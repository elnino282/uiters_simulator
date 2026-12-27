"""Hostile bytes: broken WebSocket frames before the login, a real client's packets changed and sent by logged-in
connections, malformed HTTP. The server must stay up, without a script error, without growing, and the players in it
must notice nothing. Every byte comes from the seed, and after the login also from a recording made in the same run, which
is never twice the same: mutated_packets keeps what it sent when it fails, and run.py --replay-packets sends that again."""
from __future__ import annotations

import json
import re
import select
import socket
import statistics
import time
from concurrent.futures import ThreadPoolExecutor

from case import Case
from crowd import PING_BASE_SECONDS
from processes import Bots, Server, free_port, wait_until
from rawws import AUTH, CLOSED, PING, TEXT, RawSocket, hello, mutate, packets

WITNESSES = ["Lan Anh", "Minh Khoa"]
## A connection that never finishes the handshake is closed by the engine; the limit is a few seconds, never this long.
HANDSHAKE_SECONDS = 20
## The packets of mutated_packets, one a line: the number of the connection, how it was sent ("enter" as it was recorded,
## "changed"), its bytes.
SENT = "sent.txt"
## ChatRules.RATE_PER_SECOND: a player who talks faster than one line a second is refused.
LINE_SECONDS = 1.1
RSS_GROWTH_MB = 128
LOG_LIMIT_MB = 30


class Witnesses:
    """Two players who walk and chat while something else abuses the server."""

    def __init__(self, case: Case, server: Server) -> None:
        self.case, self.server = case, server
        self.bots: Bots = case.bots(*WITNESSES)
        case.enter(self.bots, server.url, WITNESSES)
        self.bots.do("walk", bots=WITNESSES, on=True)
        # A ping holds the wait for a frame at both ends, so it depends on this machine too: what it is before the abuse.
        time.sleep(PING_BASE_SECONDS)
        self.pings = {name: state["pings"] for name, state in self.bots.state().items()}
        self.lines = 0
        self.spoke = dict.fromkeys(WITNESSES, 0.0)
        self.sockets = server.sockets()
        self.rss = server.rss_mb()

    def talk(self) -> None:
        name = WITNESSES[self.lines % 2]
        time.sleep(max(0.0, self.spoke[name] + LINE_SECONDS - time.monotonic()))
        self.spoke[name] = time.monotonic()
        self.bots.do("say", name, text=f"witness line {self.lines}")
        self.lines += 1

    def verdict(self, message: str) -> None:
        case, server = self.case, self.server
        case.require(server.is_alive(), f"{message}: the server is alive")
        states = self.bots.state()
        case.equal([state["lost"] for state in states.values()], [0, 0], f"{message}: the players kept their connection")
        for name in WITNESSES:
            case.until(lambda name=name: len({e["text"] for e in self.bots.heard("chat", name) if e["text"].startswith("witness")}) == self.lines,
                       10, f"{message}: {name} heard the {self.lines} lines of the two")
        case.equal(self.bots.heard("chat_refused")[:1], [], f"{message}: no line of theirs was refused")
        pings = [ping for name, state in states.items() for ping in state["pings"][len(self.pings[name]):]]
        base = statistics.median([ping for before in self.pings.values() for ping in before] or [0])
        median, limit = statistics.median(pings) if pings else 1e9, max(150, 2 * base + 50)
        case.check(median < limit, f"{message}: their ping stayed low (median {median} ms of {len(pings)}, before {base} ms, limit {limit:g} ms)")
        case.until(lambda: server.sockets() <= self.sockets, 25, f"{message}: every other socket is closed again ({self.sockets} before)")
        rss = server.rss_mb()
        case.check(rss - self.rss < RSS_GROWTH_MB, f"{message}: the memory stayed bounded ({self.rss:.0f} -> {rss:.0f} MB)")
        case.check(server.log.size() < LOG_LIMIT_MB << 20, f"{message}: the log stayed under {LOG_LIMIT_MB} MB")
        case.metrics.update(witness_ping_ms=median, witness_ping_before_ms=base, rss_before_mb=round(self.rss, 1), rss_after_mb=round(rss, 1),
                            log_kb=server.log.size() >> 10)


