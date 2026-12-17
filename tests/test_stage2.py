"""poly data, import, snapshot, load, report, uninstall: what protects the data and the machine"""
import contextlib
import json
import os
import shutil
import signal
import subprocess
import tarfile
import unittest
import uuid
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import mock

from support import LIKES, POSTGRES, RunnerCase, config, services, shell, state

from runner import docker, runs, volumes
from runner.commands import environment, history, infra, load, snapshot, watch
from runner.errors import PolyError

PLAN = load.Plan("10,20", "30s", "0", "1")


def interrupt():
    raise KeyboardInterrupt


class Generate(RunnerCase):
    def test_once_for_a_version(self):
        dataset = state.Dataset("social", "s", "1")
        version = history._version_of(config.TOOLS / "data" / "social.py")

        def generated():
            state.write_json(dataset.folder / "manifest.json", {"version": version})

        self.shell.on("social.py", do=generated)
        history.generate(dataset)
        history.generate(dataset)
        self.assertEqual(len(self.shell.commands), 1)
        state.write_json(dataset.folder / "manifest.json", {"version": version - 1})
        history.generate(dataset)
        self.assertEqual(len(self.shell.commands), 2)

    def test_a_failure_leaves_no_dataset(self):
        dataset = state.Dataset("social", "s", "1")
        state.write_json(dataset.folder / "manifest.json", {"version": 0})
        self.shell.on("social.py", code=137)
        with self.assertRaises(PolyError):
            history.generate(dataset)
        self.assertFalse(dataset.is_ready)


class ImportHistory(RunnerCase):
    def setUp(self):
        super().setUp()
        self.shell.up = {"postgres"}
        self.replace(history, "generate", lambda dataset, force=False: None)

    def test_while_the_importer_is_writing_progress(self):
        def concurrent_commands():
            for attempt in (lambda: history.import_(LIKES.id, "s", "1", 4), infra.db_reset, lambda: snapshot.save("x")):
                with self.assertRaisesRegex(PolyError, "another poly command"):
                    attempt()
            watch._check(LIKES)
            self.assertIn("another poly command", self.printed())
            self.assertFalse(self.shell.ran("DROP DATABASE"))
            self.assertFalse(self.shell.ran("orange-opensource/hurl"))

        self.shell.on("importer.py", do=concurrent_commands)
        history.import_(LIKES.id, "s", "1", 4)
        self.assertTrue(self.shell.ran("importer.py"))
        infra.db_reset()
        self.assertTrue(self.shell.ran("DROP DATABASE"))

    def test_one_import_in_a_db(self):
        this = self.imported()
        with self.assertRaisesRegex(PolyError, "already holds another import"):
            history.import_(LIKES.id, "s", "2", 4)
        history.import_(LIKES.id, "s", "1", 4)
        self.assertTrue(self.shell.ran("importer.py"))
        self.assertTrue(this.file.exists())

    def test_the_db_is_not_the_snapshot_any_more(self):
        self.imported()
        state.restored_mark("postgres").write_text("x")
        self.shell.on("importer.py", code=1)
        with self.assertRaisesRegex(PolyError, "resumes"):
            history.import_(LIKES.id, "s", "1", 4)
        self.assertFalse(state.restored_mark("postgres").exists())

    def test_jobs(self):
        for jobs in (0, 17):
            with self.assertRaisesRegex(PolyError, "1..16"):
                history.import_(LIKES.id, "s", "1", jobs)

    def test_verify_needs_an_import(self):
        with self.assertRaisesRegex(PolyError, "nothing is imported"):
            history.verify()
        self.imported()
        history.verify()
        self.shell.on("verify.py", code=1)
        with self.assertRaisesRegex(PolyError, "not everything matches"):
            history.verify()


