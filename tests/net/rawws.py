"""A WebSocket client that can break every rule of RFC 6455, the frames a real client sent (from proxy.py's recording),
and seeded changes of its packets. Standard library only."""
from __future__ import annotations

import base64
import math
import random
import re
import select
import socket
import struct
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
## SceneMultiplayer's packet kinds that matter here (first byte): a system packet, and its authentication subkind.
AUTH = b"\x07\x00"
TEXT, BINARY, CLOSE, PING, PONG = 1, 2, 8, 9, 10
CLOSED = "closed"


def hello() -> bytes:
    """The protocol hello of this checkout (NetProtocol.hello)."""
    source = (ROOT / "game/scripts/net/net_protocol.gd").read_text(encoding="utf-8")
    version = re.search(r"^const VERSION := (\d+)", source, re.M)[1]
    return AUTH + f"upl:{version}".encode()


def frame(data: bytes, op: int = BINARY, fin: bool = True, masked: bool = True, rsv: int = 0, declared: int | None = None,
          key: bytes = b"\x11\x22\x33\x44") -> bytes:
    """One frame; `declared` lies about the length, `masked` off breaks the rule for clients."""
    size = len(data) if declared is None else declared
    head = bytes([(0x80 if fin else 0) | rsv << 4 | op])
    mask = 0x80 if masked else 0
    if size < 126:
        head += bytes([mask | size])
    elif size < 65536:
        head += bytes([mask | 126]) + struct.pack(">H", size)
    else:
        head += bytes([mask | 127]) + struct.pack(">Q", size)
    return head + (key + _masked(data, key) if masked else data)


def _masked(data: bytes, key: bytes) -> bytes:
    long_key = int.from_bytes((key * (len(data) // 4 + 1))[:len(data)], "big")
    return (int.from_bytes(data, "big") ^ long_key).to_bytes(len(data), "big")


def split_frame(data: bytes) -> tuple[int, bytes, int] | None:
    """The first frame of `data`: (op, payload, bytes used), or None while it is incomplete."""
    if len(data) < 2:
        return None
    size, at = data[1] & 0x7F, 2
    if size >= 126:
        width = 2 if size == 126 else 8
        if len(data) < at + width:
            return None
        size, at = int.from_bytes(data[at:at + width], "big"), at + width
    key = b""
    if data[1] & 0x80:
        key, at = data[at:at + 4], at + 4
    if len(data) < at + size:
        return None
    payload = bytes(data[at:at + size])
    return data[0] & 15, _masked(payload, key) if key else payload, at + size


def packets(recording: bytes) -> list[bytes]:
    """The binary packets in what a client sent, its HTTP upgrade first."""
    data = bytes(recording).partition(b"\r\n\r\n")[2]
    found = []
    while (part := split_frame(data)) is not None:
        if part[0] == BINARY:
            found.append(part[1])
        data = data[part[2]:]
    return found


class RawSocket:
    def __init__(self, port: int, upgrade: bool = True) -> None:
        self.link = socket.create_connection(("127.0.0.1", port), 10)
        self.buffer = b""
        if upgrade:
            key = base64.b64encode(b"tests/net raw ws").decode()
            self.link.sendall((f"GET / HTTP/1.1\r\nHost: 127.0.0.1\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
                               f"Sec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n\r\n").encode())
            while b"\r\n\r\n" not in self.buffer:
                data = self.link.recv(4096)
                if not data:
                    raise ConnectionError("closed during the upgrade")
                self.buffer += data
            head, _, self.buffer = self.buffer.partition(b"\r\n\r\n")
            if b" 101 " not in head.split(b"\r\n")[0]:
                raise ConnectionError(f"no upgrade: {head[:80]!r}")

    def send(self, data: bytes, **how) -> None:
        self.link.sendall(frame(data, **how))

    def send_bytes(self, data: bytes) -> None:
        self.link.sendall(data)

    def receive(self, seconds: float):
        """(op, payload), CLOSED, or None when nothing came."""
        end = time.monotonic() + seconds
        while True:
            part = split_frame(self.buffer)
            if part is not None:
                self.buffer = self.buffer[part[2]:]
                return part[0], part[1]
            if not select.select([self.link], [], [], max(end - time.monotonic(), 0.0))[0]:
                return None
            try:
                data = self.link.recv(65536)
            except OSError:
                return CLOSED
            if not data:
                return CLOSED
            self.buffer += data

    def authenticate(self) -> None:
        """As far as a client gets without logging in: both hellos, and both say they are done."""
        self.send(hello())
        self.send(AUTH)
        end = time.monotonic() + 15
        while time.monotonic() < end:
            got = self.receive(1.0)
            if got == CLOSED:
                raise ConnectionError("closed during the handshake")
            if got == (BINARY, AUTH):
                return
        raise ConnectionError("the server never finished the handshake")

    def fate(self, seconds: float) -> str:
        """How the server took what was sent: "open" when it still answers a ping, else how it closed: "closed" or its
        close code."""
        try:
            self.send(b"still there?", op=PING)
        except OSError:
            pass  # closed already; its close frame may be waiting
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            got = self.receive(end - time.monotonic())
            if got == CLOSED:
                return CLOSED
            if got is not None and got[0] == PONG:
                return "open"
            if got is not None and got[0] == CLOSE:
                return str(int.from_bytes(got[1][:2], "big")) if len(got[1]) >= 2 else CLOSED
        return "silent"

    def drain(self) -> None:
        """Reads what is waiting, so that an unread socket is never the reason for what happens next."""
        while self.receive(0) not in (None, CLOSED):
            pass

    def close(self) -> None:
        self.link.close()


## Not a number, infinite and the ends of the integers, as Godot writes them (little endian).
STRANGE_NUMBERS = [struct.pack(form, value) for form in ("<f", "<d") for value in (math.nan, math.inf, -math.inf, 1e30)] \
    + [struct.pack(form, value) for form, value in (("<i", -1 << 31), ("<i", (1 << 31) - 1), ("<i", -1), ("<q", -1 << 63))]


def mutate(rng: random.Random, corpus: list[bytes]) -> bytes:
    """A packet of the corpus with one thing wrong with it, or bytes shaped like a packet."""
    packet = bytearray(rng.choice(corpus))
    kind = rng.randrange(7)
    if kind == 0 and packet:
        for _ in range(rng.randint(1, 4)):
            packet[rng.randrange(len(packet))] = rng.randrange(256)
    elif kind == 1:
        del packet[rng.randrange(len(packet) + 1):]
    elif kind == 2:
        packet += rng.randbytes(rng.randint(1, 200))
    elif kind == 3:
        packet = bytearray([rng.randrange(8) | rng.randrange(32) << 3]) + rng.randbytes(rng.randrange(80))
    elif kind == 4:
        packet = bytearray([0, rng.randrange(1, 4), rng.randrange(64), rng.randrange(6)]) + rng.randbytes(rng.randrange(60))
    elif kind == 5 and packet:
        start = rng.randrange(len(packet))
        packet[start:start] = packet[start:start + rng.randint(1, 40)]
    elif kind == 6 and packet:
        # A number of the packet, if the place is right, becomes one no client sends.
        value = rng.choice(STRANGE_NUMBERS)
        start = rng.randrange(len(packet))
        packet[start:start + len(value)] = value
    return bytes(packet)