# --- before the login ---

def raw_websocket(case: Case) -> None:
    server = case.server()
    case.expects_engine_errors.append(server)
    witnesses = Witnesses(case, server)
    rng = case.rng
    upgrade = b"GET / HTTP/1.1\r\nHost: x\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Version: 13\r\n"
    # What is sent instead of a handshake; all of it at once, so that they wait together.
    unfinished = {
        "nothing at all": b"", "half a request": b"GET / HTTP/1.1\r\nHost: x\r\n", "a plain request": b"GET / HTTP/1.1\r\nHost: x\r\n\r\n",
        "10 kB of noise": rng.randbytes(10_000), "10 kB without a line end": b"A" * 10_000, "a bad method": b"BREW / HTTP/9.9\r\n\r\n",
        "no key": upgrade + b"\r\n", "an endless header": upgrade + b"X: " + b"y" * 40_000, "zeros": bytes(2000),
        "a TLS hello": b"\x16\x03\x01\x02\x00\x01\x00\x01\xfc\x03\x03" + rng.randbytes(500),
    }
    waiting: dict[str, RawSocket] = {}
    for name, data in unfinished.items():
        waiting[name] = RawSocket(server.port, upgrade=False)
        waiting[name].send_bytes(data)
    for name, first in {"no hello": None, "another version": AUTH + b"upl:1", "a hello that is no text": AUTH + b"\xff\xfe\x00upl",
                        "a very long hello": AUTH + b"upl:" + b"9" * 5000, "an RPC before the hello": b"\x20" + rng.randbytes(60)}.items():
        waiting[name] = RawSocket(server.port)
        if first is not None:
            waiting[name].send(first)
    witnesses.talk()
    ends = time.monotonic() + HANDSHAKE_SECONDS
    for name, link in waiting.items():
        closed = False
        while time.monotonic() < ends and not closed:
            closed = link.receive(max(ends - time.monotonic(), 0)) == CLOSED
        case.check(closed, f"A connection with {name} is closed within {HANDSHAKE_SECONDS} s")
        link.close()

    # Frames of a connection that passed the handshake but did not log in: how each must end.
    data = rng.randbytes(40)
    cases = [
        ("an unmasked frame", lambda ws: ws.send(data, masked=False), {"1002"}),
        ("a reserved bit", lambda ws: ws.send(data, rsv=4), {"1002"}),
        ("a reserved opcode", lambda ws: ws.send(data, op=3), {"1002"}),
        ("a continuation of nothing", lambda ws: ws.send(data, op=0), {"1002"}),
        ("a fragmented ping", lambda ws: ws.send(data, op=PING, fin=False), {"1002", CLOSED}),
        ("a ping of 200 bytes", lambda ws: ws.send(rng.randbytes(200), op=PING), {"1002", CLOSED}),
        ("a frame of 70 kB", lambda ws: ws.send(bytes(70_000)), {"1009"}),
        ("a frame of 1 MB", lambda ws: ws.send(bytes(1 << 20)), {"1009", CLOSED}),
        ("a frame that says 4 EB", lambda ws: ws.send(data, declared=1 << 62), {"1009"}),
        ("a frame longer than a length can be", lambda ws: ws.send(data, declared=(1 << 63) + 5), {"1002", "1009", CLOSED}),
        ("text that is not UTF-8", lambda ws: ws.send(b"\xff\xfe\xfd", op=TEXT), {"1007"}),
        ("60 kB of zeros", lambda ws: ws.send(bytes(60_000)), {"open"}),
        ("an empty frame", lambda ws: ws.send(b""), {"open"}),
        ("a text frame", lambda ws: ws.send(b"hello", op=TEXT), {"open"}),
        ("a second hello", lambda ws: ws.send(hello()), {"open"}),
        ("another version after the handshake", lambda ws: ws.send(AUTH + b"upl:1"), {"open"}),
        ("a packet of an unknown kind", lambda ws: ws.send(b"\x07\x09" + data), {"open"}),
        ("a forged new peer", lambda ws: ws.send(b"\x07\x01" + (5).to_bytes(4, "little")), {"open"}),
        ("a forged lost peer", lambda ws: ws.send(b"\x07\x02" + (1).to_bytes(4, "little")), {"open"}),
        ("a packet to be relayed", lambda ws: ws.send(b"\x07\x03" + (2).to_bytes(4, "little") + data), {"open"}),
        ("a spawn from a client", lambda ws: ws.send(b"\x04" + data), {"open"}),
        ("an RPC to a node nobody knows", lambda ws: ws.send(b"\x20" + (0x80000005).to_bytes(4, "little") + data), {"open"}),
        ("a hundred frames at once", lambda ws: [ws.send(rng.randbytes(30)) for _ in range(100)], {"open"}),
    ]
    for number, (name, attack, fates) in enumerate(cases):
        link = RawSocket(server.port)
        try:
            link.authenticate()
            try:
                attack(link)
            except OSError:
                pass  # closed while the rest was being sent
            fate = link.fate(10)
            case.check(fate in fates, f"{name}: {' or '.join(sorted(fates))} (got {fate})")
        except ConnectionError as error:
            case.check(False, f"{name}: a new connection still passes the handshake ({error})")
        link.close()
        if number % 6 == 0:
            witnesses.talk()
    if case.long:
        _half_frames(case, server)
        _never_reads(case, server)
    witnesses.verdict("After broken frames")


