"""The command line: which words call which function. No logic here.

`./poly help` prints help.txt; `./poly <command> -h` is made by argparse from the definitions below."""
from __future__ import annotations

import argparse
import logging
import platform
import shlex
import signal
import time
from pathlib import Path
from typing import Callable, Container, NoReturn, Optional, Sequence

from . import config, log, services
from .commands import app, check, environment, history, infra, lab, load, snapshot, start, watch
from .console import error, say
from .errors import PolyError, Terminated, UsageError
from .services import CACHE, DB, MOCK, QUEUE

HELP = Path(__file__).with_name("help.txt")
INTERRUPTED = 130                    # what a shell returns after Ctrl+C

logger = logging.getLogger("poly")


class Parser(argparse.ArgumentParser):
    def __init__(self, **options):
        super().__init__(allow_abbrev=False, **options)

    def error(self, message: str) -> NoReturn:
        raise UsageError(f"{message}\n{self.format_usage().strip()}")


def main(arguments: Sequence[str]) -> int:
    for number in (signal.SIGTERM, signal.SIGHUP):
        signal.signal(number, _terminated)
    log.start(config.settings.debug or "--debug" in arguments[:1])
    logger.info("=== ./poly %s  (Python %s, %s)", shlex.join(arguments), platform.python_version(), platform.platform())
    started = time.monotonic()
    code = _run(arguments)
    logger.info("=== exit %d, %.1f s", code, time.monotonic() - started)
    return code


def _run(arguments: Sequence[str]) -> int:
    """Runs the command. All errors end here: one the user can act on is a sentence, any other is a bug with a traceback in the log."""
    try:
        parsed = parse(arguments)
        run = _help if parsed.show_help else parsed.run      # `poly --help db reset` must not reset anything
        return run(parsed) or 0
    except UsageError as e:
        error(str(e))
        return 1
    except PolyError as e:
        error(str(e))
        logger.debug("raised here:", exc_info=True)
        return 1
    except KeyboardInterrupt as e:
        error("stopped" if isinstance(e, Terminated) else "interrupted")
        return INTERRUPTED
    except Exception as e:
        logger.exception("a bug of the runner")
        error(f"a bug of the runner, not of your service: {type(e).__name__}: {e}\n"
              f"The whole story is at the end of {config.short(log.path())}. Please report it with that part of the log.")
        return 1


def _terminated(*_) -> NoReturn:
    for number in (signal.SIGTERM, signal.SIGHUP):       # a closed terminal sends it twice: the second one must not hit the cleanup
        signal.signal(number, signal.SIG_IGN)
    raise Terminated()


def parse(arguments: Sequence[str]) -> argparse.Namespace:
    parser, commands = _build_parser()
    command = next((word for word in arguments if not word.startswith("-")), None)
    if command and command not in commands:      # argparse would print all the names there are
        raise UsageError(f"unknown command: {command}. See: ./poly help")
    return parser.parse_args(arguments)


# ── the commands ──
def _build_parser() -> tuple[Parser, Container[str]]:
    """The parser, and the names of the commands."""
    parser = Parser(prog="poly", add_help=False)
    parser.add_argument("--debug", action="store_true")
    parser.add_argument("-h", "--help", action="store_true", dest="show_help")
    parser.set_defaults(run=_help)
    commands = parser.add_subparsers(metavar="<command>")
    _command(commands, "help", _help)
    _getting_started(commands)
    _infrastructure(commands)
    _lab_work(commands)
    _incidents(commands)
    _stage_2(commands)
    return parser, commands.choices


def _help(_: argparse.Namespace) -> None:
    say(HELP.read_text().rstrip())


def _command(commands, name: str, run: Callable[[argparse.Namespace], Optional[int]]) -> Parser:
    parser = commands.add_parser(name, prog=f"poly {name}")
    parser.set_defaults(run=run)
    return parser


