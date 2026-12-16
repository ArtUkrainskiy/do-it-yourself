"""The report of a stage 2 run: what the client saw (k6) and what the server did (DB statistics, containers).

    python report.py <run dir> [--compare <other run dir>]

Reads k6-measure.json, db.json, docker.csv and meta.json from the run dir; writes report.txt and report.json there
and prints the text. Information only: nothing here passes or fails a run. Stdlib only."""
import csv, json, os, re, sys

def load(path, default=None):
    try: return json.load(open(path))
    except (OSError, ValueError): return default

def k6_table(k6):
    """{step: {"rate": target, "dropped": n, "reqs": n, "actions": {action: {p50, p95, p99, max, count, failed}}}}"""
    m = k6.get("metrics", {}) if k6 else {}
    steps = {}
    for key, v in m.items():
        g = re.fullmatch(r"(\w+)\{(.*)\}", key)
        if not g: continue
        name, tags = g.group(1), dict(t.split(":", 1) for t in g.group(2).split(","))
        step = tags.get("step") or tags.get("scenario")
        if not step or not step.startswith("s"): continue
        st = steps.setdefault(step, {"rate": int(re.search(r"_(\d+)rps", step).group(1)), "dropped": 0, "reqs": 0,
                                     "iterations": 0, "all": {}, "actions": {}})
        vals = v.get("values", {})
        target = st["actions"].setdefault(tags["action"], {}) if "action" in tags else st["all"]
        if name == "http_req_duration":
            target.update({k.replace("p(", "p").replace(")", ""): round(x, 1) for k, x in vals.items()})
        elif name == "http_req_failed": target["failed"] = vals.get("rate", 0)
        elif name == "answered_4xx": target["c4xx"] = vals.get("rate", 0)
        elif name == "dropped_iterations": st["dropped"] = int(vals.get("count", 0))
        elif name == "iterations": st["iterations"] = int(vals.get("count", 0))
        elif name == "http_reqs": st["reqs"] = int(vals.get("count", 0))
    return dict(sorted(steps.items(), key=lambda kv: int(re.match(r"s(\d+)", kv[0]).group(1))))

def docker_table(path, meta):
    """{container: {"all": {cpu_avg, cpu_max, mem_last}, "steps": {step: cpu_avg}}}. Rows: ts,name,cpu%,mem (older runs:
    name,cpu%,mem). A row docker could not measure ("--") is skipped. Steps are placed by time from measure_started:
    approximate (k6 needs a second or two to start)."""
    rows = []
    try:
        for r in csv.reader(open(path)):
            if len(r) == 3: r = [""] + r
            if len(r) < 4: continue
            try: cpu = float(r[2].rstrip("%"))
            except ValueError: continue
            rows.append((int(r[0]) if r[0].isdigit() else None, r[1], cpu, r[3].split("/")[0].strip()))
    except OSError: pass
    rates = [x for x in str(meta.get("rates", "")).split(",") if x]
    step_s, gap = int(meta.get("step_seconds") or 0), 12
    start = int(meta.get("measure_started") or 0)
    def step_of(ts):
        if ts is None or not start or not step_s: return None
        i, off = divmod(ts - start, step_s + gap)
        return f"s{i + 1}_{rates[i]}rps" if 0 <= i < len(rates) and off < step_s else None
    out = {}
    for ts, name, cpu, mem in rows:
        o = out.setdefault(name, {"all": {"sum": 0, "n": 0, "cpu_max": 0, "mem_last": mem}, "steps": {}})
        o["all"]["sum"] += cpu; o["all"]["n"] += 1; o["all"]["cpu_max"] = max(o["all"]["cpu_max"], cpu); o["all"]["mem_last"] = mem
        st = step_of(ts)
        if st: o["steps"].setdefault(st, []).append(cpu)
    for o in out.values():
        a = o["all"]; a["cpu_avg"] = round(a.pop("sum") / max(a.pop("n"), 1), 1)
        o["steps"] = {k: round(sum(v) / len(v), 1) for k, v in o["steps"].items()}
    return out

