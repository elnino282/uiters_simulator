"""Playtest report (audit Sprint 4): reads the server's accounts database and prints, in Markdown, what real players
did in the minigames, so the computer's levels can be balanced from results instead of guesses.

    python tools/playtest_report.py --db <path to uiters.db> [--since YYYY-MM-DD] [--min-players 20]
                                    [--measure <folder>]

The database is opened read-only; a running server is not disturbed. The rows come from ServerScores:
matches against the computer (games `versus_npc` and `football_npc`, the level in `song_id`, the player's points in
`score`, the rest in `detail_json`: NpcMatchScoreGame), Ném bóng (`basketball_shootout`), the piano (`piano`) and
the classroom's lessons (`classroom`, the subject in `song_id`, saved by the server itself).

The win-rate bands are a proposal for the owner, not a rule of the game: a level reads as balanced when real players
win it about that often. A row is marked as too thin until it has `--min-players` players and three matches each. Every
table says how many people it is about, and no share is printed for fewer than `--min-players` people, only the counts:
a handful of testers finds problems but measures nothing (PX-49).

The funnel reads the other tables as they are: `players` (accounts and when they were created), `drl_events` (the first
quest and the days a player earned anything), `matches` and `match_players` (online matches, by sport) and
`friendships`. A day counts as active when the account saved a round, played an online match or earned ĐRL on it (the
gate check-in included). It is left out for a database without the `players` table.

The last section reads the server's anonymous measurements (game/scripts/net/server_measure.gd): one JSON line for each
visit in `<folder>/<day>.jsonl`, by default the `measure` folder beside the database. They know what the tables cannot:
who left before logging in, how long each quest step took, games not finished, links opened, loading time and frame
rate. A person has a new random ID every day, so one person on two days counts as two there.
Docs: docs/PLAYTEST.md.
"""
from __future__ import annotations

import argparse
import datetime
import json
import re
import sqlite3
import statistics
import sys
import time
from pathlib import Path

NPC_GAMES = {"versus_npc": "Bóng rổ đối kháng", "football_npc": "Bóng đá", "badminton_npc": "Cầu lông", "pool_npc": "Bida", "pingpong_npc": "Bóng bàn"}
# The `game` of an online match (EloRules, NetMatchLobby) -> its name, and the same sport against the computer.
ONLINE_GAMES = {"basketball_versus": "Bóng rổ online", "badminton": "Cầu lông online", "pool": "Bida online", "pingpong": "Bóng bàn online"}
SAME_SPORT = {"basketball_versus": "versus_npc", "badminton": "badminton_npc", "pool": "pool_npc", "pingpong": "pingpong_npc"}
GAMES = {"basketball_shootout": "Ném bóng", "piano": "Piano", **NPC_GAMES, "classroom": "Lớp học", **ONLINE_GAMES,
         "online": "Trận online (cả bốn môn)"}
LEVELS = {"easy": "Dễ", "normal": "Vừa", "hard": "Khó"}
# Proposed share of matches a real player should win at each level (low, high).
WIN_BANDS = {"easy": (0.60, 0.85), "normal": (0.40, 0.60), "hard": (0.15, 0.40)}
MATCHES_EACH = 3
# Vietnam time, as the server's weeks and days.
TIME_ZONE = datetime.timezone(datetime.timedelta(hours=7))
DAY = 86400
# The funnel's thresholds: a first session that tried this many games, and the days after the first that count as a return.
GAMES_TRIED = 3
RETURN_WINDOW = 7
QUEST_SOURCE = "quest"
# Fewer people than this: counts only, no share.
MIN_PLAYERS = 20
# The steps of the first quest, as game/data/quests/quest_orientation_day.tres describes them.
QUEST_STEPS = ["Trình giấy báo ở cổng A", "Vào tòa A nhận thẻ sinh viên", "Nhận áo polo UIT ở quầy",
               "Chơi một ván hoặc ghé cây đàn"]


