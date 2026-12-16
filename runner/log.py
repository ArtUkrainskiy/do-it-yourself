"""The log of the runner: .poly/log/poly.log. It holds every command that was run, its exit code, time and errors.

`./poly --debug <command>` (or POLY_DEBUG=1) shows the same on the screen."""
from __future__ import annotations

import logging
import sys
from pathlib import Path

from . import config

MAX_BYTES = 2_000_000
FORMAT = "%(asctime)s %(process)d %(levelname)-7s %(name)s: %(message)s"


def path() -> Path:
    return config.POLY_DIR / "log" / "poly.log"


def start(debug: bool) -> None:
    logger = logging.getLogger("poly")
    logger.setLevel(logging.DEBUG)
    logger.propagate = False
    logger.handlers.clear()
    try:
        path().parent.mkdir(parents=True, exist_ok=True)
        if path().exists() and path().stat().st_size > MAX_BYTES:
            path().replace(path().with_suffix(".log.1"))            # one old file is enough
        logger.addHandler(_handler(logging.FileHandler(path(), encoding="utf-8")))
    except OSError as e:       # a log that cannot be written must not stop the work
        print(f"! no log: {e}", file=sys.stderr)
    if debug:
        screen = _handler(logging.StreamHandler(sys.stderr))
        screen.addFilter(lambda record: record.name != "poly.console")      # these are on the screen already
        logger.addHandler(screen)


def _handler(handler: logging.Handler) -> logging.Handler:
    handler.setFormatter(logging.Formatter(FORMAT))
    return handler
