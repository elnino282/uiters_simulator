"""tools/run_godot_suites.py: what makes a check pass or fail, with a stub in place of Godot that prints canned output, the
counts file, --only, --repeat, --rerun-failed and the report. Also that suites.txt lists every suite and only
files that exist. (The shards and the workers are in test_ci_tools.py.)

    python -m unittest discover -s tests -p test_godot_runner.py -v
"""
from __future__ import annotations

import atexit
import contextlib
import io
import json
from pathlib import Path
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
sys.path.insert(0, str(ROOT / "tools"))

import run_godot_suites as suites  # noqa: E402

# Answers with $STUB_ANSWERS/<script>.<run>, or the last run there is; the first line is what it does at the end. It writes
# down its arguments, its home folder and whether an earlier run left something there.
STUB = """#!{python}
import os, re, subprocess, sys, time
from pathlib import Path
here = Path(os.environ["STUB_ANSWERS"])
line = " ".join(sys.argv[1:])
found = re.search(r"res://\\S*?([^/\\s]+)\\.gd", line)
name = "import" if "--editor" in line else found[1] if found else "smoke"
home = Path(os.environ["HOME"])
with open(here / "calls.log", "a") as log:
    log.write(f"{{name}}|{{line}}|{{home}}|{{(home / 'used').exists()}}\\n")
if home != here:
    (home / "used").touch()
run = sum(call.startswith(name + "|") for call in (here / "calls.log").read_text().splitlines())
answers = sorted(here.glob(f"{{name}}.*"), key=lambda p: int(p.suffix[1:]))
end, _, text = answers[min(run, len(answers)) - 1].read_text(encoding="utf-8").partition("\\n")
print("Godot Engine v4.7.2.stable.official\\n\\n" + text, flush=True)
if end == "abort":
    os.abort()
if end in ("hang", "leave"):
    # In a group of its own, as a program that Godot starts with OS.create_process.
    child = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(60)"], start_new_session=True)
    (here / "child.pid").write_text(str(child.pid))
    time.sleep(60 if end == "hang" else 0)
    end = "0"
sys.exit(int(end))
"""
NO_SCRIPT = "ERROR: Failed loading resource: res://tests/a_test.gd.\nERROR: Can't load script: res://tests/a_test.gd\n"
SCRIPT_ERROR = "SCRIPT ERROR: Invalid access to property or key 'x' on a base object of type 'Nil'.\n   at: run_tests (res://a.gd:9)\n"
LEAKS = ("WARNING: 1271 ObjectDB instances were leaked at exit (run with `--verbose` for details).\n"
         "ERROR: 220 resources still in use at exit (run with --verbose for details).\n")


STUB_FOLDER = tempfile.TemporaryDirectory()
atexit.register(STUB_FOLDER.cleanup)  # not addModuleCleanup: at import it belongs to whichever module runs first
## One file for all tests: macOS checks a new executable for half a second when it first runs.
GODOT = Path(STUB_FOLDER.name) / "godot"
GODOT.write_text(STUB.format(python=sys.executable), encoding="utf-8")
GODOT.chmod(0o755)


def end_process(pid: int) -> None:
    with contextlib.suppress(ProcessLookupError):
        os.kill(pid, signal.SIGKILL)


