"""poly start | stop | status"""
from __future__ import annotations

from typing import Sequence

from .. import config, docker, incident, labs, monitoring, services, state
from ..console import BOLD, note, ok, say, styled
from ..errors import PolyError
from ..labs import Lab
from ..services import CACHE, DB, MOCK, QUEUE


@state.exclusive_data()
def start(words: Sequence[str]) -> None:
    """`words`: a lab and, in any order, the services to use instead of the default ones."""
    chosen = {services.ALL[word].kind: services.ALL[word] for word in words if word in services.ALL}
    names = [word for word in words if word not in services.ALL]
    if len(names) != 1:
        raise PolyError("usage: ./poly start <lab> [postgres|mysql|mongo]. The labs: ./poly labs")
    lab = labs.find(names[0])
    docker.require()
    if lab.is_incident:
        _start_incident(lab)
    else:
        _start_lab(lab, chosen)


def _start_lab(lab: Lab, chosen: dict) -> None:
    if any(incident.is_running(copy) for copy in range(1, incident.MAX_COPIES + 1)):
        note(f"stopping the incident's service: yours runs on {config.settings.app_url}")
        incident.remove()
    started = []
    for kind in (DB, CACHE, QUEUE):
        if kind in lab.requires or kind == DB:
            service = chosen.get(kind) or services.default(kind)
            services.start(service)
            started.append(service)
        elif running := services.running(kind):
            note(f"{running.name} keeps running; this lab does not need a {kind} (poly {kind} down)")
    for mock in services.of_kind(MOCK):
        if mock.name in lab.requires:
            services.start(mock)
            started.append(mock)
    state.remember("lab", lab.id)
    monitoring.follow()
    _explain_lab(lab, started)


def _explain_lab(lab: Lab, started: list[services.Service]) -> None:
    addresses = [("DB for your service", started[0].address)]
    hints = []
    for service in started[1:]:
        if service.kind == MOCK:
            addresses.append((f"{service.name} (mock)", service.address))
            hints.append((f"./poly mock logs {service.name} -f", f"what the {service.name} mock receives"))
        else:
            addresses.append((f"{service.kind} ({service.name})", service.address))
            hints.append((f"./poly {service.kind} shell", f"console of the {service.kind} ({service.name})"))
    folder = config.short(lab.path)
    say(f"\n{styled(lab.heading, BOLD)}  ({lab.id}, needs: {' '.join(lab.requires)})\n")
    _table([("Task", f"{folder}/README.md"), ("Contract", f"{folder}/contract/openapi.yaml"), ("Reference data", f"{folder}/fixtures/"),
            *addresses, ("Your service", f"should answer at {config.settings.app_url}  (GET /health → 200)")])
    say("\n  Next:")
    _table([("./poly check", "check your progress step by step (or keep ./poly watch open)"),
            (f"./poly test {lab.id}", "all contract tests at once"),
            ("./poly db shell", "console of the DB"),
            ("./poly db reset", "start over with an empty DB"),
            *hints,
            (f"./poly solve {lab.id}", "walkthrough — LAST")], indent=4, colon="")


def _start_incident(lab: Lab) -> None:
    services.start(services.ALL[lab.description.fields["engine"]])
    if incident.needs_push(lab):
        services.start(services.ALL["push"])
    incident.copy_code(lab)
    state.remember("lab", lab.id)
    incident.deploy(lab)
    monitoring.follow()
    folder = config.short(lab.path)
    second = f" and {incident.url(2)} (two copies)" if incident.copies(lab) > 1 else ""
    say(f"\n{styled(lab.heading, BOLD)}  ({lab.id})\n")
    if incident.is_release(lab):
        second = " is the version in production; your release comes next to it"
    _table([("The ticket", f"{folder}/README.md"), ("The promises", f"{folder}/contract/openapi.yaml"),
            ("The code", f"{config.short(incident.code(lab))}/"), ("The service", incident.url(1) + second)])
    say()
    _table([("./poly reproduce", "see the incident"),
            ("./poly check", "is it repaired? (builds and starts what you have changed)"),
            ("./poly app logs [-f]", "the log of the service"),
            ("./poly app shell", "psql in its database"),
            ("./poly app restart | reset | diff", ""),
            *([("./poly mock logs -f", "what the push gateway receives")] if incident.needs_push(lab) else []),
            ("./poly hint", "stuck: the next hint"),
            (f"./poly solve {lab.id}", "walkthrough — LAST")], colon="")


def _table(rows: list[tuple[str, str]], indent: int = 2, colon: str = ":") -> None:
    width = max(len(name) for name, _ in rows) + 3
    for name, text in rows:
        say(f"{' ' * indent}{name + colon:<{width}}{text}".rstrip())


@state.exclusive_data()
def stop(wipe: bool) -> None:
    docker.require()
    incident.remove()
    services.stop_all(wipe)
    if wipe:
        state.forget_import(services.ALL)
    ok("stopped, data deleted" if wipe else "stopped (data kept; --wipe deletes it)")


def status() -> None:
    docker.require()
    up = docker.running_services()
    if not any(name in up for name in services.ALL):
        say("nothing is running")
    for service in services.ALL.values():
        if service.name in up:
            say(f"{service.kind:<6} {service.name:<10} {services.health(up[service.name]):<9} {service.address}")
    if monitoring.PROMETHEUS in up:
        say(f"monitor  {monitoring.grafana()}  (./poly monitor status)")
    say(f"app    {config.settings.app_url}")
