"""A full room and the player after it, private rooms beside it, and what everybody sees and reads."""
from __future__ import annotations

import math
import statistics
import time

from case import KNOWN_ERRORS, Case
from processes import Bots, Server, wait_until
from proxy import Proxy

ROOM_SIZE = 20  # RoomRules.MAX_PLAYERS
LINES_EACH = 4
## How long the pings are measured before a disturbance: three of each player (NetClient.PING_SECONDS).
PING_BASE_SECONDS = 6.5
CLOSED_ROOM_TRIES = 5


def names_seen(state: dict) -> list[str]:
    return sorted(member["name"] for member in state["members"])


def same_room(case: Case, processes: list[Bots], expected: list[str], seconds: float, message: str) -> bool:
    """Every client of `expected` sees exactly those, each once."""
    want = sorted(expected)

    def wrong() -> dict[str, list[str]]:
        states = {name: state for bots in processes for name, state in bots.state().items() if name in expected}
        return {name: names_seen(state) for name, state in states.items() if names_seen(state) != want}

    if wait_until(lambda: not wrong(), seconds, 0.1):
        return case.check(True, message)
    return case.check(False, f"{message} (within {seconds:g} s): expected {want}, but {wrong()}")


def positions_agree(case: Case, server: Server, processes: list[Bots], names: list[str], message: str, seconds: float = 5) -> None:
    """Everybody stands still: each player is where its own client put it, for the server and for every other client."""
    def furthest() -> float:
        states = {name: state for bots in processes for name, state in bots.state().items()}
        truth = {name: (states[name]["x"], states[name]["y"]) for name in names}
        copies = [member for name in names for member in states[name]["members"]] \
            + [member for member in server.members() if member["name"] in truth]
        return max(math.dist(truth[member["name"]], (member["x"], member["y"])) for member in copies if member["name"] in truth)

    # A position that moved less than half a pixel is only sent again a second later (NetClient.POSITION_KEEPALIVE).
    wait_until(lambda: furthest() < 2.0, seconds, 0.1)
    distance = furthest()
    case.check(distance < 2.0, f"{message} (furthest {distance:.2f} px)")


def closed_rooms(case: Case, server: Server) -> None:
    """A player alone in a private room walks on while it joins the shared one: its room closes behind it, and what it sent
    before it heard so arrives after that. The stall puts both into one packet, which a slow link does by itself. The server
    may still read them in two frames and find no room for the positions at all, so only several tries without an error say
    that the bug is gone."""
    name, proxy = "Mover One", case.proxy(server)
    bots = case.bots(name)
    errors = tries = 0
    while errors == 0 and tries < CLOSED_ROOM_TRIES:
        if tries:
            bots.do("leave", name, logout=False)
        errors = _close_behind(case, server, proxy, bots, name)
        tries += 1
    case.known_bug("TB-16", errors == 0, f"Positions for a room that has just closed are ignored ({errors} script errors, try {tries})")
    bots.close()


def _close_behind(case: Case, server: Server, proxy: Proxy, bots: Bots, name: str) -> int:
    """One try; the script errors it left."""
    case.enter(bots, proxy.url, [name], "new")
    bots.do("walk", bots=[name], on=True)
    # Once a position has arrived, the client names its room by the short number both sides agreed on.
    seen = {member["x"] for member in server.members() if member["name"] == name}
    case.until(lambda: {member["x"] for member in server.members() if member["name"] == name} - seen, 5, "It walks there")
    start = server.log.size()
    proxy.stall(True)
    joining = bots.order("enter", name, url=proxy.url, room="UIT")
    time.sleep(1)  # some twenty positions
    proxy.stall(False)
    bots.answer(joining)
    case.until(lambda: bots.state()[name]["room"].startswith("UIT"), 10, "A player leaves its private room for the shared one")
    # The positions may come a moment after the join.
    return len(wait_until(lambda: KNOWN_ERRORS["TB-16"].findall(server.log.text(start)), 1))


def lines(bots: Bots, name: str, since: int) -> list[tuple[str, str]]:
    return [(event["from"], event["text"]) for event in bots.heard("chat", name, since)]


