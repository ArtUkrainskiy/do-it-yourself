"""What the user reads. Every message goes to the log too, so that the log alone tells the whole story."""
from __future__ import annotations

import logging
import os
import sys
from typing import TextIO

log = logging.getLogger("poly.console")

RED, GREEN, YELLOW, CYAN, BOLD, DIM = "31", "32", "33", "36", "1", "2"


def styled(text: str, *codes: str) -> str:
    if os.environ.get("NO_COLOR") or not sys.stdout.isatty():
        return text
    return f"\033[{';'.join(codes)}m{text}\033[0m"


def say(text: str = "") -> None:
    """Plain text: an answer to a question (a list, an address, a report)."""
    _write(text, sys.stdout)
    log.debug("%s", text)


def note(text: str) -> None:
    _write(f"{styled('→', CYAN)} {text}", sys.stdout)
    log.info("%s", text)


def ok(text: str) -> None:
    _write(f"{styled('✓', GREEN)} {text}", sys.stdout)
    log.info("%s", text)


def warn(text: str) -> None:
    _write(f"{styled('!', YELLOW)} {text}", sys.stderr)
    log.warning("%s", text)


def error(text: str) -> None:
    _write(f"{styled('poly:', RED)} {text}", sys.stderr)
    log.error("%s", text)


def _write(text: str, screen: TextIO) -> None:
    """Nobody may be reading any more (`| head`, a closed terminal). That must not stop the work, least of all a cleanup:
    from then on the output goes nowhere."""
    try:
        print(text, file=screen, flush=True)
    except OSError as e:
        log.info("the output is gone: %s", e)
        os.dup2(os.open(os.devnull, os.O_WRONLY), screen.fileno())


def confirm(question: str, default: bool) -> bool:
    """Asks on the terminal; Enter means the default."""
    try:
        answer = input(f"{question} [{'Y/n' if default else 'y/N'}] ").strip().lower()
    except EOFError:                 # Ctrl+D: nobody has agreed
        say()
        return False
    log.info("%s -> %r", question, answer)
    return default if not answer else answer in ("y", "yes", "д", "да")
