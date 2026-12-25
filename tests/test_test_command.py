"""tools/test.py, the one test command: which layers and suites a change needs, that a layer that broke, skipped or said nothing can
never end green, that stopping it leaves nothing running, and that a report folder is only replaced when this tool made it.

    python -B -m unittest tests.test_test_command -v
"""
from __future__ import annotations

import argparse
import contextlib
import io
import json
import os
from pathlib import Path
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
sys.path.insert(0, str(ROOT / "tools"))

import test as command  # noqa: E402  (tools/test.py; the standard library's `test` package is not needed here)
import test_report  # noqa: E402


class PlanTests(unittest.TestCase):
    def test_documentation_needs_nothing(self) -> None:
        self.assertEqual(command.plan_changed(["docs/GDD.md", "README.md", "game/art_source/x/README.md"]), ([], [], []))

    def test_layers_follow_the_changed_files(self) -> None:
        cases = {
            "docs/art/manifests/x.json": ["python"],
            "tools/validate_repo.py": ["python"],
            "tools/discord/lib/a.mjs": ["python", "node"],
            "deploy/build.sh": ["python", "e2e"],
            "deploy/build_outage.py": ["python", "e2e"],
            "deploy/Caddyfile": ["python", "e2e"],
            "deploy/remote/restore.sh": ["python"],
            "tools/music_rights.py": ["python", "e2e"],
            "game/scripts/net/net_server.gd": ["python", "godot", "net", "e2e"],
            "game/scripts/ui/toast.gd": ["python", "godot"],
            "game/web/shell.html": ["python", "godot", "e2e"],
            "game/tests/zz_new_test.gd": ["python", "godot"],
            "tests/net/run.py": ["python", "net"],
            "tests/e2e/package.json": ["python", "e2e"],
            "android/build.sh": ["python"],
            ".claude/skills/verify/SKILL.md": ["python"],
            "docs/GDD.png": [],
            "docs/GDD.md": [],
            "docs/CAMPUS_REFERENCE.md": ["python"],
            "game/data/campus_3d/PROVENANCE.md": ["python"],
            "game/scripts/net/discord_rules.gd": ["python", "node", "godot", "net", "e2e"],
        }
        for file, layers in cases.items():
            with self.subTest(file=file):
                self.assertEqual(command.plan_changed([file])[0], layers)

    def test_the_real_tree_maps_a_script_to_its_suites(self) -> None:
        for file, suite in {"game/scripts/net/server_drl.gd": "tests/drl_test.gd",
                            "game/scripts/net/google_id_token.gd": "tests/auth_test.gd",
                            "game/scripts/minigames/pool/view/pool_hud.gd": "tests/pool_online_test.gd"}.items():
            with self.subTest(file=file):
                self.assertTrue((ROOT / file).is_file(), f"{file} moved: update this test")
                self.assertIn(suite, command.suites_for([file])[0])

    def test_a_fixture_runs_the_suites_that_read_its_folder(self) -> None:
        chosen, uncovered = command.suites_for(["game/tests/fixtures/db/v05.sql"])
        self.assertIn("tests/account_store_test.gd", chosen)
        self.assertEqual(uncovered, [])

    def test_a_script_that_the_list_runs_by_itself(self) -> None:
        self.assertIn("campus_map_cli.gd", command.suites_for(["game/scripts/campus/campus_map_cli.gd"])[0])
        # The smoke test's row expects a text with this name, which --only does not look at.
        shell = command.suites_for(["game/scenes/main/game.tscn"])[0]
        self.assertGreater(len(shell), 5)
        self.assertNotIn("game.tscn", shell)
        for file in ("game/tests/suites.txt", "game/tests/suite_counts.json", "game/tests/net_process/bot.gd"):
            self.assertEqual(command.suites_for([file]), ([], []), "python and net cover these")

    def test_the_fuzz_runs_share_no_round(self) -> None:
        """fuzz_server_test.gd plays the rounds seed, seed + 1, …; the seed of a nightly run is one more than the night before."""
        rounds = [number for seed in (50, 51) for script, options in command.fuzz_cases(seed) if "server" in script
                  for first in [int(re.search(r"--seed (\d+)", options)[1])]
                  for number in range(first, first + int(re.search(r"--rounds (\d+)", options)[1]))]
        self.assertEqual((len(rounds), len(set(rounds))), (2 * command.FUZZ_SEEDS * 120, 2 * command.FUZZ_SEEDS * 120))
        self.assertEqual(command.fuzz_cases(50), command.fuzz_cases(50), "--seed repeats a run")

    def test_paths_the_planner_names_still_exist(self) -> None:
        listed = (ROOT / "game/tests/suites.txt").read_text(encoding="utf-8")
        for text in command.ALWAYS:
            self.assertTrue(text in listed, f"{text} is not in suites.txt")
        for path in ("game/scripts/net", "game/scripts/boot", "game/scripts/main", "game/web", "deploy/build.sh", "tests/net", "tests/e2e",
                     "game/tests/support/probe_server.gd"):
            self.assertTrue((ROOT / path).exists(), path)


