"""An incident: a lab that comes with a service to repair.

`./poly start` copies the service to solutions/. The runner builds it and runs it in a container of its own, so that it can
kill it, with a database of its own next to `polygon`. Some incidents run two copies, to show what a lock in the process is worth."""
from __future__ import annotations

import shutil
import time
from pathlib import Path
from typing import Optional

from . import config, docker, engines, k6, net, services, shell, state
from .console import note, ok, say
from .errors import PolyError
from .labs import Lab

IMAGE = "testsaregreen-app"
MAX_COPIES = 2
START_WITHIN = 300                   # seconds: the first start fills the database
LOAD_LIMIT = 120


# ── what lab.yaml says ──
def database(lab: Lab) -> str:
    return lab.description.fields["database"]


def copies(lab: Lab) -> int:
    return int(lab.description.fields.get("copies", "1"))


def given_code(lab: Lab) -> Path:
    return lab.path / lab.description.fields["service"]


def needs_push(lab: Lab) -> bool:
    return "push" in lab.requires


# ── the code and the containers ──
def code(lab: Lab) -> Path:
    """The learner's copy of the service."""
    return config.settings.solutions / lab.id


def container(copy: int) -> str:
    return f"{docker.PROJECT}-app-{copy}"


def port(copy: int) -> int:
    s = config.settings
    return s.app_port if copy == 1 else config.port_number("POLY_APP2_PORT", s.second_app_port)


def url(copy: int) -> str:
    return config.settings.app_url if copy == 1 else f"http://localhost:{port(copy)}"


def is_running(copy: int = 1) -> bool:
    return docker.is_up(container(copy))


def remove() -> None:
    """Removes the containers; nothing happens if there are none."""
    shell.run(["docker", "rm", "-f", *(container(copy) for copy in range(1, MAX_COPIES + 1))], check=False)


def require(text: Optional[str] = None) -> Lab:
    lab = state.current_lab(text)
    if not lab.is_incident:
        raise PolyError(f"{lab.id} has no ready-made service. The incidents: ./poly labs")
    return lab


def require_services(lab: Lab) -> None:
    up = docker.running_services()
    if "postgres" not in up or (needs_push(lab) and "push" not in up):
        raise PolyError(f"start the incident first: ./poly start {lab.id}")


def copy_code(lab: Lab) -> None:
    if code(lab).exists():
        return
    shutil.copytree(given_code(lab), code(lab))
    ok(f"the service's code is yours now: {config.short(code(lab))}")


def deploy(lab: Lab, force: bool = False) -> None:
    """Builds the service and (re)starts it, if the code has changed or it does not run."""
    if not (code(lab) / "Dockerfile").exists():
        raise PolyError(f"no service in {config.short(code(lab))}: ./poly start {lab.id}")
    image = _build(lab)
    if not force and all(is_running(copy) and _image_of(container(copy)) == image for copy in range(1, copies(lab) + 1)):
        return
    remove()
    if net.port_busy(port(1)):
        raise PolyError(f"port {port(1)} is taken by another process (your service of another lab?): stop it, "
                        "the incident's service runs there")
    if needs_push(lab):
        services.restart(services.ALL["push"])       # the gateway forgets the pushes of the version before
    postgres = engines.postgres()
    if database(lab) not in postgres.databases("incident%"):
        postgres.create(database(lab))               # the migrations of the service fill it
    for copy in range(1, copies(lab) + 1):
        _start(lab, copy)
    for copy in range(1, copies(lab) + 1):
        if not _wait(copy):
            say(_log_tail(copy))
            raise PolyError(f"the service does not answer at {url(copy)}/health (its log is above; all of it: ./poly app logs)")
    if copies(lab) > 1:
        note(f"it runs in {copies(lab)} copies, the second one: {url(2)}")
    ok(f"the service is running: {url(1)}  (code: {config.short(code(lab))})")


def _build(lab: Lab) -> str:
    """The id of the image. The output of the build is kept in .poly/app-build.log."""
    result = shell.run(["docker", "build", "-t", IMAGE, str(code(lab))], check=False)
    log_file = config.POLY_DIR / "app-build.log"
    state.write_whole(log_file, result.out + result.err)
    if not result.ok:
        raise shell.CommandFailed(result, f"the service does not build ({config.short(log_file)})", lines=20)
    return shell.run(["docker", "image", "inspect", "-f", "{{.Id}}", IMAGE]).out.strip()


def _image_of(name: str) -> str:
    return shell.run(["docker", "inspect", "-f", "{{.Image}}", name]).out.strip()


def _start(lab: Lab, copy: int) -> None:
    shell.run([
        "docker", "run", "-d", "--init", "--name", container(copy),
        "--label", f"com.docker.compose.project={docker.PROJECT}", "--label", "com.docker.compose.service=app",
        "--network", f"{docker.PROJECT}_default", "-p", f"127.0.0.1:{port(copy)}:8080",
        "--cpus", "1", "--memory", "256m", "--memory-swap", "256m",
        "-e", f"DATABASE_URL=postgresql://polygon:polygon@postgres:5432/{database(lab)}", "-e", "PUSH_URL=http://push:8090/push",
        # for an OpenTelemetry SDK, should the learner add one (./poly monitor up --telemetry)
        "-e", "OTEL_EXPORTER_OTLP_ENDPOINT=http://collector:4318", "-e", "OTEL_EXPORTER_OTLP_PROTOCOL=http/protobuf",
        "-e", f"OTEL_SERVICE_NAME=kadr-{copy}",
        IMAGE], what="the service does not start")


def _wait(copy: int) -> bool:
    """Until it answers; False if it has died or is too slow."""
    deadline = time.monotonic() + START_WITHIN
    while time.monotonic() < deadline:
        if net.healthy(url(copy), timeout=2):
            return True
        if not docker.is_up(container(copy)):
            return False
        time.sleep(0.5)
    return False


def _log_tail(copy: int) -> str:
    result = shell.run(["docker", "logs", "--tail", "15", container(copy)], check=False)
    return "\n".join(f"  {line}" for line in (result.out + result.err).splitlines())


def reset_database(lab: Lab) -> None:
    remove()
    engines.postgres().drop(database(lab))


# ── what the tests do to it ──
def crash() -> str:
    """SIGKILL, as the OOM killer would do it, and a new start. Returns what went wrong, or nothing."""
    if not is_running():
        return "the service does not run in the runner's container: nothing to kill (./poly app restart)\n"
    shell.run(["docker", "kill", "-s", "KILL", container(1)])
    time.sleep(1)
    shell.run(["docker", "start", container(1)])
    return "" if _wait(1) else f"{_log_tail(1)}\nthe service did not come back after a kill\n"


def load(lab: Lab, mode: str) -> shell.Result:
    """load/incident.js in a capped k6. mode: reproduce (shows the problem) or check (passes or fails)."""
    k6.require_idle()
    push = services.ALL["push"]
    env = {"MODE": mode, "BASE_URL": docker.container_url(url(1)), "BASE2_URL": docker.container_url(url(2)),
           "PUSH_BASE": docker.container_url(push.base_url)}
    try:
        return shell.run(
            k6.command("run", "--quiet", "--log-output=none", "/load/incident.js", mounts={"/load:ro": lab.path / "load"}, env=env),
            check=False, timeout=LOAD_LIMIT)
    finally:
        k6.remove()