def share(part: int, whole: int, people: int, min_players: int = MIN_PLAYERS) -> str:
    """`part` of `whole` as a percentage, or a dash when it is about fewer than `min_players` people."""
    return f"{part / whole:.0%}" if whole and people >= min_players else "–"


def count_of(part: int, whole: int, people: int, min_players: int = MIN_PLAYERS) -> str:
    """"3/15", with the percentage when there are people enough."""
    text = share(part, whole, people, min_players)
    return f"{part}/{whole}" + (f" ({text})" if text != "–" else "")


def load_rounds(db_path: str, since: int = 0) -> list[dict]:
    """Every saved round from Unix time `since`, with its details parsed."""
    uri = Path(db_path).resolve().as_uri() + "?mode=ro"
    with sqlite3.connect(uri, uri=True) as connection:
        rows = connection.execute(
            "SELECT player_id, game, song_id, score, accuracy, detail_json, created_at FROM scores "
            "WHERE created_at >= ? ORDER BY created_at, id", (since,)).fetchall()
    rounds = []
    for player_id, game, song_id, score, accuracy, detail_json, created_at in rows:
        try:
            detail = json.loads(detail_json) if detail_json else {}
        except json.JSONDecodeError:
            detail = {}
        rounds.append({"player": player_id, "game": game, "variant": song_id, "score": score, "accuracy": accuracy,
                       "detail": detail if isinstance(detail, dict) else {}, "at": created_at})
    return rounds


def npc_rows(rounds: list[dict], min_players: int = MIN_PLAYERS) -> list[dict]:
    """One row per game and level: matches, players, win rate, mean scores, and a verdict."""
    rows = []
    for game in NPC_GAMES:
        for level in LEVELS:
            matches = [r for r in rounds if r["game"] == game and r["variant"] == level]
            if not matches:
                continue
            players = {r["player"] for r in matches}
            wins = sum(1 for r in matches if int(r["detail"].get("won", 0)) == 1)
            rate = wins / len(matches)
            low, high = WIN_BANDS[level]
            enough = len(players) >= min_players and len(matches) >= min_players * MATCHES_EACH
            if not enough:
                verdict = "chưa đủ dữ liệu"
            elif rate < low:
                verdict = "máy quá mạnh"
            elif rate > high:
                verdict = "máy quá yếu"
            else:
                verdict = "trong khoảng"
            rows.append({"game": game, "level": level, "matches": len(matches), "players": len(players), "wins": wins, "win_rate": rate,
                         "mine": statistics.mean(r["score"] for r in matches),
                         "theirs": statistics.mean(int(r["detail"].get("against", 0)) for r in matches),
                         "band": (low, high), "enough": enough, "verdict": verdict})
    return rows


def shootout_row(rounds: list[dict]) -> dict | None:
    played = [r for r in rounds if r["game"] == "basketball_shootout"]
    if not played:
        return None
    makes = [int(r["detail"].get("makes", 0)) for r in played]
    return {"rounds": len(played), "players": len({r["player"] for r in played}),
            "points_mean": statistics.mean(r["score"] for r in played),
            "points_median": statistics.median(r["score"] for r in played),
            "makes_mean": statistics.mean(makes), "headband": sum(1 for m in makes if m >= 20)}


def piano_rows(rounds: list[dict]) -> list[dict]:
    rows = []
    for variant in sorted({r["variant"] for r in rounds if r["game"] == "piano"}):
        played = [r for r in rounds if r["game"] == "piano" and r["variant"] == variant]
        rows.append({"variant": variant, "plays": len(played), "players": len({r["player"] for r in played}),
                     "accuracy": statistics.mean(r["accuracy"] for r in played)})
    return rows


