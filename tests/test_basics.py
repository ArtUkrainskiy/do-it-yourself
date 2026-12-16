"""Settings, the log, starting programs, the state"""
import os
import signal
import socket
import subprocess
import sys
import threading
import time
import unittest
from pathlib import Path

from support import POSTGRES, RunnerCase, close_log, config, shell, state

from runner import docker, log, net
from runner.errors import PolyError, Terminated


class Settings(unittest.TestCase):
    def test_env_file(self):
        text = '# POLY_DB=no\nPOLY_DB=mysql\nexport X=1\nOTHER=1\nPOLY_APP_URL="http://localhost:3000/"\n broken\n'
        self.assertEqual(config.read_env_file(text), {"POLY_DB": "mysql", "POLY_APP_URL": "http://localhost:3000/"})

    def test_the_environment_wins_and_empty_means_default(self):
        settings = config.Settings.read({"POLY_APP_URL": "http://localhost:3000/", "POLY_DB": ""})
        self.assertEqual((settings.app_url, settings.app_port, settings.db), ("http://localhost:3000", 3000, "postgres"))

    def test_ports(self):
        for url, port in (("http://x", 80), ("https://x", 443), ("http://x:81", 81)):
            self.assertEqual(config.Settings.read({"POLY_APP_URL": url}).app_port, port)
        for url in ("http://x:y", "localhost:8080", "http://x:"):
            with self.subTest(url), self.assertRaisesRegex(PolyError, "POLY_APP_URL"):
                _ = config.Settings.read({"POLY_APP_URL": url}).app_port
        with self.assertRaisesRegex(PolyError, "POLY_X=0"):
            config.port_number("POLY_X", "0")


class Shell(unittest.TestCase):
    """With real programs."""

    def test_output_and_input(self):
        result = shell.run(["sh", "-c", "cat; echo err >&2"], stdin="привет")
        self.assertEqual((result.code, result.out, result.err), (0, "привет", "err\n"))

    def test_a_failure_says_what_and_why(self):
        with self.assertRaises(shell.CommandFailed) as caught:
            shell.run(["sh", "-c", "echo no room >&2; exit 3"], what="cannot copy")
        self.assertEqual(str(caught.exception), "cannot copy\nno room")
        self.assertEqual(shell.run(["sh", "-c", "exit 3"], check=False).code, 3)

    def test_a_program_that_is_not_there(self):
        with self.assertRaisesRegex(shell.CommandFailed, "not found"):
            shell.run(["no-such-program-here"])

    def test_timeout(self):
        started = time.monotonic()
        self.assertEqual(shell.attached(["sleep", "30"], timeout=0.2), shell.TIMED_OUT)
        self.assertLess(time.monotonic() - started, 5)

    def test_a_timeout_keeps_the_output(self):
        self.assertIn("so far", shell.run(["sh", "-c", "echo so far; exec sleep 30"], timeout=0.5, check=False).out)

    def test_uninterrupted(self):
        """Like Ctrl+C: the signal goes to the whole group of the terminal."""
        script = ("import os, signal, sys, threading; sys.path.insert(0, '.'); from runner import shell\n"
                  "threading.Timer(0.5, os.killpg, (0, signal.SIGINT)).start()\n"
                  "try:\n with shell.uninterrupted(): print(shell.run(['sh', '-c', 'sleep 1.5; echo finished']).out)\n"
                  "except KeyboardInterrupt: print('interrupted after it')\n")
        result = subprocess.run([sys.executable, "-c", script], capture_output=True, text=True, cwd=config.ROOT, start_new_session=True, timeout=20)
        self.assertEqual(result.stdout.split("\n"), ["finished", "", "interrupted after it", ""], result.stderr)

    def test_closing_the_terminal_runs_the_cleanup(self):
        script = ("import os, signal, sys; sys.path.insert(0, '.'); from runner import cli\n"
                  "def lint():\n try: os.kill(os.getpid(), signal.SIGHUP)\n"
                  " finally: os.kill(os.getpid(), signal.SIGHUP); print('cleaned')\n"
                  "cli.lab.lint = lint; sys.exit(cli.main(['lint']))\n")
        result = subprocess.run([sys.executable, "-c", script], capture_output=True, text=True, cwd=config.ROOT, timeout=20)
        self.assertEqual((result.stdout, result.returncode), ("cleaned\n", 130), result.stderr)

    def test_sigterm_stops_the_child_too(self):
        def terminated(*_):
            raise Terminated()
        before = signal.signal(signal.SIGTERM, terminated)
        self.addCleanup(signal.signal, signal.SIGTERM, before)
        timer = threading.Timer(0.3, os.kill, (os.getpid(), signal.SIGTERM))
        timer.start()
        started = time.monotonic()
        with self.assertRaises(Terminated):
            shell.run(["sleep", "30"])
        self.assertLess(time.monotonic() - started, 5)


