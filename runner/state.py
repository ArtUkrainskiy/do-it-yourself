"""What the runner remembers between commands, in .poly/: the current lab, what is imported into which DB."""
from __future__ import annotations

import fcntl
import json
import logging
import os
from contextlib import contextmanager
from dataclasses import dataclass
from datetime import datetime
from pathlib import Path
from typing import Any, Iterable, Iterator, Optional

from . import config, docker, labs, services, shell
from .errors import PolyError
from .services import Service

log = logging.getLogger("poly.state")


# ── small facts: .poly/state, lines of key=value ──
def recall(key: str) -> Optional[str]:
    return _facts().get(key)


def remember(key: str, value: object) -> None:
    with _one_at_a_time():
        facts = {**_facts(), key: str(value)}
        write_whole(config.POLY_DIR / "state", "".join(f"{k}={v}\n" for k, v in facts.items()))


def _facts() -> dict[str, str]:
    file = config.POLY_DIR / "state"
    if not file.exists():
        return {}
    return dict(line.split("=", 1) for line in file.read_text().splitlines() if "=" in line)


def current_lab(text: Optional[str] = None) -> labs.Lab:
    """The lab from the command line, else the one `poly start` has remembered."""
    text = recall("lab") if text is None else text
    if text is None:
        raise PolyError("which lab? Run './poly start <lab>' once, or name it: ./poly check social/01")
    return labs.find(text)


@contextmanager
def exclusive_data() -> Iterator[None]:
    """One running DB per workspace. Keep its identity, data and import progress together across processes."""
    config.POLY_DIR.mkdir(parents=True, exist_ok=True)
    with open(config.POLY_DIR / "data.lock", "a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise PolyError("another poly command is using the data in this workspace. Try again when it finishes") from None
        yield


@contextmanager
def _one_at_a_time() -> Iterator[None]:
    """`poly watch` in one terminal and `poly hint` in another: a change of one must not get lost."""
    config.POLY_DIR.mkdir(parents=True, exist_ok=True)
    with open(config.POLY_DIR / "state.lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)         # released when the file is closed
        yield


def write_whole(file: Path, text: str) -> None:
    """All or nothing: a reader (or a crash) never meets half of the file."""
    file.parent.mkdir(parents=True, exist_ok=True)
    draft = file.with_name(f"{file.name}.{os.getpid()}.tmp")
    draft.write_text(text)
    os.replace(draft, file)


def write_json(file: Path, data: Any) -> None:
    write_whole(file, json.dumps(data, indent=1) + "\n")


# ── what is imported: .poly/import/<theme>-<scale>-<seed>-<engine>.json ──
@dataclass(frozen=True)
class Dataset:
    """A generated history: the same theme, scale and seed always give the same files."""
    theme: str
    scale: str
    seed: str

    @property
    def id(self) -> str:
        return f"{self.theme}/{self.scale}-{self.seed}"

    @property
    def folder(self) -> Path:
        return config.POLY_DIR / "data" / self.theme / f"{self.scale}-{self.seed}"

    @property
    def is_ready(self) -> bool:
        return (self.folder / "manifest.json").exists()         # written last


@dataclass(frozen=True)
class Import:
    """The import of a dataset into an engine. tools/data/importer.py writes its progress to the same file."""
    dataset: Dataset
    engine: str

    @property
    def file(self) -> Path:
        d = self.dataset
        return config.POLY_DIR / "import" / f"{d.theme}-{d.scale}-{d.seed}-{self.engine}.json"

    @staticmethod
    def from_file(file: Path) -> Import:
        theme, scale, seed, engine = file.stem.rsplit("-", 3)
        return Import(Dataset(theme, scale, seed), engine)

    def read(self) -> dict:
        return json.loads(self.file.read_text()) if self.file.exists() else {}

    def is_described_by(self, about: Any) -> bool:
        """Is this the state of this import, begun at least? Its T0 and its fingerprint are what the data means."""
        if not isinstance(about, dict) or not all(about.get(key) for key in ("t0", "fingerprint", "lab")):
            return False
        try:
            datetime.fromisoformat(about["t0"])
        except (TypeError, ValueError):
            return False
        return about.get("dataset") == f"{self.dataset.scale}:{self.dataset.seed}"

    def update(self, **values: Any) -> None:
        with _one_at_a_time():
            write_json(self.file, {**self.read(), **values})


def volume_stamp(service: Service) -> str:
    """The identity of a volume. An import records it, so that its state never outlives the data it describes
    (poly stop --wipe, a volume removed by hand)."""
    if not docker.lines("volume", "ls", "-q", "--filter", f"name=^{service.volume}$"):
        return ""                    # asked on its own: if Docker itself fails, that must not look like "no volume"
    return shell.run(["docker", "volume", "inspect", "-f", "{{.CreatedAt}}", str(service.volume)]).out.strip()


def imported(service: Service) -> Optional[Import]:
    """What is imported into this DB. The states of a volume that is gone are removed on the way."""
    if reset_mark(service.name).exists():
        raise PolyError(f"the reset of {service.name} did not finish: ./poly db reset")
    found, stamp = [], volume_stamp(service)
    for file in sorted((config.POLY_DIR / "import").glob(f"*-{service.name}.json")):
        candidate = Import.from_file(file)
        if candidate.read().get("volume") not in (None, "", stamp):
            log.info("%s describes a volume that is gone: removed", file.name)
            file.unlink()
        else:
            found.append(candidate)
    if len(found) > 1:
        raise PolyError(f"several imports are recorded for {service.name}: ./poly db reset, and import one")
    return found[0] if found else None


def reset_mark(name: str) -> Path:
    return config.POLY_DIR / f"reset-incomplete-{name}"


def forget_import(names: Iterable[str]) -> None:
    """The data of these services is gone or replaced."""
    for name in names:
        for file in (config.POLY_DIR / "import").glob(f"*-{name}.json"):
            file.unlink()
        restored_mark(name).unlink(missing_ok=True)
        reset_mark(name).unlink(missing_ok=True)


def restored_mark(name: str) -> Path:
    """This file exists while nothing has written to the service since a snapshot was restored."""
    return config.POLY_DIR / f"snapshot-restored-{name}"


def mark_restored(service: Service, snapshot: str) -> None:
    write_whole(restored_mark(service.name), f"{snapshot}\n{volume_stamp(service)}\n")


def restored_snapshot(service: Service) -> Optional[str]:
    """The snapshot that the data of the service is equal to, if there is one."""
    mark = restored_mark(service.name)
    if not mark.exists():
        return None
    snapshot, *stamp = mark.read_text().splitlines()
    return snapshot if stamp in ([], [volume_stamp(service)]) else None      # [volume_stamp]: not a volume that is gone


def mark_touched(by: str, *, load_lab: Optional[int] = None) -> None:
    """Something is about to write to the DB (the load, the tests). `poly verify` then allows for what it adds, and
    `poly report --compare` knows that the next run does not start from the snapshot any more."""
    service = services.running(services.DB)
    if not service:
        return
    restored_mark(service.name).unlink(missing_ok=True)
    found = imported(service)
    if not found:
        return
    about = found.read()
    if "touched" in about and "load_labs" not in about:
        return  # old import, unknown history: do not claim only the latest load ran
    loads = set(about.get("load_labs", []))
    if load_lab is not None:
        loads.add(load_lab)
    if "touched" not in about or loads != set(about.get("load_labs", [])):
        found.update(touched=about.get("touched", by), load_labs=sorted(loads))