class Snapshots(RunnerCase):
    def setUp(self):
        super().setUp()
        self.shell.up = {"postgres"}
        self.this = self.imported()
        self.replace(volumes, "size_kb", lambda volume: 1)
        self.steps: list = []
        self.replace(volumes, "save", self.step("save", lambda volume, archive: archive.write_bytes(b"data")))
        for name in ("check", "unpack", "discard_unpacked", "replace_with_unpacked"):
            self.replace(volumes, name, self.step(name))

    def step(self, name, do=lambda *_: None):
        def call(*arguments):
            self.steps.append((name, sorted(self.shell.up)))       # and what was running at that moment
            do(*arguments)
        return call

    def fail(self, name, error=PolyError("no room")):
        def call(*_):
            self.steps.append((name, sorted(self.shell.up)))
            raise error
        self.replace(volumes, name, call)

    def test_save(self):
        snapshot.save(None)
        self.assertEqual(self.steps, [("save", [])])               # copied while the DB was down
        self.assertEqual(self.shell.up, {"postgres"})
        saved = snapshot.Snapshot("social-02-s-1-postgres")
        self.assertEqual((saved.services, saved.meta["import"]), ([POSTGRES], self.this.file.name))
        snapshot.list_all()
        self.assertIn("social-02-s-1-postgres", self.printed())
        with self.assertRaisesRegex(PolyError, "exists"):
            snapshot.save(None)

    def test_a_save_that_fails_leaves_nothing(self):
        for error in (PolyError("no room"), KeyboardInterrupt()):
            self.fail("save", error)
            with self.subTest(error), self.assertRaises(type(error)):
                snapshot.save("x")
            self.assertFalse(snapshot.Snapshot("x").folder.exists())
            self.assertEqual(self.shell.up, {"postgres"})

    def test_the_broker_comes_back_too(self):
        self.shell.up = {"postgres", "redpanda"}
        self.fail("save")
        with self.assertRaisesRegex(PolyError, "no room"):
            snapshot.save("x")
        self.assertEqual(self.shell.up, {"postgres", "redpanda"})

    def test_no_room(self):
        self.replace(volumes, "size_kb", lambda volume: 10 ** 12)
        with self.assertRaisesRegex(PolyError, "not enough disk"):
            snapshot.save("x")
        self.assertFalse(self.shell.ran("stop postgres"))

    def test_names(self):
        for name in ("../x", "a/b", ".x", "a b"):
            for command in (snapshot.save, snapshot.restore, snapshot.remove):
                with self.subTest(name), self.assertRaisesRegex(PolyError, "a snapshot name is"):
                    command(name)

    def test_restore(self):
        snapshot.save("x")
        self.steps.clear()
        self.this.file.unlink()
        snapshot.restore("x")
        self.assertEqual(self.steps, [("check", ["postgres"]), ("unpack", []), ("replace_with_unpacked", [])])
        self.assertEqual(self.shell.up, {"postgres"})
        self.assertEqual(state.imported(POSTGRES), self.this)      # T0 and the fingerprint came back with the data
        self.assertTrue(state.restored_mark("postgres").read_text().startswith("x (20"))

    def test_an_archive_from_another_snapshot_is_rejected_before_stopping(self):
        snapshot.save("x")
        self.shell.commands.clear()
        snapshot.Snapshot("x").archive(POSTGRES).write_bytes(b"other")
        with self.assertRaisesRegex(PolyError, "SHA-256"):
            snapshot.restore("x")
        self.assertFalse(self.shell.ran("stop postgres"))

    def test_an_old_snapshot_validates_both_services_before_replacement(self):
        self.shell.up.add("redpanda")
        snapshot.save("x")
        snapshot.Snapshot("x").meta_file.write_text(f"saved=now\nservices=postgres redpanda\nimport={self.this.file.name}\n")

        def unpack(volume, archive, service):
            if service == "redpanda":
                raise PolyError("wrong layout")

        self.replace(volumes, "unpack", self.step("unpack", unpack))
        with self.assertRaisesRegex(PolyError, "wrong layout"):
            snapshot.restore("x")
        self.assertEqual(self.shell.up, {"postgres", "redpanda"})
        self.assertEqual(self.steps.count(("unpack", [])), 2)
        self.assertNotIn(("replace_with_unpacked", []), self.steps)
        self.assertTrue(self.this.file.exists())

    def test_restore_refuses_unlabelled_target(self):
        snapshot.save("x")
        self.shell.commands.clear()
        self.shell.on("docker volume ls -q --filter label=", out="")
        with self.assertRaisesRegex(PolyError, "refusing to overwrite"):
            snapshot.restore("x")
        self.assertFalse(self.shell.ran("stop postgres"))

    def test_a_restore_that_fails_early_changes_nothing(self):
        snapshot.save("x")
        for name in ("check", "unpack"):
            for error in (PolyError("no room"), KeyboardInterrupt()):
                self.steps.clear()
                self.fail(name, error)
                with self.subTest(name), self.assertRaises(type(error)):
                    snapshot.restore("x")
                self.assertNotIn("replace_with_unpacked", [step for step, _ in self.steps])
                self.assertTrue(self.this.file.exists())
                self.assertEqual(self.shell.up, {"postgres"})
            self.replace(volumes, name, self.step(name))

    def test_a_restore_that_fails_late_says_so(self):
        snapshot.save("x")
        self.fail("replace_with_unpacked")
        with self.assertRaises(PolyError):
            snapshot.restore("x")
        self.assertIn("Run it again: ./poly snapshot restore x", self.printed())
        self.assertIsNone(state.imported(POSTGRES))                # nothing claims the data is there

    def test_another_engine_gives_way(self):
        snapshot.save("x")
        self.shell.up = {"mysql", "valkey"}
        snapshot.restore("x")
        self.assertEqual(self.shell.up, {"postgres", "valkey"})
        self.assertTrue(self.shell.ran("flushall"))                # the cache does not match the data


    def test_a_complete_snapshot_stays_if_the_db_does_not_start(self):
        for error in (PolyError("not healthy"), KeyboardInterrupt()):
            with self.subTest(error), mock.patch.object(services, "wait_healthy", side_effect=error):
                self.shell.up = {"postgres"}
                with self.assertRaises(type(error)):
                    snapshot.save("x")
                self.assertTrue(snapshot.Snapshot("x").meta_file.exists())
                snapshot.remove("x")

    def test_a_failed_cleanup_does_not_leave_the_db_stopped(self):
        snapshot.save("x")
        self.fail("unpack", PolyError("the first error"))
        self.fail("discard_unpacked", PolyError("no docker"))
        with self.assertRaisesRegex(PolyError, "the first error"):
            snapshot.restore("x")
        self.assertEqual(self.shell.up, {"postgres"})

    def test_a_broken_db_can_be_restored(self):
        snapshot.save("x")
        self.shell.on("psql", code=2, err="the database system is in recovery mode")
        snapshot.restore("x")

    def test_ctrl_c_waits_for_the_end_of_the_replacement(self):
        snapshot.save("x")
        self.replace(volumes, "replace_with_unpacked", self.step("replace", lambda *_: os.kill(os.getpid(), signal.SIGINT)))
        with self.assertRaises(KeyboardInterrupt):
            snapshot.restore("x")
        self.assertEqual(state.imported(POSTGRES), self.this)      # the data and what we know about it are there
        self.assertIsNotNone(state.restored_snapshot(POSTGRES))

    def test_everything_runs_after_ctrl_c_in_the_replacement(self):
        self.shell.up = {"postgres", "redpanda", "valkey"}
        snapshot.save("x")
        self.replace(volumes, "replace_with_unpacked", self.step("replace", lambda *_: os.kill(os.getpid(), signal.SIGINT)))
        with self.assertRaises(KeyboardInterrupt):
            snapshot.restore("x")
        self.assertEqual(self.shell.up, {"postgres", "redpanda", "valkey"})
        self.assertTrue(self.shell.ran("flushall"))

    def test_ctrl_c_while_one_service_starts_does_not_leave_the_next_one_stopped(self):
        self.shell.up = {"postgres", "redpanda"}
        snapshot.save("x")
        for command in (lambda: snapshot.restore("x"), lambda: snapshot.save("y")):
            with mock.patch.object(services, "wait_healthy", side_effect=KeyboardInterrupt), self.assertRaises(KeyboardInterrupt):
                command()
            self.assertEqual(self.shell.up, {"postgres", "redpanda"})

    def test_a_damaged_snapshot_is_found_before_anything_stops(self):
        snapshot.save("x")
        folder = snapshot.Snapshot("x").folder
        saved = {file: file.read_text() for file in (folder / "meta", folder / self.this.file.name)}
        damage = (("meta", "saved=now\n"), ("meta", "services=oracle\nsaved=now\n"), ("meta", "services=postgres\n"),
                  (self.this.file.name, "{broken"), (self.this.file.name, "[]"), (self.this.file.name, ""), ("x.json", "{}"),
                  ("social-s-1-oracle.json", "{}"))
        for name, text in damage:
            self.shell.commands.clear()
            self.steps.clear()
            (folder / name).write_text(text)
            with self.subTest(name=name, text=text), self.assertRaisesRegex(PolyError, "damaged"):
                snapshot.restore("x")
            self.assertFalse(self.shell.ran("stop postgres"))
            self.assertNotIn("unpack", [step for step, _ in self.steps])
            (folder / name).unlink()
            for file, content in saved.items():
                file.write_text(content)

    def test_the_import_state_belongs_to_the_data(self):
        snapshot.save("x")
        folder, name = snapshot.Snapshot("x").folder, self.this.file.name
        meta, about = (folder / "meta").read_text(), (folder / name).read_text()

        def lost():
            (folder / name).unlink()

        def empty():
            (folder / name).write_text("{}")

        def of_another_dataset():
            (folder / name).write_text(about.replace("s:1", "m:1"))

        def of_mysql():
            other = name.replace("postgres", "mysql")
            (folder / name).rename(folder / other)
            (folder / "meta").write_text(meta.replace(name, other))

        def one_service_twice():
            (folder / "meta").write_text(meta.replace("services=postgres", "services=postgres postgres"))

        for damage in (lost, empty, of_another_dataset, of_mysql, one_service_twice):
            self.steps.clear()
            damage()
            with self.subTest(damage.__name__), self.assertRaisesRegex(PolyError, "damaged"):
                snapshot.restore("x")
            self.assertNotIn("unpack", [step for step, _ in self.steps])
            for file in folder.glob("*.json"):
                file.unlink()
            (folder / name).write_text(about)
            (folder / "meta").write_text(meta)
        snapshot.restore("x")

    def test_an_import_that_has_not_begun_is_not_saved(self):
        state.write_json(self.this.file, {"volume": "created-1"})
        with self.assertRaisesRegex(PolyError, "nothing yet"):
            snapshot.save("x")

    def test_an_empty_name_is_not_the_default_one(self):
        snapshot.save(None)
        for command in (snapshot.remove, snapshot.restore, snapshot.save):
            with self.assertRaisesRegex(PolyError, "a snapshot name is"):
                command("")
        self.assertTrue(snapshot.Snapshot("social-02-s-1-postgres").folder.exists())
        with self.assertRaisesRegex(PolyError, "no run"):
            load.report("")

    def test_a_cache_that_is_not_flushed_fails_the_restore(self):
        self.shell.up.add("valkey")
        snapshot.save("x")
        self.shell.on("flushall", code=1, err="busy")
        with self.assertRaisesRegex(PolyError, "the cache is not empty"):
            snapshot.restore("x")
        self.assertEqual(self.shell.up, {"postgres", "valkey"})
        self.assertIsNone(state.restored_snapshot(POSTGRES))       # report --compare will say so
        self.assertEqual(state.imported(POSTGRES), self.this)

    def test_the_mark_of_a_volume_that_is_gone(self):
        state.mark_restored(POSTGRES, "x")
        self.assertEqual(state.restored_snapshot(POSTGRES), "x")
        self.shell.on("docker volume inspect", out="created-2\n")
        self.assertIsNone(state.restored_snapshot(POSTGRES))


