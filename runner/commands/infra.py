"""poly db | cache | queue | mock | monitor: the infrastructure, by hand"""
from __future__ import annotations

from typing import Optional, Sequence

from .. import config, docker, engines, monitoring, net, services, shell, state
from ..console import note, ok, say, warn
from ..errors import PolyError
from ..services import CACHE, DB, MOCK, Service


# ── any of db, cache, queue ──
@state.exclusive_data()
def up(kind: str, name: Optional[str]) -> None:
    docker.require()
    service = services.ALL[name] if name else services.default(kind)
    services.start(service)
    if kind == DB:
        monitoring.follow()
    say(f"   Console:  ./poly {kind} shell")


def url(kind: str) -> None:
    docker.require()
    say(services.need(kind).address)


# ── db ──
def db_status() -> None:
    docker.require()
    service = services.running(DB)
    if not service:
        say("no engine is running")
        return
    say(f"engine: {service.name} ({services.health(docker.container_of(service.name))})")
    say(f"url:    {service.address}")
    say(f"app:    {config.settings.app_url}")


def db_shell() -> int:
    docker.require()
    return shell.attached(engines.running().shell_command())


@state.exclusive_data()
def db_down(wipe: bool) -> None:
    docker.require()
    up = docker.running_services()
    active = [service for service in services.of_kind(DB) if service.name in up]
    if not active and not wipe:
        ok("no DB is running")
        return
    if len(active) != 1:
        raise PolyError("expected exactly one running DB: ./poly status")
    engine = active[0]
    if wipe and engine.volume not in docker.project_volumes():
        raise PolyError(f"cannot confirm that {engine.volume} belongs to {docker.PROJECT}")
    services.remove(engine)
    if wipe:
        shell.run(["docker", "volume", "rm", str(engine.volume)], what=f"cannot delete the data of {engine.name}")
        state.forget_import([engine.name])
    ok(f"{engine.name} stopped, data {'deleted' if wipe else 'kept'}")


@state.exclusive_data()
def db_reset() -> None:
    docker.require()
    engine = engines.running()
    note(f"dropping and recreating database polygon in {engine.name}")
    # DROP may succeed even if CREATE or initialization fails in the same command.
    state.reset_mark(engine.name).touch()
    state.restored_mark(engine.name).unlink(missing_ok=True)
    engine.reset()
    state.forget_import([engine.name])
    ok("database polygon is empty")


def db_logs(follow: bool) -> int:
    docker.require()
    return shell.attached(engines.running().log_command(follow))


# ── cache and queue ──
@state.exclusive_data()
def down(kind: str) -> None:
    docker.require()
    service = services.running(kind)
    if not service:
        ok(f"no {kind} is running")
        return
    services.remove(service)
    ok(f"{service.name} stopped")


def broker_shell(kind: str) -> int:
    docker.require()
    service = services.need(kind)
    if kind == CACHE:
        return shell.attached(docker.exec_in(service.name, "valkey-cli", interactive=True))
    note("rpk: 'rpk topic list', 'rpk topic consume <t> -n 5', 'rpk group list'")
    return shell.attached(docker.exec_in(service.name, "bash", interactive=True))


@state.exclusive_data()
def broker_reset(kind: str) -> None:
    docker.require()
    service = services.need(kind)
    if kind == CACHE:
        flush(service)
    else:                                       # a queue has no "forget everything": a new volume
        note(f"recreating {service.name} with no data")
        services.remove(service)
        shell.run(["docker", "volume", "rm", "-f", str(service.volume)], what=f"cannot delete the data of {service.name}")
        services.start_and_wait(service)
    ok(f"{service.name} is empty")


def flush(cache: Service) -> None:
    shell.run(docker.exec_in(cache.name, "valkey-cli", "flushall"), what=f"cannot flush {cache.name}")


# ── mocks ──
def mock(action: str, words: Sequence[str], follow: bool = False) -> int:
    """`words`: the name of the mock, if it has to be said, and for `mode` the JSON of the new mode."""
    docker.require()
    words = list(words)
    named = services.ALL[words.pop(0)] if words and words[0] in services.names(MOCK) else None
    if words and not (action == "mode" and len(words) == 1):
        raise PolyError(f"unknown: {' '.join(words)}. The mocks: {', '.join(services.names(MOCK))}")
    service = named or (_the_running_mock() if action not in ("up", "down") else services.ALL["push"])
    if action == "up":
        services.start(service)
    elif action == "down":
        services.remove(service)
        ok(f"{service.name} stopped")
    elif not services.is_running(service):
        raise PolyError(f"{service.name} is not running: ./poly mock up {service.name}")
    elif action == "url":
        say(service.address)
    elif action == "logs":
        return shell.attached(["docker", "logs", "--tail", "100", *(["-f"] if follow else []), docker.container_of(service.name)])
    elif action == "mode":
        say(mock_mode(service, words[0] if words else None))
    elif action == "reset":
        services.restart(service)               # it keeps everything in memory
        ok(f"{service.name} forgot everything")
    return 0


def _the_running_mock() -> Service:
    up_now = [service for service in services.of_kind(MOCK) if services.is_running(service)]
    if len(up_now) > 1:
        raise PolyError(f"more than one mock is running, say which: {', '.join(service.name for service in up_now)}")
    return up_now[0] if up_now else services.ALL["push"]


def heal(service: Service) -> None:
    """The mock works again. Used in cleanups, so a failure is only a warning: it must not hide what went wrong before."""
    try:
        mock_mode(service, "{}")
    except PolyError as e:
        warn(str(e))


def mock_mode(service: Service, mode: Optional[str] = None) -> str:
    """Shows how the mock fails, or sets it: JSON, `{}` means healthy."""
    try:
        return net.request("PUT" if mode is not None else "GET", f"{service.base_url}/_mock/mode", mode)
    except OSError as e:
        detail = e.read().decode(errors="replace") if hasattr(e, "read") else str(e)
        raise PolyError(f"{service.name} does not accept this mode: {detail}") from e


# ── monitoring ──
def monitor_up(telemetry: bool) -> None:
    docker.require()
    telemetry = telemetry or monitoring.has_telemetry()         # a second `up` does not take it away
    monitoring.start(telemetry)
    ok("the monitoring is ready")
    _monitoring_addresses(telemetry)
    if not telemetry:
        say("   Traces and logs of your service, too: ./poly monitor up --telemetry")


def monitor_down() -> None:
    docker.require()
    monitoring.stop()
    ok("the monitoring is stopped (its history and your dashboards are kept)")


def monitor_status() -> None:
    docker.require()
    if not monitoring.is_up():
        say("the monitoring is not running: ./poly monitor up")
        return
    _monitoring_addresses(monitoring.has_telemetry())


def _monitoring_addresses(telemetry: bool) -> None:
    say(f"   Dashboards:  {monitoring.grafana()}")
    say(f"   Prometheus:  {monitoring.PROMETHEUS_PAGE.url}")
    if telemetry:
        say(f"   Traces:      {monitoring.JAEGER.url}")
        say(f"   OTLP:        {monitoring.OTLP.url}  (your service sends traces, logs and metrics here: infra/monitoring/README.md)")
