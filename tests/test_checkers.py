"""The checkers must not call a wrong answer right: tools/data/verify.py, tools/report/report.py, tools/mocks/push.py"""
import collections, contextlib, importlib.util, io, json, pathlib, threading, time, types, unittest, urllib.request, uuid
from http.server import ThreadingHTTPServer

ROOT = pathlib.Path(__file__).resolve().parent.parent

def module(path):
    spec = importlib.util.spec_from_file_location(pathlib.Path(path).stem, ROOT / path)
    m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
    return m
verify, report, push = module("tools/data/verify.py"), module("tools/report/report.py"), module("tools/mocks/push.py")

END = "2026-01-01T00:00:00.001Z"
OLD, NEW = "2025-12-31T00:00:00.000Z", "2026-01-02T00:00:00.000Z"

def data(touched):
    """60 posts of one author; post p<i> has 100 - i likes; the load may have taken 5 likes of p0 back."""
    d = types.SimpleNamespace(touched=touched, graph_changed=touched, likes_changed=touched, lab=4, END=END, DAY=86400, name=["ann"], show=["Ann"], by_name={"ann": 0}, viewers=[],
                              random_posts={"p0"}, liked_by=set(), rank=["aa", "ab", "ac", "ad", "ae"], tags=["aa"])
    d.P = {f"p{i}": (0, OLD, "text", [], [], None) for i in range(60)}
    d.windows = {1: collections.Counter({p: 100 - i for i, p in enumerate(d.P)})}
    d.likes_n, d.comments_n = collections.Counter(d.windows[1]), collections.Counter()
    d.gone_likes_n = collections.Counter({"p0": 5})
    d.tag_n = collections.Counter({t: 50 - i for i, t in enumerate(d.rank)})
    d.pairs = {"aa": collections.Counter({"x": 9, "y": 4})}
    d.at = lambda t: t if isinstance(t, (str, type(None))) else OLD
    d.is_open, d.visible, d.unsure = lambda a: True, lambda a, v: True, lambda a, v: False
    return d

def post(d, pid):
    return {"id": pid, "author": {"username": "ann", "display_name": "Ann"}, "text": "text", "hashtags": [], "media": [], "created_at": OLD,
            "edited_at": None, "like_count": d.likes_n[pid], "comment_count": 0, "liked_by_me": False}

