"""The labs: tracks/<theme>/<NN-name>/ and their lab.yaml.

lab.yaml is YAML kept flat on purpose, so that a small strict reader is enough: no library to install, and an error names the line.
The format is described in tracks/social/01-profiles/lab.yaml."""
from __future__ import annotations

import re
from dataclasses import dataclass, field
from functools import cached_property
from pathlib import Path
from typing import Optional

from . import config, services
from .errors import PolyError

LAB_FIELDS = {"title", "requires", "engine", "service", "database", "copies", "production", "reproduce", "steps"}
STEP_FIELDS = {"id", "title", "goal", "tests", "seed", "reads"}
_LINE = re.compile(r"(?P<indent> *)(?P<dash>- )?(?P<key>[a-z]+):(?: +(?P<value>.*))?")


class LabError(PolyError):
    """A mistake in the files of a lab."""


# ── steps ──
@dataclass(frozen=True)
class Group:
    """Part of the tests of a step."""
    SEQUENCE, RACE, CRASH, LOAD, ROLLOUT = "sequence", "race", "crash", "load", "rollout"
    FANOUT, SCHEDULED = "fanout", "scheduled"
    kind: str
    files: tuple[Path, ...] = ()     # of a sequence (one after another) or a race (at the same time)


@dataclass(frozen=True)
class Step:
    id: str
    title: str
    goal: str
    tests: str                       # as it is written in lab.yaml
    seed: tuple[str, ...] = ()       # the fixture files to load before the step
    reads: Optional[int] = None      # of an incident: how many pages of the database one request may read, on average

    def groups(self, folder: Path) -> list[Group]:
        """The tests in the order they run. `tests: a [race/*] b @crash c` is: a, then race/* together, then b, a kill, c."""
        groups: list[Group] = []
        sequence: list[Path] = []
        race: Optional[list[Path]] = None

        def end_sequence() -> None:
            if sequence:
                groups.append(Group(Group.SEQUENCE, tuple(sequence)))
                sequence.clear()

        for word in re.findall(r"\[|\]|[^\s\[\]]+", self.tests):
            if word == "[" and race is None:
                end_sequence()
                race = []
            elif word == "]" and race is not None:
                groups.append(Group(Group.RACE, tuple(race)))
                race = None
            elif word in ("[", "]"):
                raise LabError(f"step {self.id}: the brackets in `tests: {self.tests}` do not match")
            elif word.startswith("@scheduled:") and race is None:
                end_sequence()
                files = self._files(folder, word.partition(":")[2])
                if len(files) != 1:
                    raise LabError(f"step {self.id}: @scheduled needs one Hurl file")
                groups.append(Group(Group.SCHEDULED, tuple(files)))
            elif word in ("@crash", "@load", "@rollout", "@fanout"):
                end_sequence()
                groups.append(Group(word[1:]))
            else:
                (sequence if race is None else race).extend(self._files(folder, word))
        if race is not None:
            raise LabError(f"step {self.id}: the brackets in `tests: {self.tests}` do not match")
        end_sequence()
        if not groups:
            raise LabError(f"step {self.id} has no tests")
        return groups

    def _files(self, folder: Path, name: str) -> list[Path]:
        found = sorted(folder.glob(f"{name}.hurl"))
        if not found:
            raise LabError(f"step {self.id}: there is no {config.short(folder)}/{name}.hurl")
        return found