class Runner(unittest.TestCase):
    """The runner on a project of its own, with suites.txt, suite_counts.json and the stub's answers of the test."""

    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name).resolve()
        self.report_dir = self.root / "report"
        (self.root / "game/tests").mkdir(parents=True)
        self.list = self.root / "game/tests/suites.txt"
        self.counts = self.root / "game/tests/suite_counts.json"
        self.answers = self.root / "answers"
        self.answers.mkdir()
        self.answer("import", "")
        for name, value in {"ROOT": self.root, "LIST": self.list, "COUNTS": self.counts, "ON_CI": False}.items():
            patch = mock.patch.object(suites, name, value)
            patch.start()
            self.addCleanup(patch.stop)
        patch = mock.patch.dict("os.environ", {"HOME": str(self.answers), "STUB_ANSWERS": str(self.answers)})
        patch.start()
        self.addCleanup(patch.stop)

    def answer(self, name: str, text: str, end: int | str = 0, run: int = 1) -> None:
        (self.answers / f"{name}.{run}").write_text(f"{end}\n{text}", encoding="utf-8")

    def steps(self, *lines: str) -> None:
        self.list.write_text("\n".join(["import | 1 | --editor --quit | Import", *lines]) + "\n", encoding="utf-8")

    def suites(self, *names: str) -> None:
        self.steps(*(f"suite | 1 | --script res://tests/{name}_test.gd | Suite {name}" for name in names))

    def write_counts(self, counts: dict[str, int], varies: dict[str, str] | None = None) -> None:
        self.counts.write_text(json.dumps({"varies": varies or {}, "counts": counts}), encoding="utf-8")

    def run_it(self, *args: str) -> int:
        """The exit code; the output is in self.out and the report's checks, by label, in self.checks."""
        out, err = io.StringIO(), io.StringIO()
        argv = ["run_godot_suites.py", "--godot", str(GODOT), "--report-dir", str(self.report_dir), *args]
        with mock.patch.object(sys, "argv", argv), contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = suites.main()
        self.out = out.getvalue() + err.getvalue()
        reports = sorted(self.report_dir.glob("*.json"))
        self.layer = json.loads(reports[0].read_text(encoding="utf-8")) if reports else {"checks": []}
        self.checks = {each["name"]: each for each in self.layer["checks"]}
        return code

    def child_lives(self) -> bool:
        """Whether the program that the stub started still runs; it does not outlive the test."""
        pid = int((self.answers / "child.pid").read_text(encoding="utf-8"))
        self.addCleanup(end_process, pid)
        for _ in range(20):
            state = subprocess.run(["ps", "-o", "stat=", "-p", str(pid)], capture_output=True, text=True).stdout.strip()
            if not state or state.startswith("Z"):
                return False
            time.sleep(0.1)
        return True

    def calls(self) -> list[list[str]]:
        return [line.split("|") for line in (self.answers / "calls.log").read_text(encoding="utf-8").splitlines()]


