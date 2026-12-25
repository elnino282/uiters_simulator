"""tests/mutations.json still fits the game (each old text is in its file exactly once, each suite is in suites.txt), and
tools/mutation_check.py gives the right verdict and leaves the project as it was. A small stand-in program plays Godot.

    python -m unittest discover -s tests -p test_mutation_check.py -v
"""
from __future__ import annotations

import contextlib
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

import mutation_check as check  # noqa: E402

RULE = "func wins(points: int) -> bool:\n\treturn points >= 10\n\n\nfunc label() -> String:\n\treturn \"ten\"\n"
# What a suite of the stand-in project prints depends on the script it finds in its --path, as a real suite's does.
STAND_IN = """#!{python}
import pathlib, subprocess, sys, time
args = sys.argv[1:]
rule = (pathlib.Path(args[args.index("--path") + 1]) / "scripts/rule.gd").read_text()
suite = args[-1]
if "not gdscript" in rule:
    print("SCRIPT ERROR: Parse Error: Unexpected token"); sys.exit(1)
if "blind_test" in suite:
    print("BLIND_TEST: 3 checks, 0 failures"); sys.exit(0)
if "for_ever" in rule:
    # In a group of its own, as a program that Godot starts with OS.create_process.
    child = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(60)"], start_new_session=True)
    pathlib.Path(__file__).with_name("child.pid").write_text(str(child.pid))
    time.sleep(60)
if "crash" in rule:
    sys.exit(134)
if "null" in rule:
    print("SCRIPT ERROR: Invalid call on null\\nRULE_TEST: 1 checks, 0 failures"); sys.exit(0)
if "quiet" in rule:
    sys.exit(0)
if "red_test" in suite or "points >= 10" not in rule:
    print("ERROR: FAIL: ten points win\\nRULE_TEST: 3 checks, 1 failures"); sys.exit(1)
print("RULE_TEST: 3 checks, 0 failures")
"""


def mutation(id: str, new: str, old: str = "points >= 10", suites: tuple[str, ...] = ("rule_test",)) -> dict:
    return {"id": id, "file": "game/scripts/rule.gd", "old": old, "new": new, "why": "someone loses", "suites": list(suites)}


class RealList(unittest.TestCase):
    def test_every_mutation_applies_exactly_once(self) -> None:
        mutations = check.read_mutations(check.MUTATIONS)
        self.assertTrue(mutations)
        for each in mutations:
            with self.subTest(each["id"]):
                self.assertRegex(each["file"], r"^game/scripts/.+\.gd$")
                self.assertIsNotNone(check.mutated((ROOT / each["file"]).read_bytes(), each),
                                     f"the old text is not in {each['file']} exactly once: update tests/mutations.json")

    def test_every_suite_is_in_the_list(self) -> None:
        known = check.suite_arguments(check.SUITES)
        for each in check.read_mutations(check.MUTATIONS):
            with self.subTest(each["id"]):
                self.assertEqual([name for name in each["suites"] if name not in known], [], "not in suites.txt")


