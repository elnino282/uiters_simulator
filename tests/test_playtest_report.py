"""tools/playtest_report.py: the balance tables read from the server's saved rounds (audit Sprint 4)."""
import contextlib
import io
import json
import sqlite3
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

import playtest_report as tool  # noqa: E402

# Monday 2026-11-16 00:00 in Vietnam (UTC+7).
MONDAY = 1794762000


def make_db(folder: str, rows: list[tuple]) -> str:
    """A database with the server's scores table and `rows` of (player, game, variant, score, accuracy, detail, at)."""
    path = str(Path(folder) / "uiters.db")
    with sqlite3.connect(path) as connection:
        connection.execute("""CREATE TABLE scores (id INTEGER PRIMARY KEY AUTOINCREMENT, player_id INTEGER NOT NULL,
            game TEXT NOT NULL, song_id TEXT NOT NULL DEFAULT '', score INTEGER NOT NULL, accuracy REAL NOT NULL DEFAULT 0,
            detail_json TEXT NOT NULL DEFAULT '', created_at INTEGER NOT NULL)""")
        connection.executemany(
            "INSERT INTO scores (player_id, game, song_id, score, accuracy, detail_json, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)",
            [(p, g, v, s, a, json.dumps(d), at) for p, g, v, s, a, d, at in rows])
    return path


def match(player: int, game: str, level: str, mine: int, theirs: int, at: int = MONDAY) -> tuple:
    won = int(mine > theirs)
    return (player, game, level, mine, float(won), {"against": theirs, "won": won}, at)


class PlaytestReportTest(unittest.TestCase):
    def test_npc_levels(self) -> None:
        rows = []
        for player in range(1, 6):
            # Normal: every player loses all three (the computer is too strong). Easy: wins two of three.
            rows += [match(player, "versus_npc", "normal", 9, 27) for _ in range(3)]
            rows += [match(player, "versus_npc", "easy", 20, 10), match(player, "versus_npc", "easy", 18, 12),
                     match(player, "versus_npc", "easy", 8, 14)]
        rows.append(match(1, "football_npc", "hard", 5, 2))
        with tempfile.TemporaryDirectory() as folder:
            rounds = tool.load_rounds(make_db(folder, rows))
        table = {(row["game"], row["level"]): row for row in tool.npc_rows(rounds)}
        normal = table[("versus_npc", "normal")]
        self.assertEqual((normal["matches"], normal["players"]), (15, 5))
        self.assertEqual(normal["win_rate"], 0.0)
        self.assertAlmostEqual(normal["mine"], 9.0)
        self.assertAlmostEqual(normal["theirs"], 27.0)
        self.assertEqual(normal["verdict"], "máy quá mạnh")
        easy = table[("versus_npc", "easy")]
        self.assertAlmostEqual(easy["win_rate"], 2 / 3)
        self.assertEqual(easy["verdict"], "trong khoảng")
        hard = table[("football_npc", "hard")]
        self.assertFalse(hard["enough"])
        self.assertEqual(hard["verdict"], "chưa đủ dữ liệu")
        self.assertNotIn(("football_npc", "easy"), table)

    def test_too_weak_and_other_games(self) -> None:
        rows = [match(player, "football_npc", "hard", 6, 1) for player in range(1, 6) for _ in range(3)]
        rows += [(1, "basketball_shootout", "", 30, 0.5, {"makes": 12}, MONDAY),
                 (2, "basketball_shootout", "", 50, 0.7, {"makes": 20}, MONDAY),
                 (1, "piano", "ode:easy", 900, 0.9, {}, MONDAY), (2, "piano", "ode:easy", 700, 0.7, {}, MONDAY)]
        with tempfile.TemporaryDirectory() as folder:
            rounds = tool.load_rounds(make_db(folder, rows))
        self.assertEqual(tool.npc_rows(rounds)[0]["verdict"], "máy quá yếu")
        shootout = tool.shootout_row(rounds)
        self.assertEqual((shootout["rounds"], shootout["players"]), (2, 2))
        self.assertAlmostEqual(shootout["points_mean"], 40.0)
        self.assertAlmostEqual(shootout["headband"], 0.5)
        piano = tool.piano_rows(rounds)
        self.assertEqual(len(piano), 1)
        self.assertAlmostEqual(piano[0]["accuracy"], 0.8)

    def test_render_and_since(self) -> None:
        rows = [match(1, "versus_npc", "normal", 9, 27, MONDAY - 10), match(1, "versus_npc", "normal", 12, 10, MONDAY + 10)]
        with tempfile.TemporaryDirectory() as folder:
            path = make_db(folder, rows)
            self.assertEqual(len(tool.load_rounds(path, MONDAY)), 1)
            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                self.assertEqual(tool.main(["--db", path, "--since", "2026-11-16"]), 0)
            # Read-only: the report never changes the file.
            with sqlite3.connect(path) as connection:
                self.assertEqual(connection.execute("SELECT COUNT(*) FROM scores").fetchone()[0], 2)
        text = out.getvalue()
        self.assertIn("1 lượt chơi đã lưu của 1 người chơi", text)
        self.assertIn("Chưa đủ người chơi", text)
        self.assertIn("| Bóng rổ đối kháng | Vừa | 1 | 1 | 100% |", text)
        self.assertIn("Chưa có lượt nào được lưu.", text)

    def test_classroom(self) -> None:
        rows = [(1, "classroom", "net", 4200, 0.8, {"correct": 4, "total": 5, "passed": 1}, MONDAY),
                (2, "classroom", "net", 1800, 0.4, {"correct": 2, "total": 5, "passed": 0}, MONDAY),
                (1, "classroom", "db", 3000, 0.6, {"correct": 3, "total": 5, "passed": 1}, MONDAY)]
        with tempfile.TemporaryDirectory() as folder:
            rounds = tool.load_rounds(make_db(folder, rows))
        table = {row["subject"]: row for row in tool.classroom_rows(rounds)}
        self.assertEqual((table["net"]["lessons"], table["net"]["players"]), (2, 2))
        self.assertAlmostEqual(table["net"]["accuracy"], 0.6)
        self.assertAlmostEqual(table["net"]["passed"], 0.5)
        self.assertAlmostEqual(table["db"]["score"], 3000.0)
        self.assertIn("| net | 2 | 2 | 60% | 50% | 3000 |", tool.render(rounds))
        self.assertIn("Chưa có buổi nào được lưu.", tool.render([]))

    def test_missing_database(self) -> None:
        err = io.StringIO()
        with contextlib.redirect_stderr(err):
            self.assertEqual(tool.main(["--db", "/nonexistent/uiters.db"]), 1)
        self.assertIn("no database", err.getvalue())

    def test_broken_details_are_skipped(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            path = make_db(folder, [])
            with sqlite3.connect(path) as connection:
                connection.execute("INSERT INTO scores (player_id, game, song_id, score, accuracy, detail_json, created_at) "
                                   "VALUES (1, 'versus_npc', 'easy', 3, 0, 'not json', ?)", (MONDAY,))
            rounds = tool.load_rounds(path)
        self.assertEqual(rounds[0]["detail"], {})
        self.assertEqual(tool.npc_rows(rounds)[0]["win_rate"], 0.0)


if __name__ == "__main__":
    unittest.main()