class Plan(unittest.TestCase):
    def test_limits(self):
        plan = load.Plan("10,20,40", "2m", "20s@10", "1")
        self.assertEqual((plan.has_warmup, plan.warmup_limit, plan.measure_limit), (True, 80, 3 * 132 + 60))
        self.assertFalse(load.Plan("10", "30s", "0", "1").has_warmup)

    def test_mistakes(self):
        for values in (("10,", "30s", "0"), ("x", "30s", "0"), ("10", "30", "0"), ("10", "1h", "0"), ("10", "30s", "20s"), ("10", "30s", "@5")):
            with self.subTest(values), self.assertRaises(PolyError):
                load.Plan(*values, "1")


class Load(RunnerCase):
    def setUp(self):
        super().setUp()
        self.shell.up = {"postgres"}
        self.this = self.imported(lab=4)
        self.replace(load, "_container_statistics", lambda file: contextlib.nullcontext())
        self.shell.on("docker ps -aq --filter 'name=^poly-k6$'")
        self.shell.on("json_build_object", out='{"calls": 5, "note": "", "top": []}')
        self.k6()

    def k6(self, code=0, writes=True, do=None):
        def run():
            if writes:
                (runs.last().folder / "k6-measure.json").write_text("{}")
            if do:
                do()
        self.shell.on("load/stage2.js", code=code, do=run)

    def status(self):
        return runs.last().meta["status"]

    def test_a_run(self):
        load.load(LIKES.id, PLAN, label="base")
        meta = runs.last().meta
        self.assertEqual((meta["status"], meta["engine"], meta["label"], meta["step_seconds"]), ("complete", "postgres", "base", 30))
        self.assertEqual(json.loads((runs.last().folder / "db.json").read_text())["calls"], 5)
        self.assertTrue(self.shell.ran("report.py"))
        self.assertEqual(self.this.read()["touched"], "load")
        self.assertEqual(self.this.read()["load_labs"], [4])
        command = next(line for line in self.shell.commands if "load/stage2.js" in line)
        for limit in ("--memory 384m", "--memory-swap 384m", "--cpus 0.5", "MAX_VUS=50", "T0=2026-01-01T00:00:00+00:00"):
            self.assertIn(limit, command)

    def test_load_effects_accumulate_without_overwriting_the_first_touch(self):
        state.mark_touched("tests")
        self.assertEqual(self.this.read()["load_labs"], [])
        for lab in (4, 3, 4):
            state.mark_touched("load", load_lab=lab)
        self.assertEqual(self.this.read()["touched"], "tests")
        self.assertEqual(self.this.read()["load_labs"], [3, 4])
        self.this.file.unlink()
        self.imported(lab=4, touched="load")
        state.mark_touched("load", load_lab=4)
        self.assertNotIn("load_labs", self.this.read())

    def test_the_run_says_which_snapshot_it_started_from(self):
        state.restored_mark("postgres").write_text("base (2026)\n")
        load.load(LIKES.id, PLAN)
        self.assertEqual(runs.last().meta["snapshot"], "base (2026)")
        self.assertFalse(state.restored_mark("postgres").exists())         # the next run does not

    def test_failures(self):
        self.k6(code=99)
        load.load(LIKES.id, PLAN)
        self.assertEqual(self.status(), "k6 exit 99: partial")

    def test_out_of_memory_is_not_a_time_limit(self):
        self.k6(code=load.KILLED)                                  # long before the limit
        load.load(LIKES.id, PLAN)
        self.assertEqual(self.status(), "k6 exit 137: partial")

    def test_no_summary(self):
        self.k6(code=107, writes=False)
        with self.assertRaisesRegex(PolyError, "k6 failed"):
            load.load(LIKES.id, PLAN)
        self.assertEqual(self.status(), "failed (k6 exit 107)")
        self.assertFalse(self.shell.ran("report.py"))
        self.assertIn("docker rm -f poly-k6", self.shell.commands)

    def test_ctrl_c_still_gives_a_report(self):
        before = signal.getsignal(signal.SIGINT)
        self.k6(code=105, do=lambda: os.kill(os.getpid(), signal.SIGINT))
        load.load(LIKES.id, PLAN)
        self.assertRegex(self.status(), r"interrupted after \d+s: partial")
        self.assertTrue(self.shell.ran("report.py"))
        self.assertIs(signal.getsignal(signal.SIGINT), before)

    def test_ctrl_c_in_the_warm_up_ends_it(self):
        self.k6(writes=False, do=lambda: os.kill(os.getpid(), signal.SIGINT))
        with self.assertRaisesRegex(PolyError, "interrupted"):
            load.load(LIKES.id, load.Plan("10", "30s", "5s@5", "1"))
        self.assertEqual(self.status(), "interrupted in the warm-up")

    def test_no_statistics_is_no_reason_to_stop(self):
        self.shell.on("pg_stat_statements_reset", code=1, err="denied")
        load.load(LIKES.id, PLAN)
        self.assertEqual(self.status(), "complete")
        self.assertFalse((runs.last().folder / "db.json").exists())

    def test_a_run_that_was_killed_says_so(self):
        self.k6(do=interrupt)
        with self.assertRaises(KeyboardInterrupt):
            load.load(LIKES.id, PLAN)
        self.assertEqual(self.status(), "stopped")

    def test_a_db_that_does_not_answer_leaves_no_run(self):
        self.shell.on("pg_settings", code=1)
        with self.assertRaises(PolyError):
            load.load(LIKES.id, PLAN)
        self.assertEqual(runs.all_runs(), [])

    def test_ctrl_c_before_the_load(self):
        self.shell.on("pg_stat_statements_reset", do=lambda: os.kill(os.getpid(), signal.SIGINT))
        with self.assertRaisesRegex(PolyError, "before the load"):
            load.load(LIKES.id, PLAN)
        self.assertFalse(self.shell.ran("load/stage2.js"))

    def test_the_import_has_to_be_finished(self):
        self.this.update(finished=False)
        with self.assertRaisesRegex(PolyError, "not finished"):
            load.load(LIKES.id, PLAN)

    def test_one_load_at_a_time(self):
        self.shell.on("docker ps -aq --filter 'name=^poly-k6$'", out="id\n")
        with self.assertRaisesRegex(PolyError, "another load is running"):
            load.load(LIKES.id, PLAN)
        self.assertEqual(runs.all_runs(), [])

    def test_reports(self):
        for lab, name in (("04-likes", "20260101-100000"), ("02-posts", "20260102-100000")):
            (self.poly / "runs" / lab / name).mkdir(parents=True)
        self.assertEqual(runs.last().name, "20260102-100000")
        self.assertEqual(runs.find("0101-10").name, "20260101-100000")
        for text in ("nope", ""):
            with self.assertRaisesRegex(PolyError, "no run"):
                runs.find(text)
        load.report("0102", compare="0101")
        self.assertTrue(self.shell.ran("--compare /other"))
        self.shell.on("report.py", code=1)
        with self.assertRaisesRegex(PolyError, "could not be made"):
            load.report(None)