def classroom_rows(rounds: list[dict]) -> list[dict]:
    """Use the participation flag for hot seats and preserve historical subject grades."""
    rows = []
    for subject in sorted({r["variant"] for r in rounds if r["game"] == "classroom"}):
        lessons = [r for r in rounds if r["game"] == "classroom" and r["variant"] == subject]
        flag = "completed" if subject == "hotseat_v1" else "passed"
        rows.append({"subject": subject, "lessons": len(lessons), "players": len({r["player"] for r in lessons}),
                     "accuracy": statistics.mean(r["accuracy"] for r in lessons),
                     "passed": sum(1 for r in lessons if int(r["detail"].get(flag, 0)) == 1),
                     "score": statistics.mean(r["score"] for r in lessons)})
    return rows


def day_of(at: int) -> int:
    """The Vietnam day number of Unix time `at` (as DailyRules.day_of on the server)."""
    return (at + int(TIME_ZONE.utcoffset(None).total_seconds())) // DAY


def day_text(day: int) -> str:
    return (datetime.date(1970, 1, 1) + datetime.timedelta(days=day)).isoformat()


def load_accounts(db_path: str, since: int = 0) -> dict | None:
    """What the tables beside `scores` hold about the accounts created from Unix time `since`: None for a database
    without `players`; a table an older schema lacks reads as empty."""
    uri = Path(db_path).resolve().as_uri() + "?mode=ro"
    with sqlite3.connect(uri, uri=True) as connection:
        tables = {row[0] for row in connection.execute("SELECT name FROM sqlite_master WHERE type = 'table'")}
        if "players" not in tables:
            return None

        def rows(table: str, sql: str) -> list[tuple]:
            return connection.execute(sql).fetchall() if table in tables else []

        players = {}
        for player_id, avatar_json, created_at in rows("players", "SELECT id, avatar_json, created_at FROM players"):
            # Godot writes the creation time as a UTC datetime string.
            created = int(datetime.datetime.fromisoformat(created_at).replace(tzinfo=datetime.timezone.utc).timestamp())
            if created >= since:
                players[player_id] = {"created": created, "avatar": bool(avatar_json)}
        earned = [row for row in rows("drl_events", "SELECT player_id, source, day FROM drl_events") if row[0] in players]
        seats = rows("match_players", 'SELECT match_id, player_id, "left" FROM match_players')
        matches = []
        for match_id, game, rated, ended_at in rows("matches", "SELECT id, game, rated, ended_at FROM matches ORDER BY id"):
            seated = [seat for seat in seats if seat[0] == match_id and seat[1] in players]
            if seated:
                matches.append({"players": [seat[1] for seat in seated], "game": game, "rated": bool(rated), "at": ended_at,
                                "left": any(seat[2] for seat in seated)})
        pairs = [pair for pair in rows("friendships", "SELECT user_a, user_b FROM friendships WHERE status = 1")
                 if pair[0] in players and pair[1] in players]
    return {"players": players, "quest": {row[0] for row in earned if row[1] == QUEST_SOURCE},
            "earned_days": [(row[0], row[2]) for row in earned], "matches": matches, "friends": pairs}