def _half_frames(case: Case, server: Server) -> None:
    """NetServer.HEARTBEAT_INTERVAL: 30 s to the first ping, 30 s more for its answer."""
    halves = {"a frame that never ends": lambda ws: ws.send(bytes(10), declared=60_000), "a message without its last part": lambda ws: ws.send(bytes(10), fin=False)}
    links = {name: RawSocket(server.port) for name in halves}
    for name, link in links.items():
        link.authenticate()
        halves[name](link)
    ends = time.monotonic() + 80
    for name, link in links.items():
        got = None
        while got != CLOSED and time.monotonic() < ends:
            got = link.receive(1)
        case.check(got == CLOSED, f"{name}: closed within 80 s")
        link.close()


def _never_reads(case: Case, server: Server) -> None:
    link = RawSocket(server.port)
    link.authenticate()
    before = server.sockets()
    case.until(lambda: server.sockets() < before, 80, "A connection that never answers a ping is closed within 80 s")
    link.close()


# --- after the login ---

def _record(case: Case, server: Server) -> tuple[bytes, list[bytes], int]:
    """A real client enters and does one of everything: (its name, its packets, how many of them it took to be in the
    room)."""
    name = "Rec 000"
    proxy = case.proxy(server)
    bots = case.bots(name)
    case.enter(bots, proxy.url, [name])
    entered = len(packets(proxy.recordings[0]))
    bots.do("walk", bots=[name], on=True)
    bots.do("say", name, text="a line to change")
    bots.do("everything", name)
    bots.do("walk", bots=[name], on=False)
    case.equal(bots.state()[name]["lost"], 0, "One request of each kind costs an honest client nothing")
    bots.close()
    case.until(lambda: name not in [member["name"] for member in server.members()], 10, "The recorded client has left")
    found = packets(proxy.recordings[0])
    case.require(len(found) > 60 and entered >= 3, f"The recording has enough packets ({entered} to enter, {len(found)} in all)")
    return name.encode(), found, entered


