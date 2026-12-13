"""tools/ci_scope.py and tools/ci_prepare.sh (which checks CI may skip), tools/ci_local.sh, and the --jobs option of tools/run_godot_suites.py."""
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


class PrepareTest(ScopeRepo):
    """tools/ci_prepare.sh in a clone, as tools/ci_local.sh checks it out."""

    def prepare(self, branch: str) -> tuple[int, Path]:
        subprocess.run(["git", "clone", "-q", "-b", branch, ".", "clone"], check=True, capture_output=True)
        out = Path("out").resolve()
        done = subprocess.run(["bash", str(ROOT / "tools/ci_prepare.sh"), "headless", str(out)], cwd="clone",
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


class LocalTest(ScopeRepo):
    """tools/ci_local.sh in a clone, with checks, Godot and gh that only write down that they ran."""

    def setUp(self) -> None:
        super().setUp()
        self.base = Path.cwd()
        stubs = self.base / ".git/stubs"
        stubs.mkdir()
        for name, text in {"godot": "echo 4.7.2.stable", "python": "exit 0", "gh": f'echo "$*" >> "{self.base}/.git/gh.log"'}.items():
            (stubs / name).write_text(f"#!/bin/sh\n{text}\n", encoding="utf-8")
            (stubs / name).chmod(0o755)
        patch = mock.patch.dict(os.environ, {"PATH": f"{stubs}{os.pathsep}{os.environ['PATH']}", "GODOT": str(stubs / "godot")})
        patch.start()
        self.addCleanup(patch.stop)
        Path("tools").mkdir()
        for name in ("ci_scope.py", "ci_local.sh", "ci_prepare.sh"):
            shutil.copy(ROOT / "tools" / name, f"tools/{name}")
        Path("tools/run_python_checks.sh").write_text("test ! -e game/bad.gd\n", encoding="utf-8")
        self.git("add", "-A")
        self.git("commit", "-qm", "tools")
        self.git("checkout", "-qb", "pr")

    def local(self, *args: str, email: str = "t@example.org", unpushed: bool = False, made_here: bool = True,
              setup: tuple[str, ...] = ()) -> tuple[int, list[str]]:
        """The exit code and the statuses sent, as "check state". The branch's commits are made again in the clone, as
        on the owner's machine, and pushed (`made_here`), or come only from the clone; `setup` is git arguments run in
        the clone first."""
        subprocess.run(["git", "clone", "-q", "-b", "pr", ".", ".git/clone"], check=True, capture_output=True)
        self.git("-C", ".git/clone", "config", "user.email", email)
        for line in setup:
            self.git("-C", ".git/clone", *line.split())
        if made_here:
            base = subprocess.run(["git", "-C", ".git/clone", "merge-base", "origin/main", "HEAD"], check=True,
                                  capture_output=True, encoding="utf-8").stdout.strip()
            self.git("-C", ".git/clone", "reset", "-q", "--soft", base)
            self.git("-C", ".git/clone", "commit", "-qm", "made here")
            self.git("-C", ".git/clone", "push", "-q", "origin", "HEAD:refs/heads/made-here")
        if unpushed:
            self.git("-C", ".git/clone", "commit", "-q", "--allow-empty", "-m", "x")
        done = subprocess.run(["bash", "tools/ci_local.sh", *args], cwd=".git/clone", capture_output=True, encoding="utf-8")
        self.log = done.stdout + done.stderr
        trees = subprocess.run(["git", "-C", ".git/clone", "worktree", "list"], check=True, capture_output=True, encoding="utf-8")
        self.assertEqual(len(trees.stdout.splitlines()), 1, "the temporary worktree is gone")
        sent = Path(".git/gh.log")
        lines = sent.read_text(encoding="utf-8").splitlines() if sent.exists() else []
        return done.returncode, [" ".join(w.split("=")[1] for w in l.split() if w.startswith(("context=", "state="))) for l in lines]

    PENDING = ["mac/assets pending", "mac/headless pending"]

    def test_both_pass(self) -> None:
        self.commit("game/c.gd")
        self.assertEqual(self.local(), (0, self.PENDING + ["mac/assets success", "mac/headless success"]))

    def test_one_fails_and_the_other_still_runs(self) -> None:
        self.commit("game/bad.gd")
        self.assertEqual(self.local(), (1, self.PENDING + ["mac/assets failure", "mac/headless success"]))

    def test_a_conflict_fails_both(self) -> None:
        self.commit("game/a.gd")
        self.git("checkout", "-q", "main")
        Path("game/a.gd").write_text("another\n", encoding="utf-8")
        self.git("commit", "-qam", "x")
        self.git("checkout", "-q", "pr")
        self.assertEqual(self.local(), (1, self.PENDING + ["mac/assets failure", "mac/headless failure"]))

    def test_other_peoples_commits_need_trust(self) -> None:
        self.commit("game/c.gd")
        self.assertEqual(self.local(email="me@example.org"), (2, []))
        self.assertIn("--trust", self.log)

    def test_trust(self) -> None:
        self.commit("game/c.gd")
        self.assertEqual(self.local("--trust", "--no-status", email="me@example.org"), (0, []))

    def test_my_address_on_a_commit_from_elsewhere_needs_trust(self) -> None:
        """Anybody can write the owner's address as a commit's author (SEC-M13)."""
        self.commit("game/c.gd")
        self.assertEqual(self.local(made_here=False), (2, []))
        self.assertIn("--trust", self.log)
        shutil.rmtree(".git/clone")
        self.assertEqual(self.local("--trust", made_here=False)[0], 0)

    @unittest.skipUnless(shutil.which("ssh-keygen"), "needs ssh-keygen to sign")
    def test_a_commit_signed_with_my_address_is_mine(self) -> None:
        subprocess.run(["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", ".git/key"], check=True, capture_output=True)
        key = Path(".git/key.pub").read_text(encoding="utf-8").split()
        signers = Path.cwd() / ".git/signers"
        signers.write_text(f"t@example.org {key[0]} {key[1]}\n", encoding="utf-8")
        signing = ("config gpg.format ssh", f"config user.signingkey {Path.cwd() / '.git/key'}",
                   f"config gpg.ssh.allowedSignersFile {signers}")
        for line in signing:
            self.git(*line.split())
        self.commit("game/c.gd")
        self.git("commit", "-q", "--amend", "--no-edit", "-S")
        code, sent = self.local(made_here=False, setup=signing[2:])
        self.assertEqual((code, sent), (0, self.PENDING + ["mac/assets success", "mac/headless success"]), self.log)
        # The same signature does not make another address's commit mine.
        shutil.rmtree(".git/clone")
        self.assertEqual(self.local(email="me@example.org", made_here=False, setup=signing[2:])[0], 2)

    def test_the_tested_tree_runs_without_keys(self) -> None:
        Path("tools/run_python_checks.sh").write_text(
            'test -z "${SSH_AUTH_SOCK:-}${GH_TOKEN:-}${GITHUB_TOKEN:-}" && test ! -e "$GH_CONFIG_DIR/hosts.yml"\n',
            encoding="utf-8")
        self.commit("game/c.gd")
        keys = {"SSH_AUTH_SOCK": "/tmp/agent.sock", "GH_TOKEN": "x", "GITHUB_TOKEN": "y"}
        with mock.patch.dict(os.environ, keys):
            self.assertEqual(self.local("--no-status"), (0, []), self.log)

    def test_an_unpushed_commit_has_no_status(self) -> None:
        self.commit("game/c.gd")
        self.assertEqual(self.local(unpushed=True), (2, []))
        self.assertIn("not pushed", self.log)


class AtomsTest(unittest.TestCase):
    """One name per check (--atoms) and a JUnit report of the checks run by name (--run-atoms, --junit)."""

    def test_every_check_has_its_own_name(self) -> None:
        steps = suites.read_steps()[1:]
        atoms = [s.atom for s in steps]
        self.assertEqual(len(set(atoms)), len(atoms))
        for atom in atoms:
            self.assertNotRegex(atom, r"\s")
            if atom.endswith(".gd"):
                self.assertTrue((ROOT / atom).is_file(), atom)

    def run_main(self, *args: str) -> tuple[int, str]:
        out = io.StringIO()
        with mock.patch.object(sys, "argv", ["run_godot_suites.py", *args]), contextlib.redirect_stdout(out):
            return suites.main(), out.getvalue()

    def test_discover_prints_names_only(self) -> None:
        code, out = self.run_main("--atoms")
        self.assertEqual(code, 0)
        self.assertEqual(out.split(), [s.atom for s in suites.read_steps()[1:]])

    def test_run_some_and_report(self) -> None:
        wanted = ["game/tests/net_test.gd", "game/tests/chat_test.gd"]

        def run_step(_godot: str, step: suites.Step, _timeout: float, _env: dict | None = None) -> suites.Result:
            ok = step.atom != wanted[1]
            return suites.Result(step, ok, 1.5, "" if ok else "exit 1", "" if ok else "\x1b[31mred <&> đỏ")

        with tempfile.TemporaryDirectory() as tmp, mock.patch.object(suites, "run_step", run_step):
            path = Path(tmp) / "new" / "out.xml"
            code, _out = self.run_main("--junit", str(path), "--run-atoms", *wanted)
            cases = suites.ET.parse(path).getroot().findall("testcase")
        self.assertEqual(code, 1)
        self.assertEqual({c.get("file") for c in cases}, set(wanted), "and not the import")
        failures = {c.get("file"): c.find("failure") for c in cases}
        self.assertIsNone(failures[wanted[0]])
        self.assertEqual(failures[wanted[1]].get("message"), "exit 1")
        self.assertEqual(failures[wanted[1]].text, "[31mred <&> đỏ")

    def test_an_unknown_name_is_refused(self) -> None:
        with self.assertRaises(SystemExit):
            self.run_main("--run-atoms", "game/tests/nothing.gd")


if __name__ == "__main__":
    unittest.main()
