"""The server as an operator meets it: started from the command line on a file, killed with players in it, started again
on the same file; and the starts that cannot work."""
from __future__ import annotations

import hashlib
import signal
import socket
import sqlite3
import time

from case import Case
from processes import START_SECONDS, database_faults, free_port, rows, wait_until, write

DAY = 86400
## LoginRules.Refusal.
DEV_LOGIN_OFF, SESSION_EXPIRED = 1, 12


def restart(case: Case) -> None:
    server = case.server()
    names = ["Lan Anh", "Minh Khoa", "Quang Huy"]
    bots = case.bots(*names)
    first = case.enter(bots, server.url, names)
    # A browser keeps only the token, so the players come back with it and not with the development login.
    bots.all("leave", names, logout=False)
    case.until(lambda: server.status().get("online") == 0, 12, "status.json says that nobody is online")
    case.enter(bots, server.url, names, kind="session", tokens={name: first[name]["token"] for name in names})
    case.until(lambda: server.status().get("online") == 3, 12, "status.json says that three players are online")
    case.check(abs(server.status()["at"] - time.time()) < 12, "status.json is fresh")

    for number, how in enumerate((signal.SIGTERM, signal.SIGKILL), 1):
        measured, mark = _measured(server), bots.mark()
        wrong = server.end(how)
        case.check(not wrong, f"{how.name} ends the server{': it ' + wrong if wrong else ''}")
        if how == signal.SIGTERM:
            case.known_bug("TB-11", _measured(server) - measured >= 3,
                           f"{how.name} with 3 players online writes the 3 lines of their visits (got {_measured(server) - measured})")
        case.equal(database_faults(server.db), [], f"The database is sound after {how.name}")
        with socket.socket() as probe:
            case.check(probe.connect_ex(("127.0.0.1", server.port)) != 0, f"The port is closed after {how.name}")
        case.until(lambda: {event["bot"] for event in bots.heard("lost", since=mark)} == set(names), 5, "Every player notices")
        server.start()
        case.until(lambda: all(state["in_room"] and state["room"] == "UIT" and state["lost"] == number
                               for state in bots.state().values()), 30, f"Everybody is back in UIT after {how.name}")
        case.until(lambda: all({m["name"] for m in state["members"]} == set(names) for state in bots.state().values()), 10,
                   "Everybody sees the three of them")
        case.until(lambda: server.status().get("online") == 3, 12, "status.json counts them again")
    case.equal(rows(server.db, "SELECT COUNT(*) FROM players"), [(3,)], "Coming back made no second account")
    case.equal(rows(server.db, "SELECT COUNT(*) FROM sessions WHERE replaced_by = ''"), [(3,)],
               "Each player has one session in use")


def _measured(server) -> int:
    return sum(len(file.read_text(encoding="utf-8").splitlines()) for file in (server.folder / "measure").glob("*.jsonl"))


def bad_starts(case: Case) -> None:
    first = case.server(name="first")
    server = case.server(name="port-in-use", start=False)
    case.cannot_start.append(server)
    server.command[server.command.index("--port") + 1] = str(first.port)
    server.start(wait=False)
    case.require(server.log.wait("cannot listen on port", START_SECONDS), "A server whose port is taken says so")
    ended = wait_until(lambda: not server.is_alive(), 5)
    case.known_bug("TB-10", ended and server.process.returncode != 0,
                   "A server that cannot listen ends with an error within 5 s, so that whoever runs it starts it again")
    case.check(first.is_alive(), "The first server goes on")

    server = case.server(name="no-database", start=False)
    case.cannot_start.append(server)
    server.db.mkdir()  # a folder where the file should be
    server.start(wait=False)
    _ends_without_database(case, server, "a folder in its place")

    server = case.server(name="locked", start=False)
    case.cannot_start.append(server)
    server.start()
    server.end(signal.SIGTERM)
    lock = sqlite3.connect(server.db, isolation_level=None)
    lock.execute("BEGIN IMMEDIATE")
    server.start(wait=False)
    _ends_without_database(case, server, "a file another program holds")
    lock.execute("ROLLBACK")
    lock.close()
    server.start()
    bots = case.bots("Lan Anh")
    case.check(bots.do("enter", "Lan Anh", url=server.url, login=["dev", "Lan Anh"])["ok"],
               "Started again after the lock, it lets players in")


def _ends_without_database(case: Case, server, what: str) -> None:
    """Whoever runs the server (Docker) must notice and start it again, so it ends and never listens."""
    case.require(wait_until(lambda: not server.is_alive(), START_SECONDS), f"A server with {what} ends")
    case.check(server.process.returncode == 1, f"It ends with an error ({server.process.returncode})")
    case.check("cannot open the accounts database" in server.log.text(), "And says why")


