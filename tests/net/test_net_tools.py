"""python tests/net/test_net_tools.py
The tools of tests/net themselves, without Godot: the proxy keeps every byte in order and delays, stalls, freezes and
cuts as asked; frames and changed packets; a scenario that fails, breaks or finds a repaired bug is reported as such, and
so is one whose processes crash or complain; the command line, the exported server's too."""
import contextlib
import io
import json
import os
import random
import signal
import socket
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from pathlib import Path
from unittest import mock

sys.path[:0] = [str(Path(__file__).resolve().parent), str(Path(__file__).resolve().parents[2] / "tools")]

import case  # noqa: E402
import fuzz  # noqa: E402
import processes  # noqa: E402
import rawws  # noqa: E402
import run  # noqa: E402
from proxy import Proxy  # noqa: E402
from soak import slope_per_hour  # noqa: E402


class ProxyTest(unittest.TestCase):
    def setUp(self):
        self.echo = socket.create_server(("127.0.0.1", 0))
        self.served: list[socket.socket] = []
        self.heard: list[bytes] = []
        threading.Thread(target=self._serve, daemon=True).start()
        self.proxy = Proxy(self.echo.getsockname()[1], 1)
        self.client = self.connect()

    def tearDown(self):
        self.client.close()
        self.proxy.close()
        self.echo.close()
        for link in self.served:
            link.close()

    def connect(self) -> socket.socket:
        link = socket.create_connection(("127.0.0.1", self.proxy.port), 5)
        link.settimeout(5)
        return link

    def _serve(self):
        while True:
            try:
                link = self.echo.accept()[0]
            except OSError:
                return
            self.served.append(link)
            threading.Thread(target=self._echo, args=(link,), daemon=True).start()

    def _echo(self, link):
        with contextlib.suppress(OSError):
            while data := link.recv(65536):
                self.heard.append(data)
                link.sendall(data)

    def round_trip(self, data: bytes) -> float:
        began = time.monotonic()
        self.client.sendall(data)
        got = b""
        while len(got) < len(data):
            part = self.client.recv(65536)
            self.assertTrue(part, "the connection ended")
            got += part
        self.assertEqual(got, data)
        return time.monotonic() - began

    def test_every_byte_in_order_with_jitter(self):
        self.proxy.slow(1, 8)
        self.round_trip(random.Random(1).randbytes(600_000))
        self.assertEqual(len(self.proxy.recordings[0]), 600_000)

    def test_latency_each_way(self):
        self.proxy.slow(60)
        self.assertGreaterEqual(self.round_trip(b"x"), 0.12)
        self.proxy.slow(0)
        self.assertLess(self.round_trip(b"x"), 0.06)

    def test_a_stall_loses_nothing(self):
        self.round_trip(b"before")
        self.proxy.stall(True)
        self.client.sendall(b"held")
        self.client.settimeout(0.3)
        with self.assertRaises(TimeoutError):
            self.client.recv(10)
        self.client.settimeout(5)
        self.proxy.stall(False)
        self.assertEqual(self.client.recv(10), b"held")

    def test_what_a_stall_held_back_arrives_in_one_piece(self):
        """crowd.closed_rooms depends on it."""
        self.round_trip(b"before")
        self.proxy.stall(True)
        for part in (b"one ", b"two ", b"three"):
            self.client.sendall(part)
            time.sleep(0.05)
        self.proxy.stall(False)
        self.assertEqual(self.client.recv(100), b"one two three")
        self.assertEqual(self.heard, [b"before", b"one two three"])

    def test_cut_resets(self):
        self.round_trip(b"before")
        self.assertEqual(self.proxy.cut(), 1)
        with self.assertRaises(ConnectionError):
            if not self.client.recv(10):
                raise ConnectionAbortedError
        self.assertTrue(processes.wait_until(lambda: self.proxy.open_links() == 0, 3))

    def test_frozen_connections_stay_dead_and_new_ones_work(self):
        self.round_trip(b"before")
        self.assertEqual(self.proxy.freeze(), 1)
        self.client.sendall(b"lost")
        self.client.settimeout(0.3)
        with self.assertRaises(TimeoutError):
            self.client.recv(10)
        self.client.close()
        self.client = self.connect()
        self.round_trip(b"after")
        self.assertEqual(self.proxy.open_links(), 2)