def crowd(case: Case) -> None:
    server = case.server(probe=True)
    case.closes_rooms = True
    # Two digits: RoomRules.is_taken counts a letter typed twice in a row once.
    members = [f"Crowd {number:02}" for number in range(ROOM_SIZE)]
    late, pair_a, pair_b = "Late One", ["Secret A", "Secret B"], ["Hidden A", "Hidden B"]
    left, right = case.bots(*members[:10], late), case.bots(*members[10:], *pair_a, *pair_b)
    both = [left, right]
    case.enter(left, server.url, members[:10])
    case.enter(right, server.url, members[10:])
    case.equal(case.enter(left, server.url, [late])[late]["room"], "UIT2", "The 21st player is put in UIT2")
    same_room(case, both, members, 15, "The twenty see the same twenty")
    same_room(case, both, [late], 5, "The 21st sees only itself")
    codes = []
    for owner, guest in (pair_a, pair_b):
        code = case.enter(right, server.url, [owner], "new")[owner]["room"]
        case.enter(right, server.url, [guest], code)
        codes.append(code)
    same_room(case, both, pair_a, 10, "A private room holds its two")
    same_room(case, both, pair_b, 10, "And so does the other one")

    everybody = [*members, late, *pair_a, *pair_b]
    marks = {left: left.mark(), right: right.mark()}
    left.do("walk", bots=[*members[:10], late], on=True)
    right.do("walk", bots=[*members[10:], *pair_a, *pair_b], on=True)
    process_of = {name: left if name in members[:10] or name == late else right for name in everybody}
    # ChatRules: three lines at once, then one a second.
    for number in range(LINES_EACH):
        for name in everybody:
            process_of[name].do("say", name, text=f"line {number} of {name}")
        if number >= 2:
            time.sleep(1.2)

    def heard(name: str) -> list[tuple[str, str]]:
        return lines(process_of[name], name, marks[process_of[name]])

    def said(names: list[str]) -> list[tuple[str, str]]:
        return [(name, f"line {number} of {name}") for name in names for number in range(LINES_EACH)]

    case.until(lambda: all(len(heard(name)) >= ROOM_SIZE * LINES_EACH for name in members), 15,
               f"Everybody hears the {ROOM_SIZE * LINES_EACH} lines of the room")
    order = heard(members[0])
    case.same_items(order, said(members), "Each line of the room arrives once, and no line of another room")
    different = [name for name in members if heard(name) != order]
    case.equal(different, [], "Everybody hears the lines in the same order")
    for group in ([late], pair_a, pair_b):
        for name in group:
            case.same_items(heard(name), said(group), f"{name} hears its own room only")
    confirmed = [(event["bot"], event["text"]) for bots in both for event in bots.heard("confirmed", since=marks[bots])]
    case.same_items(confirmed, said(everybody), "Each speaker has each of its lines confirmed once")
    # A private room's code and members are not told to anyone outside it, by system lines and member lists either.
    outside = [event for bots in both for event in bots.events if event["bot"] in [*members, late]]
    secrets = [*codes, *pair_a, *pair_b]
    leaks = [event for event in outside if any(secret in str(event) for secret in secrets)]
    case.equal(leaks, [], "Nothing about the private rooms reaches the others")

    for bots in both:
        bots.do("walk", bots=[name for name in everybody if process_of[name] is bots], on=False)
    for group in (members, pair_a, pair_b):
        positions_agree(case, server, both, group, f"{len(group)} players who walked and stopped are where they stopped, for all")
    walked = [name for bots in both for name, state in bots.state().items() if abs(state["x"] + 4) + abs(state["y"] - 70) > 5]
    case.check(len(walked) >= len(everybody) - 2, f"They did walk ({len(walked)} of {len(everybody)})")
    states = {**left.state(), **right.state()}
    case.equal([name for name in everybody if states[name]["most_alike"] > 1], [], "Nobody was ever there twice")
    case.equal([name for name in everybody if states[name]["lost"]], [], "Nobody lost the connection")
    case.metrics["ping_ms_median"] = statistics.median(ping for state in states.values() for ping in state["pings"])
    case.metrics["server_rss_mb"] = round(server.rss_mb(), 1)

    closed_rooms(case, server)

    # Fourteen players lose their connection at the same moment (a school's Wi-Fi goes).
    start = server.log.size()
    right.kill()
    same_room(case, [left], members[:10], 15, "The others see ten leave")
    case.equal([name for name, state in left.state().items() if state["lost"]], [], "And stay connected themselves")
    errors = len(KNOWN_ERRORS["TB-13"].findall(server.log.text(start)))
    case.known_bug("TB-13", errors == 0, f"The server sends nothing to connections that are closed already ({errors} engine errors in the log)")