COMPARABLE = [("engine", "the DB"), ("dataset", "the dataset"), ("dataset_fingerprint", "the dataset files"),
              ("t0", "the import (T0)"), ("rates", "the steps"), ("step", "the step length"), ("warmup", "the warm-up"),
              ("load_seed", "the load seed"), ("load_scripts", "the load scripts (lib.js, stage2.js)"),
              ("k6", "the k6 limits"), ("machine", "the machine"), ("db_config", "the DB settings"),
              ("db_container", "the DB container limits"), ("snapshot", "the snapshot they started from"),
              ("monitoring", "the monitoring (it takes a part of the processor)")]

def compat(meta, other_meta):
    """What differs between two runs, besides the service itself."""
    out = []
    for k, what in COMPARABLE:
        before = "off" if k == "monitoring" else None         # runs older than the monitoring do not say it
        a, b = meta.get(k, before), other_meta.get(k, before)
        if a is None and b is None or k == "snapshot" and not (a and b): continue      # a missing snapshot is reported below
        if a is None or b is None: out.append(f"{what}: known for one run only (older run?)")
        elif a != b: out.append(f"{what} differ ({b!r} vs {a!r})")
    for m, which in ((other_meta, "the other run"), (meta, "this run")):
        if m.get("status") not in (None, "complete"): out.append(f"{which} did not complete ({m.get('status')})")
        if not m.get("snapshot"): out.append(f"{which} did not start from a freshly restored snapshot: an import, earlier runs or tests may have changed the data")
    return out

