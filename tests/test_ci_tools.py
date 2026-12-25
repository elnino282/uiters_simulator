"""tools/ci_scope.py and tools/ci_prepare.sh (which checks CI may skip), tools/ci_local.sh, tools/run_python_checks.sh, and the
--jobs and --shard options of tools/run_godot_suites.py (its verdicts are in test_godot_runner.py)."""
from __future__ import annotations

import contextlib
import io
import json
import os
from pathlib import Path
import re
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
    def needed(self, event: str) -> bool:
        return ci_scope.decide(event)[0]

    def test_documentation_skips_godot(self) -> None:
        self.merge("docs/a.md", "README.md", main_moves=True)
        for event in ("pull_request", "push"):
            self.assertFalse(self.needed(event), event)

    def test_a_game_file_runs_godot(self) -> None:
        self.merge("docs/a.md", "game/a.gd", main_moves=True)
        for event in ("pull_request", "push"):
            self.assertTrue(self.needed(event), event)

    def test_a_game_file_moved_into_docs_is_not_documentation(self) -> None:
        self.git("checkout", "-qb", "pr")
        self.git("mv", "game/a.gd", "docs/a.gd")
        self.git("commit", "-qm", "x")
        self.git("checkout", "-q", "main")
        self.git("merge", "-q", "--no-ff", "-m", "merge", "pr")
        self.assertTrue(self.needed("pull_request"))

    def test_no_merge_commit_or_another_event_always_runs(self) -> None:
        self.commit("docs/a.md")
        self.assertTrue(self.needed("push"), "a squash or rebase merge may hide earlier commits")
        self.merge("docs/a.md")
        self.assertTrue(self.needed("workflow_dispatch"))

    def test_a_failing_command_runs_the_check(self) -> None:
        out = io.StringIO()
        with mock.patch.object(sys, "argv", ["ci_scope.py", "headless"]), \
                mock.patch.dict(os.environ, {"GITHUB_EVENT_NAME": "push"}), \
                mock.patch.object(ci_scope, "output", side_effect=subprocess.CalledProcessError(1, "git")), \
                contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(ci_scope.main(), 0)
        self.assertEqual(out.getvalue(), "run=true\n")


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

        def run_step(_settings: suites.Settings, step: suites.Step, env: dict | None = None, _attempt: int = 1) -> suites.Result:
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
            return suites.Result(step, "failed" if step.label == failing else "passed", 0.0, "")

        with mock.patch.object(suites, "run_step", run_step), contextlib.redirect_stdout(io.StringIO()):
            results = suites.run_steps(suites.Settings("godot", jobs=jobs), self.STEPS)
        return started, [r.step.label for r in results], homes, most

    def test_one_job_keeps_the_list_order(self) -> None:
        started, returned, homes, _most = self.run_steps(1)
        self.assertEqual(started, [s.label for s in self.STEPS])
        self.assertEqual(returned, started)
        self.assertEqual({label for label, home in homes.items() if home is None}, {"import", "export"})
        self.assertNotEqual(homes["long"], homes["mid"])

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


