"""Streams a dataset into the service through POST /import/{entity} (see tracks/<theme>/stage2/import.yaml).

    python importer.py <dataset dir> <state file> <app url> --lab N [--jobs 4] [--batch 5000]

- Times: every `*_at` field with an integer value is seconds relative to T0; T0 is fixed when the import starts and
  kept in the state file, so a resumed import uses the same T0.
- Fields of labs after N are dropped (FIELDS below); entities of labs after N are skipped.
- Resumable: the state file remembers the batches the service confirmed; they are not sent again.
- Retries a failed batch (a connection error, a timeout, 5xx) with a backoff; 4xx stops the import.
Stdlib only."""
import argparse, datetime as dt, gzip, http.client, json, os, sys, threading, time
from concurrent.futures import ThreadPoolExecutor, FIRST_COMPLETED, wait
from urllib.parse import urlparse

# entity -> the lab that introduces it; field -> the lab that introduces it (fields not listed: the entity's lab)
ENTITY_LAB = {"users": 1, "posts": 2}
FIELDS = {"users": {"is_private": 3}}

def rfc3339(t0, off):
    return (t0 + dt.timedelta(seconds=off)).isoformat(timespec="milliseconds").replace("+00:00", "Z")

def convert(o, t0, drop):
    for k in drop: o.pop(k, None)
    for k, v in o.items():
        if k.endswith("_at") and type(v) is int: o[k] = rfc3339(t0, v)
    return o

class State:
    def __init__(self, path):
        self.path, self.lock = path, threading.Lock()
        self.d = json.load(open(path)) if os.path.exists(path) else {}
    def save(self):
        tmp = self.path + ".tmp"
        json.dump(self.d, open(tmp, "w"))
        os.replace(tmp, self.path)

def post(url, path, body, ctype, timeout=300):
    u = urlparse(url)
    c = http.client.HTTPConnection(u.hostname, u.port or 80, timeout=timeout)
    try:
        c.request("POST", path, body=body, headers={"Content-Type": ctype, "Content-Length": str(len(body))})
        r = c.getresponse()
        return r.status, r.read()
    finally:
        c.close()

def send(url, entity, no, payload):
    """Sends one batch until the service takes it. Returns the seconds it took."""
    for attempt in range(8):
        t = time.time()
        try:
            status, raw = post(url, f"/import/{entity}", payload, "application/x-ndjson")
        except (OSError, http.client.HTTPException) as e:
            status, raw = 0, str(e).encode()
        if status == 200: return time.time() - t
        if 400 <= status < 500:
            raise SystemExit(f"\n{entity} batch {no}: HTTP {status}: {raw[:500].decode(errors='replace')}")
        wait_s = min(2 ** attempt, 30)
        print(f"\n  {entity} batch {no}: {'HTTP ' + str(status) if status else raw.decode(errors='replace')[:200]}"
              f" — again in {wait_s} s", file=sys.stderr, flush=True)
        time.sleep(wait_s)
    raise SystemExit(f"\n{entity} batch {no}: the service does not take it, giving up (run the import again to resume)")

def batches(path, size, t0, drop):
    with gzip.open(path, "rt", encoding="utf-8") as f:
        no, buf = 0, []
        for line in f:
            buf.append(json.dumps(convert(json.loads(line), t0, drop), ensure_ascii=False))
            if len(buf) == size:
                yield no, len(buf), ("\n".join(buf) + "\n").encode(); no += 1; buf = []
        if buf: yield no, len(buf), ("\n".join(buf) + "\n").encode()

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dataset"); ap.add_argument("state"); ap.add_argument("url")
    ap.add_argument("--lab", type=int, required=True)
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--batch", type=int, default=5000)
    a = ap.parse_args()
    man = json.load(open(os.path.join(a.dataset, "manifest.json")))
    st = State(a.state)
    if st.d.get("dataset") not in (None, man["scale"] + ":" + str(man["seed"])):
        raise SystemExit(f"the state file is for another dataset ({st.d['dataset']}): reset the DB and remove {a.state}")
    st.d.setdefault("dataset", man["scale"] + ":" + str(man["seed"]))
    st.d.setdefault("t0", dt.datetime.now(dt.timezone.utc).isoformat())
    st.d.setdefault("lab", a.lab)
    st.d.setdefault("entities", {})
    st.save()
    t0 = dt.datetime.fromisoformat(st.d["t0"])
    print(f"T0 = {st.d['t0']}   dataset {st.d['dataset']}   lab {a.lab}", file=sys.stderr)
    total_t = time.time()
    for ent in man["entities"]:
        name = ent["name"]
        if ENTITY_LAB.get(name, 99) > a.lab: continue
        es = st.d["entities"].setdefault(name, {"done": [], "complete": False, "seconds": 0.0})
        if es["complete"]:
            print(f"{name}: already imported", file=sys.stderr); continue
        drop = [f for f, lab in FIELDS.get(name, {}).items() if lab > a.lab]
        done = set(es["done"])
        nbatches = -(-ent["lines"] // a.batch)
        sent_lines, t, last = len(done) * a.batch, time.time(), 0.0
        with ThreadPoolExecutor(a.jobs) as pool:
            running = {}
            def reap(block):
                nonlocal sent_lines
                fin, _ = wait(list(running), return_when=FIRST_COMPLETED) if block else ([f for f in running if f.done()], None)
                for f in fin:
                    no, n = running.pop(f)
                    f.result()
                    with st.lock:
                        es["done"].append(no); sent_lines += n
                        es["seconds"] = round(es["seconds"] + 0, 1)
                        st.save()
            for no, n, payload in batches(os.path.join(a.dataset, ent["file"]), a.batch, t0, drop):
                if no in done: continue
                while len(running) >= a.jobs: reap(True)
                running[pool.submit(send, a.url, name, no, payload)] = (no, n)
                now = time.time()
                if now - last > 1:
                    el = now - t
                    print(f"\r{name}: {sent_lines:,} / {ent['lines']:,}  ({len(es['done'])}/{nbatches} batches, "
                          f"{(sent_lines - len(done) * a.batch) / max(el, 1e-9):,.0f} lines/s)   ", end="", file=sys.stderr, flush=True)
                    last = now
            while running: reap(True)
        el = time.time() - t
        es["complete"], es["seconds"] = True, round(es["seconds"] + el, 1)
        st.save()
        print(f"\r{name}: {ent['lines']:,} in {el:,.1f} s ({(ent['lines'] - len(done) * a.batch) / max(el, 1e-9):,.0f} lines/s)"
              + " " * 30, file=sys.stderr, flush=True)
    if not st.d.get("finished"):
        status, raw = post(a.url, "/import/finish", b"", "application/json", timeout=3600)
        if status not in (200, 204): raise SystemExit(f"/import/finish: HTTP {status}: {raw[:300].decode(errors='replace')}")
        st.d["finished"] = True; st.save()
    print(f"import done in {time.time() - total_t:,.1f} s", file=sys.stderr)

if __name__ == "__main__":
    main()
