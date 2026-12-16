"""Where things are, and the settings of the user (`POLY_*` in the environment or in `.env`).

Read once, at import. Other modules say `config.POLY_DIR`, never `from config import POLY_DIR`: the tests replace these values."""
from __future__ import annotations

import os
import re
from dataclasses import dataclass
from pathlib import Path
from typing import Mapping, MutableMapping
from urllib.parse import urlsplit

from .errors import PolyError

ROOT = Path(__file__).resolve().parent.parent
TRACKS = ROOT / "tracks"
TOOLS = ROOT / "tools"
COMPOSE_FILE = ROOT / "infra" / "compose.yml"
ENV_FILE = ROOT / ".env"
ENV_EXAMPLE = ROOT / ".env.example"
POLY_DIR = ROOT / ".poly"            # everything the runner writes: state, datasets, snapshots, runs, the log


def read_env_file(text: str) -> dict[str, str]:
    """The POLY_* lines of a .env file. Everything else in it is ignored."""
    found = {}
    for line in text.splitlines():
        key, equals, value = line.strip().partition("=")
        if equals and re.fullmatch(r"POLY_[A-Z0-9_]+", key):
            found[key] = value.strip().strip('"')
    return found


def apply_env_file(path: Path, environ: MutableMapping[str, str]) -> None:
    """Adds .env to the environment (docker compose reads it from there too). A variable that is already set wins."""
    if not path.exists():
        return
    for key, value in read_env_file(path.read_text(encoding="utf-8", errors="replace")).items():
        if not environ.get(key):
            environ[key] = value


@dataclass(frozen=True)
class Settings:
    app_url: str                     # the service of the learner
    second_app_port: str             # the second copy, in the incidents that run two
    db: str                          # the default services
    cache: str
    queue: str
    solutions: Path                  # where the learner writes code
    request_timeout: str             # of one HTTP request of a test, seconds
    race_jobs: str                   # files of a race that run at the same time
    data_memory: str                 # the memory limit of the generator and of verify
    k6_cpus: str
    k6_memory: str
    k6_max_vus: str
    debug: bool

    @property
    def app_port(self) -> int:
        address = urlsplit(self.app_url)
        try:
            port = address.port
        except ValueError:
            port = None
        if not address.hostname or address.scheme not in ("http", "https") or (port is None and address.netloc != address.hostname):
            raise PolyError(f"POLY_APP_URL={self.app_url}: it is like http://localhost:8080")
        return port or (443 if address.scheme == "https" else 80)

    @staticmethod
    def read(env: Mapping[str, str]) -> Settings:
        def get(name: str, default: str) -> str:
            return env.get(f"POLY_{name}") or default          # an empty value means "not set"

        return Settings(
            app_url=get("APP_URL", "http://localhost:8080").rstrip("/"),
            second_app_port=get("APP2_PORT", "18082"),
            db=get("DB", "postgres"),
            cache=get("CACHE", "valkey"),
            queue=get("QUEUE", "redpanda"),
            solutions=Path(get("SOLUTION_DIR", str(ROOT / "solutions"))),
            request_timeout=get("REQUEST_TIMEOUT", "10"),
            race_jobs=get("RACE_JOBS", "16"),
            data_memory=get("DATA_MEMORY", "1500m"),
            k6_cpus=get("K6_CPUS", "0.5"),
            k6_memory=get("K6_MEMORY", "384m"),
            k6_max_vus=get("K6_MAX_VUS", "50"),
            debug=get("DEBUG", "0") != "0",
        )


def port_number(variable: str, value: str) -> int:
    if not value.isdigit() or not 0 < int(value) < 65536:
        raise PolyError(f"{variable}={value}: not a port number")
    return int(value)


apply_env_file(ENV_FILE, os.environ)
settings = Settings.read(os.environ)


def short(path: Path) -> str:
    """A path as the user sees it: relative to the repo, if it is inside."""
    try:
        return str(path.relative_to(ROOT))
    except ValueError:
        return str(path)