def funnel(rounds: list[dict], accounts: dict, now: int) -> dict:
    """How far the accounts got, how soon they first played, whether they came back, and what was played each day.
    A return needs its whole window to be over at `now`, so an account made today is not counted as lost."""
    players: dict = accounts["players"]
    plays = [(r["player"], r["game"], r["at"]) for r in rounds if r["player"] in players]
    plays += [(player, match["game"], match["at"]) for match in accounts["matches"] for player in match["players"]]
    games: dict[int, set] = {player: set() for player in players}
    first: dict[int, int] = {}
    days: dict[int, set] = {player: set() for player in players}
    for player, game, at in plays:
        games[player].add(SAME_SPORT.get(game, game))
        first[player] = min(first.get(player, at), at)
        days[player].add(day_of(at))
    for player, day in accounts["earned_days"]:
        days[player].add(day)
    today = day_of(now)
    next_day = [player for player, info in players.items() if today > day_of(info["created"]) + 1]
    week = [player for player, info in players.items() if today > day_of(info["created"]) + RETURN_WINDOW]

    def back(player: int, last: int) -> bool:
        start = day_of(players[player]["created"])
        return any(start < day <= start + last for day in days[player])

    by_game = {}
    for player, game, _at in plays:
        row = by_game.setdefault(game, {"plays": 0, "players": set()})
        row["plays"] += 1
        row["players"].add(player)
    by_day: dict[int, dict] = {}
    for info in players.values():
        by_day.setdefault(day_of(info["created"]), {"new": 0, "active": set(), "plays": 0})["new"] += 1
    for player, active in days.items():
        for day in active:
            by_day.setdefault(day, {"new": 0, "active": set(), "plays": 0})["active"].add(player)
    for _player, _game, at in plays:
        by_day[day_of(at)]["plays"] += 1
    return {
        "accounts": len(players),
        "steps": [("Tạo tài khoản", len(players)),
                  ("Tạo nhân vật", sum(1 for info in players.values() if info["avatar"])),
                  ("Xong nhiệm vụ đầu", len(accounts["quest"])),
                  ("Có ít nhất một lượt chơi được lưu", len(first)),
                  (f"Chơi từ {GAMES_TRIED} trò trở lên", sum(1 for tried in games.values() if len(tried) >= GAMES_TRIED)),
                  ("Hoạt động từ 2 ngày trở lên", sum(1 for active in days.values() if len(active) >= 2))],
        "first_play_minutes": statistics.median((first[p] - players[p]["created"]) / 60 for p in first) if first else None,
        "returns": [("Hôm sau", len(next_day), sum(1 for p in next_day if back(p, 1))),
                    (f"Trong {RETURN_WINDOW} ngày sau ngày đầu", len(week), sum(1 for p in week if back(p, RETURN_WINDOW)))],
        "by_game": [(game, row["plays"], len(row["players"])) for game, row in by_game.items()],
        "by_day": [(day, row["new"], len(row["active"]), row["plays"]) for day, row in sorted(by_day.items())],
        "matches": len(accounts["matches"]), "rated": sum(1 for match in accounts["matches"] if match["rated"]),
        "left": sum(1 for match in accounts["matches"] if match["left"]),
        "friend_pairs": len(accounts["friends"]), "with_friends": len({p for pair in accounts["friends"] for p in pair}),
    }


def render_funnel(data: dict, min_players: int = MIN_PLAYERS) -> list[str]:
    total = data["accounts"]
    lines = ["", "## Phễu người chơi", ""]
    if total == 0:
        return lines + ["Chưa có tài khoản nào."]
    lines += [few(total, min_players), "| Bước | Tài khoản | Tỉ lệ |", "|---|---|---|"]
    lines += [f"| {name} | {count} | {share(count, total, total, min_players)} |" for name, count in data["steps"]]
    if data["first_play_minutes"] is not None:
        lines += ["", f"Từ lúc tạo tài khoản tới khi lượt chơi đầu được lưu: trung vị {data['first_play_minutes']:.1f} phút "
                      "(tính tới lúc lượt đó kết thúc)."]
    lines += ["", "### Quay lại", "", "| | Tài khoản đã đủ thời gian | Có quay lại | Tỉ lệ |", "|---|---|---|---|"]
    for name, eligible, returned in data["returns"]:
        lines.append(f"| {name} | {eligible} | {returned} | {share(returned, eligible, eligible, min_players)} |")
    lines += ["", "### Theo trò", ""]
    if data["by_game"]:
        lines += ["| Trò | Lượt | Người chơi |", "|---|---|---|"]
        lines += [f"| {GAMES.get(game, game)} | {plays} | {players} |" for game, plays, players in data["by_game"]]
    else:
        lines.append("Chưa có lượt nào được lưu.")
    lines += ["", "### Theo ngày", "", "| Ngày | Tài khoản mới | Người hoạt động | Lượt chơi |", "|---|---|---|---|"]
    lines += [f"| {day_text(day)} | {new} | {active} | {plays} |" for day, new, active, plays in data["by_day"]]
    lines += ["", "### Người với người", "",
              f"{data['matches']} trận online ({data['rated']} trận tính Elo, {data['left']} trận có người bỏ giữa chừng). "
              f"{data['friend_pairs']} cặp bạn bè, {data['with_friends']} tài khoản có ít nhất một người bạn."]
    return lines


