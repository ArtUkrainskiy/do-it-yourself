"""Which words call what, and how errors end"""
import re
import subprocess
from unittest import mock

from support import RunnerCase, close_log, config

from runner import cli, log
from runner.errors import PolyError, Terminated

COMMANDS = {          # words: the function and its arguments
    "start social/01 mysql": ("start.start", (["social/01", "mysql"],)),
    "stop --wipe": ("start.stop", (True,)),
    "status": ("start.status", ()),
    "doctor": ("environment.doctor", ()),
    "setup mysql": ("environment.setup", (["mysql"],)),
    "setup": ("environment.setup", ([],)),
    "uninstall --keep-images -y": ("environment.uninstall", (True, True)),
    "monitor up": ("infra.monitor_up", (False,)),
    "monitor up --telemetry": ("infra.monitor_up", (True,)),
    "monitor down": ("infra.monitor_down", ()),
    "monitor status": ("infra.monitor_status", ()),
    "db up": ("infra.up", ("db", None)),
    "db up mongo": ("infra.up", ("db", "mongo")),
    "db down": ("infra.db_down", (False,)),
    "db down --wipe": ("infra.db_down", (True,)),
    "db status": ("infra.db_status", ()),
    "db url": ("infra.url", ("db",)),
    "db shell": ("infra.db_shell", ()),
    "db reset": ("infra.db_reset", ()),
    "db logs -f": ("infra.db_logs", (True,)),
    "cache up": ("infra.up", ("cache", None)),
    "cache shell": ("infra.broker_shell", ("cache",)),
    "queue down": ("infra.down", ("queue",)),
    "queue reset": ("infra.broker_reset", ("queue",)),
    "mock up search": ("infra.mock", ("up", ["search"])),
    "mock mode push {}": ("infra.mock", ("mode", ["push", "{}"])),
    "mock logs push -f": ("infra.mock", ("logs", ["push"], True)),
    "labs": ("lab.show_labs", ()),
    "check": ("check.check", (None, False, "ask", False)),
    "check social/04 --all -v --yes": ("check.check", ("social/04", True, "yes", True)),
    "check --no-commit": ("check.check", (None, False, "no", False)),
    "watch": ("watch.watch", (None,)),
    "seed social/01 a.json": ("check.seed", ("social/01", ["a.json"])),
    "test social/01": ("check.test", ("social/01", 1, True, False)),
    "test social/01 --stage 2 --no-seed -v": ("check.test", ("social/01", 2, False, True)),
    "solve social/01 --stage 2": ("lab.solve", ("social/01", 2)),
    "hint": ("lab.hint", (None,)),
    "lint": ("lab.lint", ()),
    "reproduce": ("app.reproduce", (None,)),
    "app up": ("app.restart", ()),
    "app restart": ("app.restart", ()),
    "app reset": ("app.reset", ()),
    "app down": ("app.down", ()),
    "app shell": ("app.console", ()),
    "app diff": ("app.diff", ()),
    "app logs 2 -f": ("app.logs", (2, True)),
    "data social/04 --scale m --seed 7 --force": ("history.data", ("social/04", "m", "7", True)),
    "import social/04 --jobs 2": ("history.import_", ("social/04", "s", "1", 2)),
    "verify": ("history.verify", ()),
    "snapshot save": ("snapshot.save", (None,)),
    "snapshot restore x": ("snapshot.restore", ("x",)),
    "snapshot list": ("snapshot.list_all", ()),
    "snapshot rm x": ("snapshot.remove", ("x",)),
    "load social/04 --label a=b": ("load.load", ("social/04", cli.load.Plan("10,20,40", "30s", "20s@10", "1"), None, None, "a=b")),
    "report": ("load.report", (None, None)),
    "report a --compare b": ("load.report", ("a", "b")),
}
MISTAKES = {
    "bogus": "unknown command: bogus",
    "db": "required",
    "db up oracle": "'oracle' is not one of: postgres, mysql, mongo",
    "start": "required",
    "check --al": "unrecognized arguments: --al",
    "report --compare": "expected one argument",
    "load social/04 --label": "expected one argument",
    "load social/04 --rates x": "--rates is like",
    "load social/04 --step 10": "a duration is like",
    "data social/04 --seed": "expected one argument",
    "data social/04 --seed ../x": "not a number",
    "test social/01 --stage": "expected one argument",
    "setup oracle": "not one of",
}


