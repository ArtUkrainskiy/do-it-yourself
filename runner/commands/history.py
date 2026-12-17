"""poly data | import | verify: stage 2 begins with years of history, sent through the learner's API"""
from __future__ import annotations

import json
import re
from pathlib import Path

from .. import config, docker, labs, net, services, shell, state, testing
from ..console import note, ok
from ..errors import PolyError
from ..state import Dataset, Import

DEFAULT_SCALE, DEFAULT_SEED = "s", "1"


# ── poly data ──
@state.exclusive_data()
def data(name: str, scale: str, seed: str, force: bool = False) -> None:
    docker.require()
    generate(Dataset(labs.find(name).theme, scale, seed), force)


def generate(dataset: Dataset, force: bool = False) -> None:
    """Generates the files of a dataset, once. A dataset of an older generator lacks what later labs import: it is made
    again (the same seed gives the same data for the entities it had)."""
    generator = config.TOOLS / "data" / f"{dataset.theme}.py"
    if not generator.exists():
        raise PolyError(f"no history generator for the theme {dataset.theme}")
    manifest = dataset.folder / "manifest.json"
    version = _version_of(generator)
    have = json.loads(manifest.read_text()).get("version") if manifest.exists() else None
    if have == version and not force:
        ok(f"dataset {dataset.id} is ready: {config.short(dataset.folder)}")
        return
    if have not in (None, version):
        note(f"the dataset is of generator version {have}, now {version}: generating it again")
    dataset.folder.mkdir(parents=True, exist_ok=True)
    for file in (manifest, dataset.folder / "samples.json"):       # until they are written again the dataset is not ready
        file.unlink(missing_ok=True)
    note(f"generating the history of {dataset.theme}, scale {dataset.scale}, seed {dataset.seed} "
         f"(once; cached in {config.short(dataset.folder)})")
    code = shell.attached(docker.tool(
        docker.PYTHON_IMAGE, "python", "-I", f"/work/tools/data/{generator.name}", "--scale", dataset.scale, "--seed", dataset.seed,
        "--fixtures", f"/work/tracks/{dataset.theme}/01-profiles/fixtures", "--out", "/out",
        mounts={"/work/tools:ro": config.TOOLS, "/work/tracks:ro": config.TRACKS, "/out": dataset.folder},
        memory=config.settings.data_memory, as_me=True))
    if code != 0:
        raise PolyError("the generator failed (see above)")
    ok(f"dataset ready: {config.short(dataset.folder)}")


def _version_of(generator: Path) -> int:
    found = re.search(r"^VERSION = (\d+)", generator.read_text(), re.MULTILINE)
    if not found:
        raise PolyError(f"{config.short(generator)} has no VERSION")
    return int(found[1])


# ── poly import ──
@state.exclusive_data()
def import_(name: str, scale: str, seed: str, jobs: int) -> None:
    """The reference data, then the history in batches. It can be interrupted: the next run goes on from there."""
    if not 1 <= jobs <= 16:
        raise PolyError(f"--jobs is 1..16 (got: {jobs})")
    lab = labs.find(name)
    docker.require()
    net.require_app()
    engine = services.need(services.DB)
    dataset = Dataset(lab.theme, scale, seed)
    generate(dataset)
    this, other = Import(dataset, engine.name), state.imported(engine)
    if other and other != this:
        raise PolyError(f"{engine.name} already holds another import ({other.dataset.id}): ./poly db reset, then import")
    this.update(volume=state.volume_stamp(engine))
    state.restored_mark(engine.name).unlink(missing_ok=True)       # what is written from here on is not in that snapshot
    note("reference data")
    shell.run(testing.seed_command(labs.find(f"{lab.theme}/01")), what="the reference data could not be loaded")
    note(f"importing {dataset.id} into {lab.path.name} on {engine.name} (lab {lab.number} entities; progress: {config.short(this.file)})")
    code = shell.attached(docker.tool(
        docker.PYTHON_IMAGE, "python", "-I", "-u", "/work/tools/data/importer.py", "/data", f"/state/{this.file.name}",
        docker.container_url(config.settings.app_url), "--lab", str(lab.number), "--jobs", str(jobs),
        mounts={"/work/tools:ro": config.TOOLS, "/data:ro": dataset.folder, "/state": this.file.parent},
        memory="512m", reach_host=True, as_me=True))
    if code != 0:
        raise PolyError("import stopped: fix and run it again — it resumes where it stopped "
                        f"(the contract: tracks/{lab.theme}/stage2/import.yaml)")
    ok("imported. Are the answers right at this volume? ./poly verify")


# ── poly verify ──
@state.exclusive_data()
def verify() -> None:
    """The answers of the service against the imported dataset, at full volume (tools/data/verify.py). Read only."""
    docker.require()
    net.require_app()
    engine = services.need(services.DB)
    this = state.imported(engine)
    if not this:
        raise PolyError(f"nothing is imported into {engine.name}: ./poly import <lab> (without an import, ./poly check is the test)")
    dataset = this.dataset
    if not dataset.is_ready:
        raise PolyError(f"no dataset {dataset.id}: ./poly data {dataset.theme}/02 --scale {dataset.scale} --seed {dataset.seed}")
    note(f"comparing your service with the imported data ({dataset.id} on {engine.name})")
    code = shell.attached(docker.tool(
        docker.PYTHON_IMAGE, "python", "-I", "-u", "/work/tools/data/verify.py", "/data", f"/state/{this.file.name}",
        docker.container_url(config.settings.app_url),
        mounts={"/work/tools:ro": config.TOOLS, "/data:ro": dataset.folder, "/state:ro": this.file.parent},
        memory=config.settings.data_memory, reach_host=True, as_me=True))
    if code != 0:
        raise PolyError("not everything matches: wrong or missing answers, or the check could not run (see above)")
    ok("the answers match the imported data")