def few(people: int, min_players: int) -> str:
    """The sample's size, and what it is too small for; a paragraph above a table."""
    text = f"Cỡ mẫu: {people} người."
    return text + (f" Dưới {min_players} người nên không in tỉ lệ." if people < min_players else "") + "\n"


def load_visits(folder: str, since: int = 0) -> list[dict]:
    """The server's measured visits (ServerMeasure) from Unix time `since`, each with its `day` (YYYY-MM-DD); a line that
    does not parse is skipped."""
    first = day_text(day_of(since))
    visits = []
    for path in sorted(Path(folder).glob("*.jsonl")):
        if not re.fullmatch(r"\d{4}-\d\d-\d\d", path.stem) or path.stem < first:
            continue
        for text in path.read_text(encoding="utf-8").splitlines():
            try:
                line = json.loads(text)
            except json.JSONDecodeError:
                continue
            if isinstance(line, dict):
                visits.append({**line, "day": path.stem})
    return visits


def people_of(visits: list[dict]) -> list[list[dict]]:
    """The visits of each person of each day, in order. Someone who never logged in is one opened page; a connection
    that neither opened a page nor logged in (a reconnect) is nobody."""
    people: dict[tuple, list[dict]] = {}
    for number, visit in enumerate(visits):
        if visit.get("p"):
            people.setdefault((visit["day"], visit["p"]), []).append(visit)
        elif "load" in visit:
            people[(visit["day"], number)] = [visit]
    return list(people.values())


def measured(visits: list[dict]) -> dict:
    """What the measured visits say: how far people got, the first quest step by step, the games, links and numbers."""
    people = people_of(visits)

    def reached(key: str) -> int:
        return sum(1 for person in people if any(key in visit for visit in person))

    def finished(person: list[dict]) -> bool:
        return any(counts[1] > 0 for visit in person for counts in visit.get("plays", {}).values())

    # New players: nothing of the quest was done when they first logged in that day.
    new = [person for person in people if person[0].get("from") == 0]
    steps = []
    before = len(new)
    for number, name in enumerate(QUEST_STEPS, 1):
        done = [visit for person in new for visit in person if str(number) in visit.get("steps", {})]
        times = []
        for visit in done:
            start = visit.get("campus") if number == 1 else visit["steps"].get(str(number - 1))
            if start is not None:
                times.append(visit["steps"][str(number)] - start)
        steps.append({"name": name, "started": before, "done": len(done), "seconds": statistics.median(times) if times else None})
        before = len(done)
    games: dict[str, dict] = {}
    for person in people:
        for visit in person:
            for game, (started, ended) in visit.get("plays", {}).items():
                row = games.setdefault(game, {"started": 0, "finished": 0, "people": set()})
                row["started"] += started
                row["finished"] += ended
                row["people"].add(id(person))
    joined = [visit for person in people for visit in person if "campus" in visit]

    def median(key: str, rows: list[dict]) -> tuple:
        values = [visit[key] for visit in rows if key in visit]
        return (statistics.median(values) if values else None, len(values))

    return {
        "people": len(people), "days": len({visit["day"] for visit in visits}),
        "reached": [("Mở game (qua màn tiêu đề)", len(people)), ("Đăng nhập (bấm, hoặc tự vào lại)", reached("asked")), ("Vào trường", reached("campus")),
                    ("Bắt đầu một lượt chơi", reached("first_play")),
                    ("Chơi xong một lượt", sum(1 for person in people if finished(person)))],
        "new": len(new), "steps": steps,
        "games": [(game, row["started"], row["finished"], len(row["people"])) for game, row in games.items()],
        "links": [(name, sum(1 for visit in visits if visit.get("link") == kind),
                   sum(1 for visit in visits if visit.get("link") == kind and "campus" in visit))
                  for name, kind in (("Link trận", "match"), ("Link phòng", "room"))],
        "load": median("load", [visit for visit in visits if visit.get("load")]), "fps": median("fps", joined),
        "ping": median("ping", joined), "ping95": median("ping95", joined), "len": median("len", joined), "room": median("room", joined),
    }


