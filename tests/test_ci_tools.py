"""tools/ci_scope.py and tools/circleci_prepare.sh (which checks CI may skip) and the --jobs option of tools/run_godot_suites.py."""
from __future__ import annotations

import contextlib
import io
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import threading
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

import ci_scope  # noqa: E402
import run_godot_suites as suites  # noqa: E402


class ScopeRepo(unittest.TestCase):
    """A git repository of its own, in which the test runs."""

    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.addCleanup(os.chdir, os.getcwd())
        os.chdir(folder.name)
        # Not the developer's own git settings (signing, hooks).
        env = {"GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_SYSTEM": os.devnull, "GIT_AUTHOR_NAME": "t",
               "GIT_AUTHOR_EMAIL": "t@example.org", "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@example.org"}
        patch = mock.patch.dict(os.environ, env)
        patch.start()
        self.addCleanup(patch.stop)
        self.git("init", "-q", "-b", "main")
        self.commit("game/a.gd", "docs/a.md")

    def git(self, *args: str) -> None:
        subprocess.run(["git", *args], check=True, capture_output=True)

    def commit(self, *files: str) -> None:
        for name in files:
            Path(name).parent.mkdir(parents=True, exist_ok=True)
            with open(name, "a", encoding="utf-8") as f:
                f.write(f"{name}\n")
        self.git("add", "-A")
        self.git("commit", "-qm", "x")

    def merge(self, *files: str, main_moves: bool = False) -> None:
        """Merges a branch that changes `files` into main, on which another file may have changed meanwhile."""
        self.git("checkout", "-qb", "pr")
        self.commit(*files)
        self.git("checkout", "-q", "main")
        if main_moves:
            self.commit("game/other.gd")
        self.git("merge", "-q", "--no-ff", "-m", "merge", "pr")


class ScopeTest(ScopeRepo):
    def needed(self, check: str, event: str, passed: bool = True) -> bool:
        with mock.patch.object(ci_scope, "passed", return_value=passed):
            return ci_scope.decide(check, event)[0]

    def test_documentation_skips_godot_only(self) -> None:
        self.merge("docs/a.md", "README.md", main_moves=True)
        for event in ("pull_request", "push"):
            self.assertFalse(self.needed("headless", event), event)
            self.assertTrue(self.needed("assets", event), event)

    def test_a_game_file_runs_both(self) -> None:
        self.merge("docs/a.md", "game/a.gd", main_moves=True)
        for check in ci_scope.CHECKS:
            for event in ("pull_request", "push"):
                self.assertTrue(self.needed(check, event), (check, event))

    def test_a_game_file_moved_into_docs_is_not_documentation(self) -> None:
        self.git("checkout", "-qb", "pr")
        self.git("mv", "game/a.gd", "docs/a.gd")
        self.git("commit", "-qm", "x")
        self.git("checkout", "-q", "main")
        self.git("merge", "-q", "--no-ff", "-m", "merge", "pr")
        self.assertTrue(self.needed("headless", "pull_request"))

    def test_a_merge_with_the_files_of_its_pull_request(self) -> None:
        self.merge("game/a.gd")
        for check in ci_scope.CHECKS:
            self.assertFalse(self.needed(check, "push"), check)
            self.assertTrue(self.needed(check, "push", passed=False), "merged without passing (a bypass)")
            self.assertTrue(self.needed(check, "pull_request"), "the pull request itself is always tested")

    def test_no_merge_commit_or_another_event_always_runs(self) -> None:
        self.commit("docs/a.md")
        self.assertTrue(self.needed("headless", "push"), "a squash or rebase merge may hide earlier commits")
        self.merge("docs/a.md")
        self.assertTrue(self.needed("headless", "workflow_dispatch"))

    def test_a_failing_command_runs_the_check(self) -> None:
        out = io.StringIO()
        with mock.patch.object(sys, "argv", ["ci_scope.py", "headless"]), \
                mock.patch.dict(os.environ, {"GITHUB_EVENT_NAME": "push"}), \
                mock.patch.object(ci_scope, "output", side_effect=subprocess.CalledProcessError(1, "git")), \
                contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(ci_scope.main(), 0)
        self.assertEqual(out.getvalue(), "run=true\n")

    def test_passed_needs_a_success_of_github_actions(self) -> None:
        def answer(*runs: tuple[str, str]) -> str:
            return ci_scope.json.dumps({"check_runs": [{"app": {"slug": a}, "conclusion": c} for a, c in runs]})
        with mock.patch.dict(os.environ, {"GITHUB_REPOSITORY": "o/r"}):
            for runs, expected in (((), False), ((("github-actions", "success"),), True), ((("other", "success"),), False),
                                   ((("github-actions", "success"), ("github-actions", "failure")), False)):
                with mock.patch.object(ci_scope, "output", return_value=answer(*runs)):
                    self.assertEqual(ci_scope.passed("headless", "abc"), expected, runs)


