"""poly load | report: stage 2, the service under load

A run: warm-up, then load in steps (k6, an open model: the rate does not wait for the service), then the report.
The script of the load is tracks/<lab>/load/stage2.js, on top of tools/load/lib.js."""
from __future__ import annotations

import hashlib
import json
import os
import re
import signal
import threading
import time
from contextlib import contextmanager
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterator, Optional, Sequence

from .. import config, docker, engines, k6, labs, monitoring, net, runs, services, shell, state
from ..console import note, say, warn
from ..errors import PolyError
from ..labs import Lab
from ..runs import Run
from ..state import Dataset, Import
from .history import DEFAULT_SCALE, DEFAULT_SEED

PAUSE = 12                           # seconds after every step: the timeout of a request + 2 s (GAP in lib.js)
SPARE = 60                           # k6 may take that much longer than planned
KILLED = 137                         # the exit code after SIGKILL


# ── what to run ──
@dataclass(frozen=True)
class Plan:
    rates: str                       # requests per second, step by step: "10,20,40"
    step: str                        # how long a step is: "30s"
    warmup: str                      # "20s@10" (10 rps), or "0"
    seed: str

    def __post_init__(self) -> None:
        if not re.fullmatch(r"\d+(,\d+)*", self.rates):
            raise PolyError(f"--rates is like 10,20,40 (got: {self.rates})")
        if self.warmup != "0" and not re.fullmatch(r"\d+[sm]@\d+", self.warmup):
            raise PolyError(f"--warmup is like 20s@10 or 0 (got: {self.warmup})")
        seconds(self.step)

    @property
    def has_warmup(self) -> bool:
        return self.warmup != "0"

    @property
    def warmup_limit(self) -> int:
        return seconds(self.warmup.split("@")[0]) + SPARE

    @property
    def measure_limit(self) -> int:
        return (seconds(self.step) + PAUSE) * len(self.rates.split(",")) + SPARE


def seconds(text: str) -> int:
    found = re.fullmatch(r"(\d+)([sm])", text)
    if not found:
        raise PolyError(f"a duration is like 30s or 2m (got: {text})")
    return int(found[1]) * (60 if found[2] == "m" else 1)


def _what_is_imported(lab: Lab, scale: Optional[str], seed: Optional[str]) -> Import:
    """The data the load reads: what was imported into the running DB, unless the user has said another scale or seed."""
    engine = services.need(services.DB)
    found = state.imported(engine)
    if scale or seed or not found or found.dataset.theme != lab.theme:
        dataset = Dataset(lab.theme, scale or DEFAULT_SCALE, seed or DEFAULT_SEED)
    else:
        dataset = found.dataset
    this = Import(dataset, engine.name)
    if not dataset.is_ready:
        raise PolyError(f"no dataset {dataset.id}: ./poly import {lab.id} --scale {dataset.scale} --seed {dataset.seed}")
    about = this.read()
    if not about:
        warn(f"nothing says {dataset.id} is imported into {engine.name} — the load reads keys that may not exist")
    elif not about.get("finished"):
        raise PolyError(f"the import into {engine.name} is not finished: ./poly import {lab.id} --scale {dataset.scale} "
                        f"--seed {dataset.seed} (it resumes where it stopped)")
    elif about.get("lab") != lab.number:
        warn(f"the data was imported for lab {about.get('lab')}, not {lab.number}: fields and entities of other labs are missing — "
             "./poly db reset and import")
    return this


# ── poly load ──
@state.exclusive_data()
def load(name: str, plan: Plan, scale: Optional[str] = None, seed: Optional[str] = None, label: str = "") -> None:
    lab = labs.find(name)
    docker.require()
    net.require_app()
    if not lab.load_script.exists():
        raise PolyError(f"{lab.id} has no stage 2 load yet")
    this = _what_is_imported(lab, scale, seed)
    k6.require_idle()
    shell.run(docker.tool(docker.PYTHON_IMAGE, "python", "-I", "/work/tools/data/samples.py", "/data",
                          mounts={"/work/tools:ro": config.TOOLS, "/data": this.dataset.folder}, as_me=True),
              what="the samples of the keys could not be made")
    engine = engines.running()
    about = _describe(lab, this, engine, plan, label)
    run = Run.create(lab)
    run.update_meta(**about, run=run.name, status="running")
    state.mark_touched("load", load_lab=lab.number)  # after recording which snapshot this run starts from
    with _ctrl_c_is_remembered() as interrupted:
        try:
            if plan.has_warmup:
                _warm_up(lab, this, plan, run, interrupted)
            _measure(lab, this, plan, run, engine, interrupted)
        except BaseException:
            if run.meta["status"] == "running":
                run.update_meta(status="stopped")
            raise
        finally:
            k6.remove()
    run.report()
    note(f"saved in {config.short(run.folder)}")


