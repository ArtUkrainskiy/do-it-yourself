"""Tests of the polygon itself: the checkers must not call a wrong answer right. Stdlib only:

    python3 -m unittest discover tests

The tests of the volume copies need Docker and are skipped without it."""
import collections, contextlib, importlib.util, io, json, pathlib, shutil, subprocess, tempfile, threading, time, types, unittest, urllib.request, uuid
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

def sh(script, **kw): return subprocess.run(["bash", "-c", f"source '{ROOT}/bin/poly'\n{script}"], capture_output=True, text=True, timeout=kw.pop("timeout", 20), **kw)

class Runner(unittest.TestCase):
    def setUp(self): self.d = tempfile.mkdtemp(); self.addCleanup(shutil.rmtree, self.d)
    def lab(self, steps): (pathlib.Path(self.d) / "lab.yaml").write_text("title: T\nsteps:\n  - id: a\n    title: A\n" + steps)
    def test_quoted_values(self):
        self.lab('    goal: "One: two"\n    tests: "[race/*] 24-check"\n')
        self.assertEqual(sh(f"load_steps '{self.d}'; echo \"${{S_GOAL[0]}}|${{S_TESTS[0]}}\"").stdout, "One: two|[race/*] 24-check\n")
    def test_lint_yaml(self):
        for value, good in (("plain, text", 1), ('"One: two"', 1), ("One: two", 0), ("[race/*] x", 0), ("@load", 0), ("a #b", 0), ('"a "b" c"', 0)):
            self.lab(f"    goal: {value}\n")
            self.assertEqual(sh(f"lint_yaml '{self.d}'").returncode == 0, bool(good), value)
    def test_all_labs_lint(self): self.assertEqual(sh("cmd_lint").returncode, 0)
    def test_hurl_writes(self):
        f = pathlib.Path(self.d) / "x.hurl"
        for text, writes in (("GET {{host}}/health\nHTTP 200\n", False), ("GET {{host}}/a\n\nPOST {{host}}/a\n", True)):
            f.write_text(text); self.assertEqual(sh(f"hurl_writes '{f}'").returncode == 0, writes)
    def test_a_write_ends_the_restored_state(self):
        (pathlib.Path(self.d) / "import").mkdir(); st = pathlib.Path(self.d) / "import/social-s-1-mysql.json"; st.write_text('{"lab": 4}')
        mark = pathlib.Path(self.d) / "snapshot-restored-mysql"; mark.write_text("base\n")
        r = sh(f"STATE_DIR='{self.d}'; running_of() {{ echo mysql; }}; volume_stamp() {{ echo x; }}; mark_touched load")
        self.assertEqual(r.returncode, 0, r.stderr); self.assertFalse(mark.exists()); self.assertEqual(json.loads(st.read_text())["touched"], "load")
    def test_flag_without_a_value(self):      # used to loop forever
        for c in ("report --compare", "load social/04 --label", "data social/04 --seed", "test social/01 --stage"):
            r = subprocess.run([ROOT / "poly", *c.split()], capture_output=True, text=True, timeout=10)
            self.assertIn("needs a value", r.stderr, c)

def docker(): return shutil.which("docker") and subprocess.run(["docker", "image", "inspect", "python:3.12-slim"], capture_output=True).returncode == 0

@unittest.skipUnless(docker(), "needs Docker and the image python:3.12-slim")
class Volumes(unittest.TestCase):
    def setUp(self):
        self.d, self.v = tempfile.mkdtemp(), f"poly-test-{uuid.uuid4().hex[:8]}"
        self.addCleanup(shutil.rmtree, self.d); self.addCleanup(subprocess.run, ["docker", "volume", "rm", "-f", self.v], capture_output=True)
        self.inside("mkdir /v/base; echo one > /v/base/a; echo two > /v/.b; chown -R 999 /v; chmod 700 /v")
    def inside(self, c): return subprocess.run(["docker", "run", "--rm", "-v", f"{self.v}:/v", "python:3.12-slim", "sh", "-c", c], capture_output=True, text=True, timeout=60).stdout
    def state(self): return self.inside("cd /v; stat -c '%a %u' .; ls -A; cat base/a .b")
    def sh(self, c): return sh(c, timeout=120).returncode
    def test_save_and_restore(self):
        was = self.state(); self.assertEqual(self.sh(f"vol_save {self.v} {self.d} x.gz"), 0)
        self.inside("echo changed > /v/base/a; echo > /v/extra; chmod 755 /v")
        self.assertEqual(self.sh(f"vol_stage {self.v} {self.d} x.gz && vol_swap {self.v}"), 0); self.assertEqual(self.state(), was)
    def test_unreadable_file_fails_the_save(self):      # root without its capabilities cannot read a 000 file of somebody else
        self.inside("chmod 755 /v /v/base; chmod 000 /v/base/a")
        self.assertNotEqual(self.sh(f"vol_run() {{ docker run --rm --cap-drop ALL \"$@\"; }}; chmod 777 {self.d}; vol_save {self.v} {self.d} x.gz"), 0)
        self.assertFalse((pathlib.Path(self.d) / "x.gz").exists())
    def test_damaged_archive_keeps_the_data(self):
        was = self.state(); (pathlib.Path(self.d) / "x.gz").write_bytes(b"not an archive")
        self.assertNotEqual(self.sh(f"vol_stage {self.v} {self.d} x.gz"), 0); self.sh(f"vol_unstage {self.v}"); self.assertEqual(self.state(), was)

if __name__ == "__main__":
    unittest.main()
