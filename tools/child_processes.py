#!/usr/bin/env python3
"""Starts the programs under test so that nothing stays behind: with its time limit, or when this process is stopped, a program
ends together with everything it started. For the runners in tools/ and, as a command, for tools/run_python_checks.sh:

    python tools/child_processes.py <seconds> <command> [argument ...]      exit code 124 after a timeout

It follows the parents, not the process group: a child of Godot's OS.create_process has a group of its own. What ends in time is
left alone, so that a suite that leaves a process behind is seen. Standard library only; Linux, macOS and Windows.
"""
from __future__ import annotations

import contextlib
import os
import signal
import subprocess
import sys

TIMED_OUT = 124
STOPPED = 143
## What run() has started and not ended yet; one set for all worker threads.
_running: set[subprocess.Popen] = set()
_stopping = False


def descendants(pid: int) -> list[int]:
	"""Every process below this one. To be asked while it lives: its children get another parent when it ends."""
	try:
		table = subprocess.run(["ps", "-axo", "pid=,ppid="], capture_output=True, text=True).stdout
	except OSError:
		return []
	children: dict[int, list[int]] = {}
	for line in table.splitlines():
		child, parent = line.split()
		children.setdefault(int(parent), []).append(int(child))
	found = [pid]
	for each in found:
		found += children.get(each, [])
	return found[1:]


def kill_tree(process: subprocess.Popen, family: list[int] | None = None) -> None:
	"""Kills the process and all below it (`family`, when the caller has asked before). It does not wait for the end: a signal
	handler, which may have interrupted a wait(), calls it too."""
	if sys.platform == "win32":
		subprocess.run(["taskkill", "/T", "/F", "/PID", str(process.pid)], capture_output=True)
		return
	if family is None:
		family = descendants(process.pid) if process.poll() is None else []
	process.kill()
	for pid in family:
		with contextlib.suppress(ProcessLookupError, PermissionError):
			os.kill(pid, signal.SIGKILL)


def end(process: subprocess.Popen, grace: float = 20.0) -> None:
	"""Asks a runner to stop, which lets it end its own programs and save what it knows, and kills what is left of it."""
	if process.poll() is not None:
		return
	family = None
	if sys.platform != "win32":
		family = descendants(process.pid)
		process.terminate()
		with contextlib.suppress(subprocess.TimeoutExpired):
			process.wait(grace)
	kill_tree(process, family)
	process.wait()


def run(command: list[str], timeout: float | None = None, **options: object) -> tuple[int | None, str]:
	"""(exit code, what it wrote to stdout=PIPE). The code is None when it did not end in time."""
	if _stopping:
		sys.exit(STOPPED)
	process = subprocess.Popen(command, **options)
	_running.add(process)
	note = ""
	try:
		try:
			out = process.communicate(timeout=timeout)[0]
			code: int | None = process.returncode
		except subprocess.TimeoutExpired:
			code = None
			note = f"\n(timed out after {timeout:.0f} s)\n"
			if process.poll() is not None:
				note = f"\n(it ended with {process.returncode}, but a program that it started had its output open for {timeout:.0f} s)\n"
			kill_tree(process)
			try:
				out = process.communicate(timeout=10)[0]
			except subprocess.TimeoutExpired as late:
				out = late.stdout
	finally:
		_running.discard(process)
		if process.poll() is None:
			kill_tree(process)
			process.wait()
	if _stopping:
		sys.exit(STOPPED)
	return code, (out or b"").decode("utf-8", "replace").replace("\r\n", "\n") + note


def stop_with_sigterm() -> None:
	"""SIGTERM (a stopped background task, a cancelled job) also ends what run() has started, in every thread, and exits 143."""
	def stop(_number: int, _frame: object) -> None:
		global _stopping
		_stopping = True
		for process in list(_running):
			kill_tree(process)
		sys.exit(STOPPED)
	signal.signal(signal.SIGTERM, stop)


def main() -> int:
	if len(sys.argv) < 3:
		raise SystemExit(__doc__)
	stop_with_sigterm()
	code, out = run(sys.argv[2:], float(sys.argv[1]))
	print(out, end="", flush=True)
	return TIMED_OUT if code is None else code


if __name__ == "__main__":
	sys.exit(main())
