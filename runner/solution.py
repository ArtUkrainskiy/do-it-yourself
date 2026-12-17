"""The learner's git repo in solutions/: every step that turns green can become a commit."""
from __future__ import annotations

import re
from pathlib import Path
from typing import Optional

from . import config, shell
from .console import ok
from .labs import Lab


def repo() -> Optional[Path]:
    """The repo of the solutions, if it is one of its own (a plain folder belongs to the repo of the polygon)."""
    folder = config.settings.solutions
    if not folder.is_dir():
        return None
    result = _git(folder, "rev-parse", "--show-toplevel", check=False)
    top = Path(result.out.strip())
    if result.ok and top.resolve() == folder.resolve() and top.resolve() != config.ROOT.resolve():
        return top
    return None


def message(lab: Lab, passed: int) -> str:
    return f"{lab.id} · step {passed}/{len(lab.steps)} {lab.steps[passed - 1].id} ✓"


def committed_step(folder: Path, lab: Lab) -> int:
    """The highest step of the lab that has a commit."""
    log = _git(folder, "log", "--format=%s", check=False).out          # fails in a repo without commits: 0
    return max((int(n) for n in re.findall(rf"^{re.escape(lab.id)} · step (\d+)/", log, re.MULTILINE)), default=0)


def commit_step(folder: Path, lab: Lab, passed: int) -> None:
    text = message(lab, passed)
    changed = _stage_all(folder)
    _git(folder, "commit", "-q", "--allow-empty", "-m", text)
    ok(f"committed to {config.short(folder)}: {text}" if changed else f"nothing changed in the code; recorded the step: {text}")


def commit_wip(folder: Path, lab: Lab) -> bool:
    """A commit between two steps. False if there is nothing new."""
    if not _stage_all(folder):
        return False
    _git(folder, "commit", "-q", "-m", f"{lab.id} · wip")
    ok(f"committed: {lab.id} · wip")
    return True


def _stage_all(folder: Path) -> bool:
    _git(folder, "add", "-A")
    return not _git(folder, "diff", "--cached", "--quiet", check=False).ok


def _git(folder: Path, *arguments: str, check: bool = True) -> shell.Result:
    return shell.run(["git", "-C", str(folder), *arguments], check=check)
