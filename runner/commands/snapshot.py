"""poly snapshot save | restore | list | rm: the data of the running DB (and of the broker), copied while they are stopped

A snapshot is a folder .poly/snapshots/<name>/: an archive per service, the state of the import (it goes with the data: T0,
the fingerprint of the dataset) and `meta`, written last."""
from __future__ import annotations

import hashlib
import json
import re
import shutil
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Optional

from .. import config, docker, engines, services, shell, state, volumes
from ..console import note, ok, say, warn
from ..errors import PolyError
from ..services import CACHE, DB, QUEUE, Service
from . import infra


def _sha256(file: Path) -> str:
    digest = hashlib.sha256()
    with file.open("rb") as stream:
        while chunk := stream.read(1024 * 1024):
            digest.update(chunk)
    return digest.hexdigest()


@dataclass(frozen=True)
class Snapshot:
    name: str

    @property
    def folder(self) -> Path:
        return config.POLY_DIR / "snapshots" / self.name

    @property
    def meta_file(self) -> Path:
        return self.folder / "meta"

    def archive(self, service: Service) -> Path:
        return self.folder / f"{service.name}.tar.gz"

    @property
    def meta(self) -> dict[str, str]:
        """saved (when), services (names), import (the file of its state)"""
        meta = dict(line.split("=", 1) for line in self.meta_file.read_text().splitlines() if "=" in line)
        if not meta.get("saved") or not meta.get("services"):
            raise self._damaged("meta does not say when it was saved, or of which services")
        return meta

    @property
    def services(self) -> list[Service]:
        names = self.meta["services"].split()
        if unknown := [name for name in names if name not in services.ALL]:
            raise self._damaged(f"meta names a service that does not exist: {' '.join(unknown)}")
        found = [services.ALL[name] for name in names]
        kinds = [service.kind for service in found]
        if kinds not in ([DB], [DB, QUEUE]):
            raise self._damaged(f"meta names `{' '.join(names)}`, not one DB and at most one queue after it")
        return found

    @property
    def import_states(self) -> list[Path]:
        return sorted(self.folder.glob("*.json"))

    def check(self) -> None:
        """Everything that can be wrong with the files, before the data they replace is touched."""
        self._check_import()
        meta = self.meta
        if meta.get("format") != "2" and ("format" in meta or any(key.startswith("sha256.") for key in meta)):
            raise self._damaged("unknown snapshot format")
        for service in self.services:
            archive = self.archive(service)
            if not archive.is_file():
                raise self._damaged(f"there is no {archive.name}")
            if "format" in meta and meta.get(f"sha256.{service.name}") != _sha256(archive):
                raise self._damaged(f"wrong SHA-256 for {archive.name}")
            volumes.check(archive)

    def _check_import(self) -> None:
        """The state of the import belongs to the data: the one that meta names, of the DB in the archive."""
        named, files = self.meta.get("import"), [file.name for file in self.import_states]
        if files != ([named] if named else []):              # an older poly did not name it, and kept none
            raise self._damaged(f"meta names the import state {named or '(none)'}, the folder has {' '.join(files) or 'none'}")
        for file in self.import_states:
            try:
                this, about = state.Import.from_file(file), json.loads(file.read_text())
            except ValueError:       # not the name of an import, or not JSON
                raise self._damaged(f"{file.name} is not the state of an import") from None
            if this.engine != self.services[0].name:
                raise self._damaged(f"{file.name} is the import of {this.engine}, the data is of {self.services[0].name}")
            if not this.is_described_by(about):
                raise self._damaged(f"{file.name} does not say what was imported and when")

    def _damaged(self, why: str) -> PolyError:
        return PolyError(f"snapshot {self.name} is damaged: {why}")

    @property
    def size(self) -> str:
        total = sum(file.stat().st_size for file in self.folder.iterdir())
        return f"{total / 1e9:.1f} GB" if total >= 1e9 else f"{total / 1e6:.0f} MB"


def list_all() -> None:
    found = [Snapshot(file.parent.name) for file in sorted((config.POLY_DIR / "snapshots").glob("*/meta"))]
    if not found:
        say("no snapshots")
    for snapshot in found:
        try:
            saved = snapshot.meta["saved"]
        except PolyError:
            saved = "damaged"
        say(f"{snapshot.name:<40} {snapshot.size:>8}  {saved}")


