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
    d = types.SimpleNamespace(touched=touched, lab=4, END=END, DAY=86400, name=["ann"], show=["Ann"], by_name={"ann": 0}, viewers=[],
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
