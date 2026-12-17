"""Compares the answers of the service with the imported dataset, through the API, at full volume.

    python verify.py <dataset dir> <import state file> <app url>

Read only. It picks users, posts, hashtags, lists and searches (always the same ones for a dataset: the biggest, some
in the middle, the odd ones: deleted, private, blocked, placeholders), computes the right answers from the data files
and the contracts, and asks the service.

If the state file says the data was `touched` (by `poly load` or the tests), the answers may contain more: what
was written after the import (T0) or by users the dataset does not know. The load removes only the likes and follows listed
in samples.json, so only those may be missing. Lists must still agree with their counters, so a lost or a doubled
increment is seen. Rankings keep their lower bound: what was in the dataset and beats the last item shown must be
there. The few answers that cannot be known any more are skipped, and the output says which.
What does not depend on the data is checked always, whatever was written, for new items too: the fields, the order, no item
twice, the period and the filters of the request.
Stdlib only."""
import argparse, collections, datetime as dt, gzip, heapq, http.client, json, os, random, re, sys, time, traceback, unicodedata
from array import array
from urllib.parse import quote, urlencode, urlparse
from importlib.util import spec_from_file_location, module_from_spec

_s = spec_from_file_location("importer", os.path.join(os.path.dirname(os.path.abspath(__file__)), "importer.py"))
importer = module_from_spec(_s); _s.loader.exec_module(importer)

DAY = 86400
MAX_PAGES = 300                  # of 100 items: a list longer than that is compared as far as it was read
TIMEOUT = 30
STAMP = re.compile(r"\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(\.\d+)?Z")
GIVE_UP = 4                      # a group stops after this many requests without an answer

# ───────────── the rules of the contracts ─────────────
def is_tag_char(c): return c == "_" or unicodedata.category(c)[0] in "LM" or unicodedata.category(c) == "Nd"

def hashtags(text):
    out, i, n = [], 0, len(text)
    while i < n:
        if text[i] == "#" and (i == 0 or not is_tag_char(text[i - 1])):
            j = i + 1
            while j < n and is_tag_char(text[j]): j += 1
            t = text[i + 1:j]
            if 1 <= len(t) <= 50 and any(unicodedata.category(c)[0] == "L" for c in t) and t.lower() not in out:
                out.append(t.lower())
            i = max(j, i + 1)
        else: i += 1
    return out

def media_out(m):
    return [{"kind": x["kind"], "url": x["url"], "width": x["width"], "height": x["height"],
             "duration_ms": x.get("duration_ms"), "alt": x.get("alt")} for x in m]

# ───────────── HTTP ─────────────
class NoAnswer(Exception): pass
class GiveUp(Exception): pass

class Api:
    def __init__(self, url):
        u = urlparse(url); self.host, self.port, self.c, self.n, self.dead, self.last = u.hostname, u.port or 80, None, 0, 0, ""
    def get(self, path, viewer=None):
        """(status, body). A timeout is a NoAnswer; a connection the service closed meanwhile is opened again once."""
        self.n += 1; self.last = url(path, viewer)
        for attempt in (0, 1):
            fresh = self.c is None
            try:
                if fresh: self.c = http.client.HTTPConnection(self.host, self.port, timeout=TIMEOUT)
                self.c.request("GET", path, headers={"X-Viewer": quote(viewer)} if viewer else {})
                r = self.c.getresponse(); raw = r.read()
                try: return r.status, json.loads(raw) if raw else None
                except ValueError: return r.status, raw[:200].decode(errors="replace")
            except (OSError, http.client.HTTPException) as e:
                self.c.close(); self.c = None
                if not fresh and not isinstance(e, TimeoutError): continue
                self.dead += 1
                why = f"no answer in {TIMEOUT} s" if isinstance(e, TimeoutError) else f"{type(e).__name__}: {e}"
                if self.dead >= GIVE_UP: raise GiveUp(why)
                raise NoAnswer(why)

def url(path, viewer=None): return f"GET {path}" + (f"   X-Viewer: {viewer}" if viewer else "")
def short(x, n=160): s = json.dumps(x, ensure_ascii=False) if not isinstance(x, str) else x; return s if len(s) <= n else s[:n] + "…"

# ───────────── the report ─────────────
class Report:
    def __init__(self, api):
        self.api, self.failed, self.total = api, 0, 0
        self.silent = 0                  # requests without an answer: too slow, not wrong
    def group(self, title, fn):
        self.bad, self.slow, self.checks, self.api.dead = [], [], 0, 0
        t, n = time.time(), self.api.n
        try: fn()
        except GiveUp as e: self.slow.append(f"{GIVE_UP} requests without an answer ({e}): the rest of this group is skipped")
        except (TypeError, AttributeError, KeyError, ValueError, IndexError) as e:      # a field of another type than the contract says
            at = traceback.extract_tb(e.__traceback__)[-1]
            self.checks += 1
            self.bad.append(f"{self.api.last}\nan answer of an unexpected shape, the rest of this group is skipped ({type(e).__name__}: {e}; verify.py:{at.lineno})")
        self.total += self.checks; self.failed += len(self.bad); self.silent += len(self.slow)
        mark = "\033[31m✗\033[0m" if self.bad else "\033[33m?\033[0m" if self.slow else "\033[32m✓\033[0m"
        print(f"  {mark} {title:<52} {self.api.n - n:>5} req {time.time() - t:>6.1f} s"
              + (f"   {len(self.bad)} wrong" if self.bad else "") + (f"   {len(self.slow)} without an answer" if self.slow else ""), flush=True)
        for b in self.slow: print("      " + b.replace("\n", "\n        "))
        for b in self.bad[:3]: print("      " + b.replace("\n", "\n        "))
        if len(self.bad) > 3: print(f"      … and {len(self.bad) - 3} more")
    def ok(self, cond, where, what):
        self.checks += 1
        if not cond: self.bad.append(f"{where}\n{what}")
        return bool(cond)
    def eq(self, got, want, where, name):
        return self.ok(got == want, where, f"{name}: got {short(got)}, expected {short(want)}")

# ───────────── the dataset ─────────────
def load_effects(state):
    """Only social/03 changes the imported graph, only social/04 changes likes.
    Before load_labs was recorded, touched could mean either or both."""
    loads = state.get("load_labs", [3, 4] if state.get("touched") else [])
    return 3 in loads, 4 in loads