def _group(commands, name: str):
    """A command with commands of its own: poly db up."""
    group = commands.add_parser(name, prog=f"poly {name}").add_subparsers(metavar="<what>", required=True)

    def add(what: str, run: Callable[[argparse.Namespace], Optional[int]]) -> Parser:
        parser = group.add_parser(what, prog=f"poly {name} {what}")
        parser.set_defaults(run=run)
        return parser

    return add


def _getting_started(commands) -> None:
    p = _command(commands, "start", lambda a: start.start(a.words))
    p.add_argument("words", nargs="+", metavar="<lab> [service]")
    p = _command(commands, "stop", lambda a: start.stop(a.wipe))
    p.add_argument("--wipe", action="store_true")
    _command(commands, "status", lambda _: start.status())
    _command(commands, "doctor", lambda _: environment.doctor())
    p = _command(commands, "setup", lambda a: environment.setup(a.services))
    p.add_argument("services", nargs="*", type=_one_of([*services.ALL, "all"]), metavar="service|all")
    p = _command(commands, "uninstall", lambda a: environment.uninstall(a.keep_images, a.yes))
    p.add_argument("--keep-images", action="store_true")
    p.add_argument("--yes", "-y", action="store_true")


def _infrastructure(commands) -> None:
    db = _group(commands, "db")
    p = db("up", lambda a: infra.up(DB, a.name))
    p.add_argument("name", nargs="?", type=_one_of(services.names(DB)), metavar="|".join(services.names(DB)))
    p = db("down", lambda a: infra.db_down(a.wipe))
    p.add_argument("--wipe", action="store_true")
    db("status", lambda _: infra.db_status())
    db("url", lambda _: infra.url(DB))
    db("shell", lambda _: infra.db_shell())
    db("reset", lambda _: infra.db_reset())
    p = db("logs", lambda a: infra.db_logs(a.follow))
    p.add_argument("-f", dest="follow", action="store_true")
    for kind in (CACHE, QUEUE):
        _broker(commands, kind)
    monitor = _group(commands, "monitor")
    monitor("up", lambda a: infra.monitor_up(a.telemetry)).add_argument(
        "--telemetry", action="store_true", help="a place for the traces, logs and metrics of your service, too")
    monitor("down", lambda _: infra.monitor_down())
    monitor("status", lambda _: infra.monitor_status())
    mock = _group(commands, MOCK)
    for action in ("up", "down", "url", "mode", "reset"):
        p = mock(action, lambda a, action=action: infra.mock(action, a.words))
        p.add_argument("words", nargs="*", metavar="name" if action != "mode" else "name|json")
    p = mock("logs", lambda a: infra.mock("logs", a.words, a.follow))
    p.add_argument("words", nargs="*", metavar="name")
    p.add_argument("-f", dest="follow", action="store_true")


def _broker(commands, kind: str) -> None:
    add = _group(commands, kind)
    p = add("up", lambda a: infra.up(kind, a.name))
    p.add_argument("name", nargs="?", type=_one_of(services.names(kind)), metavar="|".join(services.names(kind)))
    add("down", lambda _: infra.down(kind))
    add("url", lambda _: infra.url(kind))
    add("shell", lambda _: infra.broker_shell(kind))
    add("reset", lambda _: infra.broker_reset(kind))


def _lab_work(commands) -> None:
    _command(commands, "labs", lambda _: lab.show_labs())
    p = _command(commands, "check", lambda a: check.check(a.lab, a.verbose, a.commit, a.all))
    p.add_argument("lab", nargs="?")
    p.add_argument("--all", action="store_true", help="this lab and every lab before it")
    p.add_argument("-v", dest="verbose", action="store_true", help="full requests and responses")
    p.add_argument("--no-commit", dest="commit", action="store_const", const=check.NO, default=check.ASK)
    p.add_argument("--yes", "-y", dest="commit", action="store_const", const=check.YES, help="commit without asking")
    p = _command(commands, "watch", lambda a: watch.watch(a.lab))
    p.add_argument("lab", nargs="?")
    p = _command(commands, "seed", lambda a: check.seed(a.lab, a.files))
    p.add_argument("lab")
    p.add_argument("files", nargs="*")
    p = _command(commands, "test", lambda a: check.test(a.lab, a.stage, a.seed, a.verbose))
    p.add_argument("lab")
    p.add_argument("--stage", type=int, default=1)
    p.add_argument("--no-seed", dest="seed", action="store_false")
    p.add_argument("-v", dest="verbose", action="store_true")
    p = _command(commands, "solve", lambda a: lab.solve(a.lab, a.stage))
    p.add_argument("lab")
    p.add_argument("--stage", type=int, choices=(1, 2), default=1)
    p = _command(commands, "hint", lambda a: lab.hint(a.lab))
    p.add_argument("lab", nargs="?")
    _command(commands, "lint", lambda _: lab.lint())


