"""poly doctor | setup | uninstall"""
from __future__ import annotations

import json
import re
import sys
from typing import Sequence

from .. import config, docker, incident, monitoring, net, services, shell, state
from ..console import confirm, note, ok, say, warn
from ..errors import PolyError


def doctor() -> int:
    """0 if the polygon can work here."""
    problems = 0
    server = shell.run(["docker", "version", "-f", "{{.Server.Version}}"], check=False)
    compose = shell.run(["docker", "compose", "version"], check=False)
    if not server.ok:
        warn("Docker is not running or not available to this user")
        return 1
    ok(f"Docker {server.out.strip()}")
    if compose.ok:
        ok(compose.out.strip())
    else:
        warn("Docker Compose v2 is required (the 'docker compose' command)")
        problems += 1
    ok(f"Python {sys.version.split()[0]}")
    up, free = docker.running_services(), []
    for service in services.ALL.values():
        if service.name in up:
            ok(f"{service.name} is running on :{service.port}")
        elif net.port_busy(service.port):
            warn(f"port {service.port} ({service.name}) is taken by another process — change {service.port_variable} in .env")
            problems += 1
        else:
            free.append(service.port)
    if free:
        ok(f"ports are free: {' '.join(map(str, free))}")
    if docker.has_image(docker.HURL_IMAGE):
        ok("images are pulled")
    else:
        note("images are not pulled yet — './poly setup' pulls them in advance")
    if net.port_busy(config.settings.app_port):
        ok(f"something is listening on {config.settings.app_url} (your service?)")
    else:
        note(f"nothing on {config.settings.app_url} yet — that's fine until you start your service")
    return 1 if problems else 0


def setup(names: Sequence[str]) -> None:
    """Pulls the images in advance and creates .env."""
    if "all" in names:
        chosen = list(services.ALL.values())
    else:
        chosen = [services.ALL[name] for name in names] or [services.default(services.DB)]
    if doctor() != 0:
        raise PolyError("fix the problems above and run again")
    note(f"pulling images: {' '.join(service.name for service in chosen)} + test tools")
    for image in dict.fromkeys([*services.images(chosen), docker.HURL_IMAGE, docker.PYTHON_IMAGE]):
        shell.run(["docker", "pull", "-q", image], what=f"failed to pull {image}")
        ok(image)
    engine = next((service.name for service in chosen if service.kind == services.DB and service.name in names), config.settings.db)
    if not config.ENV_FILE.exists():
        example = config.ENV_EXAMPLE.read_text()
        config.ENV_FILE.write_text(re.sub(r"^POLY_DB=.*$", f"POLY_DB={engine}", example, flags=re.MULTILINE))
        ok(f"created .env (default DB: {engine})")
    ok(f"ready. Next: ./poly start social/01 {engine}")


# ── uninstall ──
@state.exclusive_data()
def uninstall(keep_images: bool, yes: bool) -> None:
    """Removes everything that belongs to the polygon in Docker, after showing the list."""
    docker.require()
    ours = f"label=com.docker.compose.project={docker.PROJECT}"
    containers = docker.lines("ps", "-a", "--filter", ours, "--format", "{{.Names}}")
    project = json.loads(shell.run(docker.compose(["*"], "config", "--format", "json")).out)
    declared = {volume["name"] for volume in project["volumes"].values() if not volume.get("external")}
    volumes = [name for name in docker.project_volumes() if name in declared]
    networks = docker.lines("network", "ls", "--filter", ours, "--format", "{{.Name}}")
    images = [] if keep_images else _removable_images()
    if not (containers or volumes or networks or images):
        ok("nothing to remove — testsaregreen is already cleaned up")
        return
    say("Will be removed:")
    for title, names in (("containers", containers), ("volumes (ALL DB data, the queue's too)", volumes), ("networks", networks),
                         (f"images ({_size(images)})", images)):
        if names:
            say(f"  {title}: {' '.join(names)}")
    say("Untouched: the repo folder, .env, solutions/ and other Docker projects.")
    for name in ("data", "snapshots", "runs"):
        folder = config.POLY_DIR / name
        if folder.is_dir():
            say(f"  kept: {config.short(folder)} — rm -r {config.short(folder)} to free the space")
    if not yes:
        if not sys.stdin.isatty():
            raise PolyError("non-interactive mode: add --yes")
        if not confirm("\nRemove?", default=False):
            say("cancelled")
            return
    done = [_remove("containers", ["docker", "rm", "-f"], containers)]
    for volume in volumes:
        removed = _remove(volume, ["docker", "volume", "rm"], [volume])
        done.append(removed)
        if removed:
            state.forget_import(service.name for service in services.ALL.values() if service.volume == volume)
    done.append(_remove("networks", ["docker", "network", "rm"], networks))
    done.append(_remove("images", ["docker", "rmi"], images))
    if not all(done):
        raise PolyError("not everything was removed (see above)")
    ok("done. To start again: ./poly setup")


def _remove(what: str, command: list[str], names: list[str]) -> bool:
    """False if it did not work: the rest is removed all the same."""
    if not names:
        return True
    result = shell.run([*command, *names], check=False)
    if result.ok:
        ok(f"{what} removed")
    else:
        warn(str(shell.CommandFailed(result, f"cannot remove all the {what}")))
    return result.ok


def _removable_images() -> list[str]:
    """The images of the polygon that are here and that no container of somebody else uses."""
    removable = []
    for image in [*services.images(services.ALL.values()), *monitoring.images(), docker.HURL_IMAGE, docker.PYTHON_IMAGE, docker.K6_IMAGE, incident.IMAGE,
                  incident.PRODUCTION_IMAGE]:
        if not docker.has_image(image) or image in removable:
            continue
        users = docker.lines("ps", "-a", "--filter", f"ancestor={image}", "--format", '{{.Names}}\t{{.Label "com.docker.compose.project"}}')
        others = [name for name, _, project in (user.partition("\t") for user in users) if project != docker.PROJECT]
        if others:
            warn(f"keeping {image} — it is used by other containers: {' '.join(others)}")
        else:
            removable.append(image)
    return removable


def _size(images: list[str]) -> str:
    if not images:
        return "0 GB"
    sizes = docker.lines("image", "inspect", "-f", "{{.Size}}", *images)
    return f"{sum(map(int, sizes)) / 1e9:.1f} GB"