@contextmanager
def _ctrl_c_is_remembered() -> Iterator[threading.Event]:
    """Ctrl+C reaches k6 too: it stops and still writes its summary. So we go on, to a report of a partial run."""
    pressed = threading.Event()
    before = signal.signal(signal.SIGINT, lambda *_: pressed.set())
    try:
        yield pressed
    finally:
        signal.signal(signal.SIGINT, before)


def _warm_up(lab: Lab, this: Import, plan: Plan, run: Run, interrupted: threading.Event) -> None:
    duration, rate = plan.warmup.split("@")
    note(f"warm-up {duration} at {rate} rps (not measured)")
    code = _k6(lab, this, plan, run, "warmup", plan.warmup_limit, ["--summary-mode", "disabled"])
    k6.remove()
    if interrupted.is_set():
        run.update_meta(status="interrupted in the warm-up")
        raise PolyError("interrupted")
    if code != 0:
        run.update_meta(status="warm-up failed")
        raise PolyError(f"the k6 warm-up failed:\n{_log_tail(run, 'warmup')}")


def _measure(lab: Lab, this: Import, plan: Plan, run: Run, engine: engines.Engine, interrupted: threading.Event) -> None:
    before, has_statistics = None, True
    try:
        before = engine.start_statistics()
    except (PolyError, ValueError) as e:
        has_statistics = False
        warn(f"the DB statistics could not be reset, the server part of the report is left out: {e}")
    if interrupted.is_set():
        raise PolyError("interrupted before the load")
    note(f"load: {plan.rates} rps, {plan.step} each (an open model: the rate does not wait for your service)")
    started = time.time()
    run.update_meta(measure_started=int(started))
    with _container_statistics(run.folder / "docker.csv"):
        code = _k6(lab, this, plan, run, "measure", plan.measure_limit)
    took = int(time.time() - started)
    status = "complete"
    if interrupted.is_set():
        status = f"interrupted after {took}s: partial"
    elif code in (shell.TIMED_OUT, KILLED) and took >= plan.measure_limit:
        status = f"stopped by the time limit ({plan.measure_limit}s)"
    elif code != 0:
        status = f"k6 exit {code}: partial"
    if not run.is_measured:
        run.update_meta(status=f"failed (k6 exit {code})")
        raise PolyError(f"k6 failed:\n{_log_tail(run, 'measure')}")
    run.update_meta(status=status)
    if has_statistics:
        try:
            state.write_json(run.folder / "db.json", engine.statistics(before))
        except (PolyError, ValueError) as e:
            warn(f"the DB statistics could not be collected: {e}")


def _k6(lab: Lab, this: Import, plan: Plan, run: Run, phase: str, limit: int, options: Sequence[str] = ()) -> int:
    env = {"BASE_URL": docker.container_url(config.settings.app_url), "SAMPLES": "/data/samples.json", "OUT": "/out",
           "T0": this.read().get("t0", ""), "RATES": plan.rates, "STEP": plan.step, "WARMUP": plan.warmup,
           "MAX_VUS": config.settings.k6_max_vus, "LOAD_SEED": plan.seed, "PHASE": phase}
    mounts = {"/work/tools:ro": config.TOOLS, "/work/lab:ro": lab.path, "/data:ro": this.dataset.folder, "/out": run.folder}
    with open(run.folder / f"k6-{phase}.log", "w") as log_file, open(os.devnull, "w") as nowhere:
        return shell.attached(k6.command("run", "--quiet", *options, "/work/lab/load/stage2.js", mounts=mounts, env=env, as_me=True),
                              timeout=limit, stdout=nowhere, stderr=log_file)