def _incidents(commands) -> None:
    p = _command(commands, "reproduce", lambda a: app.reproduce(a.lab))
    p.add_argument("lab", nargs="?")
    add = _group(commands, "app")
    add("up", lambda _: app.restart())
    add("restart", lambda _: app.restart())
    add("reset", lambda _: app.reset())
    add("down", lambda _: app.down())
    add("shell", lambda _: app.console())
    add("diff", lambda _: app.diff())
    p = add("logs", lambda a: app.logs(a.copy, a.follow))
    p.add_argument("copy", nargs="?", type=int, choices=(1, 2), default=1)
    p.add_argument("-f", dest="follow", action="store_true")


def _stage_2(commands) -> None:
    p = _command(commands, "data", lambda a: history.data(a.lab, a.scale, a.seed, a.force))
    p.add_argument("lab")
    _dataset(p, history.DEFAULT_SCALE, history.DEFAULT_SEED)
    p.add_argument("--force", action="store_true", help="generate it again")
    p = _command(commands, "import", lambda a: history.import_(a.lab, a.scale, a.seed, a.jobs))
    p.add_argument("lab")
    _dataset(p, history.DEFAULT_SCALE, history.DEFAULT_SEED)
    p.add_argument("--jobs", type=int, default=4, help="batches sent at the same time, 1..16")
    _command(commands, "verify", lambda _: history.verify())
    _snapshots(commands)
    p = _command(commands, "load", lambda a: load.load(
        a.lab, load.Plan(a.rates, a.step, a.warmup, a.load_seed), a.scale, a.seed, a.label))
    p.add_argument("lab")
    _dataset(p, None, None)          # by default: what is imported
    p.add_argument("--rates", default="10,20,40", help="requests per second, step by step")
    p.add_argument("--step", default="30s", help="how long a step is")
    p.add_argument("--warmup", default="20s@10", help="how long and how fast, or 0")
    p.add_argument("--label", default="", help="what you have changed since the last run")
    p.add_argument("--load-seed", default="1")
    p = _command(commands, "report", lambda a: load.report(a.name, a.compare))
    p.add_argument("name", nargs="?", metavar="run|list")
    p.add_argument("--compare", metavar="run")


def _dataset(parser: Parser, scale: Optional[str], seed: Optional[str]) -> None:
    parser.add_argument("--scale", choices=("s", "m", "l"), default=scale)
    parser.add_argument("--seed", type=_number, default=seed)


def _snapshots(commands) -> None:
    add = _group(commands, "snapshot")
    add("list", lambda _: snapshot.list_all())
    for name, run in (("save", snapshot.save), ("restore", snapshot.restore)):
        add(name, lambda a, run=run: run(a.name)).add_argument("name", nargs="?")
    add("rm", lambda a: snapshot.remove(a.name)).add_argument("name")


# ── types of arguments ──
def _one_of(names: Sequence[str]) -> Callable[[str], str]:
    """Like `choices`, which argparse does not check well together with `nargs`."""
    def check_name(text: str) -> str:
        if text not in names:
            raise argparse.ArgumentTypeError(f"'{text}' is not one of: {', '.join(names)}")
        return text
    return check_name


def _number(text: str) -> str:
    """Digits that stay text: they go into the names of files."""
    if not text.isdigit():
        raise argparse.ArgumentTypeError(f"'{text}' is not a number")
    return text
