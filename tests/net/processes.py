"""The processes a scenario of tests/net runs: the game server (the stock scene, the probe or an exported binary) and
processes of real clients (game/tests/net_process/bot.gd). Everything started here is killed by kill_all(), whatever
happened. Standard library only; Linux and macOS."""
from __future__ import annotations

import json
import os
import re
import shutil
import signal
import socket
import sqlite3
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SERVER_SCENE = "res://scenes/net/server_main.tscn"
PROBE_SCRIPT = "res://tests/support/probe_server.gd"
BOT_SCRIPT = "res://tests/net_process/bot.gd"
BOTS_DONE = "BOTS DONE: "
## Ports of the servers people run by hand on a development machine (docs/NETWORK_DEV.md).
RESERVED_PORTS = (9080, 9082, 9083, 9183)
## Only a limit: Godot is up in 3 s here, and took 43 s on the slow cores of a busy Mac.
START_SECONDS = 120.0
_running: list[subprocess.Popen] = []


class Gone(Exception):
    """A process that should be running is not."""


def free_port() -> int:
    while True:
        with socket.socket() as probe:
            probe.bind(("127.0.0.1", 0))
            port = probe.getsockname()[1]
        if port not in RESERVED_PORTS:
            return port


def wait_until(condition, seconds: float, step: float = 0.03):
    """The first true value of `condition`, or its last one after `seconds`."""
    end = time.monotonic() + seconds
    while True:
        value = condition()
        if value or time.monotonic() > end:
            return value
        time.sleep(step)


def kill_all() -> None:
    for process in _running:
        if process.poll() is None:
            process.kill()
    for process in _running:
        process.wait()
    _running.clear()


def _spawn(command: list[str], log: Path, home: Path, cwd: Path = ROOT) -> subprocess.Popen:
    # A user's or CI's Discord and admin settings must not reach the server under test.
    env = {key: value for key, value in os.environ.items() if not key.startswith(("DISCORD_", "ADMIN_"))}
    env["HOME"] = str(home)
    env.pop("XDG_DATA_HOME", None)
    with log.open("ab") as out:
        # A session of its own: Ctrl+C reaches this program alone, which then ends its children in order.
        process = subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=out, stderr=subprocess.STDOUT, env=env,
                                   cwd=cwd, start_new_session=True)
    _running.append(process)
    return process


def rows(db: Path, sql: str, args: tuple = ()) -> list[tuple]:
    """Reads the accounts database beside the running server, or after it was killed."""
    try:
        return _query(f"file:{db}?mode=ro", sql, args)
    except sqlite3.OperationalError as error:
        if "readonly" not in str(error):
            raise
    # Killed in the middle of a write: that write has to be taken back first, which a reader may not do. It is done in a
    # copy, so that the server still finds its files as the kill left them.
    with tempfile.TemporaryDirectory() as folder:
        copy = Path(folder) / db.name
        for end in ("", "-journal"):
            if Path(f"{db}{end}").exists():
                shutil.copyfile(f"{db}{end}", f"{copy}{end}")
        return _query(f"file:{copy}", sql, args)


def _query(uri: str, sql: str, args: tuple) -> list[tuple]:
    link = sqlite3.connect(uri, uri=True, timeout=5)
    try:
        return link.execute(sql, args).fetchall()
    finally:
        link.close()


def write(db: Path, sql: str, args: tuple = ()) -> None:
    link = sqlite3.connect(db, timeout=5)
    try:
        with link:
            link.execute(sql, args)
    finally:
        link.close()


def database_faults(db: Path) -> list:
    """What SQLite finds wrong with the file; integrity_check does not look at foreign keys."""
    faults = [row for row in rows(db, "PRAGMA integrity_check") if row != ("ok",)]
    return faults + rows(db, "PRAGMA foreign_key_check")


def server_command(godot: str, args: list[str], probe: bool = False, binary: str = "") -> list[str]:
    """An exported server has its scene built in, so it takes neither --path nor a scene (deploy/compose.yaml)."""
    if binary:
        return [binary, "--headless", "--", *args]
    start = ["--script", PROBE_SCRIPT] if probe else [SERVER_SCENE]
    return [godot, "--headless", "--path", str(ROOT / "game"), *start, "--", *args]


class Log:
    def __init__(self, path: Path) -> None:
        self.path = path
        path.touch()

    def text(self, start: int = 0) -> str:
        with self.path.open("rb") as file:
            file.seek(start)
            return file.read().decode("utf-8", "replace")

    def size(self) -> int:
        return self.path.stat().st_size

    def wait(self, pattern: str, seconds: float, start: int = 0):
        return wait_until(lambda: re.search(pattern, self.text(start)), seconds)