def _hash(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()


def sessions(case: Case) -> None:
    """Without --dev-login, as in production: only a session token opens the door here, so the rows are put in first.
    With --server-binary this is the exported server."""
    server = case.server("--http-port", str(http_port := free_port()), dev_login=False)
    # Its first start made the tables.
    case.equal(database_faults(server.db), [], "The first start makes a sound database")
    server.end(signal.SIGTERM)
    now = int(time.time())
    names = ["Lan Anh", "Minh Khoa", "Quang Huy", "Ngoc Tran"]
    tokens = {name: case.rng.randbytes(32).hex() for name in names}
    for number, name in enumerate(names, 1):
        write(server.db, "INSERT INTO players (id, google_sub, name, created_at) VALUES (?, ?, ?, '2026-01-01T00:00:00')",
              (number, f"google:test-{number}", name))
        # Two that must not work: past its time, and older than SESSION_MAX_DAYS however often it was used.
        expires = now - 60 if name == "Quang Huy" else now + DAY
        created = now - 91 * DAY if name == "Ngoc Tran" else now - DAY
        write(server.db, "INSERT INTO sessions (token_hash, player_id, expires_at, created_at) VALUES (?, ?, ?, ?)",
              (_hash(tokens[name]), number, expires, created))
    server.start()
    bots = case.bots("Lan Anh", "Minh Khoa", "Thief")

    def refused(kind: str, value: str, reason: int, message: str) -> None:
        answer = bots.do("enter", "Thief", url=server.url, login=[kind, value])
        case.equal((answer["ok"], answer.get("reason")), (False, reason), message)

    refused("dev", "Lan Anh", DEV_LOGIN_OFF, "A bare name logs nobody in without --dev-login")
    refused("session", case.rng.randbytes(32).hex(), SESSION_EXPIRED, "A made-up token is refused")
    refused("session", _hash(tokens["Lan Anh"]), SESSION_EXPIRED, "What the database keeps is no token")
    refused("session", tokens["Quang Huy"], SESSION_EXPIRED, "A token past its time is refused")
    # A connection has five logins at once, so the thief takes another one.
    bots.do("leave", "Thief", logout=False)
    refused("session", tokens["Ngoc Tran"], SESSION_EXPIRED, "A session older than 90 days is refused")

    lan = case.enter(bots, server.url, ["Lan Anh"], kind="session", tokens=tokens)["Lan Anh"]
    case.check(len(lan["token"]) == 64 and lan["token"] != tokens["Lan Anh"], "A session login gives a new token")
    # The grace of the old token (two minutes) is over. Written while the server is down: a server in a
    # container does not see at once what this process writes beside it.
    for name in ("Lan Anh", "Thief"):
        bots.do("leave", name, logout=False)
    server.end(signal.SIGTERM)
    write(server.db, "UPDATE sessions SET expires_at = ? WHERE token_hash = ?", (now - 1, _hash(tokens["Lan Anh"])))
    server.start()
    refused("session", tokens["Lan Anh"], SESSION_EXPIRED, "The old token is refused after its grace")
    lan = case.enter(bots, server.url, ["Lan Anh"], kind="session", tokens={"Lan Anh": lan["token"]})["Lan Anh"]

    # In its grace the old token works once more: the reconnect that lost the new one.
    minh = case.enter(bots, server.url, ["Minh Khoa"], kind="session", tokens=tokens)["Minh Khoa"]
    bots.do("leave", "Minh Khoa", logout=False)
    again = case.enter(bots, server.url, ["Minh Khoa"], kind="session", tokens=tokens)["Minh Khoa"]
    bots.do("leave", "Thief", logout=False)
    refused("session", tokens["Minh Khoa"], SESSION_EXPIRED, "The old token works once in its grace, not twice")
    refused("session", minh["token"], SESSION_EXPIRED, "The token that got lost is refused")

    # The current token from a second connection: the first one is told and closed.
    bots.do("leave", "Thief", logout=False)
    second = bots.do("enter", "Thief", url=server.url, login=["session", again["token"]])
    case.check(second["ok"], "The same account logs in from a second place")
    case.until(lambda: bots.state()["Minh Khoa"]["taken_over"] and not bots.state()["Minh Khoa"]["online"], 10,
               "The first place is told that its session was taken over, and closed")
    case.until(lambda: server.status().get("online") == 2, 12, "One connection an account")

    server.end(signal.SIGKILL)
    server.start()
    case.until(lambda: bots.state()["Lan Anh"]["in_room"], 30, "The player with a session is back after a restart")
    last = bots.state()["Lan Anh"]["token"]
    bots.do("leave", "Lan Anh", logout=True)
    case.until(lambda: rows(server.db, "SELECT COUNT(*) FROM sessions WHERE player_id = 1") == [(0,)], 5,
               "Logging out deletes the session")
    bots.do("leave", "Thief", logout=False)
    refused("session", last, SESSION_EXPIRED, "A token is refused after the logout")
    held = server.db.read_bytes()
    case.check(not any(token.encode() in held for token in (*tokens.values(), lan["token"], minh["token"], last)),
               "No token is written in the database file")
    with socket.create_connection(("127.0.0.1", http_port), 5) as link:
        link.sendall(b"GET /internal/health HTTP/1.1\r\nHost: x\r\n\r\n")
        case.check(b" 200 OK" in link.recv(4096), "The health check of the server answers")
    case.equal(database_faults(server.db), [], "The database is sound at the end")