class PacketTest(unittest.TestCase):
    def test_frames_come_back(self):
        for size in (0, 1, 125, 126, 65535, 65536):
            data = random.Random(size).randbytes(size)
            made = rawws.frame(data)
            self.assertEqual(rawws.split_frame(made + b"next"), (rawws.BINARY, data, len(made)))
            self.assertIsNone(rawws.split_frame(made[:-1]))
        self.assertEqual(rawws.split_frame(rawws.frame(b"a", masked=False)), (rawws.BINARY, b"a", 3))

    def test_a_mask_is_what_the_rfc_says(self):
        # RFC 6455 §5.7: a masked "Hello".
        self.assertEqual(rawws.frame(b"Hello", op=rawws.TEXT, key=bytes.fromhex("37fa213d")), bytes.fromhex("818537fa213d7f9f4d5158"))

    def test_packets_of_a_recording(self):
        sent = b"GET / HTTP/1.1\r\n\r\n" + rawws.frame(b"one") + rawws.frame(b"", op=rawws.PONG) + rawws.frame(b"two") + rawws.frame(b"cut")[:4]
        self.assertEqual(rawws.packets(sent), [b"one", b"two"])

    def test_the_same_seed_makes_the_same_packets(self):
        corpus = [b"first packet", b"second one", b"\x00\x01\x02"]
        one, two, other = ([rawws.mutate(rng, corpus) for _ in range(200)] for rng in map(random.Random, (5, 5, 6)))
        self.assertEqual(one, two)
        self.assertNotEqual(one, other)
        self.assertGreater(sum(packet not in corpus for packet in one), 150)

    def test_the_hello_is_this_checkouts(self):
        self.assertRegex(rawws.hello(), rb"^\x07\x00upl:\d+$")


