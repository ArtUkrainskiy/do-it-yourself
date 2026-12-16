"""Prometheus, Grafana and an exporter for the DB that runs; with telemetry also a place for the traces and logs of the service.

No lab needs it, and it may run next to any of them. The exporter follows the DB: `follow` is called whenever another one was started."""
from __future__ import annotations

import os
import time
from dataclasses import dataclass
from typing import Optional

from . import config, docker, engines, incident, net, services, shell, state
from .console import note, ok, warn
from .errors import PolyError

PROMETHEUS = "prometheus"
METRICS = (PROMETHEUS, "grafana", "node-exporter")      # in compose.yml: the profile `monitoring`
TELEMETRY = ("collector", "jaeger", "loki")             # the profile `telemetry`
EXPORTERS = {name: f"{name}-exporter" for name in services.names(services.DB)}
READY_WITHIN = 120                   # seconds


@dataclass(frozen=True)
class Page:
    """Where something can be opened on this machine."""
    port_variable: str
    default_port: int
    ready: str                       # a path that answers 200 when it works
    body: Optional[str] = None       # sent with a POST, if the path wants one

    @property
    def url(self) -> str:
        port = config.port_number(self.port_variable, os.environ.get(self.port_variable) or str(self.default_port))
        return f"http://localhost:{port}"


GRAFANA = Page("POLY_GRAFANA_PORT", 13000, "/api/health")
PROMETHEUS_PAGE = Page("POLY_PROMETHEUS_PORT", 19090, "/-/ready")
JAEGER = Page("POLY_JAEGER_PORT", 16686, "/")
OTLP = Page("POLY_OTLP_PORT", 4318, "/v1/traces", "{}")


def grafana() -> str:
    """The dashboard of the DB that runs."""
    engine = services.running(services.DB)
    return f"{GRAFANA.url}/d/{engine.name}" if engine else GRAFANA.url


def is_up() -> bool:
    return PROMETHEUS in docker.running_services()


def has_telemetry() -> bool:
    return TELEMETRY[0] in docker.running_services()


# ── start and stop ──
def start(telemetry: bool) -> None:
    profiles = ["monitoring", *(["telemetry"] if telemetry else [])]
    names = [*METRICS, *(TELEMETRY if telemetry else ())]
    note(f"starting {', '.join(names)}")
    # attached: the first start pulls the images, the user sees the progress. --force-recreate: they read their configuration only once
    if shell.attached(docker.compose(profiles, "up", "-d", "--force-recreate", *names)) != 0:
        raise PolyError("the monitoring did not start (docker compose says why above). A port is taken? They are in .env")
    _watch_the_running_db()
    for page in (PROMETHEUS_PAGE, GRAFANA, *([JAEGER, OTLP] if telemetry else [])):
        _wait(page)


def _wait(page: Page) -> None:
    deadline = time.monotonic() + READY_WITHIN
    while time.monotonic() < deadline:
        try:
            net.request("POST" if page.body else "GET", page.url + page.ready, page.body)
            return
        except OSError:
            time.sleep(1)
    raise PolyError(f"{page.url} does not answer after {READY_WITHIN} s: docker ps -a, docker logs <container>")


def stop() -> None:
    """Stops and removes the containers; the history and your own dashboards are in volumes and stay."""
    names = [*METRICS, *TELEMETRY, *EXPORTERS.values()]
    shell.run(docker.compose(["*"], "rm", "-sf", *names), what="cannot stop the monitoring")


def follow() -> None:
    """After another DB was started. A lab must not fail because of the monitoring: a problem is only a warning."""
    if not is_up():
        return
    try:
        _watch_the_running_db()
    except PolyError as e:
        warn(f"the lab works, its monitoring does not: {e}")


def _watch_the_running_db() -> None:
    """The exporter of the running DB, and no other one."""
    up = docker.running_services()
    engine = services.running(services.DB)
    others = [exporter for name, exporter in EXPORTERS.items() if exporter in up and (not engine or name != engine.name)]
    if others:
        shell.run(docker.compose(others, "rm", "-sf", *others), what="cannot stop the exporter of the other DB")
    if not engine:
        note("no DB is running: its metrics will come when you start one")
        return
    exporter, database = EXPORTERS[engine.name], _database(engine.name)
    # compose starts it anew only if the database is another one than before
    shell.run(["env", f"POLY_MONITORED_DATABASE={database}", *docker.compose([exporter], "up", "-d", exporter)],
              what=f"cannot start {exporter}")
    ok(f"monitoring {engine.name}, database {database}: {grafana()}")


def _database(engine: str) -> str:
    """The tables of one database are watched: that of the current incident, else the learner's."""
    name = state.recall("lab")
    lab = state.current_lab() if name else None
    if engine == "postgres" and lab and lab.is_incident and incident.database(lab) in engines.postgres().databases("incident%"):
        return incident.database(lab)
    return engines.DATABASE


def images() -> list[str]:
    names = [*METRICS, *TELEMETRY, *EXPORTERS.values()]
    return list(dict.fromkeys(shell.run(docker.compose(["*"], "config", "--images", *names)).out.split()))
