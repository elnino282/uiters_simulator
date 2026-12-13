"""deploy/ci_gate.sh (a commit goes to the players only from main and after CI) and deploy/pull_backups.sh (the backups
reach the Mac and the newest one is readable), with a stand-in for gh and a local folder for the VPS."""
from __future__ import annotations

import os
from pathlib import Path
import shutil
import sqlite3
import subprocess
import tempfile
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]


class Repo(unittest.TestCase):
    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.dir = Path(folder.name)
        env = {"GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_SYSTEM": os.devnull, "GIT_AUTHOR_NAME": "t",
               "GIT_AUTHOR_EMAIL": "t@example.org", "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@example.org"}
        patch = mock.patch.dict(os.environ, env)
        patch.start()
        self.addCleanup(patch.stop)

    def run_script(self, args: list[str], cwd: Path, env: dict[str, str] | None = None) -> subprocess.CompletedProcess[str]:
        return subprocess.run(["bash", *args], cwd=cwd, env=os.environ | (env or {}), capture_output=True, encoding="utf-8")


class GateTest(Repo):
    """The repository is a clone of `origin`, whose main has one commit; `pr` is a commit that is not merged."""

    def git(self, *args: str, cwd: Path | None = None) -> str:
        return subprocess.run(["git", *args], cwd=cwd or self.dir / "origin", check=True, capture_output=True,
                              encoding="utf-8").stdout.strip()

    def setUp(self) -> None:
        super().setUp()
        origin = self.dir / "origin"
        origin.mkdir()
        self.git("init", "-q", "-b", "main")
        self.git("commit", "-q", "--allow-empty", "-m", "main")
        self.main = self.git("rev-parse", "HEAD")
        self.git("checkout", "-q", "-b", "pr")
        self.git("commit", "-q", "--allow-empty", "-m", "pr")
        self.pr = self.git("rev-parse", "HEAD")
        self.git("checkout", "-q", "main")
        self.git("clone", "-q", str(origin), str(self.dir / "clone"), cwd=self.dir)
        self.git("fetch", "-q", "origin", "pr", cwd=self.dir / "clone")
        bin_dir = self.dir / "bin"
        bin_dir.mkdir()
        # gh answers the repository's owner, the commit's `ci` check runs and its statuses as the gate's `-q` prints them
        # (one a line; statuses newest first); GH_FAILS makes it fail.
        (bin_dir / "gh").write_text('#!/bin/sh\n[ -z "$GH_FAILS" ] || exit 1\n'
                                    'case "$*" in *check-runs*) printf "%b" "$CHECKS" ;; *statuses*) printf "%b" "$ROWS" ;;'
                                    ' *) echo owner ;; esac\n', encoding="utf-8")
        (bin_dir / "gh").chmod(0o755)
        self.path = f"{bin_dir}{os.pathsep}{os.environ['PATH']}"

    @staticmethod
    def row(context: str, state: str = "success", creator: str = "owner") -> str:
        return f"{context}\t{state}\t{creator}\n"

    @staticmethod
    def check(conclusion: str = "success", app: str = "github-actions", status: str = "completed") -> str:
        return f"{app}\t{status}\t{conclusion}\n"

    def gate(self, sha: str, rows: str = "", checks: str = "", gh_fails: bool = False) -> tuple[int, str]:
        done = self.run_script([str(ROOT / "deploy/ci_gate.sh"), sha], self.dir / "clone",
                               {"PATH": self.path, "ROWS": rows, "CHECKS": checks, "GH_FAILS": "1" if gh_fails else ""})
        return done.returncode, done.stdout

    def test_main_with_the_actions_check(self) -> None:
        code, out = self.gate(self.main, checks=self.check())
        self.assertEqual(code, 0, out)
        self.assertIn("GitHub Actions", out)

    def test_the_actions_check_must_have_succeeded(self) -> None:
        for checks in (self.check("failure"), self.check("", status="in_progress"), self.check(app="someone-else"),
                       self.check("skipped")):
            code, out = self.gate(self.main, checks=checks)
            self.assertEqual(code, 1, checks)
            self.assertIn("no successful GitHub Actions 'ci' check", out)

    def test_main_with_both_mac_checks(self) -> None:
        code, out = self.gate(self.main, self.row("mac/assets") + self.row("mac/headless"), self.check("failure"))
        self.assertEqual(code, 0, out)
        self.assertIn("tools/ci_local.sh", out)

    def test_a_mac_check_missing(self) -> None:
        rows = "".join(map(self.row, ("mac/assets", "mac/headless-other", "headless")))
        code, out = self.gate(self.main, rows)
        self.assertEqual(code, 1)
        self.assertIn("missing mac/headless (", out)

    def test_circleci_statuses_no_longer_count(self) -> None:
        code, out = self.gate(self.main, self.row("ci/circleci: assets") + self.row("ci/circleci: headless"))
        self.assertEqual(code, 1)
        self.assertIn("missing mac/assets mac/headless (", out)

    def test_only_the_owners_statuses_count(self) -> None:
        code, out = self.gate(self.main, self.row("mac/assets") + self.row("mac/headless", creator="someone"))
        self.assertEqual(code, 1)
        self.assertIn("missing mac/headless (", out)

    def test_the_newest_status_of_a_check_decides(self) -> None:
        older_success = self.row("mac/assets", "failure") + self.row("mac/assets")
        self.assertEqual(self.gate(self.main, older_success + self.row("mac/headless"))[0], 1)
        newer_success = self.row("mac/assets") + self.row("mac/assets", "failure")
        self.assertEqual(self.gate(self.main, newer_success + self.row("mac/headless"))[0], 0)
        # Someone else's newer failure does not hide the owner's success.
        other = self.row("mac/assets", "failure", creator="someone") + self.row("mac/assets")
        self.assertEqual(self.gate(self.main, other + self.row("mac/headless"))[0], 0)

    def test_not_in_main(self) -> None:
        code, out = self.gate(self.pr, checks=self.check())
        self.assertEqual(code, 1)
        self.assertIn("not in origin/main", out)

    def test_no_answer_from_github(self) -> None:
        code, out = self.gate(self.main, gh_fails=True)
        self.assertEqual(code, 1)
        self.assertIn("cannot read", out)