def render_measured(data: dict, min_players: int = MIN_PLAYERS) -> list[str]:
    people = data["people"]
    lines = ["", "## Đo ẩn danh", ""]
    if people == 0:
        return lines + ["Chưa có lượt nào được đo."]
    lines += [f"{data['days']} ngày có số đo. Mỗi người mang một mã ngẫu nhiên mới mỗi ngày, nên một người chơi hai ngày đếm là hai.",
              "", few(people, min_players), "| Bước | Người | Tỉ lệ |", "|---|---|---|"]
    lines += [f"| {name} | {count} | {share(count, people, people, min_players)} |" for name, count in data["reached"]]
    lines += ["", "### Nhiệm vụ đầu, từng bước", "", few(data["new"], min_players),
              "| Bước | Tới bước này | Làm xong | Dừng lại | Trung vị |", "|---|---|---|---|---|"]
    for step in data["steps"]:
        time_text = f"{step['seconds']:.0f} giây" if step["seconds"] is not None else "–"
        lines.append(f"| {step['name']} | {step['started']} | {count_of(step['done'], step['started'], step['started'], min_players)} | "
                     f"{step['started'] - step['done']} | {time_text} |")
    lines += ["", "### Lượt chơi bắt đầu và kết thúc", ""]
    if data["games"]:
        lines += ["| Trò | Bắt đầu | Chơi xong | Người |", "|---|---|---|---|"]
        lines += [f"| {GAMES.get(game, game)} | {started} | {count_of(ended, started, players, min_players)} | {players} |"
                  for game, started, ended, players in data["games"]]
    else:
        lines.append("Chưa có lượt nào.")
    lines += ["", "### Link mời và lượt vào", "", "| | Lượt mở | Vào tới trường |", "|---|---|---|"]
    lines += [f"| {name} | {opened} | {joined} |" for name, opened, joined in data["links"]]
    lines += ["", "| Trung vị | Giá trị | Số lượt đo |", "|---|---|---|"]
    for name, key, unit, scale in (("Thời gian tải", "load", "giây", 1000), ("Độ dài một lượt vào", "len", "phút", 60),
                                   ("Người trong phòng lúc rời", "room", "người", 1), ("Khung hình", "fps", "FPS", 1),
                                   ("Ping", "ping", "ms", 1), ("Ping, phân vị 95 của mỗi lượt", "ping95", "ms", 1)):
        value, count = data[key]
        lines.append(f"| {name} | {f'{value / scale:.1f} {unit}' if value is not None else '–'} | {count} |")
    return lines