class SuiteTests(unittest.TestCase):
    def setUp(self) -> None:
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.suites: list[str] = []
        self._write("game/scripts/shop/till.gd", "class_name Till\nextends RefCounted\n")
        self._write("game/scripts/minigames/darts/view/board.gd", "extends Node\n")
        self._write("game/scripts/shop/lonely.gd", "extends Node\n")
        self._write("game/scripts/odd/orphan.gd", "extends Node\n")
        self._write("game/tests/support/shop_support.gd", "class_name ShopSupport\nvar till: Till\n")
        self._suite("till_test.gd", "var t := Till.new()\n")
        self._suite("helped_test.gd", "var s := ShopSupport.new()\n")
        self._suite("tiller_test.gd", "var t := Tiller.new()\n")
        self._suite("darts_rules_test.gd", "pass\n")
        self._suite("shop_page_test.gd", "pass\n")

    def _write(self, path: str, text: str) -> None:
        file = self.root / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text, encoding="utf-8")

    def _suite(self, name: str, text: str) -> None:
        self._write(f"game/tests/{name}", text)
        self.suites.append(f"tests/{name}")

    def _for(self, *files: str) -> tuple[list[str], list[str]]:
        return command.suites_for(list(files), self.root, self.suites)

    def test_a_class_is_found_as_a_word_and_through_the_helpers(self) -> None:
        self.assertEqual(self._for("game/scripts/shop/till.gd"), (["tests/helped_test.gd", "tests/till_test.gd"], []))

    def test_an_unnamed_file_falls_back_to_its_area(self) -> None:
        self.assertEqual(self._for("game/scripts/minigames/darts/view/board.gd"), (["tests/darts_rules_test.gd"], []))
        self.assertEqual(self._for("game/scripts/shop/lonely.gd"), (["tests/shop_page_test.gd"], []))

    def test_a_file_without_any_suite_is_told(self) -> None:
        self.assertEqual(self._for("game/scripts/odd/orphan.gd"), ([], ["game/scripts/odd/orphan.gd"]))

    def test_a_suite_that_nothing_runs_is_told(self) -> None:
        self._write("game/tests/new_test.gd", "var t := Till.new()\n")
        self.assertEqual(self._for("game/tests/new_test.gd"), ([], ["game/tests/new_test.gd"]))
        self.assertEqual(self._for("game/tests/gone_test.gd"), ([], []))

    def test_a_fixture_without_a_suite_is_told(self) -> None:
        self._write("game/tests/fixtures/a/x.sql", "")
        self.assertEqual(self._for("game/tests/fixtures/a/x.sql"), ([], ["game/tests/fixtures/a/x.sql"]))
        self._suite("reads_test.gd", 'const F := "res://tests/fixtures/a"\n')
        self.assertEqual(self._for("game/tests/fixtures/a/x.sql"), (["tests/reads_test.gd"], []))

    def test_a_changed_or_deleted_file(self) -> None:
        self.assertEqual(self._for("game/tests/till_test.gd"), (["tests/till_test.gd"], []))
        self.assertEqual(self._for("game/scripts/shop/gone.gd"), (["tests/shop_page_test.gd"], []))
        self.assertEqual(self._for("game/scripts/shop/till.gd.uid", "game/art_source/a.gd"), ([], []))


