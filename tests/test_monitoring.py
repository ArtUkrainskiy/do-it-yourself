"""poly monitor: optional, so it must follow the DB and never get in the way of a lab"""
import json

from support import GATEWAY_INCIDENT, RunnerCase, config, net, services, state

from runner import monitoring
from runner.commands import infra, start
from runner.errors import PolyError

ON = set(monitoring.METRICS)


class Monitoring(RunnerCase):
    def setUp(self):
        super().setUp()
        self.replace(net, "request", lambda *_, **__: "ok")

    def exporters(self):
        return {name for name in self.shell.up if name.endswith("-exporter") and name != "node-exporter"}

    def test_the_exporter_follows_the_db(self):
        self.shell.up = {"postgres", "postgres-exporter", *ON}
        infra.up(services.DB, "mysql")
        self.assertEqual(self.exporters(), {"mysql-exporter"})

    def test_a_lab_without_monitoring_starts_nothing_of_it(self):
        start.start(["social/01"])
        self.assertFalse(self.shell.ran("exporter"))

    def test_a_lab_starts_even_if_its_monitoring_fails(self):
        self.shell.up = set(ON)
        self.shell.on("postgres-exporter", code=1, err="no space left")
        start.start(["social/01"])
        self.assertIn("no space left", self.printed())
        self.assertIn("Profiles and registration", self.printed())

    def test_up_fails_if_the_exporter_does(self):
        self.shell.up = {"postgres", *ON}
        self.shell.on("postgres-exporter", code=1, err="no space left")
        with self.assertRaisesRegex(PolyError, "no space left"):
            infra.monitor_up(telemetry=False)

    def test_the_database_of_an_incident(self):
        self.shell.up = {"postgres", *ON}
        self.shell.on("SELECT datname", out="incident_01\n")
        state.remember("lab", GATEWAY_INCIDENT.id)
        monitoring.follow()
        self.assertTrue(self.shell.ran("POLY_MONITORED_DATABASE=incident_01"))
        state.remember("lab", "social/01-profiles")
        monitoring.follow()
        self.assertTrue(self.shell.ran("POLY_MONITORED_DATABASE=polygon"))

    def test_telemetry_is_asked_for_and_stays(self):
        self.shell.up = {"postgres"}
        infra.monitor_up(telemetry=False)
        self.assertFalse(self.shell.ran("jaeger"))
        self.assertNotIn("OTLP:", self.printed())
        self.shell.up = {"postgres", *ON, *monitoring.TELEMETRY}
        infra.monitor_up(telemetry=False)
        self.assertTrue(self.shell.ran("jaeger"))
        self.assertIn("OTLP:", self.printed())

    def test_without_a_db(self):
        infra.monitor_up(telemetry=False)
        self.assertEqual(self.exporters(), set())
        self.assertIn("no DB is running", self.printed())

    def test_dashboards(self):
        files = sorted((config.ROOT / "infra" / "monitoring" / "dashboards").glob("*.json"))
        self.assertLessEqual({*services.names(services.DB), "service"}, {file.stem for file in files})
        for file in files:
            dashboard = json.loads(file.read_text())
            with self.subTest(file.name):
                self.assertEqual(dashboard["uid"], file.stem)          # monitoring.grafana() builds the address from it
                for panel in dashboard["panels"]:
                    self.assertIn(panel["datasource"]["uid"], ("prometheus", "loki"))
                    self.assertTrue(all(target["expr"] for target in panel["targets"]))
