"""The history of Kadr for stage 2: users, posts and the follow graph over three years, with the skew of a real
social network.

    python social.py --scale s|m|l [--seed 1] --fixtures DIR --out DIR

Deterministic: the same scale and seed give the same files. Times are integers — seconds relative to T0 (negative
is the past); `./poly import` turns them into RFC 3339 at the moment of the import (see docs/stage2.md).

Writes <out>/{users,posts,follows,blocks,likes,comments}.ndjson.gz and <out>/manifest.json. Each entity has its own random stream:
adding an entity does not change the files of the others. Stdlib only."""
import argparse, array, bisect, hashlib, io, gzip, json, math, os, random, sys, time, uuid

VERSION = 5                           # 5: the password hash is 60 characters, like a real one; 4: + likes, comments (3: + follows, blocks; the older files keep their bytes)
SCALES = {"s": 50_000, "m": 500_000, "l": 2_000_000}      # users; everything else follows from them
# Authors by how much they post over their life in the service: (tier, share of users, posts from, posts to).
# Inside a tier the count is log-uniform: more authors near the lower end. ~10 posts per user on average:
# s ≈ 0.5 M posts, m ≈ 5 M, l ≈ 20 M.
AUTHORS = [
    ("star",       0.0005, 1000, 4000),   # brands, bloggers: several posts a day for years
    ("active",     0.02,     50,  300),
    ("regular",    0.25,      5,   40),
    ("occasional", 0.30,      1,    4),
    ("silent",     0.4295,    0,    0),   # read only
]
YEAR = 365 * 86400
SPAN = 3 * YEAR                       # the service is three years old
AUTHOR_BITS = 22                      # author index in a packed post key: up to 4M users
# The follow graph. How many accounts a user follows: log-normal (median ~13, mean ~25, a long tail of people who
# follow thousands). Whom: their community (people they know), the popular accounts (preferential attachment:
# a few accounts collect a large share of all follows), anyone at random.
FOLLOWING = (2.6, 1.1, 3000)          # mu, sigma of ln(count), the cap
COMMUNITY = 150                       # people per community, on average
PICK = (0.45, 0.40)                   # shares of community and popular picks; the rest is random
PENDING = 0.25                        # a follow of a private account still waiting for approval
BLOCKERS = 0.003                      # users who block anyone (stars: all of them)
# Likes and comments (lab 04). A post is liked by followers of its author — fewer of them, in share, the bigger the
# audience: about LIKES[0] * sqrt(followers) per post, times a log-normal spread. Posts of public authors also get
# likes from strangers (hashtags, search), and a few go viral: thousands of strangers within days. Likes come soon
# after the post: median delay LIKE_DELAY[0] hours, a long tail.
LIKES = (0.3, 1.0)                    # factor, sigma of the spread
STRANGERS = 0.2                       # likes from strangers, relative to followers' (public authors only)
VIRAL = (0.001, 300, 1.3)             # share of public posts, median extra likers, sigma
LIKE_DELAY = (3.0, 1.6)               # hours: median, sigma of ln
COMMENTS = (0.06, 0.9, 3000)          # comments per like, sigma, the cap per post
REPLY = 0.35                          # a comment answers an earlier one
COMMENT_DELETED = 0.03
PASSWORD_HASH = "$2b$12$importedimportedimporteOq6eXgJ3sN7mGv2yQpLk8z1cWbHd4u"