def text(run, steps, db, dock, meta, other=None, warnings=None):
    L = []
    L.append(f"run {meta.get('run', os.path.basename(run))}" + (f" ({meta['label']})" if meta.get("label") else "")
             + f" — {meta.get('lab')} on {meta.get('engine')}, dataset {meta.get('dataset')}, steps of {meta.get('step')}")
    m = meta.get("machine") or {}
    L.append(f"  status: {meta.get('status', '?')}; polygon {meta.get('polygon_commit', '?')}; dataset fingerprint "
             f"{meta.get('dataset_fingerprint') or '?'}; snapshot {meta.get('snapshot') or '-'}; load seed {meta.get('load_seed', '?')}")
    L.append(f"  machine: {m.get('cpus', '?')} CPU, {m.get('memory_mb', '?')} MB; k6: {meta.get('k6', '?')}; db: {meta.get('db_config', '?')}")
    if meta.get("status") not in (None, "complete"): L.append("  !! the run did not complete: the numbers are partial")
    for w in (warnings or []): L.append(f"  !! compare: {w}")
    L.append("Numbers are for comparing your own runs: the service, the DB and k6 share one machine.\n")
    L.append("Client (k6): one iteration = one request. rate: offered per second; sent, ok: requests per second that")
    L.append("were sent / answered without an error; drop: iterations k6 could not start (all VUs busy). Latency in ms")
    hdr = f"  {'step':<14}{'rate':>6}{'sent':>7}{'ok':>7}{'drop':>6}{'err%':>6}{'p50':>8}{'p95':>8}{'p99':>8}{'max':>9}"
    L.append(hdr)
    for name, st in steps.items():
        a, step_s = st["all"], meta.get("step_seconds", 60) or 60
        sent = st["reqs"] / step_s
        ok = st["reqs"] * (1 - a.get("failed", 0)) / step_s
        L.append(f"  {name:<14}{st['rate']:>6}{sent:>7.1f}{ok:>7.1f}{st['dropped']:>6}{a.get('failed', 0) * 100:>6.1f}"
                 f"{a.get('p50', 0):>8}{a.get('p95', 0):>8}{a.get('p99', 0):>8}{a.get('max', 0):>9}")
    if steps:
        last = list(steps)[-1]
        L.append(f"\n  by action at the last step ({last}):")
        L.append(f"  {'action':<16}{'count':>7}{'err%':>6}{'4xx%':>6}{'p50':>8}{'p95':>8}{'p99':>8}{'max':>9}"
                 + ("   p99 before" if other else ""))
        prev = (other or {}).get(last, {}).get("actions", {})
        for act, v in sorted(steps[last]["actions"].items(), key=lambda kv: -kv[1].get("p99", 0)):
            extra = f"{prev.get(act, {}).get('p99', '-'):>13}" if other else ""
            L.append(f"  {act:<16}{int(v.get('count', 0)):>7}{v.get('failed', 0) * 100:>6.1f}"
                     f"{(format(v['c4xx'] * 100, '.1f') if 'c4xx' in v else '-'):>6}{v.get('p50', 0):>8}"
                     f"{v.get('p95', 0):>8}{v.get('p99', 0):>8}{v.get('max', 0):>9}{extra}")
        if any("c4xx" in v for v in steps[last]["actions"].values()):
            L.append("  4xx%: answered 4xx. Part of it is right (closed posts, a relation already gone) and not in err%. If it grows")
            L.append("  after a change, your service lost data or hides too much. The load does not check the answers: run ./poly verify.")
    if not db:
        L.append("\nServer: no DB statistics for this run (see k6-measure.log; db.json.bad if collecting failed)")
    if db:
        total_reqs = sum(st["reqs"] for st in steps.values()) or 1
        calls = int(db.get("calls") or 0)
        L.append(f"\nServer ({meta.get('engine')}): {calls:,} statements for {total_reqs:,} HTTP requests "
                 f"= {calls / total_reqs:.1f} per request (the whole measure phase, pauses between steps included)")
        if db.get("note"): L.append("  " + db["note"])
        L.append(f"  {'total ms':>10}{'calls':>9}{'mean ms':>9}{'rows':>10}  statement")
        for q in sorted(db.get("top") or [], key=lambda q: -float(q.get("total_ms") or 0))[:12]:
            stmt = " ".join(str(q.get("query", "")).split())[:110]
            L.append(f"  {q.get('total_ms', 0):>10,.0f}{q.get('calls', 0):>9,}{q.get('mean_ms', 0):>9.2f}{q.get('rows', 0):>10,}  {stmt}")
    if dock:
        names = list(steps)
        L.append("\nContainers (docker stats; CPU % of one core; by step approximately):")
        L.append(f"  {'container':<28}{'avg':>7}{'max':>7}" + "".join(f"{n:>14}" for n in names) + "  memory")
        for name, o in dock.items():
            a = o["all"]
            L.append(f"  {name:<28}{a['cpu_avg']:>7}{a['cpu_max']:>7}"
                     + "".join(f"{o['steps'].get(n, '-'):>14}" for n in names) + f"  {a['mem_last']}")
        k6 = dock.get("poly-k6")
        if k6 and k6["all"]["cpu_max"] >= 0.9 * 100 * float(re.search(r"cpus=([\d.]+)", str(meta.get("k6", "cpus=0.5"))).group(1)):
            L.append("  !! k6 reached its CPU limit: part of the latency and the drops may be k6's, not your service's")
    return "\n".join(L) + "\n"

def main():
    run = sys.argv[1]
    other = sys.argv[sys.argv.index("--compare") + 1] if "--compare" in sys.argv else None
    meta = load(os.path.join(run, "meta.json"), {})
    steps = k6_table(load(os.path.join(run, "k6-measure.json"), {}))
    db = load(os.path.join(run, "db.json"), {})
    dock = docker_table(os.path.join(run, "docker.csv"), meta)
    prev = k6_table(load(os.path.join(other, "k6-measure.json"), {})) if other else None
    warnings = compat(meta, load(os.path.join(other, "meta.json"), {})) if other else []
    t = text(run, steps, db, dock, meta, prev, warnings)
    open(os.path.join(run, "report.txt"), "w").write(t)
    json.dump({"meta": meta, "steps": steps, "db": db, "containers": dock}, open(os.path.join(run, "report.json"), "w"), indent=1)
    print(t)

if __name__ == "__main__":
    main()