class ChangedFilesTests(unittest.TestCase):
    def test_committed_changed_and_new_files_count(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            def git(*args: str) -> None:
                subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@localhost", "-c", "commit.gpgsign=false", *args],
                               cwd=folder, check=True, capture_output=True)
            git("init", "-q", "-b", "main")
            for name in ("kept", "edited", "moved"):
                (Path(folder) / name).write_text(f"{name}\n" * 5, encoding="utf-8")
            git("add", ".")
            git("commit", "-qm", "base")
            git("switch", "-qc", "work")
            git("mv", "moved", "moved đích")
            git("commit", "-qm", "move")
            (Path(folder) / "edited").write_text("other\n", encoding="utf-8")
            (Path(folder) / "new").write_text("new\n", encoding="utf-8")
            root, command.ROOT = command.ROOT, Path(folder)
            try:
                self.assertEqual(command.changed_files("main"), ["edited", "moved", "moved đích", "new"])
                with self.assertRaises(command.Problem):
                    command.changed_files("no-such-branch")
            finally:
                command.ROOT = root


class VerdictTests(unittest.TestCase):
    def setUp(self) -> None:
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.folder = Path(temp.name) / "report"

    def _new(self, *layers: str, **options: object) -> command.Run:
        args = {"report_dir": str(self.folder), "seed": None, "only": [], "list": False, "godot": "", "jobs": 1, "web_dir": ""} | options
        return command.Run(argparse.Namespace(**args), list(layers), None, False)

    def _finish(self, run: command.Run) -> tuple[int, dict]:
        """The exit code and results.json."""
        with contextlib.redirect_stdout(io.StringIO()) as out:
            code = run.everything()
        self.out = out.getvalue()
        return code, json.loads((self.folder / "results.json").read_text(encoding="utf-8"))

    def _run(self, layer: object) -> tuple[int, dict]:
        """The same, of a run whose only layer, `net`, is this function."""
        run = self._new("net")
        run.net = layer  # type: ignore[method-assign]
        return self._finish(run)

    def _tell(self, status: str, code: int) -> object:
        def layer() -> int:
            test_report.write_layer(self.folder, "net", [test_report.check("one", status)], 1.0)
            return code
        return layer

    def test_green_only_when_the_layer_passed_and_said_so(self) -> None:
        def silent() -> int:
            return 0

        def broken() -> int:
            raise command.Problem("no Godot")

        def empty() -> int:
            test_report.write_layer(self.folder, "net", [], 0.0)
            return 0
        cases = [("passed", self._tell("passed", 0), 0), ("skipped is told, not failed", self._tell("skipped", 0), 0),
                 ("failed", self._tell("failed", 1), 1), ("flaky", self._tell("flaky", 0), 1),
                 ("a failure with exit 0", self._tell("failed", 0), 1), ("exit 1 without a failure", self._tell("passed", 1), 1),
                 ("no report", silent, 1), ("an empty report", empty, 1), ("something is missing", broken, 1)]
        for name, layer, expected in cases:
            with self.subTest(case=name):
                code, results = self._run(layer)
                self.assertEqual((code, results["ok"]), (expected, expected == 0))

    def test_a_missing_tool_ends_only_its_own_layer(self) -> None:
        def missing() -> int:
            raise FileNotFoundError("npx")

        def unreadable() -> int:
            (self.folder / "e2e.json").write_text('{"layer": "e2e", "che', encoding="utf-8")
            raise ValueError("no JSON")
        run = self._new("net", "e2e", "node")
        run.net, run.e2e = missing, unreadable  # type: ignore[method-assign]
        run.node = self._tell("passed", 0)  # type: ignore[method-assign]
        code, results = self._finish(run)
        self.assertEqual((code, results["ok"]), (1, False))
        told = {layer["layer"]: [(each["status"], each["note"]) for each in layer["checks"]] for layer in results["layers"]}
        self.assertEqual(told["net"], [("passed", "")], "the layer after them ran")
        self.assertEqual(told["net-runner"], [("error", "FileNotFoundError('npx')")])
        self.assertEqual(told["e2e-runner"], [("error", "ValueError('no JSON')")])
        self.assertIn("## Tests: FAILED", (self.folder / "summary.md").read_text(encoding="utf-8"))

    def test_only_leaves_out_a_layer_where_nothing_matches(self) -> None:
        def passes(layer: str) -> object:
            def run() -> int:
                test_report.write_layer(self.folder, layer, [test_report.check("one", "passed")], 1.0)
                return 0
            return run
        run = self._new("godot", "net", only=["pool_rules"])
        run.godot, run.net = passes("godot"), passes("net")  # type: ignore[method-assign]
        code, results = self._finish(run)
        told = {layer["layer"]: [(each["status"], each["note"]) for each in layer["checks"]] for layer in results["layers"]}
        self.assertEqual((code, told), (0, {"godot": [("passed", "")], "net": [("skipped", "nothing matches --only pool_rules")]}))
        self.assertIn("Skipped (not tested)", self.out)
        # Each text goes only to the layers that have it.
        run = self._new("godot", "net", "mutation", only=["pool_rules", "raw-websocket"])
        self.assertEqual(run._filter(), [])
        self.assertEqual(run.only | {"e2e": []}, {"godot": ["pool_rules"], "net": ["raw-websocket"], "mutation": ["pool_rules"], "e2e": []})

    def test_only_that_matches_nowhere_is_an_error(self) -> None:
        for listing in (False, True):
            for layers, only in ((("godot",), ["zzznothing"]), (("godot", "net"), ["zzznothing"]), (("godot", "net"), ["pool_rules", "zzznothing"])):
                with self.subTest(layers=layers, only=only, list=listing), self.assertRaises(SystemExit) as stop:
                    self._new(*layers, only=only, list=listing).everything()
                self.assertIn("--only zzznothing matches nothing", str(stop.exception))

    def test_a_list_that_breaks_is_not_no_match(self) -> None:
        broken = subprocess.CompletedProcess([], 1, b"SyntaxError: x\n\nError: No tests found\n")
        nothing = subprocess.CompletedProcess([], 1, b"\nError: No tests found\nListing tests:\n")
        warned = subprocess.CompletedProcess([], 1, b"(node:7) Warning: The 'NO_COLOR' env is ignored.\n(Use `node --trace-warnings ...` to see)\n" + nothing.stdout)
        for done, matches in ((broken, True), (nothing, False), (warned, False)):
            with mock.patch.object(command.subprocess, "run", return_value=done), mock.patch.object(command.Run, "_has_playwright", return_value=True):
                self.assertEqual(self._new("e2e")._matches("e2e", "x"), matches)

    def test_the_list_fails_with_its_runner(self) -> None:
        for code in (0, 2):
            run = self._new("godot", "python", list=True)
            with mock.patch.object(run, "_listing", return_value=[sys.executable, "-c", f"raise SystemExit({code})"]), \
                    contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(run.everything(), code)

    def test_the_browser_tests_use_only_the_release_they_are_given(self) -> None:
        run = self._new("e2e")
        for option, expected in (("", ""), ("built/web", str(Path("built/web").resolve()))):
            run.args.web_dir = option
            with mock.patch.dict(os.environ, {"UITERS_WEB_DIR": "/an/old/release"}), mock.patch.object(command, "run", return_value=0) as started, \
                    mock.patch.object(command, "find_godot", return_value="godot"), mock.patch.object(run, "_has_playwright", return_value=True), \
                    contextlib.redirect_stdout(io.StringIO()) as out:
                run.e2e()
            self.assertEqual(started.call_args.args[1]["UITERS_WEB_DIR"], expected)
            self.assertIn("UITERS_WEB_DIR is ignored", out.getvalue())

    def test_a_skipped_discord_test_is_told_and_fails_on_ci(self) -> None:
        # What Node 22 to 26 print: a describe() that is skipped whole is in no count.
        tap = ("TAP version 13\nok 1 - says SKIP in \\# SKIP its name\n    ok 1 - inner # SKIP no token\n"
               "ok 2 - createRestClient # SKIP @discordjs/rest is not installed\n# tests 3\n# pass 3\n# fail 0\n# skipped 0\n")
        stub = Path(self.folder).parent / "bin/node"
        stub.parent.mkdir()
        stub.write_text(f"#!/bin/sh\ncat <<'END'\n{tap}END\n", encoding="utf-8")
        stub.chmod(0o755)
        for on_ci, expected in (("false", "passed"), ("true", "failed")):
            with self.subTest(ci=on_ci), mock.patch.dict(os.environ, {"PATH": f"{stub.parent}{os.pathsep}{os.environ['PATH']}", "GITHUB_ACTIONS": on_ci}):
                code, results = self._finish(self._new("node"))
                check = results["layers"][0]["checks"][0]
                self.assertEqual((code, check["status"]), (int(expected == "failed"), expected))
                self.assertIn("3 tests, 0 failures, 2 skipped", check["note"])

    def test_it_never_replaces_a_folder_it_did_not_make(self) -> None:
        self.folder.mkdir()
        (self.folder / "thesis.txt").write_text("mine", encoding="utf-8")
        with self.assertRaises(SystemExit):
            self._run(self._tell("passed", 0))
        self.assertTrue((self.folder / "thesis.txt").exists())


