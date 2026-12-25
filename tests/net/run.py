#!/usr/bin/env python3
"""The game server and real clients as separate processes over real sockets: starts and restarts, a full room, bad links,
the five online sports, hostile bytes, stolen sessions, a soak (docs/TESTING_STRATEGY.md).

    python tests/net/run.py --godot <Godot 4.7.2> [--profile quick|long] [--only TEXT] [--list]
    python tests/net/run.py --godot <Godot 4.7.2> --file /tmp/try.py     one scenario that is not in the list

Python 3.11 or newer, standard library only. The project must be imported already (tools/run_godot_suites.py does it).
Each run prints its seed; --seed repeats it, except what mutated-packets records first: a failure of that one keeps every
packet it sent, and --replay-packets sends them again. Writes <report dir>/net.json (tools/test_report.py) and the logs of every
process in <report dir>/net/. Exit code 1 when a scenario failed or none ran.

A file for --file; more to do with the clients: the orders of game/tests/net_process/bot.gd, and crowd.py as an example.

    # What it tries.
    from case import Case

    def scenario(case: Case) -> None:
        server = case.server(probe=True)       # the real server; more arguments of it first: "--http-port", "9999"
        names = ["Lan Anh", "Minh Khoa"]
        bots = case.bots(*names)               # real clients; they reconnect every second unless real_delays=True
        proxy = case.proxy(server)             # proxy.url is the server behind slow(), stall(), cut() and freeze()
        case.enter(bots, proxy.url, names)     # connect, log in and join UIT ("new": a private room)
        bots.do("say", "Lan Anh", text="hello")
        case.until(lambda: bots.heard("chat", "Minh Khoa"), 5, "Minh Khoa hears it")
        case.until(lambda: len(server.members()) == 2, 5, "And the server has both")
"""
from __future__ import annotations

import argparse
import importlib.util
import random
import shlex
import shutil
import signal
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
if sys.version_info < (3, 11):
    raise SystemExit("tests/net needs Python 3.11 or newer")
sys.path.insert(0, str(ROOT / "tools"))

import case  # noqa: E402
import chaos  # noqa: E402
import crowd  # noqa: E402
import fuzz  # noqa: E402
import lifecycle  # noqa: E402
import matches  # noqa: E402
import processes  # noqa: E402
import soak  # noqa: E402
import test_report  # noqa: E402

## name, function, what it is about, only in the long profile, works with an exported server.
SCENARIOS = [
    ("restart", lifecycle.restart, "SIGTERM and SIGKILL with players online, then the same database", False, False),
    ("bad-starts", lifecycle.bad_starts, "port in use, database that cannot open", False, False),
    ("sessions", lifecycle.sessions, "session tokens without the development login: theft, rotation, takeover, restart", False, True),
    ("crowd", crowd.crowd, "a full room, the next player, private rooms, chat order", False, False),
    ("chaos", chaos.chaos, "slow, stalled, cut and half-open links beside players with good ones", False, False),
    ("matches", matches.matches, "the five online sports, saved once each, and SIGKILL around the save", False, False),
    ("raw-websocket", fuzz.raw_websocket, "broken WebSocket frames and handshakes before the login", False, False),
    ("mutated-packets", fuzz.mutated_packets, "a real client's packets, changed, from logged-in connections", False, False),
    ("http", fuzz.http, "malformed requests to the callback and admin ports", False, False),
    ("soak", soak.soak, "players come, go, walk, chat and play for a long time", True, False),
]