class Uninstall(RunnerCase):
    def setUp(self):
        super().setUp()
        self.shell.on("config --images", out="postgres:17.6\n")
        self.shell.on("config --format json", out=json.dumps({"volumes": {
            "pg-data": {"name": POSTGRES.volume}, "mysql-data": {"name": services.ALL["mysql"].volume},
            "external": {"name": "testsaregreen-external", "external": True}}}))
        self.shell.on("docker images -q", out="id\n")
        self.shell.on("docker volume ls", out="testsaregreen-pg-data\n")
        self.shell.on("image inspect", out="1000000000\n")

    def test_images_of_others_stay(self):
        self.shell.on("ancestor=postgres:17.6", out="their-db\tother-project\n")
        environment.uninstall(keep_images=False, yes=True)
        self.assertIn("keeping postgres:17.6", self.printed())
        removed = next(line for line in self.shell.commands if line.startswith("docker rmi"))
        self.assertNotIn("postgres:17.6", removed)
        self.assertIn(docker.K6_IMAGE, removed)

    def test_nothing_happens_without_a_yes(self):
        self.replace(environment.sys, "stdin", open(os.devnull))
        self.addCleanup(environment.sys.stdin.close)
        with self.assertRaisesRegex(PolyError, "add --yes"):
            environment.uninstall(keep_images=False, yes=False)
        self.assertFalse(self.shell.ran("docker volume rm"))

    def test_goes_on_after_a_failure(self):
        self.shell.on("docker network ls", out="net\n")
        self.shell.on("docker network rm", code=1, err="has active endpoints")
        with self.assertRaisesRegex(PolyError, "not everything"):
            environment.uninstall(keep_images=False, yes=True)
        self.assertTrue(self.shell.ran("docker rmi"))
        self.assertIn("has active endpoints", self.printed())

    def test_the_import_is_forgotten(self):
        this = self.imported()
        environment.uninstall(keep_images=True, yes=True)
        self.assertFalse(this.file.exists())

    def test_only_declared_project_volumes_and_only_successful_removals(self):
        pg, mysql = self.imported(), self.imported("mysql")
        self.shell.on("docker volume ls", out="testsaregreen-pg-data\ntestsaregreen-personal-backup\ntestsaregreen-mysql-data\ntestsaregreen-external\n")
        self.shell.on("volume rm testsaregreen-pg-data", code=1, err="in use")
        with self.assertRaisesRegex(PolyError, "not everything"):
            environment.uninstall(keep_images=True, yes=True)
        self.assertTrue(self.shell.ran("volume ls -q --filter label=com.docker.compose.project=testsaregreen"))
        self.assertFalse(self.shell.ran("personal-backup"))
        self.assertFalse(self.shell.ran("testsaregreen-external"))
        self.assertTrue(pg.file.exists())
        self.assertFalse(mysql.file.exists())