def _log_tail(run: Run, phase: str) -> str:
    return "\n".join((run.folder / f"k6-{phase}.log").read_text().splitlines()[-20:])


# ── what the containers do meanwhile ──
@contextmanager
def _container_statistics(file: Path) -> Iterator[None]:
    """Samples `docker stats` of the DB, the cache, the broker and k6 itself (a starved k6 looks like a slow service)."""
    up = docker.running_services()
    watched = [container for service, container in up.items() if service in services.ALL and services.ALL[service].kind != services.MOCK]
    done = threading.Event()
    thread = threading.Thread(target=_sample, args=(file, watched, done), daemon=True)
    thread.start()
    try:
        yield
    finally:
        done.set()
        thread.join(timeout=shell.STOP_SECONDS)


def _sample(file: Path, watched: list[str], done: threading.Event) -> None:
    while not done.wait(1):          # a pause between the samples: never a busy loop
        try:
            generator = [k6.CONTAINER] if docker.is_up(k6.CONTAINER) else []
            rows = docker.lines("stats", "--no-stream", "--format", "{{.Name}},{{.CPUPerc}},{{.MemUsage}}", *watched, *generator)
        except PolyError:            # k6 was removed between the two commands
            continue
        with open(file, "a") as out:
            out.writelines(f"{int(time.time())},{row}\n" for row in rows)


# ── what was measured, on what ──
def _describe(lab: Lab, this: Import, engine: engines.Engine, plan: Plan, label: str) -> dict[str, Any]:
    """Everything the numbers depend on, except the service itself (that is what `label` is for). tools/report/report.py
    compares these fields to say whether two runs can be compared."""
    about = this.read()
    return {
        "label": label or None, "lab": lab.path.name, "engine": engine.name, "dataset": this.dataset.id,
        "dataset_version": json.loads((this.dataset.folder / "manifest.json").read_text()).get("version"),
        "dataset_fingerprint": about.get("fingerprint"), "t0": about.get("t0"), "imported_for_lab": about.get("lab"),
        "snapshot": state.restored_snapshot(services.ALL[engine.name]),
        "rates": plan.rates, "step": plan.step, "step_seconds": seconds(plan.step), "warmup": plan.warmup, "load_seed": plan.seed,
        "polygon_commit": _commit(), "load_scripts": _fingerprint(config.TOOLS / "load" / "lib.js", lab.load_script),
        "db_config": engine.describe(), "monitoring": "on" if monitoring.is_up() else "off",
        "db_container": shell.run(["docker", "inspect", "-f", "cpus={{.HostConfig.NanoCpus}} memory={{.HostConfig.Memory}}",
                                   docker.container_of(engine.name)]).out.strip(),
        "machine": {"cpus": os.cpu_count(), "memory_mb": _memory_mb()}, "k6": k6.limits(),
        "started": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    }


def _commit() -> str:
    """The commit of the polygon; "+changes" if what can change the numbers differs from it."""
    git = ["git", "-C", str(config.ROOT)]
    commit = shell.run([*git, "rev-parse", "--short", "HEAD"], check=False).out.strip() or "unknown"
    changed = shell.run([*git, "status", "--porcelain", "--", "tools", "tracks", "runner", "infra"], check=False).out.strip()
    return commit + ("+changes" if changed else "")


def _fingerprint(*files: Path) -> str:
    return hashlib.sha256(b"".join(file.read_bytes() for file in files)).hexdigest()[:12]


def _memory_mb() -> int:
    try:
        return os.sysconf("SC_PAGE_SIZE") * os.sysconf("SC_PHYS_PAGES") // 1024 ** 2
    except (ValueError, OSError):
        return 0


# ── poly report ──
def report(name: Optional[str], compare: Optional[str] = None) -> None:
    if name == "list":
        for run in runs.all_runs():
            say(f"{run.folder.parent.name:<12} {run.name:<16} {run.meta.get('engine') or '':<9} {run.meta.get('label') or ''}")
        return
    run = runs.find(name) if name is not None else runs.last()
    run.report(runs.find(compare) if compare is not None else None)
    note(f"saved in {config.short(run.folder)}")