@state.exclusive_data()
def remove(name: str) -> None:
    snapshot = _named(name)
    if not snapshot.folder.is_dir():
        raise PolyError(f"no snapshot {name}. See: ./poly snapshot list")
    shutil.rmtree(snapshot.folder)
    ok(f"removed {name}")


def _named(name: Optional[str]) -> Snapshot:
    """The default name says what is inside: theme-lab-scale-seed-engine[-broker] of the last import."""
    if name is not None:             # "" is a mistake (an empty variable of a script), not "the default one"
        if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]*", name):
            raise PolyError(f"a snapshot name is letters, digits, '.', '_', '-' (got: {name})")
        return Snapshot(name)
    engine = services.need(DB)
    this = state.imported(engine)
    if not this:
        raise PolyError(f"nothing is imported into {engine.name}: give a name (./poly snapshot list), or ./poly import <lab>")
    dataset, broker = this.dataset, services.running(QUEUE)
    # the lab is in the name: an import for lab 03 holds more than one for lab 02
    parts = [dataset.theme, f"{this.read().get('lab', 0):02d}", dataset.scale, dataset.seed, engine.name]
    return Snapshot("-".join([*parts, broker.name] if broker else parts))


# ── save ──
@state.exclusive_data()
def save(name: Optional[str]) -> None:
    docker.require()
    snapshot = _named(name)
    if snapshot.folder.exists():
        raise PolyError(f"snapshot {snapshot.name} exists: ./poly snapshot rm {snapshot.name}")
    engine, broker = services.need(DB), services.running(QUEUE)
    this = state.imported(engine)
    if not this:
        raise PolyError(f"no import state for {engine.name}: snapshot what ./poly import has loaded")
    if not this.is_described_by(this.read()):
        raise PolyError(f"the import into {engine.name} has loaded nothing yet: ./poly import <lab>")
    copied = [engine, *([broker] if broker else [])]               # the positions of the consumers have to match the DB
    snapshot.folder.parent.mkdir(parents=True, exist_ok=True)
    _require_room(copied, snapshot.folder.parent)
    snapshot.folder.mkdir()
    try:
        shutil.copy(this.file, snapshot.folder)
        note(f"stopping {_names(copied)} to copy their data")
        try:
            for service in copied:
                services.stop(service)
            for service in copied:
                note(f"copying {service.volume}")
                volumes.save(str(service.volume), snapshot.archive(service))
            saved = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
            hashes = "".join(f"sha256.{s.name}={_sha256(snapshot.archive(s))}\n" for s in copied)
            state.write_whole(snapshot.meta_file, f"format=2\nsaved={saved}\nservices={_names(copied)}\nimport={this.file.name}\n{hashes}")
        finally:
            _start_again(copied)
    except BaseException:            # Ctrl+C too
        if snapshot.meta_file.exists():
            note(f"the snapshot {snapshot.name} is complete")      # only the start has failed: it may be needed now
        else:
            shutil.rmtree(snapshot.folder)                         # half of a snapshot must not look like one
        raise
    ok(f"snapshot {snapshot.name}: {snapshot.size}")


def _start_again(stopped: list[Service]) -> None:
    """Starts all of them, even if one does not start, and waits until they work. Ctrl+C can only cut the waiting short."""
    _launch(stopped)
    for service in stopped:
        services.wait_healthy(service)


def _launch(stopped: list[Service]) -> None:
    failed = []
    with shell.uninterrupted():
        for service in stopped:
            try:
                _launch_instead_of_others(service)
            except PolyError as e:
                failed.append(str(e))
    if failed:
        raise PolyError("\n".join(failed))


def _launch_instead_of_others(service: Service) -> None:
    other = services.running(service.kind)
    if other and other != service:
        services.stop(other)
    services.launch(service)


def _require_room(copied: list[Service], folder: Path) -> None:
    """An archive is smaller than its volume: asking for the size of the volume is safe."""
    need = sum(volumes.size_kb(str(service.volume)) for service in copied) // 1024
    free = shutil.disk_usage(folder).free // 1024 ** 2
    if free <= need:
        raise PolyError(f"not enough disk for the snapshot: {need} MB needed, {free} MB free")


def _names(of: list[Service]) -> str:
    return " ".join(service.name for service in of)


