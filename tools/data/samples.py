"""Samples of keys for the load phase, taken from a dataset: who and what the load asks about.

    python samples.py <dataset dir>        → <dataset dir>/samples.json (once)

Every list is drawn *with replacement* by weight, so picking uniformly from it in k6 gives the skew:
- authors: usernames of active users who post, by number of posts (popular authors are read more);
- tags: by how often they are used;
- posts: by recency (a post's reads fade with a half-life of 7 days), active authors only;
- countries: by number of users.
With the follow graph (lab 03):
- viewers: active users by how many accounts they follow (who follows more, browses more);
- profiles: active users by followers (a popular profile is opened more);
- follows: "follower target" pairs of `following` relations between active users (uniform), for reads as a
  follower and for unfollows; private_follows: the same with a private target;
- pending: private accounts by the number of their pending requests.
With likes and comments (lab 04), over posts of active public authors:
- hot: posts by the likes they got in the last 7 days; viral: the 3 posts with the most likes in the last day;
- liked: "user post" pairs of existing likes by active users (uniform), for unlikes and `liked_by_me`;
- commented: posts by their number of comments; threads: "comment post" of top-level comments by their number
  of replies.
Stdlib only."""
import collections, gzip, json, math, os, random, sys

def main():
    d = sys.argv[1]
    out = os.path.join(d, "samples.json")
    if os.path.exists(out): return
    rng = random.Random("samples")
    users, active = {}, set()
    countries = collections.Counter()
    with gzip.open(os.path.join(d, "users.ndjson.gz"), "rt", encoding="utf-8") as f:
        for line in f:
            u = json.loads(line)
            users[u["id"]] = u["username"]
            if u.get("deleted_at") is None:
                active.add(u["id"])
                if u.get("country"): countries[u["country"]] += 1
    per_author, tags = collections.Counter(), collections.Counter()
    recent = []                       # (weight, post id)
    with gzip.open(os.path.join(d, "posts.ndjson.gz"), "rt", encoding="utf-8") as f:
        for line in f:
            p = json.loads(line)
            if p["author_id"] not in active: continue
            per_author[p["author_id"]] += 1
            for w in p["text"].split():
                if w.startswith("#"): tags[w[1:].lower()] += 1
            age_days = -p["created_at"] / 86400
            if age_days < 90: recent.append((math.pow(0.5, age_days / 7), p["id"]))
    pick = lambda items, weights, k: rng.choices(items, weights=weights, k=k)
    a = list(per_author)
    t = list(tags)
    samples = {
        "authors": [users[x] for x in pick(a, [per_author[x] for x in a], 20_000)],
        "readers": [users[x] for x in rng.sample(sorted(active), min(20_000, len(active)))],
        "tags": pick(t, [tags[x] for x in t], 5_000),
        "posts": pick([p for _, p in recent], [w for w, _ in recent], 50_000),
        "countries": pick(list(countries), list(countries.values()), 1_000),
    }
    private = set()
    graph = os.path.join(d, "follows.ndjson.gz")
    graph_private = os.path.exists(graph)
    if graph_private:
        with gzip.open(os.path.join(d, "users.ndjson.gz"), "rt", encoding="utf-8") as f:
            for line in f:
                u = json.loads(line)
                if u.get("is_private"): private.add(u["id"])
        fin, fout, pend = collections.Counter(), collections.Counter(), collections.Counter()
        pairs, ppairs, seen, pseen = [], [], 0, 0         # reservoirs: uniform over the relations
        with gzip.open(graph, "rt", encoding="utf-8") as f:
            for line in f:
                r = json.loads(line)
                fa, fb = r["follower_id"], r["target_id"]
                if fa not in active or fb not in active: continue
                if r["status"] != "following": pend[fb] += 1; continue
                fin[fb] += 1; fout[fa] += 1
                seen += 1
                if len(pairs) < 20_000: pairs.append((fa, fb))
                elif (j := rng.randrange(seen)) < 20_000: pairs[j] = (fa, fb)
                if fb in private:
                    pseen += 1
                    if len(ppairs) < 10_000: ppairs.append((fa, fb))
                    elif (j := rng.randrange(pseen)) < 10_000: ppairs[j] = (fa, fb)
        act = sorted(active)
        p = sorted(pend)
        samples.update({
            "viewers": [users[x] for x in pick(act, [1 + fout[x] for x in act], 20_000)],
            "profiles": [users[x] for x in pick(act, [1 + fin[x] for x in act], 20_000)],
            "follows": [f"{users[x]} {users[y]}" for x, y in pairs],
            "private_follows": [f"{users[x]} {users[y]}" for x, y in ppairs],
            "pending": [users[x] for x in pick(p, [pend[x] for x in p], 2_000)] if p else [],
        })
    likes = os.path.join(d, "likes.ndjson.gz")
    if os.path.exists(likes):
        week, day, pairs, seen = collections.Counter(), collections.Counter(), [], 0
        with gzip.open(likes, "rt", encoding="utf-8") as f:
            for line in f:
                r = json.loads(line)
                if r["created_at"] > -7 * 86400:
                    week[r["post_id"]] += 1
                    if r["created_at"] > -86400: day[r["post_id"]] += 1
                if r["user_id"] not in active: continue
                seen += 1
                if len(pairs) < 20_000: pairs.append((r["user_id"], r["post_id"]))
                elif (j := rng.randrange(seen)) < 20_000: pairs[j] = (r["user_id"], r["post_id"])
        ncom, nrep = collections.Counter(), collections.Counter()
        with gzip.open(os.path.join(d, "comments.ndjson.gz"), "rt", encoding="utf-8") as f:
            for line in f:
                c = json.loads(line)
                if c["deleted_at"] is not None or c["author_id"] not in active: continue
                ncom[c["post_id"]] += 1
                if c["thread_id"]: nrep[c["thread_id"]] += 1
        # which of the candidate posts are by active public authors
        cand = set(week) | set(ncom) | {p for _, p in pairs}
        public = {u for u in active if u not in private} if graph_private else active
        open_post = set()
        with gzip.open(os.path.join(d, "posts.ndjson.gz"), "rt", encoding="utf-8") as f:
            for line in f:
                p = json.loads(line)
                if p["id"] in cand and p["author_id"] in public: open_post.add(p["id"])
        tops = {}
        with gzip.open(os.path.join(d, "comments.ndjson.gz"), "rt", encoding="utf-8") as f:
            for line in f:
                c = json.loads(line)
                if c["thread_id"] is None and c["id"] in nrep and c["post_id"] in open_post: tops[f"{c['id']} {c['post_id']}"] = nrep[c["id"]]
        h = [x for x in week if x in open_post]
        cm = [x for x in ncom if x in open_post]
        th = list(tops)
        samples.update({
            "hot": pick(h, [week[x] for x in h], 20_000) if h else [],
            "viral": [x for x, _ in day.most_common() if x in open_post][:3],
            "liked": [f"{users[u]} {p}" for u, p in pairs],
            "commented": pick(cm, [ncom[x] for x in cm], 20_000) if cm else [],
            "threads": pick(th, [tops[x] for x in th], 10_000) if th else [],
        })
    tmp = out + ".tmp"
    json.dump(samples, open(tmp, "w"))
    os.replace(tmp, out)
    print(f"samples: {len(per_author):,} authors, {len(t):,} tags, {len(recent):,} recent posts", file=sys.stderr)

if __name__ == "__main__":
    main()