class VerdictTest(Runner):
    def verdict(self, line: str, name: str, text: str, end: int | str = 0, *args: str) -> dict:
        """The report's entry of one step whose Godot prints `text`; the exit code must agree with it."""
        self.answer(name, text, end)
        self.steps(line)
        code = self.run_it(*args)
        entry = self.layer["checks"][-1]
        self.assertEqual(code, 0 if entry["status"] == "passed" else 1, self.out)
        return entry

    def suite(self, text: str, end: int | str = 0, *args: str) -> dict:
        return self.verdict("suite | 1 | --script res://tests/a_test.gd | A", "a_test", text, end, *args)

    def check(self, text: str, end: int | str = 0, expect: str = " | A: no changes") -> dict:
        return self.verdict(f"check | 1 | --script res://tools/a.gd | A{expect}", "a", text, end)

    def test_a_good_suite_passes(self) -> None:
        self.write_counts({"a_test.gd": 5})
        entry = self.suite("A_TEST: 5 checks, 0 failures\n")
        self.assertEqual((entry["status"], entry["note"], entry["checks"], entry["failures"]),
                         ("passed", "5 checks, 0 failures", 5, 0))

    def test_a_suite_that_fails(self) -> None:
        self.write_counts({"a_test.gd": 5})
        good = "A_TEST: 5 checks, 0 failures\n"
        rows = {
            "a failed check": ("ERROR: FAIL: x\nA_TEST: 5 checks, 1 failures\n", 1, "failures in the summary"),
            "failures, but exit 0": ("A_TEST: 5 checks, 1 failures\n", 0, "failures in the summary"),
            "exit 1 without a failure": (good, 1, "exit 1"),
            "a crash after the summary": (good, "abort", "exit -6"),
            "a script error in an awaited function": (SCRIPT_ERROR + good, 0, "1 SCRIPT ERROR"),
            "a check that fails after the summary": (good + "ERROR: FAIL: late\n", 0, "the summary does not count"),
            "a missing script": (NO_SCRIPT, 0, "Can't load script"),
            "a script that loads another that is broken": ('ERROR: Failed to load script "res://b.gd" with error "Parse error".\n' + good, 0,
                                                            "Failed to load script"),
            "no summary": ("", 0, "no summary line"),
            "no check": ("A_TEST: 0 checks, 0 failures\n", 0, "it checked nothing"),
            "an early return": ("A_TEST: 4 checks, 0 failures\n", 0, "only 4 of the 5 checks"),
        }
        for name, (text, end, note) in rows.items():
            with self.subTest(name):
                entry = self.suite(text, end)
                self.assertEqual(entry["status"], "failed")
                self.assertIn(note, entry["note"])

    def test_a_hang_ends(self) -> None:
        # Long enough for the stub to start on a busy machine, far below its minute.
        entry = self.suite("so far\n", "hang", "--timeout", "3")
        self.assertEqual((entry["status"], "exit 124" in entry["note"]), ("failed", True), entry)
        self.assertIn("so far", (self.report_dir / entry["log"]).read_text(encoding="utf-8"), "what it printed before is kept")
        self.assertFalse(self.child_lives(), "what Godot started ends with it")

    def test_a_program_that_a_suite_leaves_behind_fails_it(self) -> None:
        entry = self.suite("A_TEST: 5 checks, 0 failures\n", "leave", "--timeout", "3")
        self.assertEqual(entry["status"], "failed", "the suite ended well, but not everything it started")
        self.assertIn("a program that it started had its output open", (self.report_dir / entry["log"]).read_text(encoding="utf-8"))
        self.assertTrue(self.child_lives())

    def test_errors_and_leaks_are_measured(self) -> None:
        """They fail nothing here: most are what a suite provokes on purpose."""
        entry = self.suite("ERROR: SQL error: test\nUSER ERROR: x\nA_TEST: 5 checks, 0 failures\n" + LEAKS)
        self.assertEqual((entry["status"], entry["metrics"]), ("passed", {"objectdb_leaked": 1271, "error_lines": 2}))
        self.assertEqual(self.suite("A_TEST: 5 checks, 0 failures\n")["metrics"], {"objectdb_leaked": 0, "error_lines": 0})

    def test_known_bugs_are_listed(self) -> None:
        entry = self.suite("KNOWN BUG TB-07: x\nKNOWN BUG TB-03: y\nA_TEST: 5 checks, 0 failures\n")
        self.assertEqual((entry["status"], entry["known_bugs"]), ("passed", ["TB-03", "TB-07"]))
        self.assertIn("KNOWN BUG TB-07: x  [A]", self.out)
        self.assertIn("== 2 known bugs", self.out)

    def test_a_check_must_print_its_line(self) -> None:
        self.assertEqual(self.check("A: no changes; left untouched.\n")["status"], "passed")
        rows = {
            "it does nothing": ("", 0, "did not print `A: no changes`"),
            "it says something else": ("A: 3 changes\n", 0, "did not print"),
            "a missing script": (NO_SCRIPT, 0, "Can't load script"),
            "it fails after its line": ("A: no changes\n", 1, "exit 1"),
        }
        for name, (text, end, note) in rows.items():
            with self.subTest(name):
                entry = self.check(text, end)
                self.assertEqual(entry["status"], "failed")
                self.assertIn(note, entry["note"])

    def test_a_check_without_a_line_to_expect_fails(self) -> None:
        self.assertIn("fifth column", self.check("anything\n", expect="")["note"])

    def test_a_failed_asset_fails_the_import(self) -> None:
        art = self.root / "game/art"
        for folder, valid in (("ok", "true"), (".godot", "false"), ("source", "false")):
            (art / folder).mkdir(parents=True)
            (art / folder / "a.png.import").write_text(f"[remap]\n\nimporter=\"texture\"\nvalid={valid}\n", encoding="utf-8")
        (art / "source/.gdignore").touch()
        self.suites("a")
        self.answer("a_test", "A_TEST: 5 checks, 0 failures\n")
        self.assertEqual(self.run_it(), 0, "folders that Godot does not import do not count")
        (art / "bad.png.import").write_text("[remap]\n\nimporter=\"texture\"\nvalid=false\n", encoding="utf-8")
        self.assertEqual(self.run_it(), 1)
        self.assertIn("1 assets did not import: art/bad.png", self.checks["Import"]["note"])
        self.assertNotIn("Suite a", self.checks, "nothing runs after a failed import")

    def test_the_reason_is_shown_above_a_long_log(self) -> None:
        noise = "WARNING: leaked\n" * 1000
        self.suite("ERROR: FAIL: The ball is in\n" + noise + "A_TEST: 5 checks, 1 failures\n" + noise, 1)
        self.assertIn("FAIL: The ball is in", self.out)
        self.assertLess(len(self.out), 3 * suites.LOG_TAIL, "the log itself is cut")
        whole = (self.report_dir / self.checks["A"]["log"]).read_text(encoding="utf-8")
        self.assertEqual(whole.count("leaked"), 2000, "but not in the report")