# ── labs ──
@dataclass(frozen=True)
class Lab:
    path: Path

    @property
    def id(self) -> str:
        """social/02-posts"""
        return f"{self.theme}/{self.path.name}"

    @property
    def theme(self) -> str:
        return self.path.parent.name

    @property
    def number(self) -> int:
        return int(self.path.name.split("-")[0])

    @property
    def tests(self) -> Path:
        return self.path / "tests" / "stage1"

    @property
    def load_script(self) -> Path:
        return self.path / "load" / "stage2.js"

    @cached_property
    def heading(self) -> str:
        """The title of its README."""
        return next((line[2:] for line in (self.path / "README.md").read_text().splitlines() if line.startswith("# ")), self.id)

    @cached_property
    def description(self) -> Description:
        file = self.path / "lab.yaml"
        if not file.exists():
            raise LabError(f"{config.short(self.path)} has no lab.yaml")
        return parse(file.read_text(), config.short(file))

    @property
    def steps(self) -> list[Step]:
        """At least one: a lab without tests must not look like one whose tests are green."""
        if not self.description.steps:
            raise LabError(f"{config.short(self.path)}/lab.yaml has no steps")
        return self.description.steps

    @property
    def requires(self) -> list[str]:
        """Kinds of services and names of mocks."""
        return self.description.fields.get("requires", services.DB).split()

    @property
    def is_incident(self) -> bool:
        """The service is given: the learner repairs it."""
        return "service" in self.description.fields

    def up_to_here(self) -> list[Lab]:
        """The labs of the theme from the first one to this one: they share one service."""
        return [lab for lab in all_labs() if lab.theme == self.theme and lab.number <= self.number]


def all_labs() -> list[Lab]:
    """Folders named NN-name; others (stage2/) hold shared files."""
    return [Lab(path) for path in sorted(config.TRACKS.glob("*/[0-9][0-9]-*")) if path.is_dir()]


def find(text: str) -> Lab:
    """A lab by its full name or a part of it: social/01-profiles, social/01, 01-profiles."""
    text = text.rstrip("/")
    found = [lab for lab in all_labs() if lab.id == text] or [lab for lab in all_labs() if text and text in lab.id]
    if not found:
        raise PolyError(f"lab '{text}' not found. See: ./poly labs")
    if len(found) > 1:
        raise PolyError(f"'{text}' is ambiguous: {' '.join(lab.id for lab in found)}")
    return found[0]


# ── lab.yaml ──
@dataclass(frozen=True)
class Description:
    fields: dict[str, str] = field(default_factory=dict)
    steps: list[Step] = field(default_factory=list)


def parse(text: str, name: str) -> Description:
    """Reads a lab.yaml: fields at the start of a line, then `steps:`, a list of objects with fields of their own."""
    fields: dict[str, str] = {}
    steps: list[dict[str, str]] = []
    for number, line in enumerate(text.splitlines(), 1):
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        where = f"{name}:{number}"
        found = _LINE.fullmatch(line.rstrip())
        if not found:
            raise LabError(f"{where}: cannot read `{line.strip()}`")
        key, value = found["key"], _plain(found["value"] or "", where)
        level = (len(found["indent"]), bool(found["dash"]))
        if level == (0, False):
            target, known = fields, LAB_FIELDS
        elif level == (2, True):
            steps.append({})
            target, known = steps[-1], STEP_FIELDS
        elif level == (4, False) and steps:
            target, known = steps[-1], STEP_FIELDS
        else:
            raise LabError(f"{where}: wrong indentation (a step is `  - id:`, its fields have 4 spaces)")
        if key not in known:
            raise LabError(f"{where}: unknown field `{key}` (known: {', '.join(sorted(known))})")
        if key in target:
            raise LabError(f"{where}: `{key}` is there twice")
        target[key] = value
    return Description(fields, [_step(values, name) for values in steps])


def _step(values: dict[str, str], name: str) -> Step:
    missing = [key for key in ("id", "title", "goal", "tests") if not values.get(key)]
    if missing:
        raise LabError(f"{name}: step {values.get('id', '?')} has no {', '.join(missing)}")
    reads = values.get("reads")
    if reads is not None and not reads.isdigit():
        raise LabError(f"{name}: step {values['id']}: reads is a number of pages (got: {reads})")
    return Step(values["id"], values["title"], values["goal"], values["tests"], tuple(values.get("seed", "").split()),
                int(reads) if reads else None)


def _plain(value: str, where: str) -> str:
    """The value without its quotes. What other YAML readers would read differently is an error."""
    if value.startswith('"'):
        if not re.fullmatch(r'"[^"\\]*"', value):
            raise LabError(f"{where}: no quotes or backslashes inside a value in quotes, and nothing after it")
        return value[1:-1]
    if re.match(r"""[\[\]{}&*!|>'%@`#,?-]""", value) or ": " in value or " #" in value or value.endswith(":"):
        raise LabError(f"{where}: YAML reads this value in another way, put it in double quotes")
    return value
