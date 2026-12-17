"""Docker volumes to archives and back. Stage and validate all the archives before replacing any old data."""
from __future__ import annotations

import os
from pathlib import Path
from typing import Mapping, Union

from . import docker, shell
from .errors import PolyError

Mounts = Mapping[str, Union[Path, str]]      # {path inside: a folder, or the name of a volume}
STAGED = ".poly-restore"             # the folder in the volume where an archive is unpacked
_LAYOUT = {
    "postgres": "test -s PG_VERSION && test -d base && test -s global/pg_control",
    "mysql": "test -d mysql && test -s ibdata1",
    "mongo": "test -s WiredTiger && test -s WiredTiger.wt",
    "redpanda": "test -d redpanda",
}


def prepare_target(volume: str) -> None:
    """A first restore may precede Compose. A plain -v would create an unlabelled volume."""
    if volume not in docker.lines("volume", "ls", "-q", "--filter", f"name=^{volume}$"):
        key = volume.removeprefix(f"{docker.PROJECT}-")
        shell.run(["docker", "volume", "create", "--label", f"com.docker.compose.project={docker.PROJECT}",
                   "--label", f"com.docker.compose.volume={key}", volume])
    if volume not in docker.project_volumes():
        raise PolyError(f"cannot confirm that {volume} belongs to {docker.PROJECT}, refusing to overwrite it")


def save(volume: str, archive: Path) -> None:
    # pipefail: without it a tar that could not read a file still leaves a valid, incomplete archive
    name = archive.name
    script = f"""tar -C /v --exclude=./{STAGED} -cf - . | gzip -1 > /s/{name}.part
                 gzip -t /s/{name}.part
                 chown {os.getuid()}:{os.getgid()} /s/{name}.part
                 mv /s/{name}.part /s/{name}"""
    _bash(script, {"/v:ro": volume, "/s": archive.parent}, f"cannot copy the volume {volume}")


def check(archive: Path) -> None:
    _bash(f"gzip -t /s/{archive.name}", {"/s:ro": archive.parent}, f"{archive.name} is damaged")


def unpack(volume: str, archive: Path, service: str = "") -> None:
    """The first half of a restore. The old data is not touched."""
    layout = _LAYOUT[service] if service else "true"
    script = f"""rm -rf /v/{STAGED}
                 mkdir /v/{STAGED}
                 cd /v/{STAGED}
                 tar -xzf /s/{archive.name}
                 test -n "$(find . -mindepth 1 -print -quit)"
                 test ! -e {STAGED}
                 {layout}"""
    _bash(script, {"/v": volume, "/s:ro": archive.parent},
          f"cannot unpack or validate {archive.name} (check the archive and free disk space)")


def discard_unpacked(volume: str) -> None:
    _bash(f"rm -rf /v/{STAGED}", {"/v": volume}, f"cannot clean the volume {volume}")


def replace_with_unpacked(volume: str) -> None:
    """The second half: the unpacked data takes the place of the old one, with the owner and the mode of its folder.
    Use it inside shell.uninterrupted(): stopped halfway, it leaves neither the old data nor the new."""
    script = f"""cd /v
                 [ -d {STAGED} ]
                 test -n "$(find {STAGED} -mindepth 1 -print -quit)"
                 find . -mindepth 1 -maxdepth 1 ! -name {STAGED} -exec rm -rf {{}} +
                 find {STAGED} -mindepth 1 -maxdepth 1 -exec mv -t . {{}} +
                 chown --reference={STAGED} .
                 chmod --reference={STAGED} .
                 rmdir {STAGED}"""
    _bash(script, {"/v": volume}, f"the data in the volume {volume} is incomplete: restore the snapshot again")


def size_kb(volume: str) -> int:
    command = docker.tool(docker.PYTHON_IMAGE, "du", "-sk", "/v", mounts={"/v:ro": volume})
    result = shell.run(command, what=f"cannot read the volume {volume}")
    return int(result.out.split()[0])


def _bash(script: str, mounts: Mounts, what: str) -> None:
    """A script in a container; it stops at the first command that fails."""
    shell.run(docker.tool(docker.PYTHON_IMAGE, "bash", "-e", "-o", "pipefail", "-c", script, mounts=mounts), what=what)