class Verify(unittest.TestCase):
    def test_allowed_deletions_follow_the_load_scenarios(self):
        self.assertEqual(verify.load_effects({}), (False, False))
        self.assertEqual(verify.load_effects({"touched": "load"}), (True, True))  # legacy
        for labs, expected in (([], (False, False)), ([2], (False, False)), ([4], (False, True)),
                               ([2, 3], (True, False)), ([3, 4], (True, True))):
            self.assertEqual(verify.load_effects({"touched": "tests", "load_labs": labs}), expected)

    def run_check(self, check, d, answer):
        """The wrong answers found by one group of checks; answer(path) -> body."""
        api = types.SimpleNamespace(n=0, dead=0, last="", get=lambda path, viewer=None: (200, answer(path)))
        r = verify.Report(api)
        with contextlib.redirect_stdout(io.StringIO()): r.group(check, getattr(verify.Verify(d, api, r), check))
        self.assertGreater(r.total, 0)
        return r.bad
    def both(self, check, answer, right):
        for touched in (False, True):
            with self.subTest(touched=touched):
                d = data(touched); bad = self.run_check(check, d, lambda path: answer(d, path))
                (self.assertEqual if right else self.assertNotEqual)(bad, [])

    def hot(self, d, skip=()): return {"items": [{"post": post(d, p), "likes": n} for p, n in d.windows[1].most_common(50 + len(skip)) if p not in skip]}
    def test_hot_right(self): self.both("check_hot", lambda d, _: self.hot(d), True)
    def test_hot_empty(self): self.both("check_hot", lambda d, _: {"items": []}, False)
    def test_hot_no_items(self): self.both("check_hot", lambda d, _: {}, False)
    def test_hot_one_missing(self): self.both("check_hot", lambda d, _: self.hot(d, skip=("p7",)), False)
    def test_hot_hollow_posts(self): self.both("check_hot", lambda d, _: {"items": [{"post": {}, "likes": x["likes"]} for x in self.hot(d)["items"]]}, False)
    def test_hot_unliked_by_the_load(self):
        def answer(d, _):
            x = self.hot(d); x["items"][0]["likes"] -= 5; x["items"][0]["post"]["like_count"] -= 5
            x["items"].sort(key=lambda i: -i["likes"]); return x
        self.assertEqual(self.run_check("check_hot", d := data(True), lambda p: answer(d, p)), [])
        self.assertNotEqual(self.run_check("check_hot", d := data(False), lambda p: answer(d, p)), [])

    def tags(self, d, path):
        if "related" in path: return {"items": [{"tag": t, "posts": n} for t, n in d.pairs["aa"].most_common()]}
        pre = path.split("prefix=")[1].split("&")[0]
        return {"items": [{"tag": t, "post_count": n} for t, n in d.tag_n.most_common() if t.startswith(pre)]}
    def test_tag_top_right(self): self.both("check_tag_top", self.tags, True)
    def test_tag_top_empty(self): self.both("check_tag_top", lambda d, _: {"items": []}, False)
    def test_tag_top_wrong_type(self): self.both("check_tag_top", lambda d, _: {"items": [{"tag": "aa", "posts": None, "post_count": "9"}]}, False)
    def test_tag_top_new_tag(self):      # written after the import: allowed only then
        def more(d, p):
            x = self.tags(d, p)
            if "related" in p or "prefix=a&" in p or "prefix=aa&" in p: x["items"].insert(0, {"tag": "aaa", "posts": 99, "post_count": 99})
            return x
        self.assertEqual(self.run_check("check_tag_top", d := data(True), lambda p: more(d, p)), [])
        self.assertNotEqual(self.run_check("check_tag_top", d := data(False), lambda p: more(d, p)), [])

    def test_post_right(self): self.both("check_posts", lambda d, _: post(d, "p0"), True)
    def test_post_empty(self): self.both("check_posts", lambda d, _: {}, False)
    def test_post_not_an_object(self): self.both("check_posts", lambda d, _: None, False)
    def test_new_needs_a_time(self):
        v = verify.Verify(data(True), None, None)
        self.assertTrue(v.new("ann", NEW)); self.assertTrue(v.new("somebody", OLD))
        for t in (None, "soon", 5, OLD): self.assertFalse(v.new("ann", t), t)

    # What does not depend on the data is checked in new items too
    def feed(self, *new, fits=None, until=None, cursor=None, touched=True, path="/feed", visible=None, drop=None):
        """The wrong answers when the feed is these new posts and the right old ones."""
        d = data(touched); want = [(OLD, p) for p in d.P]; d.visible = visible or d.visible
        old = [{k: v for k, v in post(d, p).items() if k != drop} for p in d.P]
        def check(v): v.posts(path, want, pages=5, fits=fits, until=until)
        api = types.SimpleNamespace(n=0, dead=0, last="", get=lambda path, viewer=None: (200, {"items": [*new, *old], "next_cursor": cursor}))
        r = verify.Report(api)
        with contextlib.redirect_stdout(io.StringIO()): r.group("feed", lambda: check(verify.Verify(d, api, r)))
        return r.bad
    def fresh(self, **change): return {**post(data(True), "p0"), "id": "new", "created_at": NEW, "hashtags": ["aa"], **change}
    def test_new_posts_are_allowed_after_a_load(self):
        self.assertEqual(self.feed(self.fresh(), fits=verify.tagged("aa")), [])
        self.assertNotEqual(self.feed(self.fresh(), touched=False), [])
    def test_new_post_twice(self): self.assertNotEqual(self.feed(self.fresh(), self.fresh()), [])
    def test_new_posts_in_a_wrong_order(self):
        later = self.fresh(id="later", created_at="2026-01-03T00:00:00Z")
        self.assertEqual(self.feed(later, self.fresh()), [])
        self.assertNotEqual(self.feed(self.fresh(), later), [])
    def test_new_post_after_the_period(self): self.assertNotEqual(self.feed(self.fresh(), until=END), [])
    def test_new_post_that_does_not_fit(self): self.assertNotEqual(self.feed(self.fresh(hashtags=["bb"]), fits=verify.tagged("aa")), [])
    def test_new_post_without_a_field(self):
        for field in ("liked_by_me", "text", "author", "hashtags", "media", "like_count", "created_at", "id"):
            x = self.fresh(); del x[field]
            with self.subTest(field): self.assertNotEqual(self.feed(x), [])
    def test_the_hundred_and_first_new_post(self):
        many = [self.fresh(id=f"n{i}") for i in range(101)]
        self.assertEqual(self.feed(*many), []); del many[-1]["liked_by_me"]; self.assertNotEqual(self.feed(*many), [])
    def test_null_is_not_the_same_as_no_field(self):
        x = self.fresh(); del x["edited_at"]
        self.assertNotEqual(self.feed(x), []); self.assertNotEqual(self.feed(drop="edited_at"), [])
    def test_new_post_at_the_end_of_the_period(self):        # [from, to)
        self.assertNotEqual(self.feed(self.fresh(created_at=END), until=END), [])
    def test_new_post_of_a_hidden_author(self):
        seen = lambda a, v: seen.n > 0
        seen.n = 1; self.assertEqual(self.feed(self.fresh(), visible=seen), [])
        d = data(True); d.visible = lambda a, v: False; d.P, d.unsure = {}, lambda a, v: False
        api = types.SimpleNamespace(n=0, dead=0, last="", get=lambda path, viewer=None: (200, {"items": [self.fresh()], "next_cursor": None})); r = verify.Report(api)
        with contextlib.redirect_stdout(io.StringIO()): r.group("feed", lambda: verify.Verify(d, api, r).posts("/feed", []))
        self.assertTrue(any("may not see" in x for x in r.bad), r.bad)
    def test_new_comments(self):
        right = {"id": "c", "post_id": "p0", "thread_id": None, "author": {"username": "ann"}, "text": "hi", "reply_to": None, "created_at": NEW, "deleted": False, "reply_count": 0}
        gone = {**right, "deleted": True, "text": None, "author": None, "reply_count": 2}
        def bad(x, thread=None):
            d = data(True); d.active = [True]; api = types.SimpleNamespace(n=0, dead=0, last=""); r = verify.Report(api)
            with contextlib.redirect_stdout(io.StringIO()): r.group("c", lambda: verify.Verify(d, api, r).new_comments([x], "p0", thread, "x"))
            return r.bad
        for x in (right, gone): self.assertEqual(bad(x), [])
        for x in ({**gone, "text": "still here"}, {**gone, "author": right["author"]}, {**gone, "reply_count": 0}, {**right, "post_id": "p1"}, {**right, "text": None},
                  {**right, "author": None}, {k: v for k, v in right.items() if k != "reply_to"}):
            with self.subTest(x): self.assertNotEqual(bad(x), [])
        self.assertNotEqual(bad({**gone, "thread_id": "t"}, "t"), [])                  # a deleted reply is not listed
    def test_a_list_that_never_ends(self):
        self.assertTrue(any("same next_cursor" in str(x) for x in self.feed(self.fresh(), cursor="c")))
    def test_filters_of_a_search(self):
        x = self.fresh(text="Hello World", media=[{"kind": "photo"}])
        for params, fits in (({"tags": "aa,bb"}, False), ({"tags": "aa,bb", "tags_mode": "any"}, True), ({"author": "ann"}, True), ({"author": "bob"}, False),
                             ({"media": "photo"}, True), ({"media": "video"}, False), ({"q": "WORLD"}, True), ({"q": "moon"}, False)):
            with self.subTest(params): self.assertEqual(verify.found_by(params)(x), fits)
    def test_equal_counts_are_sorted_by_tag(self):
        def check(names, truth=dict(a=5, b=5, c=5), k=2, touched=False):
            d = data(touched); api = types.SimpleNamespace(n=0, dead=0, last="", get=None); r = verify.Report(api); v = verify.Verify(d, api, r)
            with contextlib.redirect_stdout(io.StringIO()):
                r.group("top", lambda: v.top({"items": [{"tag": t, "n": 5} for t in names]}, "tag", "n", collections.Counter(truth), k, "x"))
            return r.bad
        self.assertEqual(check("ab"), []); self.assertNotEqual(check("ba"), []); self.assertNotEqual(check("ba", touched=True), [])
        self.assertNotEqual(check("ac", touched=True), [])
        self.assertNotEqual(check("ac"), [])                                             # b was left out
        self.assertEqual(check(["b_", "bä"], {"b_": 5, "bä": 5}), []); self.assertEqual(check(["bä", "b_"], {"b_": 5, "bä": 5}), [])      # a matter of the collation
    def test_timestamps_of_any_precision(self):
        self.assertLess(verify.moment("2026-01-01T00:00:00Z"), verify.moment("2026-01-01T00:00:00.05Z"))
        self.assertEqual(verify.moment("2026-01-01T00:00:00.1Z"), verify.moment("2026-01-01T00:00:00.100Z"))
        for t in (None, 5, "soon"): self.assertIsNone(verify.moment(t))