FIRST = """anna maria olga elena irina natalia tatiana svetlana yulia ekaterina daria sofia alice emma olivia ava mia
isabella sophia charlotte amelia harper evelyn abigail emily ella elizabeth camila luna sofia avery mila aria scarlett
penelope layla chloe victoria madison eleanor grace nora riley zoey hannah hazel lily ellie violet lucy aurora savannah
audrey brooklyn bella claire skylar lea mei yuki sakura aiko hana fatima aisha zara leila noor amira priya ananya
diya ivan dmitry alexey sergey andrey mikhail nikita artem maxim pavel egor kirill roman oleg denis anton igor
liam noah oliver elijah james william benjamin lucas henry alexander mason michael ethan daniel jacob logan jackson
levi sebastian mateo jack owen theodore aiden samuel joseph john david wyatt matthew luke asher carter julian grayson
leo jayden gabriel isaac lincoln anthony hudson dylan ezra thomas charles christopher jaxon maverick josiah isaiah
andrew elias joshua nathan caleb ryan adrian miles eli nolan christian aaron cameron ezekiel colton luca landon hunter
jonathan santiago axel easton cooper jeremiah angel roman connor jameson robert greyson jordan ian carson jaxson leonardo
nicholas dominic austin everett brooks xavier kai jose parker adam jace wesley kayden silas bennett declan waylon weston
evan emmett micah ryder beau damian brayden gael rowan harrison bryson sawyer amir kingston jason giovanni vincent
ayden chase myles diego nathaniel legend jonah river tyler cole braxton george milo zachary ashton luis jasper kaiden
adriel gavin bentley calvin zion juan maxwell max ryker carlos emmanuel jayce lorenzo ivan jude august kevin malachi
elliott rhett archer karter arthur luka elliot thiago brandon camden justin jesus maddox king theo enzo matteo emiliano
dean hayden finn brody antonio abel alex tristan graham zayden judah xander miguel atlas messiah barrett tucker
timothy alan edward leon dawson eric ace victor abraham nicolas jesse charlie patrick walker joel richard beckett
blake alejandro avery grant peter oscar matias amari lukas andres arlo colt adonis kyrie steven felix preston marcus
holden emilio remington jeremy kaleb brantley bryce mark knox israel phoenix kobe nash griffin caden kenneth kyler
hayes jax rafael beckham javier maximus simon paul omar kaden kash lane bryan riley zane louis aidan paxton maximiliano
karson cash cayden emerson tobias ronan brian dallas bradley jorge walter josue khalil damien jett kairo zander
""".split()
LAST = """ivanov smirnova kuznetsov popova vasiliev petrova sokolov mikhailova novikov fedorova morozov volkova alekseev
lebedeva semenov egorova pavlov kozlova stepanov nikolaeva orlov andreeva makarov zakharova smith johnson williams
brown jones garcia miller davis rodriguez martinez hernandez lopez gonzalez wilson anderson thomas taylor moore jackson
martin lee perez thompson white harris sanchez clark ramirez lewis robinson walker young allen king wright scott
torres nguyen hill flores green adams nelson baker hall rivera campbell mitchell carter roberts gomez phillips evans
turner diaz parker cruz edwards collins reyes stewart morris morales murphy cook rogers gutierrez ortiz morgan cooper
peterson bailey reed kelly howard ramos kim cox ward richardson watson brooks chavez wood james bennett gray mendoza
ruiz hughes price alvarez castillo sanders patel myers long ross foster jimenez powell jenkins perry russell sullivan
bell coleman butler henderson barnes gonzales fisher vasquez simmons romero jordan patterson alexander hamilton graham
reynolds griffin wallace moreno west cole hayes bryant herrera gibson ellis tran medina aguilar stevens murray ford
castro marshall owens harrison fernandez mcdonald woods washington kennedy wells vargas henry chen freeman webb tucker
guzman burns crawford olson simpson porter hunter gordon mendez silva shaw snyder mason dixon munoz hunt hicks holmes
palmer wagner black robertson boyd rose stone salazar fox warren mills meyer rice schmidt garza daniels ferguson
nichols stephens soto weaver ryan gardner payne grant dunn kelley spencer hawkins arnold pierce vazquez hansen peters
santos hart bradley knight elliott cunningham duncan armstrong hudson carroll lane riley andrews alvarado ray delgado
berry perkins hoffman johnston matthews pena richards contreras willis carpenter lawrence sandoval tanaka suzuki sato
watanabe yamamoto nakamura kobayashi kato yoshida yamada sasaki yamaguchi matsumoto inoue kimura hayashi shimizu
""".split()
WORDS = """the a and of to in is it you that he was for on are with as his they be at one have this from or had by
not word but what some we can out other were all there when up use your how said an each she which do their time if
will way about many then them write would like so these her long make thing see him two has look more day could go
come did number sound no most people my over know water than call first who may down side been now find any new work
part take get place made live where after back little only round man year came show every good me give our under
name very through just form sentence great think say help low line differ turn cause much mean before move right boy
old too same tell does set three want air well also play small end put home read hand port large spell add even land
here must big high such follow act why ask men change went light kind off need house picture try us again animal
point mother world near build self earth father head stand own page should country found answer school grow study
still learn plant cover food sun four between state keep eye never last let thought city tree cross farm hard start
might story saw far sea draw left late run while press close night real life few north open seem together next white
children begin got walk example ease paper group always music those both mark often letter until mile river car feet
care second book carry took science eat room friend began idea fish mountain stop once base hear horse cut sure watch
color face wood main enough plain girl usual young ready above ever red list though feel talk bird soon body dog
family direct pose leave song measure door product black short numeral class wind question happen complete ship area
half rock order fire south problem piece told knew pass since top whole king space heard best hour better true during
hundred five remember step early hold west ground interest reach fast verb sing listen six table travel less morning
coffee sunset beach weekend travel food photo summer winter autumn spring love friends family city night mountains
""".split()
TAG_EXTRA = """кофе путешествия лето зима море горы москва питер кот собака рассвет закат осень весна фото еда
café straße niño 东京 カメラ""".split()
HOURS_ACTIVE = None   # reserved: a daily cycle needs a real T0 (see docs/stage2.md)


