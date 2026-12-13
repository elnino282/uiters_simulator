"""tools/playtest_report.py: the balance tables read from the server's saved rounds (audit Sprint 4)."""
import contextlib
import datetime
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


def add_accounts(path: str, players: list[tuple], earned: list[tuple] = (), matches: list[tuple] = (),
        friends: list[tuple] = ()) -> None:
    """Adds the server's other tables to the database at `path`: `players` of (id, avatar_json, created Unix time),
    `earned` of (player, source, day), `matches` of (id, rated, ended_at, [(player, left)]) and `friends` of
    (user_a, user_b, status)."""
    with sqlite3.connect(path) as connection:
        connection.execute("""CREATE TABLE players (id INTEGER PRIMARY KEY, google_sub TEXT NOT NULL UNIQUE,
            avatar_json TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL)""")
        connection.execute("""CREATE TABLE drl_events (id INTEGER PRIMARY KEY AUTOINCREMENT, player_id INTEGER NOT NULL,
            source TEXT NOT NULL, ref TEXT NOT NULL, amount INTEGER NOT NULL, day INTEGER NOT NULL, created_at INTEGER NOT NULL)""")
        connection.execute("CREATE TABLE matches (id INTEGER PRIMARY KEY, rated INTEGER NOT NULL, ended_at INTEGER NOT NULL)")
        connection.execute("""CREATE TABLE match_players (match_id INTEGER NOT NULL, player_id INTEGER NOT NULL,
            left INTEGER NOT NULL DEFAULT 0)""")
        connection.execute("CREATE TABLE friendships (user_a INTEGER NOT NULL, user_b INTEGER NOT NULL, status INTEGER NOT NULL)")
        for player, avatar, created in players:
            # As Godot's Time.get_datetime_string_from_system(true): UTC, no zone suffix.
            text = datetime.datetime.fromtimestamp(created, datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S")
            connection.execute("INSERT INTO players VALUES (?, ?, ?, ?)", (player, f"sub{player}", avatar, text))
        connection.executemany("INSERT INTO drl_events (player_id, source, ref, amount, day, created_at) VALUES (?, ?, '', 3, ?, 0)",
                               earned)
        for match_id, rated, ended_at, seats in matches:
            connection.execute("INSERT INTO matches VALUES (?, ?, ?)", (match_id, rated, ended_at))
            connection.executemany("INSERT INTO match_players VALUES (?, ?, ?)", [(match_id, p, left) for p, left in seats])
        connection.executemany("INSERT INTO friendships VALUES (?, ?, ?)", friends)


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
        rows = [(2, "classroom", "hotseat_v1", 0, 0.2, {"completed": 1}, MONDAY),
                (1, "classroom", "net", 4200, 0.8, {"correct": 4, "total": 5, "passed": 1}, MONDAY),
                (2, "classroom", "net", 1800, 0.4, {"correct": 2, "total": 5, "passed": 0}, MONDAY),
                (1, "classroom", "db", 3000, 0.6, {"correct": 3, "total": 5, "passed": 1}, MONDAY)]
        with tempfile.TemporaryDirectory() as folder:
            rounds = tool.load_rounds(make_db(folder, rows))
        table = {row["subject"]: row for row in tool.classroom_rows(rounds)}
        self.assertEqual(table["hotseat_v1"]["passed"], 1)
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

    def _funnel_db(self, folder: str) -> str:
        """Three accounts made on Monday morning and one from the week before. Player 1 plays three games ten minutes
        in, finishes the quest, checks in on Tuesday and plays player 2 online on Wednesday; player 2 plays one round
        twenty minutes in and leaves that match; player 3 never makes a character."""
        hour, day = 3600, tool.DAY
        path = make_db(folder, [
            (1, "basketball_shootout", "", 30, 0.5, {"makes": 12}, MONDAY + 9 * hour + 600),
            (1, "piano", "ode:easy", 900, 0.9, {}, MONDAY + 9 * hour + 900),
            match(1, "versus_npc", "easy", 12, 8, MONDAY + 9 * hour + 1200),
            (2, "basketball_shootout", "", 10, 0.2, {"makes": 4}, MONDAY + 10 * hour + 1200),
            match(4, "versus_npc", "easy", 12, 8, MONDAY - 6 * day)])
        add_accounts(path,
                     players=[(1, "{}", MONDAY + 9 * hour), (2, "{}", MONDAY + 10 * hour), (3, "", MONDAY + 11 * hour),
                              (4, "{}", MONDAY - 6 * day)],
                     earned=[(1, "quest", tool.day_of(MONDAY)), (1, "checkin", tool.day_of(MONDAY) + 1), (4, "quest", 0)],
                     matches=[(1, 1, MONDAY + 2 * day + 12 * hour, [(1, 0), (2, 1)])],
                     friends=[(1, 2, 1), (1, 3, 0)])
        return path

    def test_funnel(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            path = self._funnel_db(folder)
            rounds = tool.load_rounds(path, MONDAY)
            accounts = tool.load_accounts(path, MONDAY)
        self.assertEqual(sorted(accounts["players"]), [1, 2, 3])
        data = tool.funnel(rounds, accounts, MONDAY + 10 * tool.DAY)
        self.assertEqual([count for _name, count in data["steps"]], [3, 2, 1, 2, 1, 2])
        self.assertAlmostEqual(data["first_play_minutes"], 15.0)
        # Player 1 came back the next day; player 2 only on Wednesday, inside the week.
        self.assertEqual([(eligible, returned) for _name, eligible, returned in data["returns"]], [(3, 1), (3, 2)])
        self.assertEqual(set(data["by_game"]), {("basketball_shootout", 2, 2), ("piano", 1, 1), ("versus_npc", 1, 1),
                                                (tool.ONLINE_MATCH, 2, 2)})
        monday = tool.day_of(MONDAY)
        self.assertEqual(data["by_day"], [(monday, 3, 2, 4), (monday + 1, 0, 1, 0), (monday + 2, 0, 2, 2)])
        self.assertEqual((data["matches"], data["rated"], data["left"]), (1, 1, 1))
        self.assertEqual((data["friend_pairs"], data["with_friends"]), (1, 2))
        text = "\n".join(tool.render_funnel(data))
        self.assertIn("| Xong nhiệm vụ đầu | 1 | 33% |", text)
        self.assertIn("trung vị 15.0 phút", text)
        self.assertIn("| Hôm sau | 3 | 1 | 33% |", text)
        self.assertIn("| 2026-11-16 | 3 | 2 | 4 |", text)
        self.assertIn(f"| {tool.ONLINE_MATCH} | 2 | 2 |", text)

    def test_funnel_waits_for_the_return_window(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            path = self._funnel_db(folder)
            accounts = tool.load_accounts(path, MONDAY)
            rounds = tool.load_rounds(path, MONDAY)
        # On Tuesday the next day is not over yet: nobody is counted as lost.
        data = tool.funnel(rounds, accounts, MONDAY + tool.DAY + 3600)
        self.assertEqual([eligible for _name, eligible, _returned in data["returns"]], [0, 0])
        self.assertIn("| Hôm sau | 0 | 0 | chưa đủ dữ liệu |", "\n".join(tool.render_funnel(data)))

    def test_funnel_in_the_report(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            path = self._funnel_db(folder)
            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                self.assertEqual(tool.main(["--db", path]), 0)
            # A database with only the scores table (an old one) gets the report without the funnel.
            old = make_db(tempfile.mkdtemp(dir=folder), [match(1, "versus_npc", "easy", 3, 1)])
            self.assertIsNone(tool.load_accounts(old))
            plain = io.StringIO()
            with contextlib.redirect_stdout(plain):
                self.assertEqual(tool.main(["--db", old]), 0)
        self.assertIn("## Phễu người chơi", out.getvalue())
        self.assertIn("| Tạo tài khoản | 4 | 100% |", out.getvalue())
        self.assertNotIn("## Phễu người chơi", plain.getvalue())
        self.assertIn("Chưa có tài khoản nào.", "\n".join(tool.render_funnel(tool.funnel([], {
            "players": {}, "quest": set(), "earned_days": [], "matches": [], "friends": []}, MONDAY))))


if __name__ == "__main__":
    unittest.main()
