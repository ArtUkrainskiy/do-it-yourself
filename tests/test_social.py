"""One deadline for every follower or delivery, including all retries."""
import json
from unittest import mock

from support import RunnerCase, labs, net

from runner import social, testing


class Social(RunnerCase):
    def test_followers_share_the_same_deadline(self):
        now = [0.0]
        self.replace(social.time, "monotonic", lambda: now[0])
        self.replace(social.time, "sleep", lambda delay: now.__setitem__(0, now[0] + delay))

        def answer(method, url, body=None, *, status, viewer=None, **_):
            if method == "POST":
                self.assertEqual(status, 201)
                now[0] += 3  # the clock starts at the response
                return '{"id":"new"}'
            self.assertEqual(status, 200)
            if viewer == "forun_u60" and now[0] < 9:
                return '{"items":[]}'
            return '{"items":[{"id":"new"}]}'

        self.replace(net, "request", answer)
        requests, problem = social.fanout("run")
        self.assertGreater(requests, 61)
        self.assertIn("forun_u60", problem)
        self.assertNotIn("forun_u59", problem)
        self.assertEqual(now[0], 8)

    def test_fanout_is_part_of_the_step(self):
        lab = labs.find("social/05")
        self.shell.on("orange-opensource/hurl", out="Executed requests: 250\n")
        with mock.patch.object(social, "fanout", return_value=(61, "late viewer")) as fanout:
            outcome = testing.run_step(lab, lab.steps[-1], "run", [])
        fanout.assert_called_once_with("run")
        self.assertFalse(outcome.passed)
        self.assertEqual(outcome.requests, 311)

    @staticmethod
    def report(visible="12", delivered="15", early=0):
        def stamp(second):
            return f"2026-01-02T03:04:{second}Z"

        def attempt(second, count):
            return {"captures": [{"name": "scheduled_at", "value": stamp("10")}, {"name": "visible_stories", "value": count}],
                    "calls": [{"timings": {"end_call": stamp(second)}}]}

        return json.dumps({"entries": [
            attempt("09", early), attempt(visible, 2),
            {"captures": [{"name": "delivered_at", "value": stamp(delivered)}]}]})

    def test_deadlines_include_the_boundary_and_reject_early_delivery(self):
        self.assertEqual(social.scheduled(self.report()), "")
        self.assertEqual(social.scheduled(self.report("10", "10")), "")
        self.assertIn("before", social.scheduled(self.report(early=1)))
        self.assertIn("within 2 s", social.scheduled(self.report(visible="12.001")))
        for second in ("09.999", "15.001"):
            self.assertIn("push", social.scheduled(self.report(delivered=second)))
        for report in ("", "{}", '{"entries":[]}'):
            self.assertTrue(social.scheduled(report))

    def test_green_hurl_with_late_push_is_red(self):
        lab = labs.find("social/07")
        self.shell.on("15-setup.hurl", err="Executed requests: 5\n")
        self.shell.on("15-scheduled.hurl", out=self.report(delivered="16"), err="Executed requests: 19\n")
        result = testing.run_step(lab, lab.steps[-1], "run", [])
        self.assertTrue(self.shell.ran("--json"))
        self.assertFalse(result.passed)
        self.assertIn("push", result.output)
        self.assertEqual(result.requests, 24)
