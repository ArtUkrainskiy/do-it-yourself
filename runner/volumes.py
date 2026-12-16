"""Docker volumes to archives and back.

A restore never leaves the volume half empty: the archive is unpacked next to the old data (it needs the room for both),
and takes its place only when everything is there."""
from __future__ import annotations

import os
from pathlib import Path
from typing import Mapping, Union

from . import docker, shell

Mounts = Mapping[str, Union[Path, str]]      # {path inside: a folder, or the name of a volume}
STAGED = ".poly-restore"             # the folder in the volume where an archive is unpacked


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


def unpack(volume: str, archive: Path) -> None:
    """The first half of a restore. The old data is not touched."""
    _bash(f"rm -rf /v/{STAGED}; mkdir /v/{STAGED}; tar -C /v/{STAGED} -xzf /s/{archive.name}",
          {"/v": volume, "/s:ro": archive.parent}, f"cannot unpack {archive.name} (no room? it is unpacked next to the old data)")


def discard_unpacked(volume: str) -> None:
    _bash(f"rm -rf /v/{STAGED}", {"/v": volume}, f"cannot clean the volume {volume}")


def replace_with_unpacked(volume: str) -> None:
    """The second half: the unpacked data takes the place of the old one, with the owner and the mode of its folder.
    Use it inside shell.uninterrupted(): stopped halfway, it leaves neither the old data nor the new."""
    script = f"""cd /v
                 [ -d {STAGED} ]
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
