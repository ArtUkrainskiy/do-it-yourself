"""Runs the contract tests: the groups of a step in Hurl containers, with a kill or a load in between (incidents)."""
from __future__ import annotations

import logging
import re
import time
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Sequence

from . import config, docker, engines, incident, services, shell, social, state
from .labs import Group, Lab, Step

log = logging.getLogger("poly.testing")

WRITES = re.compile(r"^(POST|PUT|PATCH|DELETE) ", re.MULTILINE)
EXECUTED = re.compile(r"^Executed requests: *(\d+).*\n?", re.MULTILINE)      # the summary of hurl --test

# Moments relative to now, for tests that need them: Hurl has no date arithmetic. {{ago_23h59m50s}} is 10 s before
# something that lives a day expires. They are computed when a group starts: keep such requests at the start of a file.
MOMENTS = {
    "ago_23h": timedelta(hours=-23), "ago_23h59m50s": timedelta(hours=-24, seconds=10), "ago_25h": timedelta(hours=-25),
    "ago_49h": timedelta(hours=-49), "ago_1d": timedelta(days=-1), "ago_7d": timedelta(days=-7), "ago_29d": timedelta(days=-29),
    "ago_31d": timedelta(days=-31), "in_10s": timedelta(seconds=10), "in_8d": timedelta(days=8),
}


@dataclass(frozen=True)
class Outcome:
    passed: bool
    requests: int
    output: str


def new_run_id() -> str:
    """{{run}} in the tests: the data of two runs does not collide. Short, because it goes into usernames.
    It starts with a letter: Hurl guesses the type of a variable, and 220e47 would be a number."""
    return "r" + f"{int(time.time()):x}"[-6:]


def run_step(lab: Lab, step: Step, run_id: str, options: Sequence[str]) -> Outcome:
    """Runs the groups of a step and stops at the first one that fails. `options` go to hurl."""
    output, requests = [], 0
    for group in step.groups(lab.tests):
        if step.reads is not None and group.kind == Group.SEQUENCE:
            outcome = _run_and_count_reads(lab, group, step.reads, run_id, options)
        else:
            outcome = _run_group(lab, group, run_id, options)
        output.append(outcome.output)
        requests += outcome.requests
        if not outcome.passed:
            return Outcome(False, requests, "".join(output))
    return Outcome(True, requests, "".join(output))


def _run_and_count_reads(lab: Lab, group: Group, limit: int, run_id: str, options: Sequence[str]) -> Outcome:
    """Right answers are not enough: they must not cost too much. Time would depend on the machine, the number of pages does not."""
    postgres, database = engines.postgres(), incident.database(lab)
    before = postgres.pages_read(database)
    outcome = _run_group(lab, group, run_id, options)
    if not outcome.passed:
        return outcome
    reads = (postgres.pages_read(database) - before) // outcome.requests
    if reads < 0:                    # somebody has called pg_stat_statements_reset() meanwhile
        return Outcome(False, outcome.requests, "pg_stat_statements was reset during the check: the pages cannot be counted. Run it again.\n")
    log.info("%d pages per request, the limit is %d", reads, limit)
    if reads <= limit:
        return outcome
    return Outcome(False, outcome.requests, outcome.output + (
        f"The answers are right, but one request reads {reads:,} pages of the database on average (8 KB each, from the cache or the disk).\n"
        f"The limit is {limit:,}. It does not depend on the speed of your machine. Which statements read them? ./poly app shell:\n"
        "  SELECT calls, shared_blks_hit + shared_blks_read AS pages, query FROM pg_stat_statements ORDER BY pages DESC LIMIT 5;\n"))


def _run_group(lab: Lab, group: Group, run_id: str, options: Sequence[str]) -> Outcome:
    if group.kind == Group.FANOUT:
        state.mark_touched("tests")
        requests, problem = social.fanout(run_id)
        return Outcome(not problem, requests, problem)
    if group.kind == Group.SCHEDULED:
        mark_touched(group.files)
        return run_hurl(group.files, run_id, options, scheduled=True)
    if group.kind == Group.CRASH:
        problem = incident.crash()
        return Outcome(not problem, 0, problem)
    if group.kind == Group.ROLLOUT:
        problem = incident.roll_out(lab)
        return Outcome(not problem, 0, problem)
    if group.kind == Group.LOAD:
        result = incident.load(lab, "check")
        sent = re.search(r"^(\d+) requests", result.out, re.MULTILINE)
        requests = int(sent[1]) if sent else 0
        nothing = "" if requests else "the load has sent nothing\n"
        return Outcome(result.ok and requests > 0, requests, result.out + result.err + nothing)
    if not lab.is_incident:          # an incident has its own database
        mark_touched(group.files)
    return run_hurl(group.files, run_id, options, at_once=group.kind == Group.RACE)


def mark_touched(files: Sequence[Path]) -> None:
    """Remembers that the tests write to the DB, if they do."""
    if any(WRITES.search(file.read_text()) for file in files):
        state.mark_touched("tests")


def run_hurl(files: Sequence[Path], run_id: str, options: Sequence[str], at_once: bool = False, *, scheduled: bool = False) -> Outcome:
    how = ["--parallel", "--jobs", config.settings.race_jobs] if at_once else ["--jobs", "1"]
    inside = [f"/work/tracks/{file.relative_to(config.TRACKS)}" for file in files]
    result = shell.run(docker.tool(
        docker.HURL_IMAGE, "--test", *how, "--max-time", config.settings.request_timeout, *(["--json"] if scheduled else []),
        *options, *_variables(run_id), *inside,
        mounts={"/work/tracks:ro": config.TRACKS}, reach_host=True), check=False)
    text = result.err if scheduled else result.out + result.err
    executed = EXECUTED.search(text)
    requests = int(executed[1]) if executed else 0
    output = EXECUTED.sub("", text).replace("/work/tracks/", "tracks/")
    if scheduled and result.ok:
        problem = social.scheduled(result.out)
        if problem:
            return Outcome(False, requests, output + problem + "\n")
    if result.ok and not requests:       # nothing was checked: that is not green
        output += "the tests have sent no request\n"
    return Outcome(result.ok and requests > 0, requests, output)


def _variables(run_id: str) -> list[str]:
    values = {
        "host": docker.container_url(config.settings.app_url),
        "host2": docker.container_url(incident.url(2)),
        "run": run_id,
        **{mock.name: docker.container_url(mock.base_url) for mock in services.of_kind(services.MOCK)},
        **moments(datetime.now(timezone.utc)),
    }
    return [part for name, value in values.items() for part in ("--variable", f"{name}={value}")]


def moments(now: datetime) -> dict[str, str]:
    return {name: (now + shift).strftime("%Y-%m-%dT%H:%M:%SZ") for name, shift in MOMENTS.items()}


# ── the reference data of a lab ──
def seed_command(lab: Lab, files: Sequence[str] = ()) -> list[str]:
    """Loads fixtures/ through the API of the learner (tools/seed.py): all of seed.json, or only these files."""
    return docker.tool(
        docker.PYTHON_IMAGE, "python", "-I", "/work/tools/seed.py", f"/work/tracks/{lab.id}", docker.container_url(config.settings.app_url),
        *files, mounts={"/work/tracks:ro": config.TRACKS, "/work/tools:ro": config.TOOLS}, reach_host=True)
