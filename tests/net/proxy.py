"""A TCP proxy between clients and the server that makes the link bad: latency and jitter, stalls, cuts and half-open
connections. It never drops, changes or reorders a byte, because TCP does not either: loss shows as a stall. It can
also keep what the clients sent, for the fuzzer. Runs in a thread of its own; every method may be called from outside."""
from __future__ import annotations

import asyncio
import random
import threading
import time

CHUNK = 16384
## Chunks waiting for their time; beyond it the proxy stops reading, so the sender feels the slow link.
WAITING = 200


class _Link:
    def __init__(self) -> None:
        self.flowing = asyncio.Event()
        self.flowing.set()
        self.frozen = False
        self.writers: list[asyncio.StreamWriter] = []
        self.sent_up = bytearray()


class Proxy:
    def __init__(self, target_port: int, seed: int) -> None:
        self._target = target_port
        self._rng = random.Random(seed)
        self._latency = self._jitter = 0.0
        self._stalled = False
        self._links: list[_Link] = []
        self._loop = asyncio.new_event_loop()
        self.recordings: list[bytearray] = []
        self.accepted = 0
        self._thread = threading.Thread(target=self._loop.run_forever, daemon=True)
        self._thread.start()
        self._server = self._run(asyncio.start_server(self._accept, "127.0.0.1", 0))
        self.port: int = self._server.sockets[0].getsockname()[1]
        self.url = f"ws://127.0.0.1:{self.port}"

    def _run(self, coroutine):
        return asyncio.run_coroutine_threadsafe(coroutine, self._loop).result(10)

    def slow(self, latency_ms: float, jitter_ms: float = 0.0) -> None:
        """Each way."""
        self._latency, self._jitter = latency_ms / 1000, jitter_ms / 1000

    def stall(self, on: bool) -> None:
        """Nothing passes either way, on any connection, until it is turned off; nothing is lost. What was held back is
        then written at once, so that it reaches the other side in one piece, as after a retransmission."""
        async def change() -> None:
            self._stalled = on
            for link in self._links:
                if not on and not link.frozen:
                    link.flowing.set()
                elif on:
                    link.flowing.clear()
        self._run(change())

    def freeze(self) -> int:
        """The connections open now go dead for good without closing (a phone that left the network): neither side is
        told. New connections work. Returns how many."""
        async def change() -> int:
            for link in self._links:
                link.frozen = True
                link.flowing.clear()
            return len(self._links)
        return self._run(change())

    def cut(self) -> int:
        """Resets every connection on both sides. Returns how many."""
        async def change() -> int:
            count = len(self._links)
            self._abort()
            return count
        return self._run(change())

    def open_links(self) -> int:
        return len(self._links)

    def _abort(self) -> None:
        for link in self._links:
            link.flowing.set()
            for writer in link.writers:
                writer.transport.abort()

    def close(self) -> None:
        async def end() -> None:
            self._server.close()
            self._abort()
            others = [task for task in asyncio.all_tasks() if task is not asyncio.current_task()]
            for task in others:
                task.cancel()
            await asyncio.gather(*others, return_exceptions=True)
        self._run(end())
        self._loop.call_soon_threadsafe(self._loop.stop)
        self._thread.join(5)
        self._loop.close()

    async def _accept(self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
        link = _Link()
        if self._stalled:
            link.flowing.clear()
        link.writers.append(writer)
        try:
            up_reader, up_writer = await asyncio.open_connection("127.0.0.1", self._target)
        except OSError:
            writer.transport.abort()
            return
        link.writers.append(up_writer)
        self.accepted += 1
        self.recordings.append(link.sent_up)
        self._links.append(link)
        try:
            await asyncio.gather(self._pump(link, reader, up_writer, link.sent_up), self._pump(link, up_reader, writer, None))
        finally:
            self._links.remove(link)

    async def _pump(self, link: _Link, reader: asyncio.StreamReader, writer: asyncio.StreamWriter, record: bytearray | None) -> None:
        queue: asyncio.Queue = asyncio.Queue(WAITING)

        async def read() -> None:
            due = 0.0
            while True:
                if link.frozen:
                    await link.flowing.wait()
                try:
                    data = await reader.read(CHUNK)
                except OSError:
                    data = b""
                if record is not None:
                    record.extend(data)
                # Never before the chunk ahead of it: a stream keeps its order.
                due = max(due, time.monotonic() + self._latency + self._rng.uniform(0, self._jitter))
                await queue.put((due, data))
                if not data:
                    return

        reading = asyncio.ensure_future(read())
        later: tuple[float, bytes] | None = None
        try:
            while True:
                due, data = later or await queue.get()
                later = None
                await asyncio.sleep(max(0.0, due - time.monotonic()))
                await link.flowing.wait()
                while data and later is None and not queue.empty():
                    later = queue.get_nowait()
                    if later[1] and later[0] <= time.monotonic():
                        data += later[1]
                        later = None
                if not data:
                    break
                writer.write(data)
                await writer.drain()
        except OSError:
            pass
        finally:
            reading.cancel()
            writer.close()