class Data:
    """Reads the files in a few passes and keeps only what the checks need (a scale m dataset does not fit in memory)."""
    def __init__(self, d, state):
        self.dir, self.state, self.lab = d, state, int(state["lab"])
        self.t0 = dt.datetime.fromisoformat(state["t0"])
        self.T0 = importer.rfc3339(self.t0, 0)
        # the last moment of the history is T0 itself: periods that end "now" end a millisecond later, and what the
        # service writes after the import is later than that
        self.END = importer.rfc3339(self.t0 + dt.timedelta(milliseconds=1), 0)
        self.touched = bool(state.get("touched"))
        self.graph_changed, self.likes_changed = load_effects(state)
        self.rng = random.Random("verify")
        self.man = {e["name"]: e["lines"] for e in json.load(open(os.path.join(d, "manifest.json")))["entities"]}
        smp = {}
        if self.touched and os.path.exists(os.path.join(d, "samples.json")): smp = json.load(open(os.path.join(d, "samples.json")))
        self.users()
        ix = self.by_name
        self.gone_follows = {(ix[a], ix[b]) for a, b in (x.split(" ") for x in smp.get("follows", []))} if self.lab >= 3 and self.graph_changed else set()
        self.gone_likes = {(ix[a], p) for a, p in (x.split(" ") for x in smp.get("liked", []))} if self.lab >= 4 and self.likes_changed else set()
        if self.lab >= 3: self.graph()
        self.posts_count()
        self.choose()
        if self.lab >= 4: self.activity_count()
        self.posts_keep()
        if self.lab >= 4: self.activity_keep()

    def at(self, off): return None if off is None else importer.rfc3339(self.t0, off)
    def read(self, name):
        with gzip.open(os.path.join(self.dir, name + ".ndjson.gz"), "rt", encoding="utf-8") as f:
            for line in f: yield json.loads(line)

    def users(self):
        n = self.man["users"]
        want = set(self.rng.sample(range(n), min(60, n)))
        self.uid, self.name, self.show, self.country = {}, [], [], []
        self.active, self.private = bytearray(n), bytearray(n)
        self.full, deleted = {}, 0
        for i, u in enumerate(self.read("users")):
            self.uid[u["id"]] = i; self.name.append(u["username"]); self.show.append(u["display_name"]); self.country.append(u["country"])
            self.active[i] = u["deleted_at"] is None
            self.private[i] = self.lab >= 3 and bool(u.get("is_private"))
            if not self.active[i]: deleted += 1
            if i in want or (not self.active[i] and deleted <= 10): self.full[i] = u
        self.n = n
        self.by_name = {x: i for i, x in enumerate(self.name)}

    def graph(self):
        n = self.n
        self.blocks = {}                                  # (blocker, blocked) -> time
        for b in self.read("blocks"): self.blocks[self.uid[b["blocker_id"]], self.uid[b["blocked_id"]]] = b["created_at"]
        self.fa, self.fb, self.fs, self.ft = array("i"), array("i"), bytearray(), array("q")
        self.start = {}                                   # the lines are grouped by follower
        self.fin, self.fout, self.pend = array("i", [0]) * n, array("i", [0]) * n, array("i", [0]) * n
        for k, r in enumerate(self.read("follows")):
            a, b = self.uid[r["follower_id"]], self.uid[r["target_id"]]
            f = r["status"] == "following"
            self.start.setdefault(a, k)
            self.fa.append(a); self.fb.append(b); self.fs.append(f); self.ft.append(r["followed_at"] if f else r["requested_at"])
            if not f:
                if self.active[a]: self.pend[b] += 1
                continue
            if self.active[a]: self.fin[b] += 1
            if self.active[b]: self.fout[a] += 1
    def out(self, a):
        """a's relations: {target: (following, time)}"""
        k, res = self.start.get(a), {}
        while k is not None and k < len(self.fa) and self.fa[k] == a: res[self.fb[k]] = (bool(self.fs[k]), self.ft[k]); k += 1
        return res
    def into(self, targets):
        """{target: {follower: (following, time)}} for a few targets, in one scan"""
        res = {t: {} for t in targets}
        for k, b in enumerate(self.fb):
            if b in res: res[b][self.fa[k]] = (bool(self.fs[k]), self.ft[k])
        return res

    def is_open(self, a): return self.active[a] and not self.private[a]
    def hidden(self, a, v): return not self.active[a] or (v is not None and self.lab >= 3 and (a, v) in self.blocks)
    def visible(self, a, v):
        if v is None: return bool(self.is_open(a))
        if not self.active[a] or (a, v) in self.blocks or (v, a) in self.blocks: return False
        return not self.private[a] or v == a or self.rel[v].get(a, (False,))[0]
    def unsure(self, a, v):
        """after a load: the viewer may have unfollowed this private author"""
        return self.touched and v is not None and bool(self.private[a]) and (v, a) in self.gone_follows

    def posts_count(self):
        self.nposts = array("i", [0]) * self.n
        self.tag_n, self.tag_last, closed = collections.Counter(), {}, set()
        pick = set(self.rng.sample(range(self.man["posts"]), min(120, self.man["posts"])))
        self.random_posts, self.phrase = set(), None
        for k, p in enumerate(self.read("posts")):
            a = self.uid[p["author_id"]]
            self.nposts[a] += 1
            tags = hashtags(p["text"])
            if self.is_open(a):
                for t in tags:
                    self.tag_n[t] += 1
                    if p["created_at"] > self.tag_last.get(t, -1 << 60): self.tag_last[t] = p["created_at"]
            else: closed.update(tags)
            if k in pick:
                self.random_posts.add(p["id"])
                w = [x for x in p["text"].split() if not x.startswith("#")]
                if self.phrase is None and self.is_open(a) and len(w) > 3: self.phrase = " ".join(w[1:3])
        self.closed_tags = sorted(closed - set(self.tag_n))

    def choose(self):
        rng, every = self.rng, range(self.n)
        posting = sorted((i for i in every if self.nposts[i] and self.is_open(i)), key=lambda i: (-self.nposts[i], i))
        self.authors = posting[:2] + rng.sample(posting, min(6, len(posting)))
        self.quiet = next((i for i in every if not self.nposts[i] and self.is_open(i)), None)
        self.deleted_author = next((i for i in every if self.nposts[i] and not self.active[i]), None)
        tags = sorted(self.tag_n, key=lambda t: (-self.tag_n[t], t))
        pos = [0, 4, 20, 100, 500, 2000, len(tags) // 2, len(tags) - 1]
        self.tags = list(dict.fromkeys([tags[p] for p in pos if p < len(tags)] + [t for t in tags if not t.isascii()][:2]))
        self.rank = tags
        self.viewers, self.rel = [], {}
        if self.lab >= 3:
            act = [i for i in every if self.active[i]]
            by_out = sorted(act, key=lambda i: (-self.fout[i], i))
            blocked = collections.Counter(b for a, b in self.blocks if self.active[a] and self.active[b])
            # the one who follows the most, two ordinary ones, the most blocked one, one who blocks
            v = [by_out[0], by_out[len(by_out) // 10], by_out[len(by_out) // 2]]
            v += [x for x, _ in blocked.most_common(1)] + [a for a, b in list(self.blocks) if self.active[a] and self.nposts[b]][:1]
            self.viewers = list(dict.fromkeys(v))
            self.rel = {x: self.out(x) for x in self.viewers}

    def searches(self):
        d30, year = -30 * DAY, -365 * DAY
        t, top, c = self.rank, self.authors[0], collections.Counter(self.country[i] for i in range(self.n) if self.active[i] and self.country[i]).most_common(4)
        mid = t[min(60, len(t) - 1)]
        code = lambda k: c[min(k, len(c) - 1)][0]
        S = [({"tags": f"{t[0]},{t[1]}"}, lambda p, a: {t[0], t[1]} <= set(p["tags"])),
             ({"tags": f"{mid},{self.tags[-1]}", "tags_mode": "any"}, lambda p, a: mid in p["tags"] or self.tags[-1] in p["tags"]),
             ({"tags": t[0], "country": code(0), "from": d30}, lambda p, a: t[0] in p["tags"] and self.country[a] == code(0) and p["created_at"] >= d30),
             ({"country": code(3), "media": "video", "from": year}, lambda p, a: self.country[a] == code(3) and p["created_at"] >= year and any(m["kind"] == "video" for m in p["media"])),
             ({"author": self.name[top], "media": "photo", "from": year}, lambda p, a: a == top and p["created_at"] >= year and any(m["kind"] == "photo" for m in p["media"]))]
        if self.phrase: S.append(({"q": self.phrase.upper()}, lambda p, a: self.phrase.lower() in p["text"].lower()))
        return S

    def activity_count(self):
        """likes of the last day / week / 30 days per post; comments per post; posts with a placeholder"""
        self.windows = {1: collections.Counter(), 7: collections.Counter(), 30: collections.Counter()}
        for r in self.read("likes"):
            t = r["created_at"]
            if t < -30 * DAY or not self.active[self.uid[r["user_id"]]]: continue
            for d, c in self.windows.items():
                if t >= -d * DAY: c[r["post_id"]] += 1
        per, gone, self.holders = collections.Counter(), set(), []
        for c in self.read("comments"):
            if c["deleted_at"] is not None or not self.active[self.uid[c["author_id"]]]:
                if c["thread_id"] is None: gone.add(c["id"])
                continue
            per[c["post_id"]] += 1
            if c["thread_id"] in gone and len(self.holders) < 40 and c["post_id"] not in self.holders: self.holders.append(c["post_id"])
        self.hot_ids = {x for c in self.windows.values() for x, _ in c.most_common(1500)}
        self.commented = [x for x, _ in per.most_common(40)]

    def posts_keep(self):
        """P: the posts the checks look at; lists of (time, id) per author, tag and search, newest first"""
        want = set(self.random_posts)
        if self.lab >= 4: want |= self.hot_ids | set(self.commented) | set(self.holders)
        authors = set(self.authors) | ({self.deleted_author} if self.deleted_author is not None else set())
        self.closed_pairs = []                                   # (viewer, private author they follow)
        if self.lab >= 3:
            for v in self.viewers:
                x = [a for a, (f, _) in self.rel[v].items() if f and self.private[a] and self.active[a] and self.nposts[a] and (v, a) not in self.gone_follows]
                if x: self.closed_pairs.append((v, max(x, key=lambda a: (self.nposts[a], a))))
            authors |= {a for _, a in self.closed_pairs}
            self.blocked_pairs = [(v, b) for v in self.viewers for a, b in self.blocks if a == v and self.is_open(b)][:2]     # v blocked b
            self.blocking_pairs = [(v, a) for v in self.viewers for a, b in self.blocks if b == v and self.active[a]][:3]    # a blocked v
        tagset = set(self.tags)
        self.P, self.by_author, self.by_tag = {}, {a: [] for a in authors}, {t: [] for t in self.tags}
        self.S = [(params, f, []) for params, f in self.searches()]
        self.pairs = {t: collections.Counter() for t in self.tags}
        for k, p in enumerate(self.read("posts")):
            a, pid, t = self.uid[p["author_id"]], p["id"], p["created_at"]
            p["tags"] = hashtags(p["text"])
            keep = pid in want
            if a in authors: self.by_author[a].append((t, pid)); keep = True
            hit = tagset.intersection(p["tags"])
            if hit and self.active[a]:
                keep = True
                for x in hit:
                    self.by_tag[x].append((t, pid))
                    if self.is_open(a): self.pairs[x].update(y for y in p["tags"] if y != x)
            if self.is_open(a):
                for params, f, heap in self.S:
                    if f(p, a):                                  # the newest 400 are enough for 3 pages
                        (heapq.heappush if len(heap) < 400 else heapq.heappushpop)(heap, (t, pid)); keep = True
            if keep: self.P[pid] = (a, t, p["text"], p["tags"], media_out(p["media"]), p["edited_at"])
        for l in list(self.by_author.values()) + list(self.by_tag.values()): l.sort(reverse=True)
        self.S = [(params, sorted(h, reverse=True)) for params, _, h in self.S]
        self.likes_n, self.comments_n, self.liked_by = collections.Counter(), collections.Counter(), set()
        self.gone_likes_n = collections.Counter(p for _, p in self.gone_likes)

    def activity_keep(self):
        pub = lambda x: x in self.P and self.is_open(self.P[x][0])
        self.walk_likes = [x for x, _ in self.windows[1].most_common(50) if pub(x)][:3] + [x for x in sorted(self.random_posts) if pub(x)][:12]
        self.walk_comments = list(dict.fromkeys([x for x in self.commented if pub(x)][:3] + [x for x in self.holders if pub(x)][:4]))
        self.likers, self.threads = {x: [] for x in self.walk_likes}, {x: [] for x in self.walk_comments}
        vs = set(self.viewers)
        for r in self.read("likes"):
            p = r["post_id"]
            if p not in self.P: continue
            u = self.uid[r["user_id"]]
            if not self.active[u]: continue
            self.likes_n[p] += 1
            if u in vs: self.liked_by.add((u, p))
            if p in self.likers: self.likers[p].append((r["created_at"], u))
        for c in self.read("comments"):
            p = c["post_id"]
            if p in self.threads: self.threads[p].append(c)
            if p in self.P and c["deleted_at"] is None and self.active[self.uid[c["author_id"]]]: self.comments_n[p] += 1

def moment(t):
    """A timestamp as something to compare: services write 10.1Z, 10.100Z or 10Z. None if it is not a timestamp."""
    if not isinstance(t, str) or not STAMP.fullmatch(t): return None
    whole, _, part = t[:-1].partition(".")
    return whole, part.ljust(9, "0")

# Does a new post belong to a feed?
def by(username): return lambda x: (x.get("author") or {}).get("username") == username
def tagged(tag): return lambda x: tag in (x.get("hashtags") or [])
def found_by(params):
    """The filters of a search. Not the country: a post does not show it."""
    def fits(x):
        have = set(x.get("hashtags") or []); tags = params.get("tags", "").split(",") if params.get("tags") else []
        hits = [t in have for t in tags]
        return ((not tags or (any(hits) if params.get("tags_mode") == "any" else all(hits)))
                and ("author" not in params or by(params["author"])(x))
                and ("media" not in params or any(isinstance(m, dict) and m.get("kind") == params["media"] for m in x.get("media") or []))
                and ("q" not in params or params["q"].lower() in str(x.get("text")).lower()))
    return fits

def plain(key):
    """The key in lower case, if every collation sorts it alike (the contracts name none): ASCII letters and digits. Else None."""
    key = key.lower()
    return key if re.fullmatch("[a-z0-9]+", key) else None

# ───────────── the checks ─────────────
class Verify:
    def __init__(self, data, api, rep): self.d, self.api, self.r = data, api, rep
    def nm(self, v): return None if v is None else self.d.name[v]
    def get(self, path, viewer=None, status=200):
        """The body, or None after reporting a wrong status or no answer."""
        w = self.nm(viewer)
        try: s, b = self.api.get(path, w)
        except NoAnswer as e: self.r.slow.append(f"{url(path, w)}\n{e}"); return None
        if s in (503, 504): self.r.slow.append(f"{url(path, w)}\nHTTP {s}"); return None
        if not self.r.ok(s == status, url(path, w), f"HTTP {s}, expected {status}: {short(b)}"): return None
        if s == 200 and not isinstance(b, dict): self.r.ok(False, url(path, w), f"not a JSON object: {short(b)}"); return None
        return b if b is not None else {}
    def items(self, b, where):
        """`items` of an answer: a list of objects, or None after reporting"""
        l = b.get("items")
        good = isinstance(l, list) and all(isinstance(x, dict) for x in l)
        return l if self.r.ok(good, where, f"`items` is not a list of objects: {short(l)}") else None
    def walk(self, path, viewer=None, pages=MAX_PAGES):
        """(items, read to the end) or None"""
        items, cur, sep, seen = [], None, "&" if "?" in path else "?", set()
        for _ in range(pages):
            b = self.get(f"{path}{sep}limit=100" + (f"&cursor={quote(str(cur), safe='')}" if cur else ""), viewer)
            if b is None: return None
            page = self.items(b, url(path, self.nm(viewer)))
            if page is None or not self.has(b, ["next_cursor"], url(path, self.nm(viewer))): return None
            items += page; cur = b.get("next_cursor")
            if not cur: return items, True
            if not self.r.ok(str(cur) not in seen, url(path, self.nm(viewer)), f"the same next_cursor again, the list never ends: {short(cur)}"): return None
            seen.add(str(cur))
            if not page: self.r.ok(False, url(path, self.nm(viewer)), "an empty page with a next_cursor"); return None
        return items, False

    def has(self, x, keys, where):
        """Fields that may be null have to be there all the same."""
        lack = [k for k in keys if k not in x]
        return self.r.ok(not lack, where, f"no field {', '.join(lack)}: {short(x)}")
    def new(self, key_user, t):
        """written after the import: allowed when something has written"""
        if not self.d.touched or moment(t) is None: return False
        return moment(t) >= moment(self.d.END) or (isinstance(key_user, str) and key_user not in self.d.by_name)
    def in_order(self, got, where, desc=True, by_key=False):
        """got: [(key, time)] of ALL the items of a list, the new ones too: each has both, none is there twice, sorted by time.
        by_key: equal times are sorted by the key, in the same direction (else in any order). False if a key or a time is missing."""
        bad = [x for x in got if not isinstance(x[0], str) or moment(x[1]) is None]
        if not self.r.ok(not bad, where, f"{len(bad)} items without a key or a time, e.g. {short(bad[:1])}"): return False
        dup = [k for k, n in collections.Counter(k for k, _ in got).items() if n > 1]
        self.r.ok(not dup, where, f"{len(dup)} items twice in the pages, e.g. {short(dup[:1])}")
        steps = [(a, b) if desc else (b, a) for a, b in zip(got, got[1:])]                       # (the later one, the earlier one)
        wrong = [(a, b) for a, b in steps if moment(a[1]) < moment(b[1])]
        self.r.ok(not wrong, where, f"not sorted by time, e.g. {short(wrong[:1])}")
        if by_key:
            wrong = [(a, b) for a, b in steps if moment(a[1]) == moment(b[1]) and plain(a[0]) and plain(b[0]) and plain(a[0]) < plain(b[0])]
            self.r.ok(not wrong, where, f"equal times are not sorted by name, e.g. {short(wrong[:1])}")
        return True
    def same(self, got, want, whole, where, desc=True, may_miss=()):
        """got, want: [(key, time)] in the order of the list, without the new ones; whole: got is the complete list.
        The order of got is checked by in_order."""
        ts = [t for _, t in got]
        if whole: must = may = dict(want)
        else:
            end = ts[-1] if ts else ("" if desc else "~")
            must = {k: t for k, t in want if (t > end if desc else t < end)}
            may = {k: t for k, t in want if (t >= end if desc else t <= end)}
        g = dict(got)
        lost = [k for k in must if k not in g and k not in may_miss]
        extra = [k for k in g if k not in may]
        of = "in the whole list" if whole else f"in the first {len(got)}"
        self.r.ok(not lost, where, f"{len(lost)} of {len(must)} items missing {of}, e.g. {short(lost[:1])}")
        self.r.ok(not extra, where, f"{len(extra)} items that should not be there {of}, e.g. {short(extra[:1])}")
        wrong = [k for k, t in got if k in may and may[k] != t]
        self.r.ok(not wrong, where, f"{len(wrong)} wrong times, e.g. {short(wrong[:1])}: got {g.get(wrong[0]) if wrong else ''}, expected {may.get(wrong[0]) if wrong else ''}")
    def count(self, got, want, where, name, may_miss=0):
        if self.d.touched: return self.r.ok(type(got) is int and got >= want - may_miss, where, f"{name}: got {short(got)}, expected at least {want - may_miss}")
        return self.r.eq(got, want, where, name)
    def ranking(self, nums, least, k, where, by):
        """nums: [(key, number)] as answered; least: the number each key has at least. Sorted, no key twice, and nothing
        left out: a key that certainly beats the last one shown (or any key, if fewer than k are shown) must be there."""
        if not self.r.ok(all(isinstance(t, str) and type(n) is int for t, n in nums), where, f"an item without its name or {by}: {short([x for x in nums if not isinstance(x[0], str) or type(x[1]) is not int][:1])}"): return False
        self.r.ok(len(nums) <= k, where, f"{len(nums)} items, the limit is {k}")
        self.r.ok(all(a[1] >= b[1] for a, b in zip(nums, nums[1:])), where, f"not sorted by {by}")
        shown = {t for t, _ in nums}
        self.r.ok(len(shown) == len(nums), where, "an item is there twice")
        last = nums[-1][1] if len(nums) >= k else 0
        lost = [(t, n) for t, n in least.items() if n > last and t not in shown]
        return self.r.ok(not lost, where, f"the top {k} by {by} has {len(nums)} items, the last one with {last}, but {short(max(lost, key=lambda x: x[1], default=''))} is not there")
    def top(self, b, key, num, truth, k, where):
        """a ranking by a counter: every number right, the biggest first, equal ones by name, nothing bigger left out"""
        got = self.items(b, where)
        if got is None: return
        nums = [(x.get(key), x.get(num)) for x in got]
        if not self.ranking(nums, truth, k, where, num) and any(type(n) is not int for _, n in nums): return
        wrong = [(a, b) for a, b in zip(nums, nums[1:]) if a[1] == b[1] and plain(a[0]) and plain(b[0]) and plain(a[0]) > plain(b[0])]
        self.r.ok(not wrong, where, f"equal {num} are not sorted by {key}, e.g. {short(wrong[:1])}")
        last, shown = nums[-1][1] if nums else 0, {t for t, _ in nums}
        ends = [plain(t) for t, n in nums if n == last and plain(t)]
        if len(nums) == k and ends:      # of the equal ones at the end the first by name; truth is a lower bound after a load: still right
            lost = [t for t, n in truth.items() if n == last and t not in shown and plain(t) and plain(t) < max(ends)]
            self.r.ok(not lost, where, f"{short(lost[:1])} has as many {num} as the last one and comes before {short(max(ends))}, but is not there")
        if self.d.touched:
            bad = [(t, n, truth[t]) for t, n in nums if n < truth[t]]
            return self.r.ok(not bad, where, f"{num} of {short(bad[0][0]) if bad else ''}: got {bad[0][1] if bad else ''}, expected at least {bad[0][2] if bad else ''}")
        bad = [(t, n, truth[t]) for t, n in nums if n != truth[t]]
        self.r.ok(not bad, where, f"{num} of {short(bad[0][0]) if bad else ''}: got {bad[0][1] if bad else ''}, expected {bad[0][2] if bad else ''}")
        self.r.eq([n for _, n in nums], [n for _, n in truth.most_common(k) if n > 0], where, f"the top {k} by {num}")

    def shape(self, x, viewer, where):
        """a post the dataset does not know (written after the import): its content is unknown, its fields are not"""
        a = x.get("author")
        good = {"id": isinstance(x.get("id"), str), "author": isinstance(a, dict) and all(isinstance(a.get(k), str) for k in ("username", "display_name")), "text": isinstance(x.get("text"), str),
                "hashtags": isinstance(x.get("hashtags"), list), "media": isinstance(x.get("media"), list),
                "created_at": moment(x.get("created_at")) is not None,
                "edited_at": "edited_at" in x and (x["edited_at"] is None or moment(x["edited_at"]) is not None)}
        if self.d.lab >= 4: good["liked_by_me"] = type(x.get("liked_by_me")) is bool and (viewer is not None or not x["liked_by_me"])
        if self.d.lab >= 4: good.update({k: type(x.get(k)) is int and x[k] >= 0 for k in ("like_count", "comment_count")})
        bad = [k for k, v in good.items() if not v]
        self.r.ok(not bad, where, f"a post with a missing or wrong {', '.join(bad)}: {short(x)}")
    def post(self, x, viewer, where):
        """one post of an answer, every field"""
        d = self.d; p = d.P.get(x.get("id"))
        if p is None: return
        a, t, text, tags, media, edited = p
        want = {"author": {"username": d.name[a], "display_name": d.show[a]}, "text": text, "hashtags": tags, "media": media,
                "created_at": d.at(t), "edited_at": d.at(edited)}
        got = {k: x.get(k) for k in want}
        if isinstance(got["author"], dict): got["author"] = {k: got["author"].get(k) for k in ("username", "display_name")}
        if isinstance(got["media"], list): got["media"] = [{k: m.get(k) for k in ("kind", "url", "width", "height", "duration_ms", "alt")} for m in got["media"]]
        where = f"{where}\npost {x['id']}"
        self.has(x, want, where)
        for k in want: self.r.eq(got[k], want[k], where, k)
        if d.lab >= 4:
            self.count(x.get("like_count"), d.likes_n[x["id"]], where, "like_count", d.gone_likes_n[x["id"]])
            self.count(x.get("comment_count"), d.comments_n[x["id"]], where, "comment_count")
            if d.likes_changed and viewer is not None: self.r.ok(type(x.get("liked_by_me")) is bool, where, f"liked_by_me: got {short(x.get('liked_by_me'))}, expected true or false")
            else: self.r.eq(x.get("liked_by_me"), viewer is not None and (viewer, x["id"]) in d.liked_by, where, "liked_by_me")
    def posts(self, path, want, viewer=None, pages=3, digest=None, whole=None, fits=None, since=None, until=None):
        """a feed: the right posts in the right order, each with the right fields. Returns the length if read to the end.
        fits(post): does a new post belong here; since, until: the period of the request"""
        d, where = self.d, url(path, self.nm(viewer))
        if digest is None:
            w = self.walk(path, viewer, pages)
            if w is None: return None
            items, whole = w
        else: items = digest
        total = len(items)
        if not self.in_order([(x.get("id"), x.get("created_at")) for x in items], where): return None
        out = [x["id"] for x in items if since and moment(x["created_at"]) < moment(since) or until and moment(x["created_at"]) >= moment(until)]      # [since, until)
        self.r.ok(not out, where, f"{len(out)} posts from outside the period, e.g. {short(out[:1])}")
        fresh = [x["id"] not in d.P and self.new((x.get("author") or {}).get("username"), x["created_at"]) for x in items]
        new = [x for x, f in zip(items, fresh) if f]
        for x in new: self.shape(x, viewer, where)
        known = [(x["id"], d.by_name.get((x.get("author") or {}).get("username"))) for x in new]
        closed = [pid for pid, a in known if a is not None and not d.visible(a, viewer) and not d.unsure(a, viewer)]
        self.r.ok(not closed, where, f"{len(closed)} new posts of authors the viewer may not see, e.g. {short(closed[:1])}")
        if fits:
            alien = [x["id"] for x in new if not fits(x)]
            self.r.ok(not alien, where, f"{len(alien)} new posts that do not fit the request, e.g. {short(alien[:1])}")
        items = [x for x, f in zip(items, fresh) if not f]
        unsure = lambda pid: d.unsure(d.P[pid][0], viewer)
        items = [x for x in items if x.get("id") not in d.P or not unsure(x["id"])]
        want = [(pid, d.at(t)) for t, pid in want if d.visible(d.P[pid][0], viewer) and not unsure(pid)]
        got = [(x.get("id"), x.get("created_at")) for x in items]
        if items or whole or not total: self.same(got, want, whole, where)
        for x in items: self.post(x, viewer, where)
        return total if whole else None

    # lab 02
    def check_users(self):
        d = self.d
        for i, u in d.full.items():
            path = f"/users/{quote(u['username'])}"
            if not d.active[i]: self.get(path, status=404); continue
            b = self.get(path)
            if b is None: continue
            self.has(b, ["bio", "birth_date", "country", "languages", "interests"], url(path))
            got = {k: b.get(k) for k in ("id", "username", "email", "display_name", "bio", "birth_date", "created_at", "updated_at")}
            for k in got: self.r.eq(got[k], d.at(u[k]) if k.endswith("_at") else u[k], url(path), k)
            code = lambda x, k: x.get(k) if isinstance(x, dict) else x
            self.r.eq(code(b.get("country"), "code"), u["country"], url(path), "country")
            self.r.eq([code(x, "code") for x in b.get("languages") or []], u["languages"], url(path), "languages")
            self.r.eq([code(x, "slug") for x in b.get("interests") or []], sorted(u["interests"]), url(path), "interests")
            if d.lab >= 3:
                self.r.eq(b.get("is_private"), bool(d.private[i]), url(path), "is_private")
                self.count(b.get("followers_count"), d.fin[i], url(path), "followers_count", sum(1 for _, t in d.gone_follows if t == i))
                self.count(b.get("following_count"), d.fout[i], url(path), "following_count", sum(1 for f, _ in d.gone_follows if f == i))
    def check_posts(self):
        d = self.d
        for pid in sorted(d.random_posts):
            a = d.P[pid][0]
            b = self.get(f"/posts/{pid}", status=200 if d.is_open(a) else 404)
            if b is not None and d.is_open(a): self.r.eq(b.get("id"), pid, url(f"/posts/{pid}"), "id"); self.post(b, None, url(f"/posts/{pid}"))
    def check_author_feeds(self):
        d = self.d
        for a in d.authors: self.posts(f"/users/{quote(d.name[a])}/posts", d.by_author[a], pages=MAX_PAGES, fits=by(d.name[a]))
        if d.quiet is not None: self.posts(f"/users/{quote(d.name[d.quiet])}/posts", [])
        if d.deleted_author is not None: self.get(f"/users/{quote(d.name[d.deleted_author])}/posts", status=404)
    def check_tags(self):
        d = self.d
        for k, t in enumerate(d.tags):
            path = f"/hashtags/{quote(t)}"
            n = self.posts(path + "/posts", d.by_tag[t], pages=MAX_PAGES if k != 1 else 3, fits=tagged(t))
            b = self.get(path)
            if b is None: continue
            self.r.eq(b.get("tag"), t, url(path), "tag")
            self.count(b.get("post_count"), d.tag_n[t], url(path), "post_count")
            if n is not None: self.r.ok(b.get("post_count") == n, url(path), f"post_count is {b.get('post_count')}, but the feed of the tag has {n} posts")
            if not self.new(None, b.get("last_post_at")): self.r.eq(b.get("last_post_at"), d.at(d.tag_last[t]), url(path), "last_post_at")
        for t in d.closed_tags[:3]:          # only deleted (and private) authors used it
            if d.touched: self.posts(f"/hashtags/{quote(t)}/posts", [], fits=tagged(t))
            else: self.get(f"/hashtags/{quote(t)}", status=404)
    def check_tag_top(self):
        d = self.d
        for t in d.tags:
            p = f"/hashtags/{quote(t)}/related?limit=20"; b = self.get(p)
            if b is not None: self.top(b, "tag", "posts", d.pairs[t], 20, url(p))
        for pre in dict.fromkeys([d.rank[0][0], d.rank[0][:2], d.rank[4][:3], d.tags[-1][:1]]):
            p = f"/hashtags?prefix={quote(pre)}&limit=20"; b = self.get(p)
            if b is None: continue
            self.r.ok(all(str(x.get("tag")).startswith(pre) for x in b.get("items") or []), url(p), "a tag without the prefix")
            self.top(b, "tag", "post_count", collections.Counter({t: n for t, n in d.tag_n.items() if t.startswith(pre)}), 20, url(p))
    def check_digest(self):
        d = self.d
        p = "/hashtag-digest?" + urlencode({"tags": ",".join(d.tags), "per_tag": 5})
        for v in [None] + d.viewers[:1]:
            b = self.get(p, v)
            if b is None: continue
            w = url(p, self.nm(v))
            self.r.eq([x.get("tag") for x in b.get("items") or []], d.tags, w, "the tags")
            for x in b.get("items") or []:
                if x.get("tag") not in d.by_tag: continue
                self.count(x.get("post_count"), d.tag_n[x["tag"]], w, f"post_count of {x['tag']}")
                self.posts(p, d.by_tag[x["tag"]], v, digest=x.get("posts") or [], whole=len(x.get("posts") or []) < 5, fits=tagged(x["tag"]))
    def check_search(self):
        d = self.d
        for params, want in d.S:
            q = {k: d.at(x) if k == "from" else x for k, x in params.items()}
            self.posts("/posts?" + urlencode({**q, "to": d.END}), want, pages=3, fits=found_by(params), since=q.get("from"), until=d.END)
    def check_stats(self):
        d = self.d
        end = d.t0.date() - dt.timedelta(days=1); start = end - dt.timedelta(days=364)
        for a in d.authors[:5]:
            p = f"/users/{quote(d.name[a])}/stats?from={start}&to={end}"; b = self.get(p)
            if b is None: continue
            days, weeks, tags = set(), collections.Counter(), collections.Counter()
            for t, pid in d.by_author[a]:
                day = dt.date.fromisoformat(d.at(t)[:10])
                if not start <= day <= end: continue
                days.add(day); weeks[day - dt.timedelta(days=day.weekday())] += 1; tags.update(d.P[pid][3])
            by, m = [], start - dt.timedelta(days=start.weekday())
            while m <= end: by.append({"week": str(m), "posts": weeks[m]}); m += dt.timedelta(days=7)
            best, run = None, 0
            for x in sorted(days):
                run = run + 1 if x - dt.timedelta(days=1) in days else 1
                if best is None or run >= best["days"]: best = {"days": run, "from": str(x - dt.timedelta(days=run - 1)), "to": str(x)}
            self.r.eq(b.get("posts"), sum(weeks.values()), url(p), "posts")
            diff = [(g, w) for g, w in zip(b.get("by_week") or [], by) if g != w]
            self.r.ok(b.get("by_week") == by, url(p), f"by_week: {len(b.get('by_week') or [])} weeks, expected {len(by)}; the first difference (got, expected): {short(diff[:1])}")
            self.r.eq(b.get("longest_streak"), best, url(p), "longest_streak")
            top = b.get("top_hashtags") or []
            self.r.ok(all(x.get("posts") == tags[x.get("tag")] for x in top) and [x.get("posts") for x in top] == [n for _, n in tags.most_common(5)],
                      url(p), f"top_hashtags: got {short(top)}, expected {short(tags.most_common(5))}")

    # lab 03
    def user_list(self, path, want, viewer, field="followed_at", may_miss=()):
        """want: [(time, user)]. Returns the length of the whole list"""
        d = self.d; w = self.walk(path, viewer)
        if w is None: return None
        items, whole = w
        got = [(x.get("username"), x.get(field)) for x in items]
        if not self.in_order(got, url(path, self.nm(viewer)), by_key=True): return None
        self.r.ok(all(isinstance(x.get("display_name"), str) for x in items), url(path, self.nm(viewer)), "a user without a display_name")
        hidden = [name for name, _ in got if name in d.by_name and d.hidden(d.by_name[name], viewer)]
        self.r.ok(not hidden, url(path, self.nm(viewer)), f"{len(hidden)} users who are deleted or hidden from the viewer, e.g. {short(hidden[:1])}")
        changed = d.likes_changed if field == "liked_at" else d.graph_changed
        if changed: got = [(name, t) for name, t in got if not self.new(name, t)]
        want = [(d.name[u], d.at(t)) for t, u in sorted(want, reverse=True) if not d.hidden(u, viewer)]
        self.same(got, want, whole, url(path, self.nm(viewer)), may_miss=may_miss)
        return len(items) if whole else None
    def check_follow_lists(self):
        d = self.d
        act = [i for i in range(d.n) if d.active[i]]
        top = sorted((i for i in act if not d.private[i]), key=lambda i: (-d.fin[i], i))
        closed = sorted((i for i in act if d.private[i]), key=lambda i: (-d.fin[i], i))
        targets = [(top[0], None), (top[len(top) // 100], None), (top[len(top) // 3], None)] + [(v, v) for v in d.viewers] + [(c, c) for c in closed[:1]]
        into = d.into({t for t, _ in targets})
        for t, v in targets:
            base = f"/users/{quote(d.name[t])}"
            b = self.get(base, v)
            lists = {"followers": [(x[1], u) for u, x in into[t].items() if x[0] and d.active[u]],
                     "following": [(x[1], u) for u, x in d.out(t).items() if x[0] and d.active[u]]}
            for what, want in lists.items():
                miss = {d.name[f if what == "followers" else g] for f, g in d.gone_follows if (g if what == "followers" else f) == t}
                n = self.user_list(f"{base}/{what}", want, v, may_miss=miss)
                if b is None: continue
                c = b.get(what + "_count")
                if d.graph_changed: self.count(c, len(want), url(base, self.nm(v)), what + "_count", len(miss))
                else: self.r.eq(c, len(want), url(base, self.nm(v)), what + "_count")
                if n is not None: self.r.ok(c == n, url(base, self.nm(v)), f"{what}_count is {c}, but the list has {n} users")
        for c in closed[:2]: self.get(f"/users/{quote(d.name[c])}/followers", status=403)
    def check_requests_blocks(self):
        d = self.d
        q = sorted((i for i in range(d.n) if d.active[i] and d.pend[i]), key=lambda i: (-d.pend[i], i))
        pick = list(dict.fromkeys(q[:2] + q[len(q) // 2:len(q) // 2 + 1]))
        into = d.into(set(pick))
        for t in pick:
            self.user_list(f"/users/{quote(d.name[t])}/follow-requests", [(x[1], u) for u, x in into[t].items() if not x[0] and d.active[u]], t, "requested_at")
        n = collections.Counter(a for a, b in d.blocks if d.active[a])
        for a, _ in n.most_common(3):
            # a user who has blocked you back is hidden, but the contract does not say whether your own block list shows them
            both = {d.name[b] for x, b in d.blocks if x == a and (b, a) in d.blocks}
            if not both: self.user_list(f"/users/{quote(d.name[a])}/blocks", [(t, b) for (x, b), t in d.blocks.items() if x == a and d.active[b]], a, "blocked_at")
    def check_visibility(self):
        d = self.d
        for v, a in d.closed_pairs:                        # a private author: a follower reads, a stranger does not
            p = f"/users/{quote(d.name[a])}/posts"
            self.posts(p, d.by_author[a], v, fits=by(d.name[a])); self.get(p, status=403)
            pid = d.by_author[a][0][1]
            b = self.get(f"/posts/{pid}", v)
            if b is not None: self.r.eq(b.get("id"), pid, url(f"/posts/{pid}", self.nm(v)), "id"); self.post(b, v, url(f"/posts/{pid}", self.nm(v)))
            self.get(f"/posts/{pid}", status=404)
        for v, a in d.blocking_pairs: self.get(f"/users/{quote(d.name[a])}", v, 404); self.get(f"/users/{quote(d.name[a])}/posts", v, 404)
        for v, b in d.blocked_pairs: self.posts(f"/users/{quote(d.name[b])}/posts", [], v)
        for v in d.viewers:
            for t in d.tags[:3] + d.tags[-2:]: self.posts(f"/hashtags/{quote(t)}/posts", d.by_tag[t], v, pages=2, fits=tagged(t))
    def check_discovery(self):
        d = self.d
        act = sorted((i for i in range(d.n) if d.is_open(i)), key=lambda i: (-d.fin[i], i))
        targets = [act[0], act[20], act[len(act) // 50]]
        into = d.into(set(targets) | set(d.viewers))
        for v in d.viewers:
            mine = [u for u, x in d.rel[v].items() if x[0] and d.active[u]]
            for u in targets:
                if u == v or d.hidden(u, v): continue
                both = [x for x in mine if into[u].get(x, (False,))[0]]
                p = f"/users/{quote(d.name[u])}/relationship"; b = self.get(p, v)
                state = lambda r: "none" if r is None else "following" if r[0] else "requested"
                want = {"following": state(d.rel[v].get(u)), "followed_by": state(into[v].get(u)), "blocking": (v, u) in d.blocks}
                if b is not None:
                    for k in want: self.r.eq(b.get(k), want[k], url(p, d.name[v]), k)
                    f = b.get("followed_by_following") or {}
                    self.r.eq(f.get("count"), len(both), url(p, d.name[v]), "followed_by_following.count")
                    self.r.eq(f.get("sample"), sorted((d.name[x] for x in both), key=str.lower)[:3], url(p, d.name[v]), "followed_by_following.sample")
                self.user_list(f"/users/{quote(d.name[u])}/known-followers", [(into[u][x][1], x) for x in both], v)
            mutual = collections.Counter()
            for u in mine: mutual.update(x for x, r in d.out(u).items() if r[0] and d.active[x])
            truth = collections.Counter({d.name[x]: n for x, n in mutual.items() if x != v and x not in d.rel[v] and (x, v) not in d.blocks and (v, x) not in d.blocks})
            p = f"/users/{quote(d.name[v])}/suggestions?limit=50"; b = self.get(p, v)
            if b is not None: self.top(b, "username", "mutual", truth, 50, url(p, d.name[v]))

    # lab 04
    def check_likes(self):
        d = self.d
        for pid in d.walk_likes:
            miss = {d.name[u] for u, p in d.gone_likes if p == pid}
            n = self.user_list(f"/posts/{pid}/likes", d.likers[pid], None, "liked_at", miss)
            b = self.get(f"/posts/{pid}")
            if b is None: continue
            self.r.eq(b.get("id"), pid, url(f"/posts/{pid}"), "id"); self.post(b, None, url(f"/posts/{pid}"))
            if n is not None: self.r.ok(b.get("like_count") == n, url(f"/posts/{pid}"), f"like_count is {b.get('like_count')}, but the list has {n} likers")
    def check_hot(self):
        d = self.d
        for v in [None] + d.viewers:
            for days, c in d.windows.items():
                p = "/posts/hot?" + urlencode({"from": d.at(-days * DAY), "to": d.END, "limit": 50}); b = self.get(p, v)
                if b is None: continue
                w = url(p, self.nm(v)); got = self.items(b, w)
                if got is None: continue
                if not self.r.ok(all(isinstance(x.get("post"), dict) for x in got), w, "an item without `post`"): continue
                for x in got: self.post(x["post"], v, w) if x["post"].get("id") in d.P else self.shape(x["post"], v, w)
                nums = [(x["post"].get("id"), x.get("likes")) for x in got]
                # nothing written after the import falls into these periods, but a like in them may have been taken back
                gone = lambda pid: d.gone_likes_n[pid] if d.touched else 0
                see = [(pid, n) for pid, n in c.most_common(1500) if d.visible(d.P[pid][0], v)]
                least = {pid: n - gone(pid) for pid, n in see if not d.unsure(d.P[pid][0], v)}
                self.ranking(nums, least, 50, w, "likes")
                if any(type(n) is not int for _, n in nums): continue
                when = [moment(x["post"].get("created_at")) or () for x in got]
                wrong = [(a[0], b[0]) for a, b, s, t in zip(nums, nums[1:], when, when[1:]) if a[1] == b[1] and s < t]
                self.r.ok(not wrong, w, f"equal likes are not sorted by the time of the post, e.g. {short(wrong[:1])}")
                if len(nums) == 50 and when[-1]:     # of the equal ones at the end, the latest posts
                    shown = {pid for pid, _ in nums}
                    lost = [pid for pid, n in least.items() if n == nums[-1][1] and pid not in shown and moment(d.at(d.P[pid][1])) > when[-1]]
                    self.r.ok(not lost, w, f"{short(lost[:1])} has as many likes as the last post and is newer, but is not there")
                self.r.ok(not [1 for pid, _ in nums if pid in d.P and not d.visible(d.P[pid][0], v) and not d.unsure(d.P[pid][0], v)], w, "a post the viewer may not see")
                bad = [(pid, n) for pid, n in nums if not c[pid] - gone(pid) <= n <= c[pid]]
                self.r.ok(not bad, w, f"likes of a post: got {short(bad[:1])}, expected {c[bad[0][0]] if bad else ''}")
                if not d.touched: self.r.eq([n for _, n in nums], heapq.nlargest(50, (n for _, n in see)), w, "the likes of the top 50")
    def comment(self, x, c, where, replies=None, reply_to=None):
        d = self.d; a = d.uid[c["author_id"]]; gone = c["deleted_at"] is not None or not d.active[a]
        want = {"post_id": c["post_id"], "thread_id": c["thread_id"], "text": None if gone else c["text"], "created_at": d.at(c["created_at"]), "deleted": gone}
        where = f"{where}\ncomment {c['id']}"
        self.has(x, [*want, "author", "reply_to"], where)
        for k in want: self.r.eq(x.get(k), want[k], where, k)
        self.r.eq((x.get("author") or {}).get("username"), None if gone else d.name[a], where, "author")
        if replies is not None: self.count(x.get("reply_count"), replies, where, "reply_count")
        if c["thread_id"]: self.r.eq((x.get("reply_to") or {}).get("username"), reply_to, where, "reply_to")
    def new_comments(self, items, pid, thread, where):
        """Comments the dataset does not know. A deleted one is shown only as a placeholder: it has replies, no text, no author."""
        def good(x):
            if x.get("post_id") != pid or x.get("thread_id") != thread or type(x.get("deleted")) is not bool: return False
            if thread is None and type(x.get("reply_count")) is not int: return False
            if x["deleted"]: return thread is None and x["reply_count"] > 0 and x["text"] is None and x["author"] is None
            a = d.by_name.get(x["author"]["username"])
            return isinstance(x["text"], str) and isinstance(x["author"]["username"], str) and (a is None or bool(d.active[a]))
        d = self.d; keys = ["id", "author", "text", "reply_to", "created_at", "deleted"]
        if not all([self.has(x, keys, where) for x in items]): return
        bad = [x for x in items if not (x["deleted"] is True or isinstance(x["author"], dict)) or not good(x)]
        self.r.ok(not bad, where, f"{len(bad)} new comments of another post or thread, or with wrong fields, e.g. {short(bad[:1])}")
    def check_comments(self):
        d = self.d
        for pid in d.walk_comments:
            cs = d.threads[pid]; byid = {c["id"]: c for c in cs}
            alive = lambda c: c["deleted_at"] is None and d.active[d.uid[c["author_id"]]]
            rep = collections.defaultdict(list)
            for c in cs:
                if c["thread_id"] and alive(c): rep[c["thread_id"]].append(c)
            tops = [c for c in cs if not c["thread_id"] and (alive(c) or rep[c["id"]])]
            path = f"/posts/{pid}/comments"; w = self.walk(path)
            if w is None: continue
            items, whole = w
            fresh = lambda x: self.new(None, x.get("created_at"))
            ends = lambda l: sorted(((c["id"], d.at(c["created_at"])) for c in l), key=lambda z: z[1])
            if not self.in_order([(x.get("id"), x.get("created_at")) for x in items], url(path), desc=False): continue
            self.same([(x.get("id"), x.get("created_at")) for x in items if not fresh(x)], ends(tops), whole, url(path), desc=False)
            self.new_comments([x for x in items if fresh(x)], pid, None, url(path))
            for x in items:
                if x.get("id") in byid: self.comment(x, byid[x["id"]], url(path), len(rep[x["id"]]))
            shown = sum(1 for x in items if not x.get("deleted")) + sum(x.get("reply_count") or 0 for x in items)
            b = self.get(f"/posts/{pid}")
            if b is not None:
                self.count(b.get("comment_count"), d.comments_n[pid], url(f"/posts/{pid}"), "comment_count")
                if whole: self.r.ok(b.get("comment_count") == shown, url(f"/posts/{pid}"), f"comment_count is {b.get('comment_count')}, but the threads have {shown} comments")
            count = {x.get("id"): x.get("reply_count") for x in items}
            look = sorted((c for c in tops if rep[c["id"]]), key=lambda c: (alive(c), -len(rep[c["id"]])))[:8]      # the placeholders first
            for c in look:
                path = f"/comments/{c['id']}/replies"; w = self.walk(path)
                if w is None: continue
                r, whole = w
                if not self.in_order([(x.get("id"), x.get("created_at")) for x in r], url(path), desc=False): continue
                self.same([(x.get("id"), x.get("created_at")) for x in r if not fresh(x)], ends(rep[c["id"]]), whole, url(path), desc=False)
                self.new_comments([x for x in r if fresh(x)], pid, c["id"], url(path))
                if whole and c["id"] in count: self.r.ok(count[c["id"]] == len(r), url(path), f"reply_count is {count[c['id']]}, but the thread has {len(r)} replies")
                for x in r:
                    if x.get("id") not in byid: continue
                    o = byid[x["id"]]; to = byid.get(o["reply_to_id"]); ta = d.uid[to["author_id"]] if to else None
                    self.comment(x, o, url(path), reply_to=d.name[ta] if ta is not None and d.active[ta] else None)

    def run(self):
        g, d = self.r.group, self.d
        g("users: every field, deleted ones are gone", self.check_users)
        g("posts by id: every field, counters", self.check_posts)
        g("author feeds, read to the end", self.check_author_feeds)
        g("hashtags: counters, feeds read to the end", self.check_tags)
        g("related hashtags, autocomplete", self.check_tag_top)
        g("hashtag digest", self.check_digest)
        g("post search", self.check_search)
        g("author statistics over a year", self.check_stats)
        if d.lab >= 3:
            g("followers, following: counters and whole lists", self.check_follow_lists)
            g("follow requests, blocks", self.check_requests_blocks)
            g("who sees what: private authors, blocks, viewers", self.check_visibility)
            if d.graph_changed: print("  - relationship, known followers, suggestions: skipped after a possible graph change")
            else: g("relationship, known followers, suggestions", self.check_discovery)
        if d.lab >= 4:
            if d.likes_changed: print("  - liked_by_me: type only for signed-in viewers after a possible like change")
            g("likes: counters and whole lists, the viral posts", self.check_likes)
            g("hot: a day, a week, a month", self.check_hot)
            g("comments: threads, placeholders, counters", self.check_comments)

def main():
    ap = argparse.ArgumentParser(); ap.add_argument("dataset"); ap.add_argument("state"); ap.add_argument("url")
    a = ap.parse_args()
    state = json.load(open(a.state)); man = json.load(open(os.path.join(a.dataset, "manifest.json")))
    if not state.get("finished"): sys.exit("the import is not finished: run poly import again")
    if state.get("fingerprint") != importer.fingerprint(a.dataset, man, int(state["lab"])):
        sys.exit("the dataset on disk is not the one that was imported (another version of the generator): poly db reset and import again")
    print("computing the right answers from the dataset…", file=sys.stderr, flush=True)
    t = time.time(); d = Data(a.dataset, state)
    print(f"ready in {time.time() - t:.0f} s: lab {d.lab}, T0 = {d.T0}" + (", the data was written to after the import" if d.touched else ""), file=sys.stderr, flush=True)
    api = Api(a.url); r = Report(api); Verify(d, api, r).run()
    print(f"\n{r.total:,} comparisons, {r.failed} wrong" + (f"; {r.silent} requests without an answer: too slow to compare" if r.silent else ""))
    if r.failed and not d.touched:
        print("Did you write to the database yourself since the import (curl, SQL)? Then the data is not the imported one any more:\n"
              "poly snapshot restore, restart your service, and run this again.")
    sys.exit(1 if r.failed or r.silent else 0)

if __name__ == "__main__":
    main()
