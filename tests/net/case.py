"""One scenario of tests/net while it runs: its processes, its checks and its log."""
from __future__ import annotations

import random
import re
import statistics
import sys
import time
from collections import Counter
from dataclasses import dataclass, field
from pathlib import Path

from processes import Bots, Gone, Server, wait_until
from proxy import Proxy

## Far below what a slow runner reaches; a player's figure jumps then for everybody.
SLOWEST_FPS = 15
SCRIPT_ERROR = re.compile(r"SCRIPT ERROR.*|Parse Error.*")
CRASH = r".*crashed with signal.*"
ANY_ERROR = re.compile(rf"^ERROR: .*|^{CRASH}", re.M)
## The game's own errors: push_error("NetServer: …"), and those of its database. The engine's errors about bad packets
## are written otherwise.
GAME_ERROR = re.compile(rf"^ERROR: [A-Z]\w+(?: Error)?: .*|^{CRASH}", re.M)

## What bugs of tests/known_bugs.json leave in a server's log whenever the timing is right. It is taken out before a log is
## judged, and counted in the metrics. test_net_tools.py fails when one of these is no longer a known bug: remove it then.
KNOWN_ERRORS = {
    "TB-13": re.compile(r'^ERROR: Condition "ready_state != STATE_OPEN" is true\..*', re.M),
    "TB-16": re.compile(r"^SCRIPT ERROR: Cannot call method 'is_server' on a null value\.\n\s+at: Net(?:Room|Match|Classroom)\._\w+ .*", re.M),
}
## What the engine says of a packet for a room that has just closed, with or without TB-16.
CLOSED_ROOM_NOISE = re.compile(r'^ERROR: (?:Node not found: "(?:[\w/]*/)?room_\w+.*|Failed to get path from RPC: (?:[\w/]*/)?room_\w+.*'
                               r"|Failed to get cached node from peer .*|Invalid packet received\. Requested node was not found\."
                               r'|Parameter "node" is null\.\n\s+at: process_simplify_path .*)', re.M)


class Stop(Exception):
    """The scenario cannot go on; its failure is noted already."""


@dataclass
class Options:
    godot: str
    long: bool
    seed: int
    folder: Path      # logs and databases of the scenarios
    home: Path
    server_binary: str = ""
    soak_seconds: int = 900
    packets: list[str] = field(default_factory=list)  # the lines of a saved sent.txt (fuzz.py)


