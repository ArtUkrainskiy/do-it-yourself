"""What the tests of the runner share: a runner whose Docker is a fake and whose .poly is a temporary folder."""
from __future__ import annotations

import contextlib
import dataclasses
import io
import logging
import shlex
import sys
import tempfile
import unittest
from pathlib import Path
from typing import Callable, Optional
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from runner import config, labs, net, services, shell, state  # noqa: E402


logging.getLogger().addHandler(logging.NullHandler())              # warnings are not printed between the results


class FakeShell:
    """Takes the place of the door to other programs (shell._execute). It remembers the commands, and knows enough of
    Docker for a service to start and to stop. `on` says how to answer a command that holds a text."""

    def __init__(self) -> None:
        self.commands: list[str] = []
        self.up: set[str] = set()                                  # the services that run
        self._answers: list[tuple[str, Callable[[], shell.Result]]] = []

    def on(self, text: str, out: str = "", code: int = 0, err: str = "", do: Optional[Callable[[], object]] = None) -> None:
        def answer() -> shell.Result:
            if do:
                do()
            return shell.Result([text], code, out, err)
        self._answers.insert(0, (text, answer))                    # the last one wins

    def ran(self, text: str) -> bool:
        return any(text in command for command in self.commands)

    def position(self, text: str) -> int:
        return next(i for i, command in enumerate(self.commands) if text in command)

    def execute(self, command, *, stdin=None, timeout=None, stdout=None, stderr=None) -> shell.Result:
        line = shlex.join(command)
        self.commands.append(line)
        for text, answer in self._answers:
            if text in line:
                return answer()
        return self._docker(list(command))

    def _docker(self, command: list[str]) -> shell.Result:
        out = ""
        if command[0] == "env":                                    # env NAME=value docker ...
            command = command[2:]
        if command[:2] == ["docker", "compose"]:
            service = command[-1]
            if "up" in command:
                self.up.add(service)
            elif "stop" in command or "rm" in command:
                self.up.discard(service)
        elif command[:2] == ["docker", "ps"] and "label=com.docker.compose.project=testsaregreen" in command:
            out = "".join(f"{service}\ttestsaregreen-{service}-1\n" for service in sorted(self.up))
        elif command[:2] == ["docker", "inspect"] and "{{.State.Health.Status}}" in command:
            out = "healthy\n"
        elif command[:3] == ["docker", "volume", "ls"]:
            out = "".join(f"{service.volume}\n" for service in services.ALL.values() if service.volume)
        elif command[:3] == ["docker", "volume", "inspect"]:
            out = "created-1\n"
        return shell.Result(command, 0, out, "")


class RunnerCase(unittest.TestCase):
    """self.shell: the fake; self.poly: the temporary .poly; self.printed(): what the user has read."""

    def setUp(self) -> None:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.poly = Path(temporary.name).resolve() / "poly"
        self.solutions = self.poly.parent / "solutions"
        self.shell = FakeShell()
        self._screen = io.StringIO()
        self.replace(config, "POLY_DIR", self.poly)
        self.replace(config, "settings", dataclasses.replace(config.Settings.read({}), solutions=self.solutions))
        self.replace(shell, "_execute", self.shell.execute)
        self.replace(net, "healthy", lambda *_, **__: True)
        self.replace(net, "port_busy", lambda port: True)
        for screen in (contextlib.redirect_stdout(self._screen), contextlib.redirect_stderr(self._screen)):
            screen.__enter__()
            self.addCleanup(screen.__exit__, None, None, None)

    def replace(self, target: object, name: str, value: object) -> None:
        patch = mock.patch.object(target, name, value)
        patch.start()
        self.addCleanup(patch.stop)

    def printed(self) -> str:
        return self._screen.getvalue()

    def imported(self, engine: str = "postgres", theme: str = "social", **values) -> state.Import:
        """An import is recorded for this engine, and its dataset is there."""
        this = state.Import(state.Dataset(theme, "s", "1"), engine)
        this.update(**{"dataset": "s:1", "fingerprint": "f", "lab": 2, "t0": "2026-01-01T00:00:00+00:00", "finished": True, "volume": "created-1", **values})
        state.write_json(this.dataset.folder / "manifest.json", {"version": 1})
        return this


LIKES, GATEWAY_INCIDENT = labs.find("social/04"), labs.find("incidents/01")
POSTGRES = services.ALL["postgres"]


def close_log() -> None:
    """After a test that called log.start."""
    logger = logging.getLogger("poly")
    for handler in logger.handlers:
        handler.close()
    logger.handlers.clear()
    logger.propagate = True