@unittest.skipUnless(shutil.which("zstd") and shutil.which("rsync"), "needs zstd and rsync")
class PullBackupsTest(Repo):
    def backup(self, name: str, good: bool = True) -> None:
        db = self.dir / "db"
        if good:
            sqlite3.connect(db).execute("create table t (x)").connection.commit()
        else:
            db.write_bytes(b"SQLite format 3\0" + b"\xff" * 4000)
        subprocess.run(["zstd", "-q", "-f", "--rm", str(db), "-o", str(self.source / name)], check=True)

    def setUp(self) -> None:
        super().setUp()
        self.source = self.dir / "vps"
        self.source.mkdir()
        self.dest = self.dir / "mac"

    def pull(self) -> subprocess.CompletedProcess[str]:
        return self.run_script([str(ROOT / "deploy/pull_backups.sh")], self.dir,
                               {"UITERS_BACKUP_SOURCE": f"{self.source}/", "UITERS_BACKUPS": str(self.dest)})

    def test_copies_new_ones_and_keeps_old_ones(self) -> None:
        self.backup("uiters-20260101T030000Z-daily.db.zst")
        (self.source / "backup.log").write_text("x", encoding="utf-8")
        self.assertEqual(self.pull().returncode, 0)
        (self.source / "uiters-20260101T030000Z-daily.db.zst").unlink()
        self.backup("uiters-20260102T030000Z-daily.db.zst")
        done = self.pull()
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertIn("ok: uiters-20260102T030000Z-daily.db.zst", done.stdout)
        self.assertEqual(sorted(p.name for p in self.dest.iterdir()),
                         ["uiters-20260101T030000Z-daily.db.zst", "uiters-20260102T030000Z-daily.db.zst"])

    def test_a_broken_newest_backup_fails(self) -> None:
        self.backup("uiters-20260101T030000Z-daily.db.zst")
        self.backup("uiters-20260102T030000Z-daily.db.zst", good=False)
        done = self.pull()
        self.assertEqual(done.returncode, 1)
        self.assertIn("BROKEN: uiters-20260102T030000Z-daily.db.zst", done.stdout)


if __name__ == "__main__":
    unittest.main()