def _plan(case: Case, server: Server) -> list[tuple[int, list[bytes], list[bytes]]]:
    """What each connection sends: (its number, the packets that enter the room, the changed ones)."""
    if case.options.packets:
        saved: dict[int, dict[str, list[bytes]]] = {}
        for number, how, data in (line.split(" ") for line in case.options.packets):
            saved.setdefault(int(number), {"enter": [], "changed": []})[how].append(bytes.fromhex(data))
        return [(number, each["enter"], each["changed"]) for number, each in saved.items()]
    recorded, corpus, entering = _record(case, server)
    plan = []
    for number in range(1, (60 if case.long else 12) + 1):
        own = [packet.replace(recorded, _fuzzer(number)) for packet in corpus]
        plan.append((number, own[:entering], [mutate(case.rng, own[1:]) for _ in range(300)]))
    return plan


def _fuzzer(number: int) -> bytes:
    return b"Fuz %03d" % number  # as long as the recorded name


def mutated_packets(case: Case) -> None:
    server = case.server(probe=True)
    case.expects_engine_errors.append(server)
    case.closes_rooms = True  # a changed request to join can open a private room
    plan = _plan(case, server)
    witnesses = Witnesses(case, server)
    start_lines = server.log.text().count("\n")
    connections, planned = len(plan), sum(len(changed) for _number, _entering, changed in plan)
    entered = closed = sent = 0
    path = case.folder / SENT
    case.for_failures.append(path)
    # Each packet is written before it is sent, so that the one that ends the server is there, also when this run is killed.
    with path.open("w", encoding="utf-8", buffering=1) as history:
        for number, entering, changed in plan:
            try:
                link = RawSocket(server.port)
            except OSError as error:
                # A server that is gone, or on its way, is the verdict's; one that is up has to take every connection.
                case.check(wait_until(lambda: not server.is_alive(), 5), f"Connection {number} is taken by a server that is up ({error})")
                break
            try:
                for packet in entering:
                    history.write(f"{number} enter {packet.hex()}\n")
                    link.send(packet)
                    link.receive(0.02)  # the answers a client waits for between its steps
                name = _fuzzer(number).decode()
                entered += bool(wait_until(lambda: name in [member["name"] for member in server.members()], 8))
                for index, packet in enumerate(changed):
                    history.write(f"{number} changed {packet.hex()}\n")
                    link.send(packet, key=case.rng.randbytes(4))
                    sent += 1
                    if index % 20 == 0:
                        link.drain()
                        time.sleep(0.02)
            except OSError:
                closed += 1
            link.close()
            witnesses.talk()
            if not server.is_alive():
                break
    server_lines = server.log.text().count("\n") - start_lines
    case.check(entered >= connections * 0.9, f"The replayed packets log in and enter the room ({entered} of {connections})")
    case.check(sent > planned / 3, f"Most changed packets were taken in ({sent} of {planned} sent, {closed} connections closed by the server)")
    witnesses.verdict(f"After {sent} changed packets")
    case.until(lambda: {member["name"] for member in server.members()} == set(WITNESSES), 15, "Nothing is left of the connections that sent them")
    bots = case.bots("New Player")
    case.enter(bots, server.url, ["New Player"])
    case.metrics.update(packets=sent, closed_by_server=closed, log_lines_per_packet=round(server_lines / max(sent, 1), 2))


# --- HTTP ---

def ask(port: int, data: bytes, seconds: float, patience: float = 0.0) -> tuple[str, bytes]:
    """The status of the answer ("closed" for none, "open" when nothing happened for `seconds`), and the whole answer.
    `patience`: after so many seconds without an answer the client ends its side, as nothing more would come."""
    got = b""
    try:
        with socket.create_connection(("127.0.0.1", port), 10) as link:
            link.sendall(data)
            if patience and not select.select([link], [], [], patience)[0]:
                link.shutdown(socket.SHUT_WR)
            link.settimeout(seconds)
            while part := link.recv(65536):
                got += part
    except TimeoutError:
        return "open", got
    except OSError:
        pass  # reset: the server closed with some of the request unread
    found = re.match(rb"HTTP/1\.1 (\d{3}) ", got)
    return found[1].decode() if found else "closed", got


