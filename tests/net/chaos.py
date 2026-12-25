"""Players behind a bad link (proxy.py) in one room with players whose link is good: everybody ends up with the same
room, each line of chat is said once, and the others notice nothing."""
from __future__ import annotations

import math
import statistics
import time

from case import Case
from crowd import PING_BASE_SECONDS, lines, positions_agree, same_room
from processes import Bots, Server, wait_until

FAR = ["Far Lan", "Far Minh", "Far Huy"]
NEAR = ["Near An", "Near Binh", "Near Chi"]
NEW = "Newly Come"


def _just_arrived(case: Case, server: Server) -> Bots:
    """A player in a room of its own whose link goes dead before the server's first keepalive."""
    proxy, bots = case.proxy(server), case.bots(NEW)
    for _attempt in range(5):
        case.enter(bots, proxy.url, [NEW], "new")
        proxy.freeze()
        if not bots.state()[NEW]["keepalive"]:
            return bots
        # The round of keepalives fell into the moment between: once more.
        bots.do("leave", NEW, logout=False)
    case.require(False, "A link can be frozen before the first keepalive")


def chaos(case: Case) -> None:
    server = case.server(probe=True)
    case.closes_rooms = True
    proxy = case.proxy(server)
    far, near = case.bots(*FAR), case.bots(*NEAR)
    both = [far, near]
    everybody = [*FAR, *NEAR]
    case.enter(near, server.url, NEAR)
    case.enter(far, proxy.url, FAR)
    same_room(case, both, everybody, 15, "Six players in one room")
    start = near.mark()
    said: list[tuple[str, str]] = []
    pings: list[int] = []

    def talk(rounds: int, note: str) -> None:
        for number in range(rounds):
            for name in everybody:
                text = f"{note} {number} from {name}"
                said.append((name, text))
                (far if name in FAR else near).do("say", name, text=text)
            time.sleep(1.1)  # ChatRules.RATE_PER_SECOND: what is said faster is refused

    def walk(on: bool) -> None:
        far.do("walk", bots=FAR, on=on)
        near.do("walk", bots=NEAR, on=on)

    def near_pings(before: dict[str, dict]) -> list[int]:
        return [ping for name, state in near.state().items() for ping in state["pings"][len(before[name]["pings"]):]]

    def all_said(message: str) -> None:
        """Every line reaches the players with a good link once; the senders have none left to send."""
        case.until(lambda: all(len(lines(near, name, start)) >= len(said) for name in NEAR)
                   and not any(state["unsent"] for state in far.state().values()), 20, f"{message}: every line arrives")
        for name in NEAR:
            got = lines(near, name, start)
            case.same_items(got, said, f"{message}: {name} reads each line once")
        case.equal(len({tuple(lines(near, name, start)) for name in NEAR}), 1, f"{message}: in the same order")

    # A ping holds the wait for a frame at both ends, so it depends on this machine too: what it is with good links only.
    before = near.state()
    walk(True)
    time.sleep(PING_BASE_SECONDS)
    base = statistics.median(near_pings(before) or [0])

    # --- slow ---
    before, far_before = near.state(), far.state()
    proxy.slow(80, 60)
    talk(4, "slow")
    walk(False)
    slow = [ping for name, state in far.state().items() for ping in state["pings"][len(far_before[name]["pings"]) + 1:]]
    pings += near_pings(before)
    case.check(slow and statistics.median(slow) >= 160, f"80-140 ms each way shows in their ping (median {statistics.median(slow or [0])} ms)")
    positions_agree(case, server, both, everybody, "Slow link: everybody is where they stopped")
    all_said("Slow link")
    proxy.slow(0)

    # --- stalled for less than NetClient.SILENCE_SECONDS ---
    before = near.state()
    walk(True)
    proxy.stall(True)
    # Three each: held up together they arrive together, and more than ChatRules.BURST at once is refused.
    talk(3, "stalled")
    time.sleep(2)
    proxy.stall(False)
    walk(False)
    pings += near_pings(before)
    all_said("After a stall")
    # They walked on for 5 s that the server knows nothing of: it lets them catch up by at most
    # NetMovementRules.MAX_BUDGET (49 px) at each of their reports, one a second while they stand.
    positions_agree(case, server, both, everybody, "After a stall: everybody is where they stopped", 15)
    case.equal([state["lost"] for state in far.state().values()], [0, 0, 0], "A short stall costs no connection")

    # --- cut in the middle of a line, far from the gate where a newcomer starts ---
    placed = far.all("place", FAR, level="", at=(384, -1826))
    case.require(all(answer["ok"] for answer in placed.values()), "The three went to the shootout")
    for number in range(1, (4 if case.long else 1) + 1):
        before = near.state()
        places = {name: (state["x"], state["y"]) for name, state in far.state().items()}
        for name in FAR:
            said.append((name, f"cut {number} from {name}"))
            far.do("say", name, text=said[-1][1])
        case.equal(proxy.cut(), len(FAR), "The proxy resets the three connections")
        case.until(lambda: all(state["lost"] == number and state["in_room"] for state in far.state().values()), 30,
                   "The three lose their connection and come back by themselves")
        same_room(case, both, everybody, 10, "After a cut: everybody sees the same six")
        case.equal({state["room"] for state in far.state().values()}, {"UIT"}, "In the same room")
        # The server holds where each stood: they do not start at the gate again (NET-08).
        def moved() -> dict[str, float]:
            return {member["name"]: math.dist(places[member["name"]], (member["x"], member["y"]))
                    for member in server.members() if member["name"] in places}

        wait_until(lambda: len(moved()) == len(FAR), 2)  # the probe looks every 0.2 s
        found = moved()
        case.check(len(found) == len(FAR) and max(found.values()) < 5, f"And where they stood ({found})")
        all_said("After a cut")
        pings += near_pings(before)

    # --- half-open: the phones left the network without a word ---
    case.until(lambda: all(state["keepalive"] for state in far.state().values()), 10, "The three heard the server's keepalive")
    new = _just_arrived(case, server)
    lost = far.state()[FAR[0]]["lost"]
    before = near.state()
    case.equal(proxy.freeze(), len(FAR), "The proxy freezes the three connections")
    frozen = time.monotonic()
    case.until(lambda: all(state["lost"] == lost + 1 for state in far.state().values()), 25,
               "The three notice the silence (NetClient.SILENCE_SECONDS)")
    case.check(time.monotonic() - frozen > 8, "Not at the first missed message")
    case.until(lambda: all(state["in_room"] for state in far.state().values()), 30, "They come back on new connections")
    # The server may still hold the old connections: the new login takes the session over.
    same_room(case, both, everybody, 10, "Half-open: nobody is there twice")
    noticed = wait_until(lambda: new.state()[NEW]["lost"] == 1, frozen + 22 - time.monotonic())
    case.known_bug("TB-15", noticed, "A player whose link dies right after the login, before the first keepalive, notices the "
                   f"silence as the others do (not after {time.monotonic() - frozen:.0f} s)")
    new.close()
    # The dead connection of the newcomer is still open for the server.
    case.until(lambda: server.status().get("online") in (6, 7), 12, "status.json counts nobody twice")
    talk(1, "after")
    all_said("After half-open links")
    pings += near_pings(before)

    states = {**far.state(), **near.state()}
    case.equal([name for name in everybody if states[name]["most_alike"] > 1], [], "Nobody was ever seen twice at once")
    case.equal([states[name]["lost"] for name in NEAR], [0, 0, 0], "The players with a good link never lost theirs")
    median = statistics.median(pings) if pings else math.inf
    limit = max(100, 2 * base + 50)
    case.check(median < limit, f"And kept their ping (median {median} ms of {len(pings)}, before {base} ms, limit {limit:g} ms)")
    case.metrics.update(near_ping_ms=median, near_ping_before_ms=base, slow_ping_ms=statistics.median(slow or [0]))
    # The server closes the frozen connections in the end: nothing stays for a phone that is gone.
    if case.long:
        case.until(lambda: sorted(member["name"] for member in server.members()) == sorted(everybody), 75, "Only the six are logged in")
        case.until(lambda: server.sockets() <= 7, 10, "The dead connections are closed")
