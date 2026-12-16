"""The runs of stage 2: .poly/runs/<lab>/<UTC time>/, a folder per load run.

meta.json            what was measured, on what
k6-measure.json      the client side; k6-*.log what k6 has said
db.json, docker.csv  the server side
report.txt, .json    made of the above by tools/report/report.py"""
from __future__ import annotations

import json
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Optional

from . import config, docker, shell, state
from .errors import PolyError
from .labs import Lab


def _root() -> Path:
    return config.POLY_DIR / "runs"


@dataclass(frozen=True)
class Run:
    folder: Path

    @staticmethod
    def create(lab: Lab) -> Run:
        run = Run(_root() / lab.path.name / datetime.now(timezone.utc).strftime("%Y%m%d-%H%M%S"))
        run.folder.mkdir(parents=True)
        return run

    @property
    def name(self) -> str:
        return self.folder.name

    @property
    def meta(self) -> dict[str, Any]:
        file = self.folder / "meta.json"
        return json.loads(file.read_text()) if file.exists() else {}

    def update_meta(self, **values: Any) -> None:
        state.write_json(self.folder / "meta.json", {**self.meta, **values})

    @property
    def is_measured(self) -> bool:
        return (self.folder / "k6-measure.json").exists()

    def report(self, other: Optional[Run] = None) -> None:
        """Writes the report and prints it, compared with another run if there is one."""
        mounts = {"/work/tools:ro": config.TOOLS, "/run": self.folder}
        if other:
            mounts["/other:ro"] = other.folder
        code = shell.attached(docker.tool(
            docker.PYTHON_IMAGE, "python", "-I", "/work/tools/report/report.py", "/run", *(["--compare", "/other"] if other else []),
            mounts=mounts, as_me=True))
        if code != 0:
            raise PolyError(f"the report could not be made (the raw numbers: {config.short(self.folder)})")


def all_runs() -> list[Run]:
    """By lab, then by time."""
    return [Run(folder) for folder in sorted(_root().glob("*/*")) if folder.is_dir()]


def last() -> Run:
    found = all_runs()
    if not found:
        raise PolyError("there are no runs yet: ./poly load <lab>")
    return max(found, key=lambda run: run.name)


def find(text: str) -> Run:
    """A run by its folder, its name (20261211-103000) or a part of the name."""
    if text and Path(text).is_dir():
        return Run(Path(text).resolve())
    found = [run for run in all_runs() if text and text in run.name]
    if not found:
        raise PolyError(f"no run '{text}'. See: ./poly report list")
    return max(found, key=lambda run: run.name)