# ── restore ──
@state.exclusive_data()
def restore(name: Optional[str]) -> None:
    docker.require()
    snapshot = _named(name)
    if not snapshot.meta_file.exists():
        raise PolyError(f"no snapshot {snapshot.name}. See: ./poly snapshot list")
    snapshot.check()
    _pull_images(snapshot.services)
    for service in snapshot.services:
        volumes.prepare_target(str(service.volume))
    has_postgres = services.ALL["postgres"] in snapshot.services
    incidents = _incident_databases() if has_postgres else []
    note(f"replacing the data of {_names(snapshot.services)} with snapshot {snapshot.name}")
    _unpack(snapshot)                                              # until here the old data is whole
    with shell.uninterrupted():                                    # Ctrl+C waits until the data, its state and the cache agree
        _replace(snapshot)
        cache_problem = _flush_cache()
        _launch(snapshot.services)
    for service in snapshot.services:
        services.wait_healthy(service)
    if has_postgres and (incidents or _incident_databases()):
        warn("the databases of the incidents are in the same volume: they are as they were when the snapshot was saved, too "
             "(a fresh one: ./poly app reset)")
    if cache_problem:
        raise PolyError(f"{snapshot.name} is restored, but the cache is not empty and does not match the data: "
                        f"./poly cache reset, then restore again if you want to compare load runs\n{cache_problem}")
    ok(f"restored {snapshot.name} — restart your service (its in-memory state does not match the data any more)")


def _pull_images(of: list[Service]) -> None:
    """Now, not after the replacement: there the download could not be interrupted."""
    for image in services.images(of):
        if not docker.has_image(image) and shell.attached(["docker", "pull", image]) != 0:
            raise PolyError(f"cannot pull {image} (see above); nothing was changed")


def _flush_cache() -> Optional[str]:
    """Returns what went wrong: the DB still has to start."""
    cache = services.running(CACHE)
    if not cache:
        return None
    try:
        infra.flush(cache)
        note(f"cache {cache.name} flushed: it does not match the restored data")
        return None
    except PolyError as e:
        for service in services.of_kind(DB):         # a load with the old cache is not a run from this snapshot
            state.restored_mark(service.name).unlink(missing_ok=True)
        return str(e)


def _unpack(snapshot: Snapshot) -> None:
    """Stops the services and unpacks everything next to their data. If that fails, nothing has changed."""
    were_running = [service for service in snapshot.services if services.is_running(service)]
    try:
        for service in were_running:
            services.stop(service)
        for service in snapshot.services:
            note(f"unpacking {service.name}")
            volumes.unpack(str(service.volume), snapshot.archive(service), service.name)
    except BaseException:
        note("stopped: putting everything back, nothing was changed")
        try:
            for service in snapshot.services:
                _discard_unpacked(service)
        finally:
            _start_again(were_running)
        raise


def _discard_unpacked(service: Service) -> None:
    try:
        volumes.discard_unpacked(str(service.volume))
    except PolyError as e:           # it takes room, no more: the next restore removes it
        warn(str(e))


def _replace(snapshot: Snapshot) -> None:
    """The unpacked data takes the place of the old one, together with the state of its import."""
    state.forget_import(service.name for service in snapshot.services)
    try:
        for service in snapshot.services:
            volumes.replace_with_unpacked(str(service.volume))
    except PolyError:
        warn(f"stopped halfway: the data of {_names(snapshot.services)} may be incomplete. "
             f"Run it again: ./poly snapshot restore {snapshot.name}")
        raise
    _restore_import_state(snapshot)


def _restore_import_state(snapshot: Snapshot) -> None:
    if not snapshot.import_states:
        warn("the snapshot has no import state (saved by an older poly): T0 of the data is unknown")
    for saved in snapshot.import_states:
        this = state.Import.from_file(saved)
        state.write_whole(this.file, saved.read_text())
        this.update(volume=state.volume_stamp(services.ALL[this.engine]))
    for service in snapshot.services:        # with the time it was saved: another snapshot may get the same name later
        state.mark_restored(service, f"{snapshot.name} ({snapshot.meta['saved']})")


def _incident_databases() -> list[str]:
    """Only for a warning."""
    if not services.is_running(services.ALL["postgres"]):
        return []
    try:
        return engines.postgres().databases("incident%")
    except PolyError:                # a damaged DB may be the very reason for the restore
        return []
