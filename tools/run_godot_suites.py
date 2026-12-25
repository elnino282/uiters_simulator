#!/usr/bin/env python3
"""Runs the Godot checks listed in game/tests/suites.txt: the import, the smoke run, the Web export check, the builder
checks and every SceneTreeTest suite. CI runs them in 4 shards with --jobs 2; locally it runs them one at a time.

    python tools/run_godot_suites.py --godot /path/to/Godot          every check, in order
    python tools/run_godot_suites.py --jobs 2                        two suites at a time (CI)
    python tools/run_godot_suites.py --shard 2/4 --jobs 2            the second of four balanced shards (CI)
    python tools/run_godot_suites.py --only football --only badminton
    python tools/run_godot_suites.py --list [--shard 1/4 --jobs 2]

The Godot binary comes from --godot, else the GODOT environment variable, else `godot` on PATH (use the 4.7.2 editor;
the `_console.exe` variant on Windows). Every check runs even after one fails. A check fails when Godot exits non-zero,
when its output has a SCRIPT ERROR, or (suites) when it prints no "<SUITE>: N checks, M failures" line. The import
runs first in every shard. With --jobs, the other kinds still run alone, then the suites share the workers, the longest
first, each worker with its own home folder (the suites write to user://). On GitHub Actions each check's log is a
collapsible group and a failure is an annotation.
Standard library only.
"""
from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LIST = ROOT / "game/tests/suites.txt"
KINDS = ("import", "check", "suite", "export")
## The export presets a release ships (deploy/build.sh).
EXPORT_PRESETS = ("Web Hosted", "Linux Server")
# What "Web Hosted" fetches later (PD-121) and "Linux Server" leaves out: checked together with each of them.
WEB_PACK_PRESET = "Web Campus Audio"
## A suite's last line: "<SUITE>: N checks, M failures" (SceneTreeTest; older suites name themselves with spaces, and
## player_day2_test prints "DAY2 PASS: N checks").
SUMMARY = re.compile(r"^(.+?): (\d+) checks(?:, (\d+) failures)?$", re.M)
SCRIPT_ERROR = "SCRIPT ERROR"
ON_CI = os.environ.get("GITHUB_ACTIONS") == "true"
## Workers print a check's whole log at once, so two logs never mix.
PRINT_LOCK = threading.Lock()


@dataclass
class Step:
	kind: str
	seconds: float
	args: str
	label: str
	index: int


@dataclass
class Result:
	step: Step
	ok: bool
	seconds: float
	note: str


def read_steps(path: Path = LIST) -> list[Step]:
	steps: list[Step] = []
	for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
		if not line.strip() or line.lstrip().startswith("#"):
			continue
		parts = [p.strip() for p in line.split("|")]
		if len(parts) != 4 or parts[0] not in KINDS:
			raise SystemExit(f"{path}:{number}: expected `kind | seconds | arguments | label` with kind in {KINDS}")
		steps.append(Step(parts[0], float(parts[1]), parts[2], parts[3], len(steps)))
	if not steps or steps[0].kind != "import":
		raise SystemExit(f"{path}: the first step must be the import")
	return steps


def shard(steps: list[Step], k: int, n: int, jobs: int = 1) -> list[Step]:
	"""The k-th (1-based) of n shards: the import, then a greedy balance of the rest by their measured seconds, each
	shard kept in list order. A step that is not a suite runs alone, so it keeps all `jobs` workers busy and counts that
	many times. Every shard of a run must be given the same `jobs`, or a check could run twice or not at all."""
	def cost(step: Step) -> float:
		return step.seconds * (1 if step.kind == "suite" else jobs)
	head, rest = steps[0], steps[1:]
	loads = [0.0] * n
	owner: dict[int, int] = {}
	for step in sorted(rest, key=lambda s: (-cost(s), s.index)):
		i = min(range(n), key=lambda j: (loads[j], j))
		loads[i] += cost(step)
		owner[step.index] = i
	return [head] + [s for s in rest if owner[s.index] == k - 1]


def godot_command(godot: str, args: str) -> list[str]:
	return [godot, "--headless", "--path", "game", *args.split()]


def worker_env(home: str) -> dict[str, str]:
	"""The environment of a Godot whose user:// (and editor settings) live in `home`: Linux, macOS and Windows names."""
	return os.environ | {"HOME": home, "XDG_DATA_HOME": f"{home}/data", "XDG_CONFIG_HOME": f"{home}/config",
			"XDG_CACHE_HOME": f"{home}/cache", "APPDATA": f"{home}/appdata"}


def run(command: list[str], timeout: float, env: dict[str, str] | None = None) -> tuple[int, str]:
	try:
		done = subprocess.run(command, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
				encoding="utf-8", errors="replace", timeout=timeout, env=env)
		return done.returncode, done.stdout
	except subprocess.TimeoutExpired as e:
		out = e.stdout.decode("utf-8", "replace") if isinstance(e.stdout, bytes) else (e.stdout or "")
		return 124, out + f"\n(timed out after {timeout:.0f} s)\n"