class Zipf:
    """Ranks 0..n-1 with weight 1 / (rank + q) ** s (q flattens the very top: Zipf-Mandelbrot)."""
    def __init__(self, n, s, q=1.0):
        acc, self.cum = 0.0, []
        for r in range(n):
            acc += 1.0 / (r + q) ** s
            self.cum.append(acc)
        self.total = acc
    def __call__(self, rng):
        return bisect.bisect_left(self.cum, rng.random() * self.total)


def uid(rng): return str(uuid.UUID(int=rng.getrandbits(128), version=4))

def b36(n):
    s = ""
    while True:
        n, r = divmod(n, 36)
        s = "0123456789abcdefghijklmnopqrstuvwxyz"[r] + s
        if not n: return s

def grown(rng, k=3.0):
    """A moment of a service that grows exponentially: offsets in (-SPAN, 0], more of them recently."""
    t = math.log1p(rng.random() * math.expm1(k)) / k
    return -int(SPAN * (1 - t))

def load_fixtures(d):
    j = lambda f: json.load(open(os.path.join(d, f), encoding="utf-8"))
    countries = sorted({c["code"].strip().upper() for c in j("countries.json")})
    languages = sorted({l["code"].strip().lower() for l in j("languages.json")})
    interests = sorted({i["slug"].strip().lower() for i in j("interests.json")})
    return countries, languages, interests

def writer(path):
    # mtime=0 and no file name in the gzip header: the same data gives the same bytes (and the same sha256)
    raw = gzip.GzipFile(filename="", mode="wb", fileobj=open(path, "wb"), compresslevel=1, mtime=0)
    return io.TextIOWrapper(raw, encoding="utf-8", newline="\n")

def line(o): return json.dumps(o, ensure_ascii=False, separators=(",", ":")) + "\n"

