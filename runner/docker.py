"""Docker: containers of the polygon, and one-off containers for the tools."""
from __future__ import annotations

import os
import sys
import uuid
from pathlib import Path
from typing import Mapping, Optional, Sequence, Union
from urllib.parse import urlsplit

from . import config, shell
from .errors import PolyError

PROJECT = "testsaregreen"            # the name of the compose project: containers, the network, labels
PYTHON_IMAGE = "python:3.12-slim"
HURL_IMAGE = "ghcr.io/orange-opensource/hurl:7.1.0"
K6_IMAGE = "grafana/k6:2.4.0"

_OURS = f"label=com.docker.compose.project={PROJECT}"
_SERVICE = '{{.Label "com.docker.compose.service"}}'


def require() -> None:
    if not shell.run(["docker", "info"], check=False).ok:
        raise PolyError("Docker is not running (or this user may not use it): ./poly doctor")


def lines(*arguments: str) -> list[str]:
    """The output of a docker command that lists things."""
    return shell.run(["docker", *arguments]).out.split("\n")[:-1]


# ── the services of the compose file ──
def compose(profiles: Sequence[str], *arguments: str) -> list[str]:
    """A `docker compose` command. A service belongs to the profile of its own name: without it compose does not see it."""
    flags = [flag for name in profiles for flag in ("--profile", name)]
    return ["docker", "compose", "--project-name", PROJECT, "-f", str(config.COMPOSE_FILE), *flags, *arguments]


def project_volumes() -> list[str]:
    """Only volumes carrying our Compose label, even if another volume shares the prefix."""
    return lines("volume", "ls", "-q", "--filter", _OURS)


def running_services() -> dict[str, str]:
    """{service: container} of what is running now."""
    rows = lines("ps", "--filter", _OURS, "--format", _SERVICE + "\t{{.Names}}")
    return dict(reversed([row.split("\t", 1) for row in rows]))      # the first one wins, as `docker ps` sorts them


def container_of(service: str) -> str:
    found = running_services().get(service)
    if not found:
        raise PolyError(f"{service} is not running")
    return found


def has_image(image: str) -> bool:
    return bool(lines("images", "-q", image))


def is_up(container: str) -> bool:
    return bool(lines("ps", "-q", "--filter", f"name=^{container}$"))


def exec_in(service: str, *command: str, interactive: bool = False) -> list[str]:
    """The command line that runs something inside the container of a service."""
    return ["docker", "exec", *(["-it"] if interactive else []), container_of(service), *command]


# ── one-off containers ──
def tool(image: str, *command: str, mounts: Optional[Mapping[str, Union[Path, str]]] = None,
         env: Optional[Mapping[str, object]] = None, name: Optional[str] = None,
         memory: Optional[str] = None, cpus: Optional[str] = None, reach_host: bool = False, as_me: bool = False,
         detached: bool = False) -> list[str]:
    """The command line of a container that does one thing and is gone.

    mounts      {"/path/inside[:ro]": a path outside, or the name of a volume}
    reach_host  it talks to the learner's service on this machine (use container_url for the address)
    as_me       the files it writes belong to the user, not to root
    detached    it runs while we do something else; it stays when it has finished: `docker wait`, `docker logs`, `docker rm`
    memory      the limit; swap is not allowed on top of it, so a greedy tool dies instead of the machine"""
    # Ctrl+C has to stop it, whatever runs inside: --init passes the signal on, the variable makes it reach the whole group
    # (a bash that waits for its tar would ignore it)
    # By its name shell.py removes it, should it live longer than we do.
    line = ["docker", "run", "-d" if detached else "--rm", "--init", "-e", "TINI_KILL_PROCESS_GROUP=1", "--name", name or f"poly-tool-{uuid.uuid4().hex[:8]}"]
    if reach_host:
        line += ["--network", "host"] if on_linux() else ["--add-host", "host.docker.internal:host-gateway"]
    if as_me:
        line += ["--user", f"{os.getuid()}:{os.getgid()}"]
    if memory:
        line += ["--memory", memory, "--memory-swap", memory]
    if cpus:
        line += ["--cpus", cpus]
    for inside, outside in (mounts or {}).items():
        target, _, mode = inside.partition(":")
        line += ["-v", f"{outside}:{target}" + (f":{mode}" if mode else "")]
    for key, value in (env or {}).items():
        line += ["-e", f"{key}={value}"]
    return [*line, image, *command]


def on_linux() -> bool:
    return sys.platform.startswith("linux")


def container_url(url: str) -> str:
    """An address on this machine as a container sees it: elsewhere than on Linux containers live in a VM."""
    address = urlsplit(url)
    if on_linux() or address.hostname not in ("localhost", "127.0.0.1"):
        return url
    port = f":{address.port}" if address.port else ""
    return address._replace(netloc=f"host.docker.internal{port}").geturl()
