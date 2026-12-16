"""poly watch: runs `check` again when the service restarts or the code changes"""
from __future__ import annotations

import os
import select
import sys
import time
from contextlib import contextmanager
from pathlib import Path
from typing import Iterator, Optional

from .. import config, net, solution, state
from ..console import DIM, error, say, styled, warn
from ..errors import PolyError
from ..labs import Lab
from . import check

SKIPPED = {".git", "node_modules", "target", "build", "dist", ".idea", "__pycache__", "vendor", ".venv"}
CLEAR = "\033[2J\033[H"


def watch(name: Optional[str]) -> None:
    lab = state.current_lab(name)
    was_up, checked_at = False, None
    with _single_keys():
        while True:
            up = net.port_busy(config.settings.app_port)
            restarted = up and not was_up
            stopped = was_up and not up
            if checked_at is None or restarted or stopped or (up and changed_since(config.settings.solutions, checked_at)):
                if up:
                    time.sleep(1)                # a service that has just started, an editor that is still saving
                checked_at = time.time()
                _check(lab)
            was_up = up
            key = _key(timeout=1)
            if key == "q":
                say()
                return
            if key == "r":
                checked_at = None
            elif key == "c":
                try:
                    _commit(lab)
                except PolyError as e:       # no user.name, a hook
                    error(str(e))


def changed_since(folder: Path, moment: float) -> bool:
    for parent, folders, files in os.walk(folder):
        folders[:] = [name for name in folders if name not in SKIPPED]
        for name in files:
            try:
                if os.stat(os.path.join(parent, name)).st_mtime > moment:
                    return True
            except OSError:          # it was deleted meanwhile
                continue
    return False


def _check(lab: Lab) -> None:
    if sys.stdout.isatty():
        print(CLEAR, end="")
    try:
        check.check(lab.id, commit=check.NO)
    except PolyError as e:           # Docker is down, the service does not build: the next change may repair it
        error(str(e))
    folder = config.short(config.settings.solutions)
    keys = "[r] re-run  [c] commit  [q] quit"
    say(styled(f"\n{time.strftime('%H:%M:%S')} · watching {folder}/ and {config.settings.app_url} · {keys}", DIM))


def _commit(lab: Lab) -> None:
    checked, _, passed = (state.recall("last-check") or "").partition(" ")
    folder = solution.repo()
    if checked != lab.id or passed in ("", "0"):
        warn("no green step to commit yet")
    elif not folder:
        warn(f"no git repo in {config.short(config.settings.solutions)}/")
    elif int(passed) > solution.committed_step(folder, lab):
        solution.commit_step(folder, lab, int(passed))
    elif not solution.commit_wip(folder, lab):
        warn(f"step {passed} is already committed, nothing new")


# ── the keyboard ──
@contextmanager
def _single_keys() -> Iterator[None]:
    """Keys arrive at once, without Enter. The terminal is put back at the end."""
    if not sys.stdin.isatty():
        yield
        return
    import termios                   # not on Windows; the runner does not run there either (WSL2 does)
    import tty
    before = termios.tcgetattr(sys.stdin)
    tty.setcbreak(sys.stdin)
    try:
        yield
    finally:
        termios.tcsetattr(sys.stdin, termios.TCSADRAIN, before)


def _key(timeout: float) -> str:
    if not sys.stdin.isatty():
        time.sleep(timeout)
        return ""
    ready, _, _ = select.select([sys.stdin], [], [], timeout)
    return os.read(sys.stdin.fileno(), 1).decode(errors="replace").lower() if ready else ""
