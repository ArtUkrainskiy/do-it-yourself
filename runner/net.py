"""Small things about the network: does a port answer, does the service of the learner answer."""
from __future__ import annotations

import http.client
import logging
import socket
import urllib.error
import urllib.request
from datetime import datetime
from typing import Optional

from . import config, docker, shell
from .errors import PolyError

log = logging.getLogger("poly.net")
_open = urllib.request.build_opener(urllib.request.ProxyHandler({})).open      # these are local addresses: never through a proxy


def port_busy(port: int) -> bool:
    try:
        socket.create_connection(("127.0.0.1", port), timeout=1).close()
        return True
    except OSError:
        return False


def timestamp(value: str) -> datetime:
    if not isinstance(value, str):
        raise ValueError("missing timestamp")
    parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
    if parsed.tzinfo is None:
        raise ValueError("missing time zone")
    return parsed


def request(method: str, url: str, body: Optional[str] = None, timeout: float = 3, *,
            viewer: Optional[str] = None, status: Optional[int] = None) -> str:
    """The body of a 2xx answer; anything else is an OSError (urllib's errors are)."""
    data = body.encode() if body is not None else None
    message = urllib.request.Request(url, data, {"Content-Type": "application/json"}, method=method)
    if viewer:
        message.add_header("X-Viewer", viewer)
    try:
        with _open(message, timeout=timeout) as answer:
            if status is not None and answer.status != status:
                raise OSError(f"{method} {url}: expected HTTP {status}, got {answer.status}")
            return answer.read().decode(errors="replace")
    except http.client.HTTPException as e:       # it does not speak HTTP, or the answer is cut off
        raise OSError(f"not a valid HTTP answer: {type(e).__name__}: {e}") from e


def healthy(url: str, timeout: float = 3) -> bool:
    try:
        request("GET", f"{url}/health", timeout=timeout)
        return True
    except (OSError, ValueError) as e:
        log.debug("%s/health: %s", url, e)
        return False


def require_app() -> None:
    """The learner's service answers: to us, and to the containers with the tests."""
    url = config.settings.app_url
    if not healthy(url):
        raise PolyError(f"the app does not answer at {url}/health. Start it, or set POLY_APP_URL.")
    inside = docker.container_url(url)
    probe = f"import urllib.request; urllib.request.urlopen('{inside}/health', timeout=3)"
    if not shell.run(docker.tool(docker.PYTHON_IMAGE, "python", "-I", "-c", probe, reach_host=True), check=False).ok:
        hint = ("Docker Desktop? Turn on host networking in its settings" if docker.on_linux()
                else "it has to listen on 0.0.0.0, not on 127.0.0.1")
        raise PolyError(f"the app answers at {url}, but not to a container ({inside}): {hint}")
