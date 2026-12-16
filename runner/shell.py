"""The only door to other programs. Everything the runner starts goes through `run` or `attached`, and so into the log."""
from __future__ import annotations

import logging
import shlex
import signal
import subprocess
import time
from contextlib import contextmanager
from dataclasses import dataclass
from typing import Iterator, Optional, Sequence

from .errors import PolyError, Terminated

log = logging.getLogger("poly.shell")

NOT_FOUND, TIMED_OUT = 127, 124      # the exit codes a shell and `timeout` use
STOP_SECONDS = 15                    # how long a program may take to stop after Ctrl+C
LOGGED_LINES = 30                    # of the output of a command that failed
STOP_SIGNALS = (signal.SIGINT, signal.SIGTERM, signal.SIGHUP)      # Ctrl+C, kill, the terminal was closed

_protected = False                   # inside `uninterrupted`


@dataclass(frozen=True)
class Result:
    command: Sequence[str]
    code: int
    out: str = ""
    err: str = ""

    @property
    def ok(self) -> bool:
        return self.code == 0


class CommandFailed(PolyError):
    """A command that had to work did not. `what` is the sentence for the user, the rest is what the command said."""

    def __init__(self, result: Result, what: Optional[str] = None, lines: int = 5):
        self.result = result
        said = _tail(result.err or result.out, lines)
        super().__init__((what or f"`{shlex.join(result.command)}` failed (exit {result.code})") + (f"\n{said}" if said else ""))


def run(command: Sequence[str], *, check: bool = True, what: Optional[str] = None, stdin: Optional[str] = None,
        timeout: Optional[float] = None) -> Result:
    """Runs a command and returns what it has printed. With `check`, an exit code other than 0 is a CommandFailed saying `what`."""
    pipe = subprocess.PIPE
    result = _execute(command, stdin=stdin, timeout=timeout, stdout=pipe, stderr=pipe)
    if check and not result.ok:
        raise CommandFailed(result, what)
    return result


def attached(command: Sequence[str], *, timeout: Optional[float] = None, stdout=None, stderr=None) -> int:
    """Runs a command on the user's terminal (or with its output in open files) and returns its exit code."""
    return _execute(command, stdin=None, timeout=timeout, stdout=stdout, stderr=stderr).code


def _execute(command, *, stdin, timeout, stdout, stderr) -> Result:
    log.debug("$ %s", shlex.join(command))
    started = time.monotonic()
    try:
        process = subprocess.Popen(command, stdin=subprocess.PIPE if stdin is not None else None, stdout=stdout, stderr=stderr,
                                   encoding="utf-8", errors="replace", start_new_session=_protected)
    except FileNotFoundError:
        log.error("%s is not installed", command[0])
        return Result(command, NOT_FOUND, err=f"{command[0]}: not found")
    out, err = "", ""
    try:
        out, err = process.communicate(stdin, timeout=timeout)
        code = process.returncode
    except subprocess.TimeoutExpired:
        log.error("stopping it: more than %s s", timeout)
        process.terminate()
        out, err = _let_it_stop(process)
        code = TIMED_OUT
    except KeyboardInterrupt as e:
        # Ctrl+C has reached the child too (the same terminal); SIGTERM has reached only us
        if isinstance(e, Terminated):
            process.terminate()
        _let_it_stop(process)
        log.warning("interrupted: %s", shlex.join(command))
        raise
    result = Result(command, code, out or "", err or "")
    log.debug("  exit %d, %.2f s", code, time.monotonic() - started)
    if code != 0:
        log.debug("  it said:\n%s", _tail(f"{result.out}\n{result.err}".strip(), LOGGED_LINES) or "  (nothing)")
    return result


def _let_it_stop(process: subprocess.Popen) -> tuple[str, str]:
    """Returns what it has printed. Whatever happens, even a second Ctrl+C, it does not run any more afterwards."""
    try:
        return process.communicate(timeout=STOP_SECONDS)
    except subprocess.TimeoutExpired:
        process.kill()
        return process.communicate()
    finally:
        process.kill()
        _remove_container(process.args)


def _remove_container(command) -> None:
    """The container of a killed `docker run --rm` would live on, and write to a volume or call the service behind our back."""
    if command[:2] != ["docker", "run"] or "--rm" not in command or "--name" not in command:
        return
    name = command[command.index("--name") + 1]
    log.debug("removing the container %s, if it is still there", name)
    with uninterrupted():
        subprocess.run(["docker", "rm", "-f", name], capture_output=True, start_new_session=True, check=False)


@contextmanager
def uninterrupted() -> Iterator[None]:
    """For a short piece of work that must not stop halfway. Ctrl+C, SIGTERM and SIGHUP wait until the end of it; the programs
    it starts are in a session of their own, so Ctrl+C does not reach them either."""
    global _protected
    if _protected:
        yield
        return
    waiting: list[int] = []
    before = {number: signal.signal(number, lambda number, _: waiting.append(number)) for number in STOP_SIGNALS}
    _protected = True
    try:
        yield
    finally:
        _protected = False
        for number, handler in before.items():
            signal.signal(number, handler)
        if waiting:
            log.info("a signal has waited: %s", signal.Signals(waiting[0]).name)
            signal.raise_signal(waiting[0])


def _tail(text: str, lines: int) -> str:
    return "\n".join(text.strip().splitlines()[-lines:])