def gen_users(n, rng, fx, out):
    countries, languages, interests = fx
    cz, lz = Zipf(len(countries), 1.0), Zipf(len(languages), 1.2)
    users = []          # (id, signup offset, number of posts, deleted offset or None)
    with writer(os.path.join(out, "users.ndjson.gz")) as w:
        for i in range(n):
            first, last = rng.choice(FIRST), rng.choice(LAST)
            name = f"{first}_{last}"[:25] + "_" + b36(i)
            r, acc_ = rng.random(), 0.0
            for tier, share, lo, hi in AUTHORS:
                acc_ += share
                if r < acc_: break
            # stars have been here from the first year (a thousand posts in a week is not a star, it is a bot)
            signup = -int(SPAN * rng.uniform(0.7, 1.0)) if tier == "star" else grown(rng)
            deleted = rng.randint(signup, 0) if tier != "star" and rng.random() < 0.02 else None
            nposts = 0 if hi == 0 else int(round(math.exp(rng.uniform(math.log(lo), math.log(hi + 1)) ) - 0.5))
            nposts = max(lo, min(hi, nposts))
            u = {"id": uid(rng), "username": name, "email": f"{name}@example.com", "password_hash": PASSWORD_HASH,
                 "display_name": f"{first.capitalize()} {last.capitalize()}",
                 "bio": " ".join(rng.choices(WORDS, k=rng.randint(3, 25))).capitalize() if rng.random() < 0.4 else None,
                 "birth_date": f"{rng.randint(1960, 2008)}-{rng.randint(1, 12):02d}-{rng.randint(1, 28):02d}" if rng.random() < 0.7 else None,
                 "country": countries[cz(rng)] if rng.random() < 0.8 else None,
                 "languages": list(dict.fromkeys(languages[lz(rng)] for _ in range(rng.choice((1, 1, 1, 2, 2, 3))))),
                 "interests": rng.sample(interests, rng.choice((0, 0, 1, 2, 3, 5))),
                 "created_at": signup, "updated_at": rng.randint(signup, deleted if deleted is not None else 0),
                 "deleted_at": deleted, "is_private": rng.random() < 0.1}
            users.append((u["id"], signup, nposts, deleted, tier, u["is_private"]))
            w.write(line(u))
    return users

def make_tags(rng, n):
    tags, seen = [], set()
    while len(tags) < n:
        r = rng.random()
        if r < 0.55: t = rng.choice(WORDS)
        elif r < 0.9: t = rng.choice(WORDS) + rng.choice(WORDS)
        elif r < 0.97: t = rng.choice(WORDS) + str(rng.randint(1, 2030))
        else: t = rng.choice(TAG_EXTRA) + (rng.choice(WORDS) if rng.random() < 0.5 else "")
        if t not in seen and len(t) <= 50: seen.add(t); tags.append(t)
    # the most popular tags are plain words; combinations and numbers live in the long tail
    plain = [t for t in tags if t in WORDS]
    rest = [t for t in tags if t not in WORDS]
    rng.shuffle(plain); rng.shuffle(rest)
    return plain + rest