def render(rounds: list[dict], min_players: int = MIN_PLAYERS, funnel_data: dict | None = None,
           visits: list[dict] | None = None) -> str:
    players = {r["player"] for r in rounds}
    lines = ["# Báo cáo playtest", "",
             f"{len(rounds)} lượt chơi đã lưu của {len(players)} người chơi."]
    if len(players) < min_players:
        lines += ["", f"**Chưa đủ người chơi:** cần ít nhất {min_players}, mới có {len(players)}. "
                      "Các bảng dưới chỉ để tham khảo, chưa đủ để chỉnh độ khó."]
    lines += ["", "## Đấu với máy", ""]
    npc = npc_rows(rounds, min_players)
    if npc:
        lines += ["| Trò | Mức | Trận | Người chơi | Thắng | Khoảng đề xuất | Điểm TB (người – máy) | Nhận xét |",
                  "|---|---|---|---|---|---|---|---|"]
        for row in npc:
            low, high = row["band"]
            lines.append(f"| {NPC_GAMES[row['game']]} | {LEVELS[row['level']]} | {row['matches']} | {row['players']} | "
                         f"{count_of(row['wins'], row['matches'], row['players'], min_players)} | {low:.0%}–{high:.0%} | {row['mine']:.1f} – {row['theirs']:.1f} | "
                         f"{row['verdict']} |")
    else:
        lines.append("Chưa có trận nào được lưu.")
    lines += ["", "## Ném bóng", ""]
    shootout = shootout_row(rounds)
    if shootout:
        lines += ["| Lượt | Người chơi | Điểm TB | Điểm trung vị | Số quả vào TB | Lượt đạt 20 quả |", "|---|---|---|---|---|---|",
                  f"| {shootout['rounds']} | {shootout['players']} | {shootout['points_mean']:.1f} | "
                  f"{shootout['points_median']:.1f} | {shootout['makes_mean']:.1f} | {count_of(shootout['headband'], shootout['rounds'], shootout['players'], min_players)} |"]
    else:
        lines.append("Chưa có lượt nào được lưu.")
    lines += ["", "## Piano", ""]
    piano = piano_rows(rounds)
    if piano:
        lines += ["| Bài : mức | Lượt | Người chơi | Chính xác TB |", "|---|---|---|---|"]
        lines += [f"| {row['variant']} | {row['plays']} | {row['players']} | {row['accuracy']:.0%} |" for row in piano]
    else:
        lines.append("Chưa có lượt nào được lưu.")
    lines += ["", "## Lớp học", ""]
    classroom = classroom_rows(rounds)
    if classroom:
        lines += ["| Môn / chế độ | Lượt | Người chơi | Đúng TB | Đạt mục tiêu | Điểm TB |", "|---|---|---|---|---|---|"]
        lines += [f"| {row['subject']} | {row['lessons']} | {row['players']} | {row['accuracy']:.0%} | {count_of(row['passed'], row['lessons'], row['players'], min_players)} | "
                  f"{row['score']:.0f} |" for row in classroom]
    else:
        lines.append("Chưa có buổi nào được lưu.")
    if funnel_data is not None:
        lines += render_funnel(funnel_data, min_players)
    if visits is not None:
        lines += render_measured(measured(visits), min_players)
    return "\n".join(lines) + "\n"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--db", required=True, help="the server's accounts database (uiters.db)")
    parser.add_argument("--since", default="", help="only rounds from this day on (YYYY-MM-DD, Vietnam time)")
    parser.add_argument("--min-players", type=int, default=MIN_PLAYERS, help="people a table needs before shares are printed and a level is judged")
    parser.add_argument("--measure", default="", help="the folder of the server's measurements (default: `measure` beside the database)")
    args = parser.parse_args(argv)
    if not Path(args.db).is_file():
        print(f"ERROR: no database at {args.db}", file=sys.stderr)
        return 1
    since = 0
    if args.since:
        day = datetime.datetime.strptime(args.since, "%Y-%m-%d").replace(tzinfo=TIME_ZONE)
        since = int(day.timestamp())
    rounds = load_rounds(args.db, since)
    accounts = load_accounts(args.db, since)
    folder = Path(args.measure) if args.measure else Path(args.db).resolve().parent / "measure"
    visits = load_visits(str(folder), since) if folder.is_dir() else None
    sys.stdout.write(render(rounds, args.min_players, funnel(rounds, accounts, int(time.time())) if accounts else None, visits))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