class Verdicts(unittest.TestCase):
    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.rule = self.root / "game/scripts/rule.gd"
        self.rule.parent.mkdir(parents=True)
        self.rule.write_text(RULE, encoding="utf-8")
        suites = self.root / "game/tests/suites.txt"
        suites.parent.mkdir()
        suites.write_text("import | 1 | --editor --quit | Import\n" + "".join(
            f"suite | 1 | --script res://tests/{name}.gd | {name}\n" for name in ("rule_test", "blind_test", "red_test")),
            encoding="utf-8")
        self.godot = self.root / "godot"
        self.godot.write_text(STAND_IN.format(python=sys.executable), encoding="utf-8")
        self.godot.chmod(0o755)
        for name, value in {"ROOT": self.root, "SUITES": suites, "MUTATIONS": self.root / "mutations.json"}.items():
            patch = mock.patch.object(check, name, value)
            patch.start()
            self.addCleanup(patch.stop)

    def run_tool(self, mutations: list[dict], *args: str) -> tuple[int, dict[str, dict], str]:
        """(exit code, id → its check in the report, output)."""
        check.MUTATIONS.write_text(json.dumps({"mutations": mutations}), encoding="utf-8")
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            code = check.main(["--godot", str(self.godot), "--report-dir", str(self.root / "report"), *args])
        layer = json.loads((self.root / "report/mutation.json").read_text(encoding="utf-8"))
        self.assertEqual(self.rule.read_text(encoding="utf-8"), RULE, "the project itself is never changed")
        return code, {each["name"]: each for each in layer["checks"]}, output.getvalue()

    def test_a_noticed_bug_is_killed(self) -> None:
        code, checks, output = self.run_tool([mutation("off-by-one", "points > 10")])
        self.assertEqual((code, checks["off-by-one"]["status"]), (0, "passed"))
        self.assertIn("killed: rule_test: ten points win", checks["off-by-one"]["note"])
        self.assertIn("== 1 mutations", output)

    def test_every_way_a_suite_goes_red_kills(self) -> None:
        for new, note in (("crash", "exit 134"), ("null", "SCRIPT ERROR: Invalid call"), ("quiet", "no summary line")):
            with self.subTest(new):
                code, checks, _output = self.run_tool([mutation("m", new)])
                self.assertEqual((code, checks["m"]["status"]), (0, "passed"))
                self.assertIn(note, checks["m"]["note"])

    def test_a_suite_that_hangs_is_stopped_and_kills(self) -> None:
        code, checks, _output = self.run_tool([mutation("m", "for_ever")], "--timeout", "5")
        self.assertEqual((code, checks["m"]["status"]), (0, "passed"))
        self.assertIn("no end after 5 s", checks["m"]["note"])
        self.assertLess(checks["m"]["seconds"], 30)
        pid = (self.root / "child.pid").read_text(encoding="utf-8")
        state = subprocess.run(["ps", "-o", "stat=", "-p", pid], capture_output=True, text=True).stdout.strip()
        self.assertTrue(not state or state.startswith("Z"), "what the suite started ends with it")

    def test_an_unnoticed_bug_survives_and_fails_the_run(self) -> None:
        code, checks, _output = self.run_tool([mutation("m", "points > 10", suites=("blind_test",))])
        self.assertEqual((code, checks["m"]["status"]), (1, "failed"))
        self.assertIn("survived: blind_test stayed green", checks["m"]["note"])
        self.assertIn("BLIND_TEST", (self.root / "report" / checks["m"]["log"]).read_text(encoding="utf-8"))

    def test_one_of_the_named_suites_is_enough(self) -> None:
        code, checks, _output = self.run_tool([mutation("m", "points > 10", suites=("blind_test", "rule_test"))])
        self.assertEqual((code, checks["m"]["status"]), (0, "passed"))

    def test_the_bug_is_taken_out_before_the_next_one(self) -> None:
        code, checks, _output = self.run_tool([mutation("first", "points > 10"),
                                               mutation("second", '"zehn"', old='"ten"')])
        self.assertEqual((code, checks["first"]["status"], checks["second"]["status"]), (1, "passed", "failed"))

    def test_a_text_that_is_gone_or_there_twice_is_an_error(self) -> None:
        code, checks, _output = self.run_tool([mutation("gone", "x", old="points >= 11"), mutation("twice", "x", old="return")])
        self.assertEqual((code, checks["gone"]["status"], checks["twice"]["status"]), (1, "error", "error"))
        self.assertIn("stale", checks["gone"]["note"])
        self.assertIn("2 times", checks["twice"]["note"])

    def test_a_bug_that_does_not_compile_proves_nothing(self) -> None:
        code, checks, _output = self.run_tool([mutation("m", "not gdscript")])
        self.assertEqual((code, checks["m"]["status"]), (1, "error"))
        self.assertIn("broken", checks["m"]["note"])

    def test_a_suite_that_is_already_red_proves_nothing(self) -> None:
        code, checks, _output = self.run_tool([mutation("m", "points > 10", suites=("red_test",))])
        self.assertEqual((code, checks["m"]["status"]), (1, "error"))
        self.assertIn("no baseline: red_test: ten points win", checks["m"]["note"])

    def test_only_and_jobs(self) -> None:
        mutations = [mutation(f"shot-{index}", "points > 10") for index in range(4)] + [mutation("other", "crash")]
        code, checks, _output = self.run_tool(mutations, "--only", "SHOT", "--only", "nothing", "--jobs", "3")
        self.assertEqual((code, sorted(checks)), (0, ["shot-0", "shot-1", "shot-2", "shot-3"]))

    def test_mistakes_in_the_call_or_the_list_stop_it(self) -> None:
        for mutations, args in (([mutation("m", "x")], ["--only", "zzz"]), ([mutation("m", "x", suites=("no_test",))], []),
                                ([mutation("m", "points >= 10")], []), ([mutation("m", "x"), mutation("m", "y")], []),
                                ([mutation("m", "x") | {"why": ""}], [])):
            with self.subTest(mutations=mutations, args=args), contextlib.redirect_stderr(io.StringIO()), \
                    self.assertRaises(SystemExit) as stop:
                self.run_tool(mutations, *args)
            self.assertNotIn(stop.exception.code, (0, None))


if __name__ == "__main__":
    unittest.main()
