"""The load generator. One at a time, and capped (CPU, memory): a slow service must not take the machine down."""
from __future__ import annotations

from . import config, docker, shell
from .errors import PolyError

CONTAINER = "poly-k6"


def command(*arguments: str, **options) -> list[str]:
    """The command line of k6 with the limits from the settings. `options` are those of docker.tool."""
    return docker.tool(docker.K6_IMAGE, *arguments, name=CONTAINER, reach_host=True, cpus=config.settings.k6_cpus,
                       memory=config.settings.k6_memory, **options)


def limits() -> str:
    s = config.settings
    return f"cpus={s.k6_cpus} memory={s.k6_memory} max_vus={s.k6_max_vus} timeout=10s"


def require_idle() -> None:
    if docker.lines("ps", "-aq", "--filter", f"name=^{CONTAINER}$"):
        raise PolyError(f"another load is running (container {CONTAINER}): wait, or docker rm -f {CONTAINER}")


def remove() -> None:
    shell.run(["docker", "rm", "-f", CONTAINER], check=False)