class Net(unittest.TestCase):
    def test_answers_that_are_not_http(self):
        for answer in (b"220 mail.example.com\r\n", b"HTTP/1.1 200 OK\r\nContent-Length: 99\r\n\r\nshort", b""):
            with self.subTest(answer), socket.create_server(("127.0.0.1", 0)) as server:
                def reply(server=server, answer=answer):
                    client, _ = server.accept()
                    with client:
                        client.recv(1000)
                        client.sendall(answer)
                thread = threading.Thread(target=reply)
                thread.start()
                self.assertFalse(net.healthy(f"http://127.0.0.1:{server.getsockname()[1]}"))
                thread.join()


class Log(RunnerCase):
    def setUp(self):
        real = shell._execute
        super().setUp()
        self.replace(shell, "_execute", real)
        self.addCleanup(close_log)

    def test_commands_and_their_errors(self):
        log.start(debug=False)
        shell.run(["sh", "-c", "echo broken >&2; exit 4"], check=False)
        text = log.path().read_text()
        for part in ("$ sh -c 'echo broken", "exit 4", "broken"):
            self.assertIn(part, text)
        self.assertEqual(self.printed(), "")

    def test_debug_shows_it(self):
        log.start(debug=True)
        shell.run(["true"])
        self.assertIn("$ true", self.printed())

    def test_the_log_does_not_grow_forever(self):
        log.path().parent.mkdir(parents=True)
        log.path().write_text("x" * (log.MAX_BYTES + 1))
        log.start(debug=False)
        self.assertLess(log.path().stat().st_size, 1000)
        self.assertTrue(log.path().with_suffix(".log.1").exists())

    def test_no_place_for_a_log_is_not_a_reason_to_stop(self):
        self.poly.parent.mkdir(exist_ok=True)
        self.poly.write_text("a file where the folder should be")
        log.start(debug=False)
        self.assertIn("no log", self.printed())


class Tool(unittest.TestCase):
    def test_command_line(self):
        line = docker.tool("image", "do", "it", mounts={"/in:ro": Path("/out"), "/w": "volume"}, env={"A": 1}, memory="1g", name="n")
        self.assertEqual(line[:4], ["docker", "run", "--rm", "--init"])
        for part in ("-v /out:/in:ro", "-v volume:/w", "-e A=1", "--memory 1g --memory-swap 1g", "--name n"):
            self.assertIn(part, " ".join(line))
        self.assertEqual(line[-3:], ["image", "do", "it"])

    def test_this_machine_as_a_container_sees_it(self):
        real, sys.platform = sys.platform, "darwin"
        try:
            self.assertEqual(docker.container_url("http://localhost:8080/x"), "http://host.docker.internal:8080/x")
            self.assertEqual(docker.container_url("http://example.com:1"), "http://example.com:1")
        finally:
            sys.platform = real


class State(RunnerCase):
    def test_two_processes(self):
        script = ("import sys, pathlib; sys.path.insert(0, '.'); from runner import config, state\n"
                  "config.POLY_DIR = pathlib.Path(sys.argv[1])\nfor i in range(200): state.remember(sys.argv[2] + str(i), i)\n")
        writers = [subprocess.Popen([sys.executable, "-c", script, str(self.poly), name], cwd=config.ROOT) for name in ("a", "b")]
        self.assertEqual([writer.wait(60) for writer in writers], [0, 0])
        self.assertEqual(len((self.poly / "state").read_text().splitlines()), 400)

    def test_facts(self):
        self.assertIsNone(state.recall("lab"))
        state.remember("lab", "social/01")
        state.remember("hint-x", 2)
        state.remember("lab", "a=b")
        self.assertEqual((state.recall("lab"), state.recall("hint-x")), ("a=b", "2"))

    def test_no_lab_yet(self):
        with self.assertRaisesRegex(PolyError, "which lab"):
            state.current_lab()

    def test_the_import_is_found_by_engine(self):
        this = self.imported("postgres", theme="my-theme")
        self.imported("mysql")
        self.assertEqual(state.imported(POSTGRES), this)

    def test_an_import_dies_with_its_volume(self):
        this = self.imported(volume="created-0")
        self.assertIsNone(state.imported(POSTGRES))
        self.assertFalse(this.file.exists())

    def test_a_docker_that_fails_does_not_look_like_a_volume_that_is_gone(self):
        this = self.imported()
        self.shell.on("docker volume", code=1, err="the daemon is busy")
        with self.assertRaises(PolyError):
            state.imported(POSTGRES)
        self.assertTrue(this.file.exists())

    def test_a_write_ends_the_restored_state(self):
        self.shell.up = {"postgres"}
        this, mark = self.imported(), state.restored_mark("postgres")
        mark.write_text("base\n")
        state.mark_touched("load")
        state.mark_touched("tests")
        self.assertFalse(mark.exists())
        self.assertEqual(this.read()["touched"], "load")       # the first one counts
