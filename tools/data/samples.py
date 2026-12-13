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
    graph = os.path.join(d, "follows.ndjson.gz")
    if os.path.exists(graph):
        private = set()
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
    tmp = out + ".tmp"
    json.dump(samples, open(tmp, "w"))
    os.replace(tmp, out)
    print(f"samples: {len(per_author):,} authors, {len(t):,} tags, {len(recent):,} recent posts", file=sys.stderr)

if __name__ == "__main__":
    main()