class CommandTest(unittest.TestCase):
    def test_the_scene_the_probe_and_an_exported_server(self):
        args = ["--port", "1"]
        self.assertIn(processes.SERVER_SCENE, processes.server_command("godot", args))
        self.assertIn(processes.PROBE_SCRIPT, processes.server_command("godot", args, probe=True))
        self.assertEqual(processes.server_command("godot", args, binary="/x/server"), ["/x/server", "--headless", "--", "--port", "1"])

    def test_free_ports_avoid_the_servers_run_by_hand(self):
        port = processes.free_port()
        with mock.patch.object(processes, "RESERVED_PORTS", (port,)):
            self.assertNotEqual(processes.free_port(), port)

    def chosen(self, *argv: str) -> list[str]:
        return [each[0] for each in run.select(run.parse(["--godot", "g", *argv]))]

    def test_selection(self):
        self.assertNotIn("soak", self.chosen())
        self.assertIn("soak", self.chosen("--profile", "long"))
        self.assertEqual(self.chosen("--only", "restart"), ["restart"])
        self.assertEqual(self.chosen("--only", "five online"), ["matches"])
        self.assertEqual(self.chosen("--only", "nothing like it"), [])
        with tempfile.NamedTemporaryFile() as binary:
            self.assertEqual(self.chosen("--server-binary", binary.name), ["sessions"])

    def test_a_scenario_from_a_file(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "try.py"
            path.write_text("from case import Case\n\ndef scenario(case: Case) -> None:\n    case.check(False, 'tried')\n", encoding="utf-8")
            out = io.StringIO()
            with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
                code = run.main(["--godot", "g", "--file", str(path), "--report-dir", folder])
            checks = json.loads((Path(folder) / "net.json").read_text(encoding="utf-8"))["checks"]
        self.assertEqual((code, [each["name"] for each in checks]), (1, ["try"]))
        self.assertIn(f"--file {path}", checks[0]["note"])

    def test_bad_command_lines(self):
        for argv in ([], ["--godot", "g", "--server-binary", "/no/such/server"], ["--godot", "g", "--profile", "other"],
                     ["--godot", "g", "--file", "/no/such/file"], ["--godot", "g", "--replay-packets", "/no/such/file"]):
            with self.assertRaises(SystemExit), contextlib.redirect_stderr(io.StringIO()):
                run.parse(argv)


class PacketsAgainTest(unittest.TestCase):
    """A failure of mutated-packets keeps what it sent, and its replay command sends that again."""

    def test_the_packets_of_a_file(self):
        options = mock.Mock(packets=["1 enter 07aa", "1 changed 00", "1 changed ", "3 enter 07bb"])
        self.assertEqual(fuzz._plan(mock.Mock(options=options), mock.Mock()), [(1, [b"\x07\xaa"], [b"\0", b""]), (3, [b"\x07\xbb"], [])])

    def test_they_are_kept_for_a_failure_only_and_the_command_works(self):
        for fine in (True, False):
            def scenario(c, fine=fine):
                path = c.folder / fuzz.SENT
                path.write_text("1 enter 07\n", encoding="utf-8")
                c.for_failures.append(path)
                c.check(fine, "fine")

            with self.subTest(fine), tempfile.TemporaryDirectory() as folder, contextlib.redirect_stdout(io.StringIO()), \
                    mock.patch.object(run, "SCENARIOS", [("mutated-packets", scenario, "", False, False)]):
                run.main(["--godot", "g", "--seed", "7", "--report-dir", folder])
                sent = Path(folder).resolve() / "net/mutated-packets" / fuzz.SENT
                self.assertEqual(sent.is_file(), not fine)
                note = json.loads((Path(folder) / "net.json").read_text(encoding="utf-8"))["checks"][0]["note"]
                if fine:
                    continue
                argv = note.partition("run.py ")[2].split()
                again = run.parse(argv)
                self.assertEqual((again.replay_packets, [each[0] for each in run.select(again)]), (sent, ["mutated-packets"]))
                # In its own report folder the run would delete the packets before it reads them.
                with self.assertRaises(SystemExit), contextlib.redirect_stderr(io.StringIO()):
                    run.parse([*argv, "--report-dir", folder])


class ReportTest(unittest.TestCase):
    """run.main() with stand-in scenarios."""

    def report(self, *scenarios) -> tuple[int, list[dict], str]:
        rows = [(function.__name__, function, "", False, False) for function in scenarios]
        out = io.StringIO()
        with tempfile.TemporaryDirectory() as folder, mock.patch.object(run, "SCENARIOS", rows), \
                contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
            code = run.main(["--godot", "g", "--seed", "7", "--report-dir", folder])
            data = json.loads((Path(folder) / "net.json").read_text(encoding="utf-8"))
        self.assertEqual(data["seed"], 7)
        return code, data["checks"], out.getvalue()

    def test_each_outcome(self):
        def good(c):
            c.check(True, "fine")

        def bad(c):
            c.equal(1, 2, "one is two")
            c.require(False, "stop here")
            c.check(False, "never reached")

        def broken(_c):
            raise ValueError("oops")

        def empty(_c):
            pass

        def bug(c):
            c.known_bug("TB-00", False, "still there")

        def fixed(c):
            c.known_bug("TB-00", True, "gone")

        self.assertEqual(self.report(good)[0], 0)
        code, checks, out = self.report(good, bad, broken, empty, bug, fixed)
        self.assertEqual(code, 1)
        self.assertEqual([c["status"] for c in checks], ["passed", "failed", "error", "failed", "passed", "failed"])
        self.assertEqual((checks[1]["checks"], checks[1]["failures"]), (2, 2))
        self.assertIn("--seed 7 --only bad", checks[1]["note"])
        self.assertEqual(checks[4]["known_bugs"], ["TB-00"])
        self.assertIn("KNOWN BUG TB-00: still there", out)
        self.assertIn("looks fixed", checks[5]["note"])
        self.assertEqual(self.report()[0], 1, "nothing ran")

    def test_an_interrupted_run_is_no_pass(self):
        def good(c):
            c.check(True, "fine")

        def interrupted(_c):
            raise KeyboardInterrupt

        code, checks, _out = self.report(good, interrupted)
        self.assertEqual((code, [c["status"] for c in checks]), (130, ["passed", "error"]))

    @unittest.skipIf(os.name == "nt", "no SIGHUP")
    def test_a_closed_terminal_leaves_nothing_behind(self):
        program = """import sys, time
sys.path.insert(0, sys.argv[1])
import processes, run
def scenario(c):
    child = processes._spawn([sys.executable, "-c", "import time; time.sleep(60)"], c.folder / "x", c.folder)
    print("CHILD", child.pid, flush=True)
    time.sleep(60)
run.SCENARIOS = [("x", scenario, "", False, False)]
sys.exit(run.main(["--godot", "g", "--report-dir", sys.argv[2]]))"""
        with tempfile.TemporaryDirectory() as folder:
            going = subprocess.Popen([sys.executable, "-c", program, str(Path(run.__file__).parent), folder],
                                     stdout=subprocess.PIPE, text=True, env={**os.environ, "TMPDIR": folder})
            child = int(next(line for line in going.stdout if line.startswith("CHILD")).split()[1])
            going.send_signal(signal.SIGHUP)
            going.communicate(timeout=10)
            self.assertEqual(going.returncode, 128 + signal.SIGHUP)
            with self.assertRaises(ProcessLookupError):
                os.kill(child, 0)
            self.assertEqual(json.loads((Path(folder) / "net.json").read_text(encoding="utf-8"))["checks"][0]["status"], "error")
            self.assertEqual(list(Path(folder).glob("uiters-net-*")), [])


class EndTest(unittest.TestCase):
    """What case.finish() finds in the logs and in how the processes ended, with stand-ins for Godot."""

    def failures(self, scenario) -> list[str]:
        with tempfile.TemporaryDirectory() as folder, contextlib.redirect_stdout(io.StringIO()):
            options = case.Options(str(Path(folder) / "godot"), False, 1, Path(folder), Path(folder))
            try:
                done, status = case.run("x", scenario, options)
            finally:
                processes.kill_all()
        self.assertEqual(status, "failed" if done.failures else "passed", done.failures)
        self.metrics = done.metrics
        return done.failures

    TB_13 = 'ERROR: Condition "ready_state != STATE_OPEN" is true. Returning: FAILED\n'
    TB_16 = "SCRIPT ERROR: Cannot call method 'is_server' on a null value.\n          at: NetRoom._submit_position (res://x.gd:119)\n"
    GONE_ROOM = 'ERROR: Node not found: "room_HRX4DD" (relative to "/root/ServerMain/NetLobby").\n'
    ENGINE = "ERROR: Attempt to call RPC with unknown peer ID: 5.\n"
    GAME = "ERROR: ServerClassroom: the classroom stays closed\n"
    CRASH = "handle_crash: Program crashed with signal 11\n"

    def of_log(self, text: str, prepare=lambda c, server: None) -> int:
        def scenario(c):
            server = c.server(start=False)
            server.log.path.write_text(f"a line\n{text}another\n", encoding="utf-8")
            prepare(c, server)

        return len(self.failures(scenario))

    def test_every_error_of_a_server_counts(self):
        self.assertEqual(self.of_log(""), 0)
        for text in (self.ENGINE, self.GAME, self.CRASH, self.TB_16, self.GONE_ROOM, "SCRIPT ERROR: Invalid call\n"):
            with self.subTest(text):
                self.assertEqual(self.of_log(text), 1)

    def test_known_errors_are_counted_where_they_may_come(self):
        self.assertEqual(self.of_log(self.TB_13 * 3), 0)
        self.assertEqual(self.metrics, {"known_errors_TB-13": 3})

        def closes(c, _server):
            c.closes_rooms = True

        self.assertEqual(self.of_log(self.TB_16 * 2 + self.GONE_ROOM, closes), 0)
        self.assertEqual(self.metrics, {"known_errors_TB-16": 2})
        self.assertEqual(self.of_log(self.ENGINE + self.TB_16.replace("is_server", "size"), closes), 2)

    def test_under_abuse_only_the_engine_may_complain(self):
        def abused(c, server):
            c.expects_engine_errors.append(server)

        self.assertEqual(self.of_log(self.ENGINE, abused), 0)
        for text in (self.GAME, self.CRASH, "ERROR: GDSQLite Error: no such table\n"):
            with self.subTest(text):
                self.assertEqual(self.of_log(text, abused), 1)

    def test_a_start_that_cannot_work_may_say_so_but_not_crash(self):
        def cannot(c, server):
            c.cannot_start.append(server)

        self.assertEqual(self.of_log(self.GAME + self.ENGINE, cannot), 0)
        self.assertEqual(self.of_log(self.CRASH, cannot), 1)

    def test_the_known_errors_are_still_known_bugs(self):
        bugs = json.loads((Path(__file__).resolve().parents[1] / "known_bugs.json").read_text(encoding="utf-8"))["bugs"]
        self.assertEqual(set(case.KNOWN_ERRORS) - {bug["id"] for bug in bugs}, set(), "repaired: remove its line from case.KNOWN_ERRORS")

    def of_end(self, code: str, end=lambda server: None, cannot_start: bool = False) -> int:
        """A server that runs this Python code after it said that it is up."""
        def scenario(c):
            server = c.server(start=False)
            server.command = [sys.executable, "-c", f"import os, signal, sys, time\nprint('up', flush=True)\n{code}"]
            if cannot_start:
                c.cannot_start.append(server)
            server.start(wait=False)
            c.require(server.log.wait("up", 10), "It is up")
            if "sleep" not in code:
                server.process.wait(10)
            end(server)

        return len(self.failures(scenario))

    @unittest.skipIf(os.name == "nt", "tests/net runs on Linux and macOS")
    def test_how_a_server_ended(self):
        crash, wait = "os.abort()", "time.sleep(60)"

        def term(server):
            server.end(signal.SIGTERM)

        def kill(server):
            server.end(signal.SIGKILL)

        self.assertEqual([self.of_end(wait), self.of_end(wait, term), self.of_end(wait, kill)], [0, 0, 0])
        on_term = "signal.signal(signal.SIGTERM, lambda *_: %s)\nprint('up')\n" + wait
        self.assertEqual(self.of_end(on_term % "sys.exit(0)", term), 0, "in order")
        self.assertEqual(self.of_end(on_term % "os.abort()", term), 1, "a crash on SIGTERM")
        self.assertEqual([self.of_end(crash), self.of_end("sys.exit(0)")], [1, 1], "nobody asked it to end")
        self.assertEqual([self.of_end(crash, term), self.of_end(crash, kill)], [1, 1], "it had crashed before")
        self.assertEqual([self.of_end("sys.exit(1)", cannot_start=True), self.of_end(crash, cannot_start=True)], [0, 1])

    def of_bots(self, last: str, scenario) -> int:
        """Clients that end with this Python code at the order to quit."""
        def with_bots(c):
            Path(c.options.godot).write_text(f"""#!{sys.executable}
import json, os, socket, sys
link = socket.create_connection(("127.0.0.1", int(sys.argv[-1].partition("=")[2])))
for line in link.makefile("r"):
    order = json.loads(line)
    if order["op"] == "quit":
        {last}
    link.sendall(json.dumps({{"id": order["id"], "ok": True}}).encode() + b"\\n")
""", encoding="utf-8")
            Path(c.options.godot).chmod(0o755)
            scenario(c.bots("Lan Anh"))

        return len(self.failures(with_bots))

    @unittest.skipIf(os.name == "nt", "tests/net runs on Linux and macOS")
    def test_how_the_clients_ended(self):
        crash = f"print({processes.BOTS_DONE!r}, flush=True); os.abort()"
        good = f"print({processes.BOTS_DONE!r}); sys.exit(0)"
        for name, scenario in {"left to the end": lambda bots: None, "closed by the scenario": lambda bots: bots.close()}.items():
            with self.subTest(name):
                self.assertEqual([self.of_bots(good, scenario), self.of_bots(crash, scenario), self.of_bots("sys.exit(0)", scenario)], [0, 1, 1])
        self.assertEqual(self.of_bots(good, lambda bots: bots.kill()), 0, "killed by the scenario")


class DatabaseTest(unittest.TestCase):
    def test_reads_what_a_killed_writer_left(self):
        """SIGKILL in the middle of a write: the half of it is not read, and the server still finds the files as they are."""
        writer = """import os, sqlite3, sys
link = sqlite3.connect(sys.argv[1], isolation_level=None)
link.execute("CREATE TABLE t (a, filling)")
link.executemany("INSERT INTO t VALUES (7, ?)", [("x" * 3000,)] * 50)
link.execute("PRAGMA cache_size = 1")  # so that the changed pages go to the file before the end
link.execute("BEGIN")
link.execute("UPDATE t SET a = 8, filling = filling || 'y'")
os._exit(9)"""
        with tempfile.TemporaryDirectory() as folder:
            db = Path(folder) / "x.db"
            subprocess.run([sys.executable, "-c", writer, str(db)], check=False)
            left = {path.name: path.read_bytes() for path in Path(folder).iterdir()}
            self.assertEqual(sorted(left), ["x.db", "x.db-journal"])
            self.assertEqual(processes.rows(db, "SELECT DISTINCT a FROM t"), [(7,)])
            self.assertEqual(processes.database_faults(db), [])
            self.assertEqual({path.name: path.read_bytes() for path in Path(folder).iterdir()}, left)


class SlopeTest(unittest.TestCase):
    def test_slope(self):
        self.assertAlmostEqual(slope_per_hour([(at, 100 + at / 60) for at in range(0, 600, 5)]), 60)
        self.assertAlmostEqual(slope_per_hour([(at, 100.0) for at in range(0, 600, 5)]), 0)


if __name__ == "__main__":
    unittest.main()