def parse(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", default="", help="the Godot 4.7.2 editor (the clients always run in it)")
    parser.add_argument("--profile", choices=("quick", "long"), default="quick")
    parser.add_argument("--seed", type=int, help="repeats a run; random when left out. mutated-packets also "
                        "depends on packets it records in the run: --replay-packets repeats that one")
    parser.add_argument("--replay-packets", type=Path, metavar="FILE", help="runs mutated-packets with the packets of a sent.txt "
                        "that a failed run left, instead of new ones")
    parser.add_argument("--file", type=Path, help="runs scenario(case) of this Python file alone (an example is above)")
    parser.add_argument("--only", action="append", default=[], help="the scenario of this name, else those whose name or description "
                        "contains it; may be given again")
    parser.add_argument("--list", action="store_true", help="print the selection and run nothing")
    parser.add_argument("--report-dir", type=Path, default=ROOT / "test-results")
    parser.add_argument("--server-binary", default="", help="an exported Linux server to test instead of the scene; "
                        "runs the scenarios that need no development login")
    parser.add_argument("--soak-seconds", type=int, default=900, help="how long the soak plays; its memory is only judged from 600 on")
    options = parser.parse_args(argv)
    if not options.list and not options.godot:
        parser.error("--godot is needed")
    if options.server_binary and not Path(options.server_binary).is_file():
        parser.error(f"no server at {options.server_binary}")
    for path in (options.replay_packets, options.file):
        if path and not path.is_file():
            parser.error(f"no file at {path}")
    if options.replay_packets:
        if (options.report_dir.resolve() / "net") in options.replay_packets.resolve().parents:
            parser.error(f"{options.replay_packets} is in the folder that a run empties first: give another --report-dir")
        options.only = ["mutated-packets"]
    return options


def from_file(path: Path) -> tuple:
    spec = importlib.util.spec_from_file_location(f"try_{path.stem}", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return path.stem, module.scenario, str(path), False, False


def select(options: argparse.Namespace) -> list[tuple]:
    if options.file:
        return [from_file(options.file)]
    wanted = set()
    for text in [each.lower() for each in options.only] or [""]:
        exact = {each[0] for each in SCENARIOS if each[0] == text}
        wanted |= exact or {each[0] for each in SCENARIOS if text in f"{each[0]} {each[2]}".lower()}
    return [each for each in SCENARIOS if each[0] in wanted
            and (options.profile == "long" or not each[3]) and (not options.server_binary or each[4])]


def replay(options: argparse.Namespace, name: str, seed: int, sent: Path) -> str:
    """`sent`: where the scenario kept its packets, if it did (fuzz.mutated_packets)."""
    parts = ["python", "tests/net/run.py", "--godot", options.godot, "--profile", options.profile, "--seed", str(seed)]
    if sent.is_file():
        # Another report: this one holds the packets, and a run empties its folder first.
        return shlex.join([*parts, "--replay-packets", str(sent), "--report-dir", str(options.report_dir.resolve() / "replay")])
    parts += ["--file", str(options.file)] if options.file else ["--only", name]
    if name == "soak":
        parts += ["--soak-seconds", str(options.soak_seconds)]
    if options.server_binary:
        parts += ["--server-binary", options.server_binary]
    return shlex.join(parts)


def main(argv: list[str]) -> int:
    options = parse(argv)
    packets = options.replay_packets.read_text(encoding="utf-8").splitlines() if options.replay_packets else []
    chosen = select(options)
    if options.list:
        for each in chosen:
            print(f"{each[0]:16} {each[2]}{' (long profile)' if each[3] else ''}")
        return 0 if chosen else 1
    seed = options.seed if options.seed is not None else random.SystemRandom().randrange(1 << 31)
    print(f"tests/net: {len(chosen)} scenario(s), profile {options.profile}, seed {seed}", flush=True)
    # A stopped CI job sends SIGTERM: end like Ctrl+C, so that no server or client stays behind.
    # A closed terminal sends SIGHUP (Windows has none; nohup has it ignored, which stays so).
    for each in (signal.SIGTERM, getattr(signal, "SIGHUP", None)):
        if each is not None and signal.getsignal(each) != signal.SIG_IGN:
            signal.signal(each, lambda number, _frame: sys.exit(128 + number))
    began = time.monotonic()
    folder = options.report_dir.resolve() / "net"
    shutil.rmtree(folder, ignore_errors=True)
    folder.mkdir(parents=True)
    results = []
    checked = 0
    home = Path(tempfile.mkdtemp(prefix="uiters-net-"))
    settings = case.Options(options.godot, options.profile == "long", seed, folder, home,
                            str(Path(options.server_binary).resolve()) if options.server_binary else "", options.soak_seconds, packets)
    try:
        for name, scenario, _about, _long, _binary in chosen:
            start = time.monotonic()
            try:
                done, status = case.run(name, scenario, settings)
            except (KeyboardInterrupt, SystemExit):
                # A report of the scenarios before it alone would read as a run that passed.
                results.append(test_report.check(name, "error", time.monotonic() - start, "interrupted", f"net/{name}.log"))
                raise
            finally:
                processes.kill_all()
            seconds = time.monotonic() - start
            checked += done.checks
            note = ""
            if status != "passed":
                again = replay(options, name, seed, folder / name / fuzz.SENT)
                note = "; ".join(done.failures[:5]) + f" | replay: {again}"
                print(f"  replay: {again}")
            print(f"{status:7} {seconds:6.1f} s  {name} ({done.checks} checks, {len(done.failures)} failures)", flush=True)
            results.append(test_report.check(name, status, seconds, note, f"net/{name}.log", done.checks, len(done.failures),
                                             done.known_bugs, done.metrics))
    except KeyboardInterrupt:
        print("interrupted: every process it started is ended", file=sys.stderr)
        return 130
    finally:
        shutil.rmtree(home, ignore_errors=True)
        test_report.write_layer(options.report_dir.resolve(), "net", results, time.monotonic() - began, seed)
    bad = [each["name"] for each in results if each["status"] in test_report.BAD]
    print(f"NET: {len(results)} scenarios, {checked} checks, {sum(each['failures'] for each in results)} failures"
          f"{' (' + ', '.join(bad) + ')' if bad else ''}, {time.monotonic() - began:.0f} s, seed {seed}")
    return 0 if results and not bad else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
