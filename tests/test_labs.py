"""lab.yaml: what is read, what is refused, and that the real labs are in order"""
from support import RunnerCase, config

from runner import labs
from runner.commands import lab as lab_commands
from runner.labs import Group, LabError, Step

LAB = """# a comment
title: T

steps:
  - id: a
    title: A
    goal: {goal}
    tests: {tests}
    seed: x.json y.json
"""


class Parse(RunnerCase):
    def parse(self, goal="plain", tests="10-a"):
        return labs.parse(LAB.format(goal=goal, tests=tests), "lab.yaml")

    def test_fields(self):
        description = self.parse(goal='"One: two"', tests='"[race/*] 24-check"')
        self.assertEqual(description.fields, {"title": "T", "steps": ""})
        self.assertEqual(description.steps, [Step("a", "A", "One: two", "[race/*] 24-check", ("x.json", "y.json"))])

    def test_values_that_yaml_reads_in_another_way(self):
        for value in ("One: two", "[race/*] x", "@load", "a #b", '"a "b" c"', "'a'", "- a", "ends with:", '"a" b'):
            with self.subTest(value), self.assertRaisesRegex(LabError, "lab.yaml:7"):
                self.parse(goal=value)

    def test_mistakes_name_the_line(self):
        for text, message in (("titel: T", "lab.yaml:1: unknown field `titel`"), ("title: A\ntitle: B", ":2: `title` is there twice"),
                              ("title: A\n   id: b", ":2: wrong indentation"), ("what is this", ":1: cannot read"),
                              ("steps:\n  - id: a\n    title: A", "step a has no goal, tests")):
            with self.subTest(text), self.assertRaisesRegex(LabError, message):
                labs.parse(text, "lab.yaml")


class Groups(RunnerCase):
    def groups(self, tests):
        folder = self.poly / "stage1"
        (folder / "race").mkdir(parents=True, exist_ok=True)
        for name in ("a", "b", "c", "race/1", "race/2"):
            (folder / f"{name}.hurl").touch()
        return [(group.kind, [str(f.relative_to(folder))[:-5] for f in group.files])
                for group in Step("s", "S", "g", tests).groups(folder)]

    def test_order(self):
        self.assertEqual(self.groups("a [race/*] b c @crash a @load"), [
            (Group.SEQUENCE, ["a"]), (Group.RACE, ["race/1", "race/2"]), (Group.SEQUENCE, ["b", "c"]),
            (Group.CRASH, []), (Group.SEQUENCE, ["a"]), (Group.LOAD, [])])

    def test_mistakes(self):
        for tests, message in (("[a", "do not match"), ("a]", "do not match"), ("[[a]]", "do not match"), ("nope", "there is no"), ("", "no tests")):
            with self.subTest(tests), self.assertRaisesRegex(LabError, message):
                self.groups(tests)


class RealLabs(RunnerCase):
    def test_lint(self):
        for lab in labs.all_labs():
            with self.subTest(lab.id):
                self.assertEqual(list(lab_commands.problems_of(lab)), [])

    def test_lint_finds_a_forgotten_test(self):
        import shutil
        shutil.copytree(config.TRACKS / "social" / "04-likes", self.poly / "social" / "04-likes")
        (self.poly / "social/04-likes/tests/stage1/99-new.hurl").touch()
        self.assertEqual(list(lab_commands.problems_of(labs.Lab(self.poly / "social/04-likes"))), ["99-new.hurl is not in any step of lab.yaml"])

    def test_a_lab_without_steps(self):
        folder = self.poly / "social" / "01-empty"
        folder.mkdir(parents=True)
        for text in ("title: T\n", "title: T\nsteps:\n"):
            (folder / "lab.yaml").write_text(text)
            with self.subTest(text), self.assertRaisesRegex(LabError, "no steps"):
                _ = labs.Lab(folder).steps
            self.assertTrue(any("no steps" in problem for problem in lab_commands.problems_of(labs.Lab(folder))))

    def test_find(self):
        for text in ("social/04-likes", "social/04", "04-likes", "social/04-likes/"):
            self.assertEqual(labs.find(text).id, "social/04-likes")
        for text, message in (("nope", "not found"), ("", "not found"), ("social", "ambiguous")):
            with self.assertRaisesRegex(labs.PolyError, message):
                labs.find(text)

    def test_hints_go_on_from_the_last_one(self):
        for _ in range(2):
            lab_commands.hint("incidents/01")
        self.assertIn("hint 1 of", self.printed())
        self.assertIn("hint 2 of", self.printed())