class Setup(RunnerCase):
    def test_env_is_created_once(self):
        self.replace(config, "ENV_FILE", self.poly / ".env")
        self.poly.mkdir()
        self.replace(environment, "doctor", lambda: 0)
        environment.setup(["mysql"])
        self.assertIn("POLY_DB=mysql\n", config.ENV_FILE.read_text())
        config.ENV_FILE.write_text("mine")
        environment.setup([])
        self.assertEqual(config.ENV_FILE.read_text(), "mine")


def _docker_is_here() -> bool:
    return bool(shutil.which("docker")) and subprocess.run(["docker", "image", "inspect", docker.PYTHON_IMAGE], capture_output=True).returncode == 0


@unittest.skipUnless(_docker_is_here(), f"needs Docker and the image {docker.PYTHON_IMAGE}")
class Volumes(unittest.TestCase):
    """With real volumes."""

    def setUp(self):
        temporary = TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.archive = Path(temporary.name) / "x.tar.gz"
        self.volume = f"poly-test-{uuid.uuid4().hex[:8]}"
        self.addCleanup(subprocess.run, ["docker", "volume", "rm", "-f", self.volume], capture_output=True)
        self.inside("mkdir /v/base; echo one > /v/base/a; echo two > /v/.b; chown -R 999 /v; chmod 700 /v")

    def inside(self, script: str) -> str:
        return shell.run(docker.tool(docker.PYTHON_IMAGE, "sh", "-c", script, mounts={"/v": self.volume})).out

    def content(self) -> str:
        return self.inside("cd /v; stat -c '%a %u' .; ls -A; cat base/a .b")

    def test_there_and_back(self):
        before = self.content()
        volumes.save(self.volume, self.archive)
        self.assertEqual(self.archive.stat().st_uid, os.getuid())
        self.inside("echo changed > /v/base/a; echo > /v/extra; chmod 755 /v")
        volumes.check(self.archive)
        volumes.unpack(self.volume, self.archive)
        volumes.replace_with_unpacked(self.volume)
        self.assertEqual(self.content(), before)

    def test_an_empty_tar_cannot_clear_the_volume(self):
        before = self.content()
        with tarfile.open(self.archive, "w:gz"):
            pass
        volumes.check(self.archive)
        with self.assertRaises(PolyError):
            volumes.unpack(self.volume, self.archive)
        with self.assertRaises(PolyError):
            volumes.replace_with_unpacked(self.volume)
        volumes.discard_unpacked(self.volume)
        self.assertEqual(self.content(), before)

    def test_wrong_database_layout_is_rejected(self):
        before = self.content()
        volumes.save(self.volume, self.archive)
        with self.assertRaises(PolyError):
            volumes.unpack(self.volume, self.archive, "postgres")
        volumes.discard_unpacked(self.volume)
        self.assertEqual(self.content(), before)

    def test_a_damaged_archive_changes_nothing(self):
        before = self.content()
        self.archive.write_bytes(b"not an archive")
        for step in (lambda: volumes.check(self.archive), lambda: volumes.unpack(self.volume, self.archive),
                     lambda: volumes.replace_with_unpacked(f"{self.volume}")):
            with self.assertRaises(PolyError):
                step()
            volumes.discard_unpacked(self.volume)
        self.assertEqual(self.content(), before)

    def test_a_file_that_cannot_be_read_fails_the_save(self):
        """tar complains and goes on: without pipefail the incomplete archive would look good."""
        self.inside("chmod 755 /v /v/base; chmod 000 /v/base/a")
        self.archive.parent.chmod(0o777)
        real = docker.tool
        # root reads everything, unless these two rights are taken away
        ordinary = ["--cap-drop", "DAC_OVERRIDE", "--cap-drop", "DAC_READ_SEARCH"]

        def tool(*arguments, **options):
            docker_word, run_word, *rest = real(*arguments, **options)
            return [docker_word, run_word, *ordinary, *rest]

        with mock.patch.object(docker, "tool", tool), self.assertRaisesRegex(PolyError, "Permission denied"):
            volumes.save(self.volume, self.archive)
        self.assertFalse(self.archive.exists())


if __name__ == "__main__":
    unittest.main()