class Server:
    """`args` are added to --port, --db and --dev-login. A restart keeps the port and the database."""

    def __init__(self, godot: str, folder: Path, log: Path, home: Path, args: list[str], probe: bool = False,
                 dev_login: bool = True, binary: str = "") -> None:
        self.folder, self.home, self.binary = folder, home, binary
        folder.mkdir(parents=True, exist_ok=True)
        self.db = folder / "uiters.db"
        self.port = free_port()
        self.log = Log(log)
        self.command = server_command(godot, ["--port", str(self.port), "--db", str(self.db),
                                              *(["--dev-login"] if dev_login else []), *args], probe, binary)
        self.process: subprocess.Popen | None = None
        self._log_start = 0
        self._asked = False  # its end was
        self._wrong = ""  # with an end that was asked for

    @property
    def url(self) -> str:
        return f"ws://127.0.0.1:{self.port}"

    def start(self, wait: bool = True) -> "Server":
        self._log_start = self.log.size()
        self._asked = False
        (self.folder / "status.json").unlink(missing_ok=True)
        self.process = _spawn(self.command, self.log.path, self.home,
                              Path(self.binary).resolve().parent if self.binary else ROOT)
        if wait:
            wait_until(lambda: self._is_ready() or not self.is_alive(), START_SECONDS)
        if wait and not self._is_ready():
            raise Gone(f"the server did not start listening (exit code {self.process.poll()}): {self.log.text(self._log_start)[-600:]}")
        return self

    def _is_ready(self) -> bool:
        if self.process.poll() is not None:
            return False
        if not self.binary:
            return f"listening on port {self.port}" in self.run_log()
        # A release build keeps its output back until the buffer is full: its status file and an open port say it.
        if not (self.folder / "status.json").is_file():
            return False
        with socket.socket() as probe:
            return probe.connect_ex(("127.0.0.1", self.port)) == 0

    def run_log(self) -> str:
        """The log since the last start."""
        return self.log.text(self._log_start)

    def is_alive(self) -> bool:
        return self.process is not None and self.process.poll() is None

    def end(self, how: signal.Signals, seconds: float = 15.0) -> str:
        """Sends the signal and waits; what was wrong with the end ("" for nothing). A crash is an end as well, and the
        engine's crash handler turns it into another exit code (SIGABRT), so the code must be the one of `how`."""
        self._asked = True
        code = self.process.poll()
        if code is not None:
            wrong = f"had ended before {how.name}, with code {code}"
        else:
            self.process.send_signal(how)
            try:
                code = self.process.wait(seconds)
                wrong = "" if code == -how or (how == signal.SIGTERM and code == 0) else f"ended with code {code} after {how.name}"
            except subprocess.TimeoutExpired:
                wrong = f"did not end within {seconds:g} s of {how.name}"
        self._wrong = self._wrong or wrong
        return wrong

    def fault(self, may_end: bool = False) -> str:
        """What was wrong with how it ended, if it did: "" for nothing. `may_end`: by itself too, but not by a crash."""
        if self._wrong or self._asked or self.process is None or self.process.poll() is None:
            return self._wrong
        code = self.process.returncode
        return "" if may_end and code >= 0 else f"ended by itself with code {code}"

    def status(self) -> dict:
        try:
            return json.loads((self.folder / "status.json").read_text(encoding="utf-8"))
        except (OSError, ValueError):
            return {}

    def probe(self, event: str) -> list[dict]:
        """The probe's lines of one event since the last start (probe_server.gd)."""
        found = []
        for line in self.run_log().split("\n")[:-1]:  # without a last line that is still being written
            if line.startswith("PROBE {") and f'"event":"{event}"' in line:
                found.append(json.loads(line[6:]))
        return found

    def members(self) -> list[dict]:
        states = self.probe("state")
        return states[-1]["members"] if states else []

    def rss_mb(self) -> float:
        out = subprocess.run(["ps", "-o", "rss=", "-p", str(self.process.pid)], capture_output=True, text=True).stdout
        if not out.strip():
            raise Gone("the server is not running")
        return int(out) / 1024

    def sockets(self) -> int:
        """Open TCP sockets of the server, the listening ones included."""
        pid = self.process.pid
        if sys.platform.startswith("linux"):
            held = set()
            for link in Path(f"/proc/{pid}/fd").iterdir():
                try:
                    held.add(os.readlink(link))
                except OSError:
                    pass  # closed meanwhile
            tables = [Path(f"/proc/{pid}/net/{name}") for name in ("tcp", "tcp6")]
            lines = [line.split() for table in tables if table.exists() for line in table.read_text().splitlines()[1:]]
            return sum(f"socket:[{line[9]}]" in held for line in lines)  # the tenth column is the inode
        out = subprocess.run(["lsof", "-nP", "-a", "-p", str(pid), "-iTCP"], capture_output=True, text=True).stdout
        return max(len(out.splitlines()) - 1, 0)


