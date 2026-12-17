"""poly check | test | seed: the tests of a lab against the learner's service"""
from __future__ import annotations

import re
import sys
from contextlib import contextmanager
from dataclasses import dataclass
from typing import Iterator, Optional, Sequence

from .. import config, docker, incident, labs, net, services, shell, solution, state, testing
from ..console import BOLD, DIM, GREEN, RED, YELLOW, confirm, note, ok, say, styled, warn
from ..errors import PolyError
from ..labs import Lab, Step
from . import infra

ASK, YES, NO = "ask", "yes", "no"    # commit a new green step?


@dataclass(frozen=True)
class Progress:
    passed: int                      # steps
    problem: Optional[str] = None    # what the first red step says; None: everything is green


# ── poly check ──
@state.exclusive_data()
def check(name: Optional[str], verbose: bool = False, commit: str = ASK, everything: bool = False) -> int:
    lab = state.current_lab(name)
    docker.require()
    if everything:
        return _check_all(lab, verbose, commit)
    return 0 if check_lab(lab, verbose, commit) else 1


def _check_all(last: Lab, verbose: bool, commit: str) -> int:
    """The labs share one service: every lab of the theme up to this one."""
    if last.is_incident:
        raise PolyError("every incident has a service of its own: ./poly check without --all")
    needed = {name for lab in last.up_to_here() for name in lab.requires}         # `poly start` has started what the last one needs
    for mock in services.of_kind(services.MOCK):
        if mock.name in needed and not services.is_running(mock):
            services.start(mock)
    for kind in (services.CACHE, services.QUEUE):
        if kind in needed and not services.running(kind):
            warn(f"a lab before this one asks for a {kind} and none is running: if your service uses it, ./poly {kind} up")
    for lab in last.up_to_here():
        if not check_lab(lab, verbose, commit):
            return 1
        say()
    ok(f"every lab up to {last.id} is green")
    return 0


@contextmanager
def _prepared(lab: Lab) -> Iterator[None]:
    """Both entry points must test the current code, even when a previous incident is still running."""
    if lab.is_incident:
        incident.require_services(lab)
        incident.deploy(lab)
    modes = [mock for mock in services.of_kind(services.MOCK)
             if mock.name in lab.requires and services.is_running(mock)
             and any("PUT {{" + mock.name + "}}/_mock/mode" in file.read_text() for file in lab.tests.rglob("*.hurl"))]
    try:
        yield
    finally:
        for mock in modes:
            infra.heal(mock)


def check_lab(lab: Lab, verbose: bool, commit: str) -> bool:
    """Runs the steps up to the first red one, and offers to commit a new green one."""
    with _prepared(lab):
        engine = services.running(services.DB)
        title = lab.description.fields.get("title", "")
        say(f"{styled(lab.id, BOLD)} {title} · db {engine.name if engine else 'not running'} · service {config.settings.app_url}\n")
        progress = _walk(lab, engine, verbose)
    say()
    state.remember("last-check", f"{lab.id} {progress.passed}")
    if progress.problem is not None:
        _explain(lab.steps[progress.passed], progress, verbose)
    if progress.passed:
        _offer_commit(lab, progress.passed, commit)
    if progress.problem is None:
        _congratulate(lab)
    return progress.problem is None


def _walk(lab: Lab, engine: Optional[services.Service], verbose: bool) -> Progress:
    run_id = testing.new_run_id()
    options = ["--error-format", "long", "--very-verbose"] if verbose else ["--error-format", "short"]
    progress = Progress(0)
    for number, step in enumerate(lab.steps, 1):
        label = f"{number} {step.id:<10} {step.title:<26}"
        if progress.problem is not None:
            say(f"  {styled(f'· {label}', DIM)}")
            continue
        problem = _obstacle(engine) or _load_fixtures(lab, step)
        if problem is None:
            outcome = testing.run_step(lab, step, run_id, options)
            if outcome.passed:
                say(f"  {styled('✓', GREEN)} {label} {styled(f'{outcome.requests} req', DIM)}")
                progress = Progress(number)
                continue
            problem = readable(outcome.output)
        say(f"  {styled('✗', RED)} {label} {styled('← you are here', YELLOW)}")
        progress = Progress(number - 1, problem)
    return progress


def _obstacle(engine: Optional[services.Service]) -> Optional[str]:
    if not engine:
        return f"no DB is running. Start it: ./poly db up {config.settings.db}"
    if not net.port_busy(config.settings.app_port):
        return f"nothing listens on {config.settings.app_url}. Start your service (GET /health → 200)."
    return None


