"""Playtest report (audit Sprint 4): reads the server's accounts database and prints, in Markdown, what real players
did in the minigames, so the computer's levels can be balanced from results instead of guesses.

    python tools/playtest_report.py --db <path to uiters.db> [--since YYYY-MM-DD] [--min-players 5]

The database is opened read-only; a running server is not disturbed. The rows come from ServerScores:
matches against the computer (games `versus_npc` and `football_npc`, the level in `song_id`, the player's points in
`score`, the rest in `detail_json`: NpcMatchScoreGame), Ném bóng (`basketball_shootout`), the piano (`piano`) and
the classroom's lessons (`classroom`, the subject in `song_id`, saved by the server itself).

The win-rate bands are a proposal for the owner, not a rule of the game: a level reads as balanced when real players
win it about that often. A row is marked as too thin until it has `--min-players` players and three matches each.
Docs: docs/PLAYTEST.md.
"""
from __future__ import annotations

import argparse
import datetime
import json
import sqlite3
import statistics
import sys
from pathlib import Path

NPC_GAMES = {"versus_npc": "Bóng rổ đối kháng", "football_npc": "Bóng đá", "badminton_npc": "Cầu lông"}
LEVELS = {"easy": "Dễ", "normal": "Vừa", "hard": "Khó"}
# Proposed share of matches a real player should win at each level (low, high).
WIN_BANDS = {"easy": (0.60, 0.85), "normal": (0.40, 0.60), "hard": (0.15, 0.40)}
MATCHES_EACH = 3
# Vietnam time, as the server's weeks and days.
TIME_ZONE = datetime.timezone(datetime.timedelta(hours=7))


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


def npc_rows(rounds: list[dict], min_players: int = 5) -> list[dict]:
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
            rows.append({"game": game, "level": level, "matches": len(matches), "players": len(players), "win_rate": rate,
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
            "makes_mean": statistics.mean(makes), "headband": sum(1 for m in makes if m >= 20) / len(played)}


def piano_rows(rounds: list[dict]) -> list[dict]:
    rows = []
    for variant in sorted({r["variant"] for r in rounds if r["game"] == "piano"}):
        played = [r for r in rounds if r["game"] == "piano" and r["variant"] == variant]
        rows.append({"variant": variant, "plays": len(played), "players": len({r["player"] for r in played}),
                     "accuracy": statistics.mean(r["accuracy"] for r in played)})
    return rows


def classroom_rows(rounds: list[dict]) -> list[dict]:
    """One row per subject: lessons, players, mean share of right answers, share of lessons that count (passed)."""
    rows = []
    for subject in sorted({r["variant"] for r in rounds if r["game"] == "classroom"}):
        lessons = [r for r in rounds if r["game"] == "classroom" and r["variant"] == subject]
        rows.append({"subject": subject, "lessons": len(lessons), "players": len({r["player"] for r in lessons}),
                     "accuracy": statistics.mean(r["accuracy"] for r in lessons),
                     "passed": sum(1 for r in lessons if int(r["detail"].get("passed", 0)) == 1) / len(lessons),
                     "score": statistics.mean(r["score"] for r in lessons)})
    return rows


def render(rounds: list[dict], min_players: int = 5) -> str:
    players = {r["player"] for r in rounds}
    lines = ["# Báo cáo playtest", "",
             f"{len(rounds)} lượt chơi đã lưu của {len(players)} người chơi."]
    if len(players) < min_players:
        lines += ["", f"**Chưa đủ người chơi:** cần ít nhất {min_players}, mới có {len(players)}. "
                      "Các bảng dưới chỉ để tham khảo, chưa đủ để chỉnh độ khó."]
    lines += ["", "## Đấu với máy", ""]
    npc = npc_rows(rounds, min_players)
    if npc:
        lines += ["| Trò | Mức | Trận | Người chơi | Tỉ lệ thắng | Khoảng đề xuất | Điểm TB (người – máy) | Nhận xét |",
                  "|---|---|---|---|---|---|---|---|"]
        for row in npc:
            low, high = row["band"]
            lines.append(f"| {NPC_GAMES[row['game']]} | {LEVELS[row['level']]} | {row['matches']} | {row['players']} | "
                         f"{row['win_rate']:.0%} | {low:.0%}–{high:.0%} | {row['mine']:.1f} – {row['theirs']:.1f} | "
                         f"{row['verdict']} |")
    else:
        lines.append("Chưa có trận nào được lưu.")
    lines += ["", "## Ném bóng", ""]
    shootout = shootout_row(rounds)
    if shootout:
        lines += ["| Lượt | Người chơi | Điểm TB | Điểm trung vị | Số quả vào TB | Lượt đạt 20 quả |", "|---|---|---|---|---|---|",
                  f"| {shootout['rounds']} | {shootout['players']} | {shootout['points_mean']:.1f} | "
                  f"{shootout['points_median']:.1f} | {shootout['makes_mean']:.1f} | {shootout['headband']:.0%} |"]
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
        lines += ["| Môn | Buổi | Người chơi | Đúng TB | Buổi đạt | Điểm TB |", "|---|---|---|---|---|---|"]
        lines += [f"| {row['subject']} | {row['lessons']} | {row['players']} | {row['accuracy']:.0%} | {row['passed']:.0%} | "
                  f"{row['score']:.0f} |" for row in classroom]
    else:
        lines.append("Chưa có buổi nào được lưu.")
    return "\n".join(lines) + "\n"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--db", required=True, help="the server's accounts database (uiters.db)")
    parser.add_argument("--since", default="", help="only rounds from this day on (YYYY-MM-DD, Vietnam time)")
    parser.add_argument("--min-players", type=int, default=5, help="players a level needs before it is judged")
    args = parser.parse_args(argv)
    if not Path(args.db).is_file():
        print(f"ERROR: no database at {args.db}", file=sys.stderr)
        return 1
    since = 0
    if args.since:
        day = datetime.datetime.strptime(args.since, "%Y-%m-%d").replace(tzinfo=TIME_ZONE)
        since = int(day.timestamp())
    sys.stdout.write(render(load_rounds(args.db, since), args.min_players))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