def export_check(godot: str, timeout: float) -> tuple[int, str]:
	"""The exports keep every scene's properties and every data resource: dump them, export each pack, compare inside it."""
	logs = []
	with tempfile.TemporaryDirectory() as tmp:
		values = str(Path(tmp) / "values.json")
		check = str(ROOT / "game/tests/export_overrides_check.gd")
		# The export cache follows a .tres file, not its script: a script's change alone would test the old copy.
		shutil.rmtree(ROOT / "game/.godot/exported", ignore_errors=True)
		commands = [godot_command(godot, f"--script res://tests/export_overrides_check.gd -- --dump {values}")]
		later = str(Path(tmp) / "later.pck")
		commands.append(godot_command(godot, "--export-pack") + [WEB_PACK_PRESET, later])
		for preset in EXPORT_PRESETS:
			pack = str(Path(tmp) / (preset.replace(" ", "_") + ".pck"))
			commands.append(godot_command(godot, "--export-pack") + [preset, pack])
			commands.append([godot, "--headless", "--main-pack", pack, "--script", check, "--", "--compare", values,
					"--later", later, "res://data/audio/campus_audio.tres"])
		for command in commands:
			code, out = run(command, timeout)
			logs.append(out)
			if code != 0:
				return code, "".join(logs)
	out = "".join(logs)
	if len(re.findall(r"^EXPORT_OVERRIDES: .*, 0 differences$", out, re.M)) != len(EXPORT_PRESETS):
		return 1, out + "\n(an export has no `EXPORT_OVERRIDES: ..., 0 differences` line)\n"
	return 0, out


def run_step(godot: str, step: Step, timeout: float, env: dict[str, str] | None = None) -> Result:
	start = time.monotonic()
	if step.kind == "export":
		code, out = export_check(godot, timeout)
	else:
		code, out = run(godot_command(godot, step.args), timeout, env)
	seconds = time.monotonic() - start
	problems = []
	if code != 0:
		problems.append(f"exit {code}")
	if SCRIPT_ERROR in out:
		problems.append(f"{out.count(SCRIPT_ERROR)} SCRIPT ERROR")
	summary = SUMMARY.findall(out)
	if step.kind == "suite" and not summary:
		problems.append("no summary line")
	elif summary and int(summary[-1][2] or 0) > 0:
		problems.append("failures in the summary")
	note = f"{summary[-1][1]} checks, {summary[-1][2] or 0} failures" if summary else ""
	if problems:
		note = "; ".join(problems) + (f" ({note})" if note else "")
	with PRINT_LOCK:
		if ON_CI:
			print(f"::group::{'ok  ' if not problems else 'FAIL'} {step.label}", flush=True)
			print(out, flush=True)
			print("::endgroup::", flush=True)
			if problems:
				print(f"::error title=Godot check failed::{step.label}: {note}", flush=True)
		elif problems:
			print(out[-4000:], flush=True)
		print(f"{'ok  ' if not problems else 'FAIL'} {seconds:6.1f}s  {step.label}  {note}", flush=True)
	return Result(step, not problems, seconds, note)


def run_steps(godot: str, steps: list[Step], timeout: float, jobs: int) -> list[Result]:
	"""Runs the steps and returns their results in list order; only the import's result if it fails."""
	first = run_step(godot, steps[0], timeout)
	if not first.ok:
		print("The import failed; the other checks would not mean anything.", flush=True)
		return [first]
	if jobs == 1:
		return [first] + [run_step(godot, step, timeout) for step in steps[1:]]
	results = [first] + [run_step(godot, step, timeout) for step in steps[1:] if step.kind != "suite"]
	suites = sorted((s for s in steps[1:] if s.kind == "suite"), key=lambda s: (-s.seconds, s.index))
	with tempfile.TemporaryDirectory() as tmp, ThreadPoolExecutor(jobs) as pool:
		def work(step: Step) -> Result:
			# A pool thread runs one suite at a time, so its folder is never shared.
			home = Path(tmp) / str(threading.get_ident())
			home.mkdir(exist_ok=True)
			return run_step(godot, step, timeout, worker_env(str(home)))
		results += pool.map(work, suites)
	return sorted(results, key=lambda r: r.step.index)


def main() -> int:
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("--godot", default=os.environ.get("GODOT") or shutil.which("godot") or "godot")
	ap.add_argument("--shard", default="1/1",
			help="k/n: run the k-th of n balanced shards (the balance depends on --jobs: give every shard the same)")
	ap.add_argument("--only", action="append", default=[], help="run the checks whose label or arguments contain this")
	ap.add_argument("--jobs", type=int, default=1, help="suites to run at the same time")
	ap.add_argument("--list", action="store_true", help="print the checks and stop")
	ap.add_argument("--timeout", type=float, default=300.0, help="seconds per Godot run")
	args = ap.parse_args()

	k, n = (int(x) for x in args.shard.split("/"))
	if not 1 <= k <= n:
		raise SystemExit("--shard must be k/n with 1 <= k <= n")
	if args.jobs < 1:
		raise SystemExit("--jobs must be at least 1")
	steps = shard(read_steps(), k, n, args.jobs)
	if args.only:
		wanted = [s for s in steps[1:] if any(o.lower() in (s.label + " " + s.args).lower() for o in args.only)]
		steps = steps[:1] + wanted
	if args.list:
		for s in steps:
			print(f"{s.kind:6} {s.seconds:5.0f}s  {s.label}")
		print(f"{len(steps)} checks, about {sum(s.seconds for s in steps):.0f}s")
		return 0

	print(f"== {len(steps)} Godot checks (shard {k}/{n}) with {args.godot}", flush=True)
	start = time.monotonic()
	results = run_steps(args.godot, steps, args.timeout, args.jobs)
	failed = [r for r in results if not r.ok]
	total = time.monotonic() - start
	print(f"== {len(results) - len(failed)}/{len(results)} passed in {total:.0f}s (shard {k}/{n})", flush=True)
	for r in failed:
		print(f"FAILED: {r.step.label} ({r.note})", flush=True)
	return 1 if failed or len(results) < len(steps) else 0


if __name__ == "__main__":
	sys.exit(main())
