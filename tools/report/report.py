"""The report of a stage 2 run: what the client saw (k6) and what the server did (DB statistics, containers).

    python report.py <run dir> [--compare <other run dir>]

Reads k6-measure.json, db.json, docker.csv and meta.json from the run dir; writes report.txt and report.json there
and prints the text. Information only: nothing here passes or fails a run (see docs/stage2.md). Stdlib only."""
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
        elif name == "dropped_iterations": st["dropped"] = int(vals.get("count", 0))
        elif name == "iterations": st["iterations"] = int(vals.get("count", 0))
        elif name == "http_reqs": st["reqs"] = int(vals.get("count", 0))
    return dict(sorted(steps.items(), key=lambda kv: int(re.match(r"s(\d+)", kv[0]).group(1))))

def docker_table(path):
    rows = []
    try:
        for r in csv.reader(open(path)):
            if len(r) < 3: continue
            cpu = float(r[1].rstrip("%") or 0)
            mem = r[2].split("/")[0].strip()
            rows.append((r[0], cpu, mem))
    except OSError: pass
    out = {}
    for name, cpu, mem in rows:
        o = out.setdefault(name, {"cpu_avg": 0, "cpu_max": 0, "n": 0, "mem_last": mem})
        o["cpu_avg"] += cpu; o["n"] += 1; o["cpu_max"] = max(o["cpu_max"], cpu); o["mem_last"] = mem
    for o in out.values(): o["cpu_avg"] = round(o["cpu_avg"] / max(o["n"], 1), 1)
    return out

COMPARABLE = [("engine", "the DB"), ("dataset", "the dataset"), ("dataset_fingerprint", "the dataset files"),
              ("rates", "the steps"), ("step", "the step length"), ("load_seed", "the load seed"), ("k6", "the k6 limits"),
              ("machine", "the machine"), ("db_config", "the DB settings")]

def compat(meta, other_meta):
    """What differs between two runs, besides the service itself."""
    out = [f"{what} differ ({other_meta.get(k)!r} vs {meta.get(k)!r})" for k, what in COMPARABLE
           if meta.get(k) is not None and other_meta.get(k) is not None and meta.get(k) != other_meta.get(k)]
    if other_meta.get("status") not in (None, "complete"): out.append(f"the other run did not complete ({other_meta.get('status')})")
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
        L.append(f"  {'action':<16}{'count':>7}{'err%':>6}{'p50':>8}{'p95':>8}{'p99':>8}{'max':>9}"
                 + ("   p99 before" if other else ""))
        prev = (other or {}).get(last, {}).get("actions", {})
        for act, v in sorted(steps[last]["actions"].items(), key=lambda kv: -kv[1].get("p99", 0)):
            extra = f"{prev.get(act, {}).get('p99', '-'):>13}" if other else ""
            L.append(f"  {act:<16}{int(v.get('count', 0)):>7}{v.get('failed', 0) * 100:>6.1f}{v.get('p50', 0):>8}"
                     f"{v.get('p95', 0):>8}{v.get('p99', 0):>8}{v.get('max', 0):>9}{extra}")
    if db:
        total_reqs = sum(st["reqs"] for st in steps.values()) or 1
        calls = int(db.get("calls") or 0)
        L.append(f"\nServer ({meta.get('engine')}): {calls:,} statements for {total_reqs:,} HTTP requests "
                 f"= {calls / total_reqs:.1f} per request")
        if db.get("note"): L.append("  " + db["note"])
        L.append(f"  {'total ms':>10}{'calls':>9}{'mean ms':>9}{'rows':>10}  statement")
        for q in sorted(db.get("top") or [], key=lambda q: -float(q.get("total_ms") or 0))[:12]:
            stmt = " ".join(str(q.get("query", "")).split())[:110]
            L.append(f"  {q.get('total_ms', 0):>10,.0f}{q.get('calls', 0):>9,}{q.get('mean_ms', 0):>9.2f}{q.get('rows', 0):>10,}  {stmt}")
    if dock:
        L.append("\nContainers during the measure (docker stats):")
        for name, o in dock.items():
            L.append(f"  {name:<28} CPU avg {o['cpu_avg']:>6}%  max {o['cpu_max']:>6}%  memory {o['mem_last']}")
    return "\n".join(L) + "\n"

def main():
    run = sys.argv[1]
    other = sys.argv[sys.argv.index("--compare") + 1] if "--compare" in sys.argv else None
    meta = load(os.path.join(run, "meta.json"), {})
    steps = k6_table(load(os.path.join(run, "k6-measure.json"), {}))
    db = load(os.path.join(run, "db.json"), {})
    dock = docker_table(os.path.join(run, "docker.csv"))
    prev = k6_table(load(os.path.join(other, "k6-measure.json"), {})) if other else None
    warnings = compat(meta, load(os.path.join(other, "meta.json"), {})) if other else []
    t = text(run, steps, db, dock, meta, prev, warnings)
    open(os.path.join(run, "report.txt"), "w").write(t)
    json.dump({"meta": meta, "steps": steps, "db": db, "containers": dock}, open(os.path.join(run, "report.json"), "w"), indent=1)
    print(t)

if __name__ == "__main__":
    main()