class Case:
    def __init__(self, name: str, options: Options) -> None:
        self.name, self.options = name, options
        self.long = options.long
        # Its own numbers: running one scenario alone repeats what it did among the others.
        self.rng = random.Random(f"{options.seed}/{name}")
        self.folder = options.folder / name
        self.folder.mkdir(parents=True, exist_ok=True)
        self.checks = 0
        self.failures: list[str] = []
        self.known_bugs: list[str] = []
        self.metrics: dict[str, float] = {}
        self.servers: list[Server] = []
        self._bots: list[Bots] = []
        self._proxies: list[Proxy] = []
        ## Logs in which a script error is what the scenario is about.
        self.expects_script_errors: list[Server] = []
        ## Servers that get packets no client sends: the engine complains, the game itself must not.
        self.expects_engine_errors: list[Server] = []
        ## Servers that are started in a way that cannot work: their errors, and that they end, are what it is about.
        self.cannot_start: list[Server] = []
        ## The last player of a private room leaves it here while packets for it may be on their way (TB-16).
        self.closes_rooms = False
        ## Files that nobody needs when the scenario passes.
        self.for_failures: list[Path] = []
        self._began = time.monotonic()
        self._log = (options.folder / f"{name}.log").open("w", encoding="utf-8")

    def say(self, text: str) -> None:
        self._log.write(f"{time.monotonic() - self._began:7.2f}  {text}\n")
        self._log.flush()

    # --- checks ---

    def check(self, ok, message: str) -> bool:
        self.checks += 1
        self.say(f"{'ok  ' if ok else 'FAIL'}  {message}")
        if not ok:
            self.failures.append(message)
            print(f"  FAIL  {self.name}: {message}", flush=True)
        return bool(ok)

    def equal(self, actual, expected, message: str) -> bool:
        return self.check(actual == expected, message if actual == expected else
                          f"{message} (expected {expected!r}, got {actual!r})")

    def same_items(self, actual: list, expected: list, message: str) -> bool:
        """The same items, each as often, in any order; says which are missing or too many."""
        got, want = Counter(actual), Counter(expected)
        return self.check(got == want, message if got == want else
                          f"{message} (missing {list((want - got).elements())[:5]}, too many {list((got - want).elements())[:5]})")

    def require(self, ok, message: str) -> None:
        """A check nothing after it makes sense without."""
        if not self.check(ok, message):
            raise Stop

    def until(self, condition, seconds: float, message: str) -> bool:
        """`condition` becomes true within `seconds`."""
        return self.check(wait_until(condition, seconds), f"{message} (within {seconds:g} s)")

    def must(self, condition, seconds: float, message: str) -> None:
        """until() that nothing after it makes sense without."""
        if not self.until(condition, seconds, message):
            raise Stop

    def known_bug(self, bug: str, ok, message: str) -> None:
        """A bug recorded in tests/known_bugs.json; `ok` is what should hold. SceneTreeTest.known_bug, in Python."""
        self.checks += 1
        if ok:
            self.failures.append(f"{bug} looks fixed ({message}): use check() here and remove it from tests/known_bugs.json")
            print(f"  FAIL  {self.name}: {self.failures[-1]}", flush=True)
        else:
            self.known_bugs.append(bug)
            self.say(f"KNOWN BUG {bug}: {message}")
            print(f"KNOWN BUG {bug}: {message}", flush=True)

    # --- processes ---

    def server(self, *args: str, probe: bool = False, dev_login: bool = True, name: str = "server",
               start: bool = True) -> Server:
        server = Server(self.options.godot, self.folder / name, self.options.folder / f"{self.name}-{name}.log",
                        self.options.home, list(args), probe, dev_login, "" if probe else self.options.server_binary)
        self.servers.append(server)
        self.say(" ".join(server.command))
        return server.start() if start else server

    def bots(self, *names: str, real_delays: bool = False) -> Bots:
        """A client that lost its connection tries again every second. `real_delays` leaves it the game's own waits
        (ConnectionWiring.RETRY_DELAYS: 1, 2, 4 … 30 s) where a scenario is about how long a player is away."""
        number = len(self._bots) + 1
        bots = Bots(self.options.godot, self.options.folder / f"{self.name}-bots{number}.log", self.options.home)
        self._bots.append(bots)
        bots.do("add", bots=list(names), seed=self.rng.randrange(1 << 30), real_delays=real_delays)
        return bots

    def proxy(self, server: Server) -> Proxy:
        proxy = Proxy(server.port, self.rng.randrange(1 << 30))
        self._proxies.append(proxy)
        return proxy

    def enter(self, bots: Bots, server_url: str, names: list[str], room: str = "UIT", kind: str = "dev",
              tokens: dict[str, str] | None = None) -> dict[str, dict]:
        """Every named client connects, logs in and joins; the scenario stops when one cannot."""
        numbers = {name: bots.order("enter", name, url=server_url, room=room, login=[kind, (tokens or {}).get(name, name)])
                   for name in names}
        answers = {name: bots.answer(number) for name, number in numbers.items()}
        refused = {name: answer for name, answer in answers.items() if not answer["ok"]}
        self.require(not refused, f"{len(names)} client(s) log in and join {room}" + (f": {refused}" if refused else ""))
        return answers

    # --- the end ---

    def finish(self) -> None:
        """What must hold of every process, whatever the scenario was about."""
        for bots in self._bots:
            if not bots.killed:
                wrong = bots.close()
                self.check(not wrong, f"The clients end in order{': ' + wrong if wrong else ''}")
            text, where = bots.log.text(), f"the clients ({bots.log.path.name})"
            self._none_of(SCRIPT_ERROR, text, f"No script error in {where}")
            self._none_of(ANY_ERROR, text, f"No other error in {where}")
        for server in self.servers:
            where = f"the server ({server.log.path.name})"
            wrong = server.fault(may_end=server in self.cannot_start)
            self.check(not wrong, f"Only the test ends {where}{': it ' + wrong if wrong else ''}")
            self._keeps_up(server, where)
            text = self._without_known_errors(server.log.text())
            if server not in self.expects_script_errors:
                self._none_of(SCRIPT_ERROR, text, f"No script error in {where}")
            if server in self.cannot_start:
                self._none_of(re.compile(CRASH), text, f"No crash of {where}")
            elif server in self.expects_engine_errors:
                self._none_of(GAME_ERROR, text, f"No error of the game's own in {where}")
            else:
                self._none_of(ANY_ERROR, text, f"No other error in {where}")

    def _keeps_up(self, server: Server, where: str) -> None:
        """The limits of a ping are relative to one measured on the same server, so a server that is slow for everybody shows
        here. The first figure has the start in it."""
        paces = [line["fps"] for line in server.probe("pace")[1:]]
        if not paces:
            return
        pace = statistics.median(paces)
        self.metrics[f"fps_{server.folder.name}"] = pace
        self.check(pace >= SLOWEST_FPS, f"{where[:1].upper() + where[1:]} keeps up ({pace:g} frames a second, at least {SLOWEST_FPS})")

    def _without_known_errors(self, text: str) -> str:
        for bug, pattern in KNOWN_ERRORS.items():
            if bug == "TB-16" and not self.closes_rooms:
                continue
            text, count = pattern.subn("", text)
            if count:
                name = f"known_errors_{bug}"
                self.metrics[name] = self.metrics.get(name, 0) + count
        return CLOSED_ROOM_NOISE.sub("", text) if self.closes_rooms else text

    def _none_of(self, pattern: re.Pattern, text: str, message: str) -> None:
        found = pattern.findall(text)
        self.check(not found, message + (f": {len(found)}, first {found[0]}" if found else ""))

    def close(self) -> None:
        for proxy in self._proxies:
            proxy.close()
        self._log.close()


def run(name: str, scenario, options: Options) -> tuple[Case, str]:
    """Runs a scenario; ("error" when the scenario itself broke, "failed" or "passed")."""
    case = Case(name, options)
    status = "passed"
    try:
        try:
            scenario(case)
        except Stop:
            pass
        except Gone as error:
            case.check(False, str(error))
        case.finish()
    except Exception as error:  # noqa: BLE001 - one broken scenario must not hide the others' results
        case.failures.append(f"{type(error).__name__}: {error}")
        case.say(case.failures[-1])
        print(f"  ERROR {name}: {case.failures[-1]}", file=sys.stderr, flush=True)
        import traceback
        case.say(traceback.format_exc())
        status = "error"
    finally:
        case.close()
    if status == "passed" and (case.failures or case.checks == 0):
        status = "failed"
    if status == "passed":
        for path in case.for_failures:
            path.unlink(missing_ok=True)
    return case, status
