"""poly labs | solve | hint | lint: the materials of the labs"""
from __future__ import annotations

import json
from typing import Iterator, Optional

from .. import labs, services, state
from ..console import BOLD, DIM, note, ok, say, styled, warn
from ..errors import PolyError
from ..labs import Lab, LabError

STAGE_2 = "# Stage 2"                # everything in a walkthrough from this heading on is about stage 2


def show_labs() -> None:
    theme = None
    for lab in labs.all_labs():
        if lab.theme != theme:
            theme = lab.theme
            say(styled(theme, BOLD))
        say(f"  {lab.path.name:<22} {lab.heading}")


def solve(name: str, stage: int) -> None:
    lab = labs.find(name)
    file = lab.path / "walkthrough.md"
    if not file.exists():
        raise PolyError("this lab has no walkthrough yet")
    first, heading, second = file.read_text().partition(f"\n{STAGE_2}")
    if stage == 1:
        say(first)
        if heading:
            note(f"stage 2 (after you have measured your own service): ./poly solve {lab.id} --stage 2")
    elif heading:
        say(STAGE_2 + second)
    else:
        raise PolyError(f"{lab.id} has no stage 2 walkthrough yet")


def hint(name: Optional[str]) -> None:
    """The next hint; the runner remembers how many were shown."""
    lab = state.current_lab(name)
    file = lab.path / "hints.md"
    if not file.exists():
        raise PolyError(f"this lab has no hints; the walkthrough: ./poly solve {lab.id}")
    hints = [f"## {text.rstrip()}" for text in f"\n{file.read_text()}".split("\n## ")[1:]]
    key = f"hint-{lab.path.name}"
    number = int(state.recall(key) or 0) + 1
    if number > len(hints):
        number = len(hints)
        note(f"that was the last one; next is the walkthrough: ./poly solve {lab.id}")
    say(hints[number - 1])
    state.remember(key, number)
    if number < len(hints):
        say(styled(f"\nhint {number} of {len(hints)}", DIM))


# ── lint ──
def lint() -> None:
    """Every lab has its files, and they agree with each other."""
    problems = [f"{lab.id}: {problem}" for lab in labs.all_labs() for problem in problems_of(lab)]
    for problem in problems:
        warn(problem)
    if problems:
        raise PolyError(f"lint: {len(problems)} problem(s)")
    ok("lint: all clean")


def problems_of(lab: Lab) -> Iterator[str]:
    for name in ("README.md", "walkthrough.md", "contract/openapi.yaml"):
        if not (lab.path / name).exists():
            yield f"no {name}"
    fixtures, problem = _fixtures(lab)
    if problem:
        yield problem
    try:
        steps, requires = lab.steps, lab.requires
    except LabError as e:
        yield str(e)
        return
    known = {*services.KINDS, *services.names(services.MOCK)} - {services.MOCK}
    for name in requires:
        if name not in known:
            yield f"lab.yaml: requires: unknown `{name}` (known: {', '.join(sorted(known))})"
    for step in steps:
        if step.reads is not None and not lab.is_incident:
            yield f"lab.yaml: step {step.id}: reads is only for incidents (the DB of a lab may be any)"
        for name in step.seed:
            if name not in fixtures:
                yield f"lab.yaml: step {step.id}: seed {name} is not in fixtures/seed.json"
    yield from _tests_outside_steps(lab)


def _fixtures(lab: Lab) -> tuple[set[str], Optional[str]]:
    """The files that seed.json loads, and what is wrong with them."""
    plan = lab.path / "fixtures" / "seed.json"
    if not plan.exists():
        return set(), None
    try:
        files = {entry["file"] for entry in json.loads(plan.read_text())}
        for name in sorted(files):
            json.loads((plan.parent / name).read_text())
    except (OSError, ValueError, KeyError, TypeError) as e:
        return set(), f"fixtures: {type(e).__name__}: {e}"
    return files, None


def _tests_outside_steps(lab: Lab) -> Iterator[str]:
    """Every test file belongs to exactly one step."""
    owners: dict = {}
    for step in lab.steps:
        try:
            files = [file for group in step.groups(lab.tests) for file in group.files]
        except LabError as e:
            yield f"lab.yaml: {e}"
            continue
        for file in files:
            owners.setdefault(file, []).append(step.id)
    for file in sorted(lab.tests.rglob("*.hurl")):
        name = file.relative_to(lab.tests)
        if file not in owners:
            yield f"{name} is not in any step of lab.yaml"
        elif len(owners[file]) > 1:
            yield f"{name} is more than once in lab.yaml (steps: {', '.join(owners[file])})"