class Words(RunnerCase):
    def test_commands(self):
        for words, (name, arguments) in COMMANDS.items():
            module, function = name.split(".")
            with self.subTest(words), mock.patch.object(getattr(cli, module), function, return_value=None) as called:
                self.assertEqual(cli._run(words.split()), 0)
                called.assert_called_once_with(*arguments)

    def test_mistakes(self):
        for words, message in MISTAKES.items():
            with self.subTest(words):
                self.assertEqual(cli._run(words.split()), 1)
                self.assertIn(message, self.printed())
        self.assertEqual(self.shell.commands, [])

    def test_help_before_a_command_runs_nothing(self):
        for words in ("--help db reset", "-h stop --wipe", "--debug --help snapshot rm demo", "db reset --help", "db -h reset"):
            with self.subTest(words), mock.patch.object(cli.infra, "db_reset") as reset, mock.patch.object(cli.start, "stop") as stop, \
                    mock.patch.object(cli.snapshot, "remove") as remove:
                try:
                    self.assertEqual(cli._run(words.split()), 0)
                except SystemExit as e:          # argparse leaves this way after the help of one command
                    self.assertEqual(e.code, 0)
                for command in (reset, stop, remove):
                    command.assert_not_called()

    def test_help_names_every_command(self):
        for words in ([], ["help"], ["--help"], ["-h"]):
            self.assertEqual(cli._run(words), 0)
        _, commands = cli._build_parser()
        text = cli.HELP.read_text()
        for name in commands:
            if name != "help":
                self.assertRegex(text, rf"\bpoly {name}\b")

    def test_help_has_no_command_that_is_gone(self):
        _, commands = cli._build_parser()
        for name in re.findall(r"^  poly ([a-z]+)", cli.HELP.read_text(), re.MULTILINE):
            self.assertIn(name, commands)

    def test_the_whole_program(self):
        result = subprocess.run([config.ROOT / "poly", "solve"], capture_output=True, text=True, timeout=20)
        self.assertEqual((result.returncode, result.stdout), (1, ""))
        self.assertIn("required: lab", result.stderr)


    def test_a_reader_that_leaves_early(self):
        process = subprocess.run(f"'{config.ROOT}/poly' solve social/04 | head -1; echo ${{PIPESTATUS[0]}}", shell=True, executable="/bin/bash",
                                 capture_output=True, text=True, timeout=20)
        self.assertEqual(process.stdout.splitlines()[-1], "0")
        self.assertNotIn("BrokenPipe", process.stderr)


class Endings(RunnerCase):
    def setUp(self):
        super().setUp()
        log.start(debug=False)
        self.addCleanup(close_log)

    def ends(self, error=None, returns=None):
        with mock.patch.object(cli.lab, "lint", side_effect=error, return_value=returns):
            return cli._run(["lint"])

    def test_codes(self):
        for code, how in ((0, {}), (1, {"returns": 1}), (1, {"error": PolyError("x")}), (130, {"error": KeyboardInterrupt()}),
                          (130, {"error": Terminated()}), (1, {"error": ValueError("x")})):
            with self.subTest(how):
                self.assertEqual(self.ends(**how), code)

    def test_an_error_for_the_user_is_one_sentence(self):
        self.ends(PolyError("start the DB"))
        self.assertEqual(self.printed(), "poly: start the DB\n")

    def test_a_bug_leaves_a_traceback_in_the_log(self):
        self.ends(ValueError("surprise"))
        self.assertNotIn("Traceback", self.printed())
        self.assertIn("a bug of the runner", self.printed())
        self.assertIn("poly.log", self.printed())
        self.assertIn("Traceback", log.path().read_text())