class CountsTest(Runner):
    def test_more_checks_and_a_new_suite_pass_with_a_note(self) -> None:
        self.suites("a", "b")
        self.answer("a_test", "A_TEST: 7 checks, 0 failures\n")
        self.answer("b_test", "B_TEST: 2 checks, 0 failures\n")
        self.write_counts({"a_test.gd": 5})
        self.assertEqual(self.run_it(), 0, self.out)
        self.assertIn("2 more than suite_counts.json", self.checks["Suite a"]["note"])
        self.assertIn("not in suite_counts.json", self.checks["Suite b"]["note"])

    def test_update_counts(self) -> None:
        self.suites("a", "b", "c", "d")
        for name, count, end in (("a", 3, 0), ("b", 9, 0), ("c", 1, 1), ("d", 4, 0)):
            self.answer(f"{name}_test", f"{name.upper()}_TEST: {count} checks, {end} failures\n", end)
        old = {"a_test.gd": 5, "b_test.gd": 8, "c_test.gd": 6, "gone_test.gd": 1}
        self.write_counts(old, {"b_test.gd": "why"})
        self.assertEqual(self.run_it("--update-counts", "--only", "Suite a"), 0, "a drop is what it writes, no failure")
        self.assertEqual(json.loads(self.counts.read_text(encoding="utf-8"))["counts"],
                         {"a_test.gd": 3, "b_test.gd": 8, "c_test.gd": 6}, "the suites that did not run keep theirs")
        self.assertEqual(self.run_it("--update-counts"), 1)
        self.assertEqual(json.loads(self.counts.read_text(encoding="utf-8")), {"varies": {"b_test.gd": "why"}, "counts": {
            "a_test.gd": 3, "b_test.gd": 8, "c_test.gd": 6, "d_test.gd": 4}}, "a failed suite and a minimum stay")


