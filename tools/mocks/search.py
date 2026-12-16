"""A mock search cluster (Elasticsearch/OpenSearch-like, much smaller) for the labs. Runs in a container started by
`./poly`. It keeps documents your service sends; the search team builds post search on top of them.

Your service calls it:
    PUT    /docs/{id}   {"version": N, "doc": {...}}   store the document
    DELETE /docs/{id}?version=N                        delete it (a tombstone keeps the version)
    → 200 {"result": "applied"}
    → 409 {"current_version": M}   N <= M: this write is not newer than what the index has (or had, before a delete);
                                   nothing changed. A retry of a write that was applied also gets 409.
    → 400                          no integer version >= 1, or a doc that is not an object
    → 500 / 503, or a slow answer  when the index is told to fail (see mode)

Tests and you control and inspect it:
    PUT  /_mock/mode  {"fail_first": 0, "fail": "before"|"after", "delay_ms": 0, "down": false}
         fail_first N  the first N attempts of every (id, version) fail with 500;
                       "before" — nothing is written; "after" — written, but the answer is still 500
    GET  /_mock/mode
    GET  /_mock/docs/{id}          {"id", "version", "deleted", "doc", "writes"} or 404 if never written
    GET  /_mock/docs?author=NAME   {"items": [live documents whose doc.author == NAME]}
Every write is printed to the container log: `docker logs -f testsaregreen-search-1`."""
import json, threading, time, datetime as dt
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

LOCK = threading.Lock()
DEFAULT = {"fail_first": 0, "fail": "before", "delay_ms": 0, "down": False}
MODE = dict(DEFAULT)
DOCS = {}               # id -> {"id", "version", "deleted", "doc", "writes"}
TRIES = {}              # (id, version, op) -> attempts so far

def now(): return dt.datetime.now(dt.timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")

class H(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *a): pass

    def send(self, code, body):
        raw = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def body(self):
        n = int(self.headers.get("Content-Length") or 0)
        try: return json.loads(self.rfile.read(n) or b"null")
        except ValueError: return None

    def do_GET(self):
        u = urlparse(self.path)
        if u.path == "/health": return self.send(200, {"ok": True})
        if u.path == "/_mock/mode":
            with LOCK: return self.send(200, MODE)
        if u.path == "/_mock/docs":
            author = parse_qs(u.query).get("author", [None])[0]
            with LOCK:
                items = [d for d in DOCS.values() if not d["deleted"] and (author is None or d["doc"].get("author") == author)]
                return self.send(200, {"items": sorted(items, key=lambda d: str(d["doc"].get("created_at")))})
        if u.path.startswith("/_mock/docs/"):
            with LOCK: d = DOCS.get(u.path[len("/_mock/docs/"):])
            return self.send(200, d) if d else self.send(404, {"error": "never written"})
        self.send(404, {"error": "not found"})

    def do_PUT(self):
        u = urlparse(self.path)
        if u.path == "/_mock/mode":
            b = self.body()
            if not isinstance(b, dict) or set(b) - set(DEFAULT): return self.send(400, {"error": f"fields: {sorted(DEFAULT)}"})
            with LOCK:
                MODE.clear(); MODE.update({**DEFAULT, **b})
                print(f"{now()} mode {MODE}", flush=True)
                return self.send(200, MODE)
        if not u.path.startswith("/docs/"): return self.send(404, {"error": "not found"})
        b = self.body()
        v = b.get("version") if isinstance(b, dict) else None
        doc = b.get("doc") if isinstance(b, dict) else None
        self.write(u.path[len("/docs/"):], v, doc, "put")

    def do_DELETE(self):
        u = urlparse(self.path)
        if not u.path.startswith("/docs/"): return self.send(404, {"error": "not found"})
        v = parse_qs(u.query).get("version", [None])[0]
        try: v = int(v)
        except (TypeError, ValueError): v = None
        self.write(u.path[len("/docs/"):], v, None, "delete")

    def write(self, did, v, doc, op):
        with LOCK: mode = dict(MODE)
        if mode["delay_ms"]: time.sleep(mode["delay_ms"] / 1000)
        if mode["down"]:
            print(f"{now()} 503 down {op} {did} v{v}", flush=True)
            return self.send(503, {"error": "search cluster unavailable"})
        if type(v) is not int or v < 1 or (op == "put" and not isinstance(doc, dict)) or not did:
            print(f"{now()} 400 bad {op} {did} v={v!r}", flush=True)
            return self.send(400, {"error": "an integer version >= 1 is required" + (", and doc: an object" if op == "put" else "")})
        with LOCK:
            k = (did, v, op)
            TRIES[k] = n = TRIES.get(k, 0) + 1
            failing = n <= mode["fail_first"]
            cur = DOCS.get(did)
            stale = cur is not None and v <= cur["version"]
            if not stale and not (failing and mode["fail"] == "before"):
                d = DOCS.setdefault(did, {"id": did, "version": 0, "deleted": False, "doc": None, "writes": 0})
                d["version"] = v; d["writes"] += 1
                if op == "put": d["deleted"], d["doc"] = False, doc
                else: d["deleted"], d["doc"] = True, None
            current = DOCS[did]["version"] if did in DOCS else 0
        if failing:
            print(f"{now()} 500 fail {mode['fail']:6} {op} {did} v{v} try={n}", flush=True)
            return self.send(500, {"error": "internal error"})
        if stale:
            print(f"{now()} 409 stale {op} {did} v{v} (has v{current})", flush=True)
            return self.send(409, {"current_version": current})
        print(f"{now()} 200 {op} {did} v{v}", flush=True)
        self.send(200, {"result": "applied"})

if __name__ == "__main__":
    print("search cluster mock on :8091", flush=True)
    ThreadingHTTPServer(("0.0.0.0", 8091), H).serve_forever()