class PythonChecksTest(unittest.TestCase):
    """tools/run_python_checks.sh on tests of its own, with a Python that runs those and says yes to every other check."""

    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name).resolve()
        (self.root / "tools").mkdir()
        (self.root / "tests").mkdir()
        for name in ("run_python_checks.sh", "child_processes.py", "test_report.py"):
            shutil.copy(ROOT / "tools" / name, self.root / "tools" / name)
        self.python = self.root / "bin/python"
        self.python.parent.mkdir()
        self.python.write_text(f'#!/bin/sh\ncase "$1" in -*|tools/child_processes.py) exec "{sys.executable}" "$@";; esac\n', encoding="utf-8")
        self.python.chmod(0o755)

    def run_checks(self, body: str, **env: str) -> tuple[int, str]:
        """The exit code and the output, for one test file whose TestCase has this body."""
        text = "import unittest\nclass T(unittest.TestCase):\n" + "".join(f"    {line}\n" for line in body.splitlines())
        (self.root / "tests/test_x.py").write_text(text, encoding="utf-8")
        outside = {name: value for name, value in os.environ.items() if name not in ("GITHUB_ACTIONS", "REPORT_DIR", "PYTHON", "PY_TIMEOUT")}
        path = f"{self.root / 'bin'}{os.pathsep}{os.environ['PATH']}"
        done = subprocess.run(["bash", "tools/run_python_checks.sh"], cwd=self.root, env=outside | {"PATH": path} | env,
                              capture_output=True, encoding="utf-8")
        return done.returncode, done.stdout + done.stderr

    PASSES = "def test_a(self): pass\n"
    SKIPS = "@unittest.skip('no tool')\ndef test_b(self): pass\n"

    def summary(self, passed: int, tests: int, skipped: int) -> str:
        script = (ROOT / "tools/run_python_checks.sh").read_text(encoding="utf-8")
        every = len(re.findall(r'^\t"python ', script, re.M)) + 1
        return f"== {every - 1 + passed}/{every} Python checks passed ({tests} tests, {skipped} skipped)"

    def test_all_pass(self) -> None:
        for env in ({}, {"GITHUB_ACTIONS": "true"}):
            code, out = self.run_checks(self.PASSES, **env)
            self.assertEqual((code, out.splitlines()[-1]), (0, self.summary(1, 1, 0)), out)

    def test_a_failure(self) -> None:
        code, out = self.run_checks("def test_a(self): self.fail('broken')\n")
        self.assertEqual((code, out.splitlines()[-1]), (1, self.summary(0, 1, 0)), out)
        self.assertIn("broken", out, "its log is shown")

    def test_a_check_that_hangs_is_named(self) -> None:
        folder = self.root / "report"
        # The program it started, in a group of its own, ends too.
        body = ("def test_a(self):\n    import subprocess, sys, time\n"
                "    child = subprocess.Popen([sys.executable, '-c', 'import time; time.sleep(60)'], start_new_session=True)\n"
                "    open('child.pid', 'w').write(str(child.pid))\n    time.sleep(60)\n")
        code, out = self.run_checks(body, PY_TIMEOUT="3", REPORT_DIR=str(folder))
        self.assertEqual((code, out.splitlines()[-1]), (1, self.summary(0, 0, 0)), out)
        self.assertRegex(out, r"(?m)^FAIL +\d+s  python -m unittest discover -s tests -p test_x\.py")
        checks = {each["name"]: each for each in json.loads((folder / "python.json").read_text(encoding="utf-8"))["checks"]}
        self.assertEqual((checks["test_x.py"]["status"], checks["test_x.py"]["note"]), ("failed", "timed out after 3 s"))
        pid = (self.root / "child.pid").read_text(encoding="utf-8")
        state = subprocess.run(["ps", "-o", "stat=", "-p", pid], capture_output=True, text=True).stdout.strip()
        self.assertTrue(not state or state.startswith("Z"), state)

    def test_no_python_on_the_path(self) -> None:
        """A machine that has only `python3`, or none: PYTHON names it."""
        tools = self.root / "path"
        tools.mkdir()
        for name in ("bash", "dirname", "getconf", "xargs", "mktemp", "grep", "mv", "rm", "cat", "find", "wc", "tr", "awk", "sed", "head"):
            (tools / name).symlink_to(shutil.which(name))
        code, out = self.run_checks(self.PASSES, PATH=str(tools), PYTHON=str(self.python))
        self.assertEqual((code, out.splitlines()[-1]), (0, self.summary(1, 1, 0)), out)
        code, out = self.run_checks(self.PASSES, PATH=str(tools))
        self.assertEqual(code, 1)
        self.assertIn("no Python on PATH", out)
        (tools / "python3").symlink_to(self.python)
        self.assertEqual(self.run_checks(self.PASSES, PATH=str(tools))[0], 0)

    def test_a_file_without_tests_fails(self) -> None:
        code, out = self.run_checks("def helper(self): pass\n")
        self.assertEqual((code, out.splitlines()[-1]), (1, self.summary(0, 0, 0)), out)
        self.assertIn("no test ran", out)

    def test_a_skipped_test_is_counted_and_fails_on_ci(self) -> None:
        code, out = self.run_checks(self.PASSES + self.SKIPS)
        self.assertEqual((code, out.splitlines()[-1]), (0, self.summary(1, 2, 1)), out)
        code, out = self.run_checks(self.PASSES + self.SKIPS, GITHUB_ACTIONS="true")
        self.assertEqual((code, out.splitlines()[-1]), (1, self.summary(0, 2, 1)), out)

    def test_the_report(self) -> None:
        folder = self.root / "report"
        fails = "def test_c(self): self.fail('broken')\n"
        rows = ((self.PASSES + self.SKIPS, "passed", "2 tests, 0 failures, 1 skipped"), (self.SKIPS, "skipped", "1 tests, 0 failures, 1 skipped"),
                (self.PASSES + fails, "failed", "2 tests, 1 failures, 0 skipped"))
        for body, status, note in rows:
            code, out = self.run_checks(body, REPORT_DIR=str(folder))
            layer = json.loads((folder / "python.json").read_text(encoding="utf-8"))
            checks = {each["name"]: each for each in layer["checks"]}
            self.assertEqual((checks["test_x.py"]["status"], checks["test_x.py"]["note"]), (status, note), out)
            self.assertEqual((checks["tools/validate_repo.py"]["status"], checks["tools/validate_repo.py"]["checks"]), ("passed", None))
            self.assertIn("test_x.py", (folder / checks["test_x.py"]["log"]).read_text(encoding="utf-8"))
            self.assertEqual(code, int(status == "failed"))


class ShardTest(unittest.TestCase):
    STEPS = suites.read_steps()

    def test_the_shards_hold_every_check_once(self) -> None:
        for jobs in (1, 2):
            for n in (1, 3, 4, 5):
                shards = [suites.shard(self.STEPS, k, n, jobs) for k in range(1, n + 1)]
                self.assertEqual({s[0].kind for s in shards}, {"import"}, "each shard imports first")
                rest = sorted(step.index for s in shards for step in s[1:])
                self.assertEqual(rest, [step.index for step in self.STEPS[1:]], (jobs, n))

    def test_a_step_that_runs_alone_counts_for_every_worker(self) -> None:
        steps = [suites.Step(kind, seconds, name, name, i) for i, (kind, seconds, name) in enumerate(
            [("import", 1, "import"), ("export", 5, "export"), ("suite", 6, "a"), ("suite", 4, "b"), ("suite", 3, "c")])]
        labels = [[step.label for step in suites.shard(steps, k, 2, jobs)[1:]] for jobs in (1, 2) for k in (1, 2)]
        self.assertEqual(labels, [["a", "c"], ["export", "b"], ["export", "c"], ["a", "b"]])

    def test_ci_runs_every_shard(self) -> None:
        text = (ROOT / ".github/workflows/ci.yml").read_text(encoding="utf-8")
        listed = [int(k) for k in re.search(r"shard: \[([\d, ]+)\]", text)[1].split(",")]
        counts = {int(n) for n in re.findall(r"matrix\.shard \}\}/(\d+)", text)}
        self.assertEqual((listed, counts), (list(range(1, len(listed) + 1)), {len(listed)}))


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


if __name__ == "__main__":
    unittest.main()
