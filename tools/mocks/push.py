"""A mock push gateway (APNs/FCM-like) for the labs. Runs in a container started by `./poly`.

Your service calls it:
    POST /push   Idempotency-Key: <unique per push>   {"user_id": "...", "type": "...", "text": "..."}
    → 202 {"id": "<key>"}                 the push is delivered (an attempt with a key seen before is not
                                          delivered again: the key is how "exactly once" works)
    → 400                                 no Idempotency-Key, or a body without user_id/type/text
    → 500 / 503, or a slow answer         when the gateway is told to fail (see mode)

Tests and you control and inspect it:
    PUT  /_mock/mode  {"fail_first": 0, "fail": "before"|"after", "delay_ms": 0, "delay": "before"|"after", "down": false}
         fail_first N  the first N attempts of every key fail with 500;
                       "before" — nothing is delivered; "after" — delivered, but the answer is still 500
         delay_ms      answer every attempt this much later;
                       "before" — the push is delivered after the delay; "after" — at once, only the answer is late
         down          answer 503 to everything
    GET  /_mock/mode
    GET  /_mock/pushes?user_id=...   {"delivered": [...], "attempts": N, "rejected": N}
Every attempt is printed to the container log: `docker logs -f testsaregreen-push-1`."""
import json, threading, time, datetime as dt
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

LOCK = threading.Lock()
DEFAULT = {"fail_first": 0, "fail": "before", "delay_ms": 0, "delay": "before", "down": False}
MODE = dict(DEFAULT)
DELIVERED = {}          # key -> push
TRIES = {}              # key -> attempts so far
PER_USER = {}           # user_id -> {"attempts": n, "rejected": n}

def now(): return dt.datetime.now(dt.timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")

class H(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *a): pass

    def send(self, code, body):
        raw = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(raw)))
        try:
            self.end_headers()
            self.wfile.write(raw)
        except ConnectionError:      # the client gave up or was killed while it waited
            self.close_connection = True
            print(f"{now()} nobody read the answer {code}", flush=True)

    def body(self):
        n = int(self.headers.get("Content-Length") or 0)
        try: return json.loads(self.rfile.read(n) or b"null")
        except ValueError: return None

    def do_GET(self):
        u = urlparse(self.path)
        if u.path == "/health": return self.send(200, {"ok": True})
        if u.path == "/_mock/mode":
            with LOCK: return self.send(200, MODE)
        if u.path == "/_mock/pushes":
            uid = parse_qs(u.query).get("user_id", [None])[0]
            with LOCK:
                items = sorted((p for p in DELIVERED.values() if uid is None or p["user_id"] == uid), key=lambda p: p["seq"])
                st = PER_USER.get(uid, {"attempts": 0, "rejected": 0}) if uid else \
                     {"attempts": sum(s["attempts"] for s in PER_USER.values()), "rejected": sum(s["rejected"] for s in PER_USER.values())}
            return self.send(200, {"delivered": [{k: v for k, v in p.items() if k != "seq"} for p in items], **st})
        self.send(404, {"error": "not found"})

    def do_PUT(self):
        if urlparse(self.path).path != "/_mock/mode": return self.send(404, {"error": "not found"})
        b = self.body()
        if not isinstance(b, dict) or set(b) - set(DEFAULT): return self.send(400, {"error": f"fields: {sorted(DEFAULT)}"})
        with LOCK:
            MODE.clear(); MODE.update({**DEFAULT, **b})
            print(f"{now()} mode {MODE}", flush=True)
            return self.send(200, MODE)

    def do_POST(self):
        if urlparse(self.path).path != "/push": return self.send(404, {"error": "not found"})
        b, key = self.body(), self.headers.get("Idempotency-Key")
        with LOCK: mode = dict(MODE)
        uid = b.get("user_id") if isinstance(b, dict) else None
        with LOCK:
            st = PER_USER.setdefault(uid, {"attempts": 0, "rejected": 0}); st["attempts"] += 1
        pause = mode["delay_ms"] / 1000
        if pause and mode["delay"] != "after": time.sleep(pause)
        if mode["down"]:
            print(f"{now()} 503 down        key={key}", flush=True)
            return self.send(503, {"error": "gateway unavailable"})
        if not key or not isinstance(b, dict) or not all(isinstance(b.get(k), str) and b.get(k) for k in ("user_id", "type", "text")):
            with LOCK: st["rejected"] += 1
            print(f"{now()} 400 bad request key={key} body={b}", flush=True)
            return self.send(400, {"error": "Idempotency-Key header and user_id, type, text are required"})
        with LOCK:
            TRIES[key] = n = TRIES.get(key, 0) + 1
            failing = n <= mode["fail_first"]
            if not (failing and mode["fail"] == "before") and key not in DELIVERED:
                DELIVERED[key] = {"key": key, "user_id": b["user_id"], "type": b["type"], "text": b["text"],
                                  "at": now(), "seq": len(DELIVERED)}
                fresh = True
            else:
                fresh = False
        if pause and mode["delay"] == "after": time.sleep(pause)
        if failing:
            print(f"{now()} 500 fail {mode['fail']:6} key={key} try={n}", flush=True)
            return self.send(500, {"error": "internal error"})
        print(f"{now()} 202 {'delivered' if fresh else 'duplicate'} key={key} {b['type']}: {b['text']}", flush=True)
        self.send(202, {"id": key})

if __name__ == "__main__":
    print("push gateway mock on :8090", flush=True)
    ThreadingHTTPServer(("0.0.0.0", 8090), H).serve_forever()