def gen_posts(rng, users, out):
    # every author writes their count of posts between signing up and now (or their deletion), more often recently
    n = sum(u[2] for u in users)
    tags = make_tags(rng, max(2_000, n // 25))
    tz = Zipf(len(tags), 1.0, q=8)
    bursts = []        # viral tags: a few days of fame
    for _ in range(max(10, n // 50_000)):
        start = grown(rng)
        bursts.append((start, min(0, start + rng.randint(1, 5) * 86400), f"{rng.choice(WORDS)}{rng.choice(WORDS)}challenge"[:50]))
    print(f"  posts: {n:,}", file=sys.stderr, flush=True)
    # The old app exports in creation order, so the plan is sorted by (created, author). At scale l that is ~17M
    # posts: a list of tuples would take ~2 GB. Instead each post is one int64 — (created + SPAN) << 22 | author —
    # in a compact array per 30 days; the buckets are sorted one at a time (the same order as sorting tuples).
    assert len(users) < 1 << AUTHOR_BITS
    month = 30 * 86400
    buckets = [array.array("q") for _ in range(SPAN // month + 2)]
    for a, (_, signup, nposts, deleted, *_) in enumerate(users):
        end = deleted if deleted is not None else 0
        for _ in range(nposts):
            created = end - int((end - signup) * rng.random() ** 1.6) + SPAN      # >= 0
            buckets[created // month].append(created << AUTHOR_BITS | a)
    print("  posts: writing", file=sys.stderr, flush=True)
    def plan():
        mask = (1 << AUTHOR_BITS) - 1
        for i, b in enumerate(buckets):
            keys = sorted(b); buckets[i] = None
            for k in keys: yield (k >> AUTHOR_BITS) - SPAN, k & mask
    with writer(os.path.join(out, "posts.ndjson.gz")) as w:
        for created, a in plan():
            words = rng.choices(WORDS, k=rng.randint(2, 30))
            pt = [tags[tz(rng)] for _ in range(rng.choice((0, 0, 1, 1, 2, 3, 4, 6)))]
            pt += [b[2] for b in bursts if b[0] <= created <= b[1] and rng.random() < 0.15]
            for t in pt: words.insert(rng.randint(0, len(words)), "#" + t)
            media = []
            for _ in range(rng.choice((1, 1, 1, 1, 2, 3, 4))):
                video = rng.random() < 0.15
                wd, ht = rng.choice(((1080, 1080), (1080, 1350), (1080, 1920), (1920, 1080), (720, 1280)))
                media.append({"kind": "video" if video else "photo",
                              "url": f"https://cdn.kadr.example/m/{rng.getrandbits(64):016x}.{'mp4' if video else 'jpg'}",
                              "width": wd, "height": ht, "duration_ms": rng.randint(1000, 600000) if video else None,
                              "alt": None})
            edited = min(0, created + rng.randint(60, 2 * 86400)) if rng.random() < 0.05 else None
            w.write(line({"id": uid(rng), "author_id": users[a][0], "text": " ".join(words)[:2200], "media": media,
                          "created_at": created, "edited_at": edited}))
    return n

def gen_graph(rng, users, out):
    """follows.ndjson.gz (grouped by follower, as a dump of the old app's table) and blocks.ndjson.gz.
    A relation exists only while both users do: its time is between both signups and both deletions."""
    n = len(users)
    tiers = {t[0]: i for i, t in enumerate(AUTHORS)}
    # popularity: stars first, then active authors, ... with some mixing between neighbouring tiers
    by_rank = sorted(range(n), key=lambda i: tiers[users[i][4]] + rng.random() * 1.5)
    popular = Zipf(n, 1.0, q=2)
    ncomm = max(1, n // COMMUNITY)
    comm = [rng.randrange(ncomm) for _ in range(n)]
    members = [array.array("l") for _ in range(ncomm)]
    for i, c in enumerate(comm): members[c].append(i)
    def window(a, b):
        start = max(users[a][1], users[b][1])
        ends = [d for d in (users[a][3], users[b][3]) if d is not None]
        return start, min(ends + [0])
    def when(start, end): return end - int((end - start) * rng.random() ** 1.6)   # more of them recently
    def other(a):
        r = rng.random()
        if r < PICK[0]: m = members[comm[a]]; return m[rng.randrange(len(m))]
        if r < PICK[0] + PICK[1]: return by_rank[popular(rng)]
        return rng.randrange(n)
    following = (array.array("i"), array.array("i"))       # (target, follower) of `following` relations, for likes
    blocked, nblocks = set(), 0          # pairs a*n+b in both orders: a block and a follow never coexist
    with writer(os.path.join(out, "blocks.ndjson.gz")) as w:
        for a in range(n):
            star = users[a][4] == "star"
            if not star and rng.random() >= BLOCKERS: continue
            for _ in range(rng.randint(20, 200) if star else rng.randint(1, 5)):
                b = rng.randrange(n) if rng.random() < 0.5 else other(a)
                if b == a or a * n + b in blocked: continue
                start, end = window(a, b)
                if start >= end: continue
                blocked.add(a * n + b); blocked.add(b * n + a); nblocks += 1
                w.write(line({"blocker_id": users[a][0], "blocked_id": users[b][0], "created_at": when(start, end)}))
    print(f"  blocks: {nblocks:,}", file=sys.stderr, flush=True)
    mu, sigma, cap = FOLLOWING
    nfollows = npending = 0
    with writer(os.path.join(out, "follows.ndjson.gz")) as w:
        for a in range(n):
            want = min(cap, n - 1, int(rng.lognormvariate(mu, sigma)))
            seen = set()
            for _ in range(want * 2):
                if len(seen) >= want: break
                b = other(a)
                if b == a or b in seen or a * n + b in blocked: continue
                start, end = window(a, b)
                if start >= end: continue
                seen.add(b)
                t = when(start, end)
                if not users[b][5]:
                    o = {"status": "following", "requested_at": t, "followed_at": t}
                elif rng.random() < PENDING:
                    o = {"status": "requested", "requested_at": t, "followed_at": None}; npending += 1
                else:   # approved some time after the request
                    o = {"status": "following", "requested_at": max(start, t - rng.randint(0, 3 * 86400)), "followed_at": t}
                w.write(line({"follower_id": users[a][0], "target_id": users[b][0], **o}))
                if o["status"] == "following": following[0].append(b); following[1].append(a)
                nfollows += 1
            if a % 100_000 == 0 and a:
                print(f"  follows: {a:,} / {n:,} users", file=sys.stderr, flush=True)
    print(f"  follows: {nfollows:,} ({npending:,} pending)", file=sys.stderr, flush=True)
    # followers of each account as one array (CSR): followers of b are fol[start[b]:start[b + 1]]
    targets, followers = following
    start = array.array("l", [0]) * (n + 1)
    for b in targets: start[b + 1] += 1
    for b in range(n): start[b + 1] += start[b]
    fol, pos = array.array("i", [0]) * len(targets), array.array("l", start)
    for b, a in zip(targets, followers):
        fol[pos[b]] = a; pos[b] += 1
    return nfollows, nblocks, (start, fol), blocked

def gen_activity(rng, users, graph, blocked, out):
    """likes.ndjson.gz and comments.ndjson.gz, grouped by post in the order of posts.ndjson.gz (read back: the
    posts are not kept in memory). Every like and comment is possible at its moment: both users exist, they do not
    block each other, a reply answers a comment that is not gone. One thing is NOT matched with the time: a private
    author's posts are liked and commented by the followers of today, also before they followed (as if the account
    had been public then). Likes of users deleted later stay: they stop counting, and count again on restore."""
    n = len(users)
    start, fol = graph
    index = {u[0]: i for i, u in enumerate(users)}
    words = WORDS
    alive = lambda i, t: users[i][1] <= t and (users[i][3] is None or t < users[i][3])
    def delay(): return int(3600 * math.exp(rng.gauss(math.log(LIKE_DELAY[0]), LIKE_DELAY[1])))
    nlikes = ncomments = 0
    with gzip.open(os.path.join(out, "posts.ndjson.gz"), "rt", encoding="utf-8") as src, \
         writer(os.path.join(out, "likes.ndjson.gz")) as wl, writer(os.path.join(out, "comments.ndjson.gz")) as wc:
        for k, row in enumerate(src):
            p = json.loads(row)
            a, created = index[p["author_id"]], p["created_at"]
            end = users[a][3] if users[a][3] is not None else 0          # nothing happens to a post after its author left
            public = not users[a][5]
            f0, f1 = start[a], start[a + 1]
            mean = LIKES[0] * math.sqrt(f1 - f0) * math.exp(rng.gauss(0, LIKES[1]))
            who = [fol[f0 + j] for j in rng.sample(range(f1 - f0), min(f1 - f0, int(mean)))]
            if public:
                extra = int(STRANGERS * mean + rng.random())
                if rng.random() < VIRAL[0]: extra += int(min(n * 0.4, VIRAL[1] * math.exp(rng.gauss(0, VIRAL[2]))))
                who += [rng.randrange(n) for _ in range(extra)]
            likes, seen = [], set()
            for i in who:
                if i == a or i in seen or a * n + i in blocked: continue
                t = created + delay()
                if t >= end or not alive(i, t): continue
                seen.add(i); likes.append((t, i))
            likes.sort()
            for t, i in likes: wl.write(line({"post_id": p["id"], "user_id": users[i][0], "created_at": t}))
            nlikes += len(likes)
            # comments: mostly by the people who liked it
            nc = min(COMMENTS[2], int(len(likes) * COMMENTS[0] * math.exp(rng.gauss(0, COMMENTS[1])) + rng.random()))
            if not nc: continue
            pool = [i for _, i in likes] or who
            if not pool: continue
            times = sorted(created + delay() for _ in range(nc))
            done = []                    # (id, author, thread, deleted_at) of the comments written so far
            for t in times:
                if t >= end: break
                i = a if rng.random() < 0.1 else pool[rng.randrange(len(pool))]     # authors answer under their posts
                if not alive(i, t) or a * n + i in blocked: continue
                thread = reply = None
                if done and rng.random() < REPLY:
                    c = done[rng.randrange(len(done))]
                    j = c[1]
                    if (c[3] is None or c[3] > t) and alive(j, t) and j * n + i not in blocked:
                        thread, reply = c[2] or c[0], c[0]
                cid = uid(rng)
                deleted = rng.randint(t, end) if rng.random() < COMMENT_DELETED else None
                text = " ".join(rng.choices(words, k=rng.randint(1, 25))).capitalize()
                wc.write(line({"id": cid, "post_id": p["id"], "thread_id": thread, "reply_to_id": reply, "author_id": users[i][0],
                               "text": text, "created_at": t, "deleted_at": deleted}))
                done.append((cid, i, thread, deleted))
                ncomments += 1
            if k % 1_000_000 == 0 and k:
                print(f"  likes: {k:,} posts", file=sys.stderr, flush=True)
    print(f"  likes: {nlikes:,}, comments: {ncomments:,}", file=sys.stderr, flush=True)
    return nlikes, ncomments

def sha256_of(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""): h.update(chunk)
    return h.hexdigest()

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--scale", choices=SCALES, default="s")
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--fixtures", required=True)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    n_users = SCALES[a.scale]
    t = time.time()
    fx = load_fixtures(a.fixtures)
    print(f"users: {n_users:,}", file=sys.stderr, flush=True)
    users = gen_users(n_users, random.Random(f"{a.seed}:users"), fx, a.out)
    print("posts", file=sys.stderr, flush=True)
    n_posts = gen_posts(random.Random(f"{a.seed}:posts"), users, a.out)
    print("graph", file=sys.stderr, flush=True)
    n_follows, n_blocks, graph, blocked = gen_graph(random.Random(f"{a.seed}:graph"), users, a.out)
    print("likes", file=sys.stderr, flush=True)
    n_likes, n_comments = gen_activity(random.Random(f"{a.seed}:likes"), users, graph, blocked, a.out)
    del graph, blocked
    manifest = {"generator": "social", "version": VERSION, "scale": a.scale, "seed": a.seed,
                "entities": [{"name": "users", "file": "users.ndjson.gz", "lines": n_users},
                             {"name": "posts", "file": "posts.ndjson.gz", "lines": n_posts},
                             {"name": "follows", "file": "follows.ndjson.gz", "lines": n_follows},
                             {"name": "blocks", "file": "blocks.ndjson.gz", "lines": n_blocks},
                             {"name": "likes", "file": "likes.ndjson.gz", "lines": n_likes},
                             {"name": "comments", "file": "comments.ndjson.gz", "lines": n_comments}],
                "authors": [{"tier": t_, "share": sh, "posts": [lo, hi]} for t_, sh, lo, hi in AUTHORS],
                "seconds": round(time.time() - t, 1)}
    for e in manifest["entities"]: e["sha256"] = sha256_of(os.path.join(a.out, e["file"]))   # the importer checks it
    json.dump(manifest, open(os.path.join(a.out, "manifest.json"), "w"), indent=1)
    print(f"done in {manifest['seconds']} s", file=sys.stderr)

if __name__ == "__main__":
    main()