class Compare(unittest.TestCase):
    meta = {"status": "complete", "engine": "postgres", "snapshot": "base (2026-01-01T00:00:00Z)"}
    def test_same(self): self.assertEqual(report.compat(self.meta, dict(self.meta)), [])
    def test_other_snapshot(self): self.assertEqual(len(report.compat(self.meta, {**self.meta, "snapshot": "base (2026-01-02T00:00:00Z)"})), 1)
    def test_not_restored(self): self.assertEqual(len(report.compat({**self.meta, "snapshot": None}, self.meta)), 1)

class Push(unittest.TestCase):
    def setUp(self):
        self.s = ThreadingHTTPServer(("127.0.0.1", 0), push.H); threading.Thread(target=self.s.serve_forever, daemon=True).start()
        self.out = contextlib.redirect_stdout(io.StringIO()); self.out.__enter__()
    def tearDown(self): self.s.shutdown(); self.s.server_close(); self.out.__exit__(None, None, None)
    def call(self, method, path, body=None, **h):
        r = urllib.request.Request(f"http://127.0.0.1:{self.s.server_port}{path}", json.dumps(body).encode() if body is not None else None, h, method=method)
        with urllib.request.urlopen(r, timeout=5) as a: return json.load(a)
    def delivered_while_waiting(self, delay):
        u = str(uuid.uuid4()); self.call("PUT", "/_mock/mode", {"delay_ms": 600, "delay": delay})
        t = threading.Thread(target=self.call, args=("POST", "/push", {"user_id": u, "type": "like", "text": "x"}), kwargs={"Idempotency-Key": u}); t.start()
        time.sleep(0.25); early = len(self.call("GET", f"/_mock/pushes?user_id={u}")["delivered"]); t.join()
        self.assertEqual(len(self.call("GET", f"/_mock/pushes?user_id={u}")["delivered"]), 1)
        return early
    def test_delay_before(self): self.assertEqual(self.delivered_while_waiting("before"), 0)
    def test_delay_after(self): self.assertEqual(self.delivered_while_waiting("after"), 1)

if __name__ == "__main__":
    unittest.main()