class OptionsTest(Runner):
    def setUp(self) -> None:
        super().setUp()
        self.suites("a", "b")
        self.answer("a_test", "A_TEST: 5 checks, 0 failures\n")
        self.answer("b_test", "B_TEST: 5 checks, 0 failures\n")

    def test_only(self) -> None:
        self.assertEqual(self.run_it("--only", "suite A"), 0)
        self.assertEqual(list(self.checks), ["Import", "Suite a"])

    def test_only_with_no_match_is_an_error(self) -> None:
        for args in (["--only", "zzz"], ["--only", "suite a", "--only", "zzz"], ["--only", "zzz", "--list"]):
            self.assertEqual(self.run_it(*args), 2, args)
            self.assertIn("--only zzz matches no check", self.out)
        self.assertFalse((self.answers / "calls.log").exists(), "nothing ran")

    def test_every_suite_has_an_empty_home(self) -> None:
        self.assertEqual(self.run_it("--repeat", "2"), 0)
        homes = {name: [call[2:] for call in self.calls() if call[0] == name] for name in ("import", "a_test", "b_test")}
        self.assertEqual(homes["import"], [[str(self.answers), "False"]], "the import keeps the caller's")
        self.assertEqual([used for _home, used in homes["a_test"] + homes["b_test"]], ["False"] * 4)
        self.assertNotIn(str(self.answers), [home for home, _used in homes["a_test"]])
        self.assertFalse(any(Path(home).exists() for home, _used in homes["a_test"]), "and it is removed")

    def fail_then_pass(self) -> None:
        self.answer("a_test", "ERROR: FAIL: x\nA_TEST: 5 checks, 1 failures\n", 1)
        self.answer("a_test", "A_TEST: 5 checks, 0 failures\n", 0, run=2)

    def test_a_suite_that_passes_when_rerun_is_flaky(self) -> None:
        self.fail_then_pass()
        self.assertEqual(self.run_it("--rerun-failed"), 1, "flaky is not passed")
        entry = self.checks["Suite a"]
        self.assertEqual(entry["status"], "flaky")
        self.assertIn("1 of 2 runs failed", entry["note"])
        self.assertIn("FAIL: x", (self.report_dir / entry["log"]).read_text(encoding="utf-8"), "the log of the failed run")
        self.assertTrue((self.report_dir / entry["log"].replace(".log", "-run2.log")).is_file())
        self.assertIn("FLAKY: Suite a", self.out)
        self.assertEqual([call[0] for call in self.calls()], ["import", "a_test", "a_test", "b_test"], "only the failed one again")

    def test_a_suite_that_fails_twice_failed(self) -> None:
        self.answer("a_test", "A_TEST: 5 checks, 1 failures\n", 1)
        self.assertEqual(self.run_it("--rerun-failed"), 1)
        self.assertEqual((self.checks["Suite a"]["status"], len(self.calls())), ("failed", 4))

    def test_a_hang_is_not_run_again(self) -> None:
        self.answer("a_test", "", "hang")
        self.answer("a_test", "A_TEST: 5 checks, 0 failures\n", 0, run=2)
        self.assertEqual(self.run_it("--rerun-failed", "--timeout", "3"), 1)
        self.assertEqual(self.checks["Suite a"]["status"], "failed")
        self.assertEqual([call[0] for call in self.calls()], ["import", "a_test", "b_test"])

    def test_a_stopped_run_keeps_what_it_knows_and_leaves_nothing(self) -> None:
        self.answer("b_test", "", "hang")
        shutil.copytree(ROOT / "tools", self.root / "tools", ignore=lambda _folder, names: [n for n in names if not n.endswith(".py")])
        for jobs in ("1", "2"):
            with self.subTest(jobs=jobs):
                (self.answers / "child.pid").unlink(missing_ok=True)
                shutil.rmtree(self.report_dir, ignore_errors=True)
                runner = subprocess.Popen([sys.executable, str(self.root / "tools/run_godot_suites.py"), "--godot", str(GODOT), "--jobs", jobs,
                                           "--report-dir", str(self.report_dir)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                self.addCleanup(runner.kill)

                def known() -> dict[str, str]:
                    path = self.report_dir / "godot.json"
                    return {each["name"]: each["status"] for each in json.loads(path.read_text(encoding="utf-8"))["checks"]} if path.is_file() else {}
                until = time.monotonic() + 30
                while time.monotonic() < until and not ((self.answers / "child.pid").is_file() and known().get("Suite a") == "passed"):
                    time.sleep(0.05)
                runner.send_signal(signal.SIGTERM)
                self.assertEqual(runner.wait(20), 143)
                self.assertEqual(known(), {"Import": "passed", "Suite a": "passed", "Suite b": "error"}, "never green")
                self.assertFalse(self.child_lives())

    def test_without_rerun_a_failure_is_a_failure(self) -> None:
        self.fail_then_pass()
        self.assertEqual(self.run_it(), 1)
        self.assertEqual((self.checks["Suite a"]["status"], len(self.calls())), ("failed", 3))

    def test_repeat(self) -> None:
        self.answer("a_test", "A_TEST: 5 checks, 0 failures\n")
        self.answer("a_test", "A_TEST: 5 checks, 1 failures\n", 1, run=2)
        self.answer("a_test", "A_TEST: 5 checks, 0 failures\n", 0, run=3)
        self.assertEqual(self.run_it("--repeat", "4", "--jobs", "2"), 1)
        self.assertEqual(self.checks["Suite a"]["status"], "flaky")
        self.assertIn("1 of 4 runs failed", self.checks["Suite a"]["note"])
        self.assertEqual(self.checks["Suite b"]["status"], "passed")
        self.assertEqual(sorted(call[0] for call in self.calls()), ["a_test"] * 4 + ["b_test"] * 4 + ["import"])

    def test_the_report_of_a_shard(self) -> None:
        self.assertEqual(self.run_it("--shard", "2/2"), 0)
        self.assertEqual([p.name for p in self.report_dir.glob("*.json")], ["godot-2of2.json"])
        self.assertEqual((self.layer["layer"], list(self.checks)), ("godot-2of2", ["Import", "Suite b"]))
        self.assertEqual(self.checks["Suite b"]["log"], "godot/003-b-test.log", "numbered as in suites.txt: shards share a folder")


class ListTest(unittest.TestCase):
    """The repository's own suites.txt and suite_counts.json."""

    STEPS = suites.read_steps()

    def test_every_suite_is_listed_once(self) -> None:
        listed = [s.script() for s in self.STEPS if s.kind == "suite"]
        files = {p.name for p in (GAME / "tests").glob("*_test.gd")}
        self.assertEqual(files - set(listed), set(), "add these to game/tests/suites.txt: nothing runs them")
        self.assertEqual([name for name in listed if listed.count(name) > 1 or name not in files], [])

    def test_the_list_prints_on_windows(self) -> None:
        """A pipe there is cp1252, which has no Vietnamese."""
        done = subprocess.run([sys.executable, str(ROOT / "tools/run_godot_suites.py"), "--list", "--jobs", "4"], capture_output=True,
                              env=os.environ | {"PYTHONIOENCODING": "cp1252"})
        self.assertEqual(done.returncode, 0, done.stderr.decode("utf-8", "replace"))
        lines = done.stdout.decode("utf-8").splitlines()
        self.assertIn(self.STEPS[-1].label, lines[-2])
        self.assertRegex(lines[-1], rf"^{len(self.STEPS)} checks, about \d+s with --jobs 4$")

    def test_every_script_exists(self) -> None:
        scripts = [path for s in self.STEPS for path in re.findall(r"res://(\S+)", s.args)]
        self.assertGreater(len(scripts), 0)
        self.assertEqual([path for path in scripts if not (GAME / path).is_file()], [])

    def test_every_check_says_what_it_prints(self) -> None:
        self.assertEqual([s.label for s in self.STEPS if s.kind == "check" and not s.expect], [])

    def test_the_suites_use_the_shared_harness(self) -> None:
        own = [p.name for p in (GAME / "tests").glob("*_test.gd")
               if re.search(r"^extends SceneTree\b", p.read_text(encoding="utf-8"), re.M)]
        self.assertEqual(own, [], "extend SceneTreeTest: only it fails on errors nobody expected")

    def test_the_counts_are_of_listed_suites(self) -> None:
        data = suites.read_counts()
        listed = {s.script() for s in self.STEPS}
        self.assertGreater(len(data["counts"]), 0)
        self.assertEqual([name for name in [*data["counts"], *data["varies"]] if name not in listed], [])
        self.assertEqual([name for name, count in data["counts"].items() if not isinstance(count, int) or count < 1], [])
        self.assertEqual([name for name, why in data["varies"].items() if not why or name not in data["counts"]], [])


if __name__ == "__main__":
    unittest.main()