class CommandTests(unittest.TestCase):
    """tools/test.py as a program."""

    def test_doctor_reports_a_machine_without_anything(self) -> None:
        with tempfile.TemporaryDirectory() as home:
            env = {"HOME": home, "PATH": home} | {name: os.environ[name] for name in ("SYSTEMROOT",) if name in os.environ}
            done = subprocess.run([sys.executable, str(ROOT / "tools/test.py"), "doctor"], env=env, capture_output=True, encoding="utf-8")
        self.assertEqual((done.returncode, done.stderr), (1, ""), done.stdout)
        self.assertIn("MISS Node 22 or later", done.stdout)
        self.assertIn(sys.executable, done.stdout, "without a .venv the children run in the Python of the command")

    def test_stopping_it_ends_the_runner_and_its_godots(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder).resolve()
            shutil.copytree(ROOT / "tools", root / "tools", ignore=lambda _folder, names: [n for n in names if not n.endswith(".py")])
            (root / "game/tests").mkdir(parents=True)
            (root / "game/tests/suites.txt").write_text("import | 1 | --editor --quit | Import\n", encoding="utf-8")
            godot = root / "godot"
            godot.write_text(f"""#!{sys.executable}
import os, subprocess, sys, time
if "--version" in sys.argv:
    print("4.7.2.stable.official"); sys.exit()
child = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(60)"], start_new_session=True)
with open({str(root / 'pids.new')!r}, "w") as out:
    out.write(f"{{os.getppid()}} {{os.getpid()}} {{child.pid}}")
os.rename({str(root / 'pids.new')!r}, {str(root / 'pids')!r})
time.sleep(60)
""", encoding="utf-8")
            godot.chmod(0o755)
            tool = subprocess.Popen([sys.executable, str(root / "tools/test.py"), "godot", "--godot", str(godot), "--report-dir", str(root / "report")],
                                    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            self.addCleanup(tool.kill)
            until = time.monotonic() + 30
            while time.monotonic() < until and not (root / "pids").is_file():
                time.sleep(0.05)
            pids = [int(pid) for pid in (root / "pids").read_text(encoding="utf-8").split()]
            tool.send_signal(signal.SIGTERM)
            self.assertEqual(tool.wait(30), 143)
            left = []
            for pid in pids:
                state = subprocess.run(["ps", "-o", "stat=", "-p", str(pid)], capture_output=True, text=True).stdout.strip()
                if state and not state.startswith("Z"):
                    left.append(pid)
                    os.kill(pid, signal.SIGKILL)
            self.assertEqual(left, [], "the runner, its Godot and what that started")


if __name__ == "__main__":
    unittest.main()