def http(case: Case) -> None:
    callback, admin = free_port(), free_port()
    server = case.server("--http-port", str(callback), "--admin-port", str(admin), "--admin-dev")
    case.expects_engine_errors.append(server)
    witnesses = Witnesses(case, server)
    rng = case.rng

    def post(path: str, body: bytes, *headers: str, kind: str = "application/json", length: str | None = None) -> bytes:
        head = [f"POST {path} HTTP/1.1", "Host: x", "Origin: http://localhost:8060", f"Content-Type: {kind}",
                f"Content-Length: {len(body) if length is None else length}", *headers]
        return "\r\n".join(head).encode() + b"\r\n\r\n" + body

    form = "application/x-www-form-urlencoded"
    start = "/api/auth/discord/start"
    health = b"GET /internal/health HTTP/1.1\r\nHost: x\r\n\r\n"
    both = {
        "noise": (rng.randbytes(300).replace(b"\0", b"?") + b"\r\n\r\n", {"400"}), "no version": (b"GET /\r\n\r\n", {"400"}),
        "HTTP/2": (b"PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n", {"400"}), "NUL bytes": (bytes(100) + b"\r\n\r\n", {"400", "closed"}),
        "a header without a colon": (b"GET / HTTP/1.1\r\nnonsense\r\n\r\n", {"400"}), "no blank line": (b"GET / HTTP/1.1\r\n", {"closed"}),
        "bare line feeds": (b"GET / HTTP/1.1\nHost: x\n\n", {"closed"}), "nothing": (b"", {"closed"}),
        "a head of 40 kB": (b"GET / HTTP/1.1\r\nA: " + b"a" * 40_000 + b"\r\n\r\n", {"431"}),
        "a path outside": (b"GET /../../etc/passwd HTTP/1.1\r\nHost: x\r\n\r\n", {"400", "404"}),
    }
    requests = [(callback, f"callback port, {name}", *each) for name, each in both.items()]
    requests += [(admin, f"admin port, {name}", *each) for name, each in both.items()]
    requests += [
        (callback, "callback port, a bad escape", b"GET /api/auth/discord/callback?code=%zz HTTP/1.1\r\n\r\n", {"400"}),
        (callback, "callback port, a repeated parameter", b"GET /api/auth/discord/callback?code=1&code=2 HTTP/1.1\r\n\r\n", {"400"}),
        (callback, "callback port, a query that is not UTF-8", b"GET /api/auth/discord/callback?code=%ff%fe HTTP/1.1\r\n\r\n", {"400"}),
        (callback, "callback port, DELETE", b"DELETE /internal/health HTTP/1.1\r\n\r\n", {"405"}),
        (callback, "callback port, a good form while linking is off", post(start, b"t=abc", kind=form), {"503"}),
        (callback, "callback port, a form too long", post(start, b"t=" + b"a" * 5000, kind=form), {"400"}),
        (callback, "callback port, a negative length", post(start, b"t=1", kind=form, length="-3"), {"400"}),
        (callback, "callback port, a form that never comes", post(start, b"", kind=form, length="100"), {"closed"}),
        (callback, "callback port, chunks", post(start, b"t=abc", "Transfer-Encoding: chunked", kind=form), {"400"}),
        (admin, "admin port, bad JSON", post("/api/admin/overview", b"{{{"), {"400"}),
        (admin, "admin port, JSON that is no object", post("/api/admin/overview", b"[1,2]"), {"400"}),
        (admin, "admin port, 40 000 brackets", post("/api/admin/overview", b"[" * 40_000), {"400"}),
        (admin, "admin port, not UTF-8", post("/api/admin/overview", b'{"a":"\xff\xfe"}'), {"400"}),
        (admin, "admin port, a negative length", post("/api/admin/overview", b"", length="-5"), {"400"}),
        (admin, "admin port, a huge length", post("/api/admin/overview", b"", length="9" * 20), {"400"}),
        (admin, "admin port, two lengths", post("/api/admin/overview", b"{}", "Content-Length: 7"), {"400"}),
        (admin, "admin port, chunks", post("/api/admin/overview", b"{}", "Transfer-Encoding: chunked"), {"400"}),
        (admin, "admin port, no session", post("/api/admin/overview", b"{}"), {"401"}),
        (admin, "admin port, a made-up session", post("/api/admin/players", b'{"query":"a"}', "Authorization: Bearer " + "0" * 64), {"401"}),
        (admin, "admin port, another site's page", post("/api/admin/overview", b"{}").replace(b"localhost:8060", b"evil.example"), {"401", "403"}),
        (admin, "admin port, a body that never comes", post("/api/admin/overview", b"", length="100"), {"closed"}),
    ]
    results: dict[str, str] = {}

    def one(port: int, name: str, data: bytes) -> None:
        results[name] = ask(port, data, 25)[0]

    # Side by side, since the silent ones wait for a deadline; the admin port takes 8 connections, the other one 32.
    with ThreadPoolExecutor(7) as admins, ThreadPoolExecutor(20) as others:
        for port, name, data, _fates in requests:
            (admins if port == admin else others).submit(one, port, name, data)
        witnesses.talk()
    for _port, name, _data, fates in requests:
        case.check(results[name] in fates, f"{name}: {' or '.join(sorted(fates))} (got {results[name]})")

    # Good requests with bytes changed: any answer will do, silence past the deadline or a crash will not.
    good = [health, b"GET /api/auth/discord/callback?code=abc&state=def HTTP/1.1\r\nHost: x\r\nCookie: a=1; b=2\r\n\r\n",
            post(start, b"t=abc", kind=form), post("/api/admin/login", b'{"nonce":"a","credential":"b"}'),
            post("/api/admin/overview", b"{}", "Authorization: Bearer abc")]
    strange: list[str] = []
    changed = [(rng.choice((callback, admin)), mutate(rng, good)) for _ in range(1500 if case.long else 240)]
    seen: list[str] = []

    def some(part: list[tuple[int, bytes]]) -> None:
        for port, data in part:
            fate, answer = ask(port, data, 25, patience=0.5)
            seen.append(fate)
            if fate not in ("closed", "200", "303", "503") and not fate.startswith("4"):  # 503: Discord linking is off
                strange.append(f"{fate} for {data[:80]!r}")
            elif answer and b"Connection: close" not in answer:
                strange.append(f"half an answer for {data[:80]!r}")

    with ThreadPoolExecutor(7) as workers:
        for at in range(7):
            workers.submit(some, changed[at::7])
    case.equal(len(seen), len(changed), "Every changed request was tried")
    case.equal(strange[:3], [], f"{len(changed)} changed requests end with a refusal, an answer or a closed connection")
    case.check(len(set(seen)) >= 3, f"They end in different ways ({sorted(set(seen))})")
    status, answer = ask(callback, health, 5)
    case.check(status == "200" and json.loads(answer.partition(b"\r\n\r\n")[2])["http"] == "ok", f"The health check answers after all that ({status})")
    witnesses.verdict("After malformed HTTP")
    _health_with_every_place_taken(case, callback, post(start, b"", kind=form, length="100"), health)


def _health_with_every_place_taken(case: Case, port: int, slow: bytes, health: bytes) -> None:
    """32 requests whose body never comes, from another address than the health check of the server's own machine."""
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as route:
        try:
            route.connect(("192.0.2.1", 9))  # sends nothing: only asks which address this machine would use
            address = route.getsockname()[0]
        except OSError:
            address = "127.0.0.1"
    links = [socket.create_connection((address, port), 5) for _ in range(32)]
    for link in links:
        link.sendall(slow)
    time.sleep(0.3)  # the server takes them in its next frame
    status, _answer = ask(port, health, 5)
    case.known_bug("TB-14", status == "200", f"The health check answers while 32 slow requests hold the callback port (got {status})")
    for link in links:
        link.close()
    case.until(lambda: ask(port, health, 5)[0] == "200", 10, "It answers again when they are gone")