class Bots:
    """One process of clients. Orders are answered in any order; events are kept in the order they arrived."""

    def __init__(self, godot: str, log: Path, home: Path) -> None:
        self.log = Log(log)
        self.events: list[dict] = []
        self._answers: dict[int, dict] = {}
        self._next = 0
        self._news = threading.Condition()
        self._closed = False
        self.killed = False  # by the test
        self._wrong: str | None = None  # with its end
        with socket.create_server(("127.0.0.1", 0)) as listener:
            listener.settimeout(0.2)
            port = listener.getsockname()[1]
            self.process = _spawn([godot, "--headless", "--path", str(ROOT / "game"), "--script", BOT_SCRIPT, "--",
                                   f"--control={port}"], log, home)
            self._link = self._accept(listener)
        self._link.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        threading.Thread(target=self._read, daemon=True).start()

    def _accept(self, listener: socket.socket) -> socket.socket:
        end = time.monotonic() + START_SECONDS
        while time.monotonic() < end and self.process.poll() is None:
            try:
                return listener.accept()[0]
            except TimeoutError:
                pass
        raise Gone(f"the clients did not start (exit code {self.process.poll()}): {self.log.text()[-600:]}")

    def _read(self) -> None:
        try:
            with self._link, self._link.makefile("r", encoding="utf-8") as lines:
                for line in lines:
                    data = json.loads(line)
                    data["at"] = time.monotonic()
                    with self._news:
                        if "event" in data:
                            self.events.append(data)
                        else:
                            self._answers[int(data["id"])] = data
                        self._news.notify_all()
        except (OSError, ValueError):
            pass
        with self._news:
            self._closed = True
            self._news.notify_all()

    def order(self, op: str, bot: str = "", **more) -> int:
        """Sends an order without waiting for its answer; answer(id) waits."""
        self._next += 1
        line = json.dumps({"id": self._next, "op": op, "bot": bot, **more}, ensure_ascii=False)
        try:
            self._link.sendall(line.encode() + b"\n")
        except OSError as error:
            raise Gone(f"the clients' process is gone ({error}): {self.log.text()[-600:]}") from error
        return self._next

    def answer(self, number: int, seconds: float = 65.0) -> dict:
        with self._news:
            self._news.wait_for(lambda: number in self._answers or self._closed, seconds)
            if number not in self._answers:
                raise Gone(f"no answer from the clients ({'process gone' if self._closed else 'too slow'}): {self.log.text()[-600:]}")
            return self._answers.pop(number)

    def do(self, op: str, bot: str = "", **more) -> dict:
        return self.answer(self.order(op, bot, **more))

    def all(self, op: str, bots: list[str], **more) -> dict[str, dict]:
        """The same order for several clients at once."""
        numbers = {bot: self.order(op, bot, **more) for bot in bots}
        return {bot: self.answer(number) for bot, number in numbers.items()}

    def state(self) -> dict[str, dict]:
        return self.do("state")["state"]

    def heard(self, event: str, bot: str = "", since: int = 0) -> list[dict]:
        with self._news:
            return [e for e in self.events[since:] if e["event"] == event and bot in ("", e["bot"])]

    def mark(self) -> int:
        """A place in the events, for `since`."""
        with self._news:
            return len(self.events)

    def close(self) -> str:
        """Ends the process; what was wrong with its end ("" for nothing), also when it is asked again. A script error
        leaves no last line."""
        if self._wrong is None:
            self._wrong = self._end()
        return self._wrong

    def _end(self) -> str:
        try:
            self.order("quit")
            code = self.process.wait(15)
        except Gone as error:
            return str(error)
        except subprocess.TimeoutExpired:
            return "the clients' process did not end"
        if code != 0 or BOTS_DONE not in self.log.text():
            return f"the clients' process ended with code {code} and {'a' if BOTS_DONE in self.log.text() else 'no'} last line"
        return ""

    def kill(self) -> None:
        """As if the machine of these players lost its power: every socket closes at once, nobody says goodbye."""
        self.killed = True
        self.process.kill()
        self.process.wait()
