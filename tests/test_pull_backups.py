"""deploy/pull_backups.sh on temporary folders: after the newest backup passes its check only the newest 20 stay (the
privacy page promises 20); a broken newest backup deletes nothing. Never touches the VPS: the source is a local folder.
"""
from __future__ import annotations

import os
from pathlib import Path
import shutil
import sqlite3
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "deploy" / "pull_backups.sh"
KEEP = 20


def backup_name(day: int) -> str:
    return f"uiters-202611{day:02d}T030000Z-daily.db.zst"


@unittest.skipUnless(shutil.which("zstd") and shutil.which("rsync"), "needs zstd and rsync")
class PullBackupsTests(unittest.TestCase):
    def setUp(self) -> None:
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.temp = Path(temp.name)
        self.source = self.temp / "source"
        self.dest = self.temp / "dest"
        self.source.mkdir()
        self.dest.mkdir()
        db = self.temp / "good.db"
        sqlite3.connect(db).execute("CREATE TABLE t (x)").connection.commit()
        subprocess.run(["zstd", "-q", str(db), "-o", str(self.temp / "good.db.zst")], check=True)
        self.good = (self.temp / "good.db.zst").read_bytes()

    def run_script(self) -> subprocess.CompletedProcess[str]:
        env = dict(os.environ, UITERS_BACKUP_SOURCE=f"{self.source}/", UITERS_BACKUPS=str(self.dest))
        return subprocess.run(["bash", str(SCRIPT)], env=env, capture_output=True, text=True, timeout=60)

    def backups(self) -> list[str]:
        return sorted(p.name for p in self.dest.glob("uiters-*.db.zst"))

    def test_keeps_the_newest_twenty(self) -> None:
        for day in range(1, 25):
            (self.dest / backup_name(day)).write_bytes(self.good)
        (self.source / backup_name(25)).write_bytes(self.good)
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self.backups(), [backup_name(day) for day in range(26 - KEEP, 26)])
        self.assertIn("removed 5 old", result.stdout)

    def test_broken_newest_deletes_nothing(self) -> None:
        for day in range(1, 25):
            (self.dest / backup_name(day)).write_bytes(self.good)
        (self.source / backup_name(25)).write_bytes(b"not zstd")
        result = self.run_script()
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(len(self.backups()), 25)

    def test_newest_failing_integrity_check_deletes_nothing(self) -> None:
        for day in range(1, 25):
            (self.dest / backup_name(day)).write_bytes(self.good)
        not_a_db = self.temp / "not_a_db"
        not_a_db.write_bytes(b"x" * 4096)
        subprocess.run(["zstd", "-q", str(not_a_db), "-o", str(self.source / backup_name(25))], check=True)
        result = self.run_script()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("BROKEN", result.stdout)
        self.assertEqual(len(self.backups()), 25)


if __name__ == "__main__":
    unittest.main()
