"""The five online sports between two real clients: a match that ended is in the database once, also when the server is
killed around the moment it is saved."""
from __future__ import annotations

import signal
import time

from case import Case
from processes import Bots, Server, database_faults, rows

HOST, GUEST = "Hoang Nam", "Ngoc Anh"
## NetMatchLobby.Action.
READY, START, LEAVE, RANKED, LOCAL = 5, 6, 7, 13, 14
CAMPUS, FLOOR = "", "level_toa_a_f2"
## game → (level, where to stand, court, how to open it). Basketball is only rated through its own court flow.
SPORTS = {
    "basketball_versus": (CAMPUS, (400, -1826), "loc_basketball_court_1", LOCAL),
    "football": (CAMPUS, (30, -2150), "loc_football_pitch", RANKED),
    "badminton": (CAMPUS, (-1984, -1900), "loc_badminton_court_2", RANKED),
    "pool": (FLOOR, (272, 600), "loc_pool_toa_a_1", RANKED),
    "pingpong": (FLOOR, (80, 140), "loc_pingpong_toa_a_1", RANKED),
}


def told(bots: Bots, name: str, kind: str, since: int) -> list[dict]:
    return [event["data"] for event in bots.heard("match", name, since) if event["kind"] == kind]


def start_match(case: Case, bots: Bots, game: str) -> int:
    """Both players walk up and start; the place in the events where the match began."""
    level, at, court, opening = SPORTS[game]
    placed = bots.all("place", [HOST, GUEST], level=level, at=at)
    case.require(all(answer["ok"] for answer in placed.values()), f"{game}: both stand at {court}")
    since = bots.mark()

    def ask(name: str, action: int, value: str = "", target: int = 0) -> None:
        bots.do("match", name, action=action, value=value, target=target, game=game)

    ask(HOST, opening, court)
    case.must(lambda: told(bots, HOST, "lobby", since), 5, f"{game}: the table opens")
    ask(GUEST, opening, court)
    case.until(lambda: any(len(lobby["names"]) == 2 for lobby in told(bots, HOST, "lobby", since)), 5, f"{game}: the guest sits down")
    ask(HOST, READY, "", 1)
    ask(GUEST, READY, "", 1)
    case.until(lambda: any(all(lobby["ready"]) for lobby in told(bots, HOST, "lobby", since)), 5, f"{game}: both are ready")
    ask(HOST, START)
    case.must(lambda: all(told(bots, name, "start", since) for name in (HOST, GUEST)), 10, f"{game}: the match starts for both")
    return since


def give_up(bots: Bots, game: str) -> int:
    """Sent, not waited for: the number of the order."""
    return bots.order("match", GUEST, action=LEAVE, value="", target=0, game=game)


def saved(server: Server) -> list[tuple]:
    return rows(server.db, "SELECT id, game, winner, rated FROM matches ORDER BY id")


def books_balance(case: Case, server: Server, message: str) -> None:
    """Whatever was written was written whole: a match with its two players and, when rated, their ratings."""
    case.equal(database_faults(server.db), [], f"{message}: the database is sound")
    case.equal(rows(server.db, "SELECT m.id FROM matches m LEFT JOIN match_players p ON p.match_id = m.id "
                               "GROUP BY m.id HAVING COUNT(p.player_id) != 2"), [], f"{message}: every match has its two players")
    case.equal(rows(server.db, """SELECT r.player_id, r.game, r.wins, r.losses FROM ratings r WHERE r.wins + r.losses !=
            (SELECT COUNT(*) FROM matches m JOIN match_players p ON p.match_id = m.id
             WHERE p.player_id = r.player_id AND m.game = r.game AND m.rated = 1)"""), [],
               f"{message}: wins and losses are the rated matches played")
    case.equal(rows(server.db, """SELECT p.player_id, p.match_id FROM match_players p JOIN matches m ON m.id = p.match_id
            JOIN ratings r ON r.player_id = p.player_id AND r.game = m.game
            WHERE m.id = (SELECT MAX(n.id) FROM matches n WHERE n.game = m.game AND n.rated = 1) AND r.rating != p.rating_after"""),
               [], f"{message}: a rating is what the last match left")


def matches(case: Case) -> None:
    server = case.server()
    bots = case.bots(HOST, GUEST)
    case.enter(bots, server.url, [HOST, GUEST])
    for count, game in enumerate(SPORTS, 1):
        since = start_match(case, bots, game)
        case.equal(len(saved(server)), count - 1, f"{game}: nothing is saved while it is played")
        give_up(bots, game)
        case.until(lambda: told(bots, HOST, "end", since), 15, f"{game}: the host is told the end")
        ends = told(bots, HOST, "end", since)
        case.check(len(ends) == 1 and ends[0]["winner"] == 0 and ends[0]["saved"] is True,
                   f"{game}: the player who stayed has won, once, and it is saved ({[(e['winner'], e['saved']) for e in ends]})")
        if game == list(SPORTS)[-1]:
            break  # this one is followed by a power cut
        case.equal(saved(server)[count - 1:], [(count, game, 0, int(SPORTS[game][3] == RANKED))], f"{game}: one row in the database")
        # NetMatchLobby requests: eight at once, then one a second; and the guest's result page closes.
        time.sleep(2.5)
    server.end(signal.SIGKILL)
    case.equal([row[1] for row in saved(server)], list(SPORTS), "Killed right after the last \"saved\": the five matches are there, once each")
    books_balance(case, server, "Killed after a save")

    # Killed at any moment around the save: there or not, but never half.
    kept = 0
    rounds = 20 if case.long else 3
    for number in range(rounds):
        server.start()
        case.must(lambda: all(state["in_room"] for state in bots.state().values()), 30, f"Round {number + 1}: both are back")
        before = len(saved(server))
        since = start_match(case, bots, "football")
        wait = case.rng.uniform(0, 0.05)
        leaving = give_up(bots, "football")
        time.sleep(wait)
        server.end(signal.SIGKILL)
        bots.answer(leaving)
        time.sleep(0.2)  # what the server had sent is still on its way to the clients
        now = len(saved(server))
        told_saved = any(end["saved"] for end in told(bots, HOST, "end", since))
        case.check(now in (before, before + 1), f"Round {number + 1}: at most one match more ({before} -> {now})")
        case.check(not told_saved or now == before + 1, f"Round {number + 1}: a match told as saved is saved (killed after {wait * 1000:.0f} ms)")
        books_balance(case, server, f"Round {number + 1}")
        kept += now - before
    case.metrics["kills_that_kept_the_match"] = kept
    server.start()
    case.until(lambda: all(state["in_room"] for state in bots.state().values()), 30, "The players come back at the end")
