"""Players come, go, walk, chat and play for a long time: the server neither grows nor keeps sockets, and at the end the
room is as true as at the start. The memory is judged on Linux only: macOS takes pages back from a process at any time."""
from __future__ import annotations

import statistics
import sys
import time

from case import Case
from crowd import same_room
from matches import GUEST, HOST, books_balance, give_up, start_match, told

WALKERS = [f"Walker {number:02}" for number in range(8)]
SAMPLE_SECONDS = 5
GROWTH_MB_PER_HOUR = 60


def slope_per_hour(samples: list[tuple[float, float]]) -> float:
    """Least squares over (seconds, value)."""
    middle = statistics.fmean(at for at, _value in samples)
    mean = statistics.fmean(value for _at, value in samples)
    spread = sum((at - middle) ** 2 for at, _value in samples)
    return 3600 * sum((at - middle) * (value - mean) for at, value in samples) / spread if spread else 0.0


def soak(case: Case) -> None:
    server = case.server()
    case.closes_rooms = True
    players, walkers = case.bots(HOST, GUEST), case.bots(*WALKERS)
    case.enter(players, server.url, [HOST, GUEST])
    case.enter(walkers, server.url, WALKERS)
    walkers.do("walk", bots=WALKERS, on=True)
    base = server.sockets()
    began = time.monotonic()
    memory: list[tuple[float, float]] = []
    lines = matches = visits = 0
    home = set(WALKERS)
    while (now := time.monotonic() - began) < case.options.soak_seconds:
        case.require(server.is_alive(), f"The server is alive after {now:.0f} s")
        since = start_match(case, players, "football")
        give_up(players, "football")
        case.until(lambda: any(end["saved"] for end in told(players, HOST, "end", since)), 15, f"Match {matches + 1} is saved")
        matches += 1
        # Someone leaves and comes back: by the door, or as a new visit to a private room.
        name = case.rng.choice(WALKERS)
        walkers.do("leave", name, logout=case.rng.random() < 0.5)
        home.discard(name)
        room = case.rng.choice(["UIT", "new"])
        case.enter(walkers, server.url, [name], room)
        if room == "UIT":
            home.add(name)
        visits += 1
        for speaker in case.rng.sample(WALKERS, 3):
            walkers.do("say", speaker, text=f"line {lines} of {speaker}")
            lines += 1
        time.sleep(SAMPLE_SECONDS)
        memory.append((time.monotonic() - began, server.rss_mb()))
        case.say(f"memory {memory[-1][1]:.1f} MB, sockets {server.sockets()}")
    for name in sorted(set(WALKERS) - home):
        walkers.do("leave", name, logout=False)
        case.enter(walkers, server.url, [name])
    same_room(case, [players, walkers], [HOST, GUEST, *WALKERS], 20, "Everybody sees everybody at the end")
    refused = walkers.heard("chat_refused")
    case.equal(refused[:1], [], "No line was refused")
    case.until(lambda: server.sockets() <= base, 30, f"No socket is left over ({base} at the start)")
    books_balance(case, server, "After the soak")
    # The first third is caches filling up.
    steady = memory[len(memory) // 3:]
    growth = slope_per_hour(steady)
    case.metrics.update(matches=matches, visits=visits, rss_first_mb=round(memory[0][1], 1), rss_last_mb=round(memory[-1][1], 1),
                        rss_mb_per_hour=round(growth, 1))
    print(f"  soak: {matches} matches, {visits} visits, {memory[0][1]:.0f} -> {memory[-1][1]:.0f} MB, {growth:+.1f} MB an hour", flush=True)
    if sys.platform.startswith("linux") and case.options.soak_seconds >= 600:
        case.check(growth < GROWTH_MB_PER_HOUR, f"The memory grows by less than {GROWTH_MB_PER_HOUR} MB an hour ({growth:+.1f})")