def _load_fixtures(lab: Lab, step: Step) -> Optional[str]:
    """Loads the reference data the step relies on. Returns the problem, if there is one."""
    if not step.seed:
        return None
    result = shell.run(testing.seed_command(lab, step.seed), check=False)
    if result.ok:
        return None
    lines = (result.out + result.err).splitlines()
    refused = [line for line in lines if "✗" in line]
    other = [line for line in lines if "✗" not in line and not line.startswith("seed: ")]
    return "\n".join([f"loading fixtures ({', '.join(step.seed)}) through your API failed:", *refused[:3],
                      f"{len(refused)} request(s) failed; the tests of this step rely on this data.", *(other or lines[-1:])[:5]])


def readable(output: str) -> str:
    """The errors of hurl without its summary."""
    output = re.split(r"^Failure \S+\.hurl", output, maxsplit=1, flags=re.MULTILINE)[0]
    noise = re.compile(r"Success \S+\.hurl|-{20,}$|(Executed files|Succeeded files|Failed files|Duration): ")
    return "\n".join(line for line in output.splitlines() if not noise.match(line)).strip("\n")


def _explain(step: Step, progress: Progress, verbose: bool) -> None:
    say(f"{progress.problem}\n")
    say(f"Step {progress.passed + 1} {styled(step.title, BOLD)}: {step.goal}")
    if not verbose:
        say(styled("./poly check -v   full requests and responses", DIM))


def _congratulate(lab: Lab) -> None:
    if lab.is_incident:
        ok(f"all {len(lab.steps)} steps are green: the incident is closed. What else could be done: ./poly solve {lab.id}")
        return
    ok(f"all {len(lab.steps)} steps are green: stage 1 of {lab.id} is done. Walkthrough: ./poly solve {lab.id}")
    if lab.load_script.exists():
        note(f"then stage 2, volume and load: {config.short(lab.path)}/README.md")


def _offer_commit(lab: Lab, passed: int, commit: str) -> None:
    if commit == NO:
        return
    folder = solution.repo()
    if not folder:
        say(styled('no git repo in solutions/ — steps are not committed (README: "Where to write code")', DIM))
        return
    if passed <= solution.committed_step(folder, lab):
        return
    if commit == ASK:
        if not sys.stdin.isatty():
            return
        if not confirm(f'{styled(f"Step {passed} passed.", GREEN)} Commit "{solution.message(lab, passed)}"?', default=True):
            say("not committed")
            return
    try:
        solution.commit_step(folder, lab, passed)
    except PolyError as e:           # no user.name, a hook: the step is green all the same
        warn(f"not committed: {e}")


# ── poly test, poly seed ──
@state.exclusive_data()
def seed(name: str, files: Sequence[str] = ()) -> int:
    lab = labs.find(name)
    docker.require()
    net.require_app()
    return shell.attached(testing.seed_command(lab, files))


@state.exclusive_data()
def test(name: str, stage: int = 1, with_seed: bool = True, verbose: bool = False) -> int:
    """All the tests of a stage, with full errors and without steps."""
    lab = labs.find(name)
    folder = lab.path / "tests" / f"stage{stage}"
    if not folder.is_dir():
        raise PolyError(f"stage {stage} of {lab.id} has no tests")
    docker.require()
    with _prepared(lab):
        return _run_tests(lab, stage, with_seed, verbose)


def _run_tests(lab: Lab, stage: int, with_seed: bool, verbose: bool) -> int:
    net.require_app()
    if with_seed and shell.attached(testing.seed_command(lab)) != 0:
        raise PolyError("the reference data could not be loaded — the tests would be meaningless")
    run_id = testing.new_run_id()
    options = ["--color", "--error-format", "long", *(["--very-verbose"] if verbose else [])]
    if stage == 1:                   # its steps may hold races: the order of lab.yaml
        note(f"stage 1: {len(lab.steps)} steps, app {config.settings.app_url}, run={run_id}")
        outcomes: Iterator[testing.Outcome] = (testing.run_step(lab, step, run_id, options) for step in lab.steps)
    else:
        files = sorted((lab.path / "tests" / f"stage{stage}").glob("*.hurl"))
        note(f"stage {stage}: {len(files)} files, app {config.settings.app_url}, run={run_id}")
        testing.mark_touched(files)
        outcomes = iter([testing.run_hurl(files, run_id, options)])
    requests = 0
    for outcome in outcomes:
        say(outcome.output)
        requests += outcome.requests
        if not outcome.passed:
            return 1
    ok(f"stage {stage} of {lab.id} passed: {requests} requests")
    return 0