class CircleCIPrepareTest(ScopeRepo):
    """tools/circleci_prepare.sh in a clone, as CircleCI checks it out."""

    def prepare(self, branch: str) -> tuple[int, Path]:
        subprocess.run(["git", "clone", "-q", "-b", branch, ".", "clone"], check=True, capture_output=True)
        out = Path("out").resolve()
        done = subprocess.run(["bash", str(ROOT / "tools/circleci_prepare.sh"), "headless", str(out)], cwd="clone",
                              capture_output=True, encoding="utf-8")
        self.log = done.stdout + done.stderr
        return done.returncode, out

    def setUp(self) -> None:
        super().setUp()
        Path("tools").mkdir()
        shutil.copy(ROOT / "tools/ci_scope.py", "tools/ci_scope.py")
        self.commit("game/b.gd")
        self.git("checkout", "-qb", "pr")

    def tree(self, ref: str) -> str:
        return subprocess.run(["git", "rev-parse", f"{ref}^{{tree}}"], check=True, capture_output=True, encoding="utf-8").stdout

    def test_a_pull_request_is_tested_as_merged(self) -> None:
        self.commit("game/a.gd")
        self.git("checkout", "-q", "main")
        self.commit("game/other.gd")
        code, out = self.prepare("pr")
        self.assertEqual(code, 0, self.log)
        self.assertFalse((out / "skip").exists(), self.log)
        self.git("merge", "-q", "--no-ff", "-m", "merge", "pr")
        self.assertEqual((out / "tree").read_text(), self.tree("main"), "the files main gets: its run finds the cache")

    def test_documentation_is_skipped(self) -> None:
        self.commit("docs/a.md")
        code, out = self.prepare("pr")
        self.assertEqual(code, 0, self.log)
        self.assertTrue((out / "skip").exists(), self.log)

    def test_a_conflict_fails(self) -> None:
        self.commit("game/a.gd")
        self.git("checkout", "-q", "main")
        Path("game/a.gd").write_text("other\n", encoding="utf-8")
        self.git("commit", "-qam", "x")
        self.assertNotEqual(self.prepare("pr")[0], 0)

    def test_main_is_tested_as_it_is(self) -> None:
        self.commit("game/a.gd")
        self.git("checkout", "-q", "main")
        self.git("merge", "-q", "--no-ff", "-m", "merge", "pr")
        code, out = self.prepare("main")
        self.assertEqual(code, 0, self.log)
        self.assertFalse((out / "skip").exists(), self.log)
        self.assertEqual((out / "tree").read_text(), self.tree("main"))


class JobsTest(unittest.TestCase):
    STEPS = [suites.Step(kind, seconds, name, name, i) for i, (kind, seconds, name) in enumerate(
        [("import", 1, "import"), ("suite", 1, "short"), ("export", 1, "export"), ("suite", 9, "long"), ("suite", 2, "mid")])]

    def run_steps(self, jobs: int, failing: str = "") -> tuple[list[str], list[str], dict[str, str | None], int]:
        """The labels as started and as returned, each one's HOME (None: the caller's), and the most at one time."""
        started: list[str] = []
        homes: dict[str, str | None] = {}
        lock = threading.Lock()
        running, most = 0, 0
        both = threading.Barrier(2)

        def run_step(_godot: str, step: suites.Step, _timeout: float, env: dict | None = None) -> suites.Result:
            nonlocal running, most
            with lock:
                started.append(step.label)
                homes[step.label] = env["HOME"] if env else None
                running += 1
                most = max(most, running)
            if jobs == 2 and step.label in ("long", "mid"):
                both.wait(10)  # breaks, and fails the test, unless the two run at the same time
            with lock:
                running -= 1
            return suites.Result(step, step.label != failing, 0.0, "")

        with mock.patch.object(suites, "run_step", run_step), contextlib.redirect_stdout(io.StringIO()):
            results = suites.run_steps("godot", self.STEPS, 1.0, jobs)
        return started, [r.step.label for r in results], homes, most

    def test_one_job_keeps_the_list_order_and_the_home(self) -> None:
        started, returned, homes, _most = self.run_steps(1)
        self.assertEqual(started, [s.label for s in self.STEPS])
        self.assertEqual(returned, started)
        self.assertEqual(set(homes.values()), {None})

    def test_two_jobs(self) -> None:
        started, returned, homes, most = self.run_steps(2)
        self.assertEqual(started[:2], ["import", "export"], "the other kinds first, alone")
        self.assertEqual(set(started[2:4]), {"long", "mid"}, "then the longest suites")
        self.assertEqual(returned, [s.label for s in self.STEPS])
        self.assertEqual(most, 2)
        self.assertIsNone(homes["export"], "the export needs the installed templates")
        self.assertNotEqual(homes["long"], homes["mid"])

    def test_a_failed_import_stops(self) -> None:
        for jobs in (1, 2):
            self.assertEqual(self.run_steps(jobs, "import")[1], ["import"])

    def test_a_failed_suite_does_not_stop_the_others(self) -> None:
        for jobs in (1, 2):
            self.assertEqual(len(self.run_steps(jobs, "long")[1]), len(self.STEPS))


if __name__ == "__main__":
    unittest.main()
