#!/usr/bin/env python3
"""Runs the Godot checks listed in game/tests/suites.txt: the import, the smoke run, the Web export check, the builder
checks and every SceneTreeTest suite. CI runs them all in one job with --jobs 2; locally it runs them one at a time.

    python tools/run_godot_suites.py --godot /path/to/Godot          every check, in order
    python tools/run_godot_suites.py --jobs 2                        two suites at a time (CI)
    python tools/run_godot_suites.py --shard 2/3                     the second of three balanced shards
    python tools/run_godot_suites.py --only football --only badminton
    python tools/run_godot_suites.py --list [--shard 1/3]
    python tools/run_godot_suites.py --atoms                         one name per check, for CircleCI (.circleci/test-suites.yml)
    python tools/run_godot_suites.py --junit out.xml --run-atoms game/tests/net_test.gd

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
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LIST = ROOT / "game/tests/suites.txt"
KINDS = ("import", "check", "suite", "export")
## The export presets a release ships (deploy/build.sh).
EXPORT_PRESETS = ("Web Hosted", "Linux Server")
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

	@property
	def atom(self) -> str:
		"""The check's name for CircleCI, its script's path where it has one: no spaces, unique in the list."""
		if self.kind == "export":
			return "game/tests/export_overrides_check.gd"
		script = re.search(r"res://(\S+\.gd)", self.args)
		return "game/" + script[1] if script else re.sub(r"\W+", "_", self.label.lower())


@dataclass
class Result:
	step: Step
	ok: bool
	seconds: float
	note: str
	output: str = ""  # a failed check's log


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


def shard(steps: list[Step], k: int, n: int) -> list[Step]:
	"""The k-th (1-based) of n shards: the import, then a greedy balance of the rest by their measured seconds, each
	shard kept in list order."""
	head, rest = steps[0], steps[1:]
	loads = [0.0] * n
	owner: dict[int, int] = {}
	for step in sorted(rest, key=lambda s: (-s.seconds, s.index)):
		i = min(range(n), key=lambda j: (loads[j], j))
		loads[i] += step.seconds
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
		for preset in EXPORT_PRESETS:
			pack = str(Path(tmp) / (preset.replace(" ", "_") + ".pck"))
			commands.append(godot_command(godot, "--export-pack") + [preset, pack])
			commands.append([godot, "--headless", "--main-pack", pack, "--script", check, "--", "--compare", values])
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
	return Result(step, not problems, seconds, note, out if problems else "")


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


def write_junit(results: list[Result], path: Path) -> None:
	"""A JUnit report: one test case per check, named by its label, in the file of its atom."""
	failed = sum(not r.ok for r in results)
	root = ET.Element("testsuite", name="godot", tests=str(len(results)), failures=str(failed))
	for r in results:
		case = ET.SubElement(root, "testcase", name=r.step.label, classname=r.step.atom, file=r.step.atom, time=f"{r.seconds:.3f}")
		if not r.ok:
			# XML has no control characters, which a log may hold (colours).
			log = re.sub(r"[^\t\n\x20-\ud7ff\ue000-\ufffd\U00010000-\U0010ffff]", "", r.output[-20000:])
			ET.SubElement(case, "failure", message=r.note).text = log
	path.parent.mkdir(parents=True, exist_ok=True)
	ET.ElementTree(root).write(path, encoding="utf-8", xml_declaration=True)


def main() -> int:
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("--godot", default=os.environ.get("GODOT") or shutil.which("godot") or "godot")
	ap.add_argument("--shard", default="1/1", help="k/n: run the k-th of n balanced shards")
	ap.add_argument("--only", action="append", default=[], help="run the checks whose label or arguments contain this")
	ap.add_argument("--atoms", action="store_true", help="print the name of every check but the import and stop")
	ap.add_argument("--run-atoms", nargs="+", metavar="ATOM", help="run the checks with these names (see --atoms)")
	ap.add_argument("--junit", type=Path, help="write a JUnit report to this file")
	ap.add_argument("--jobs", type=int, default=1, help="suites to run at the same time")
	ap.add_argument("--list", action="store_true", help="print the checks and stop")
	ap.add_argument("--timeout", type=float, default=300.0, help="seconds per Godot run")
	args = ap.parse_args()

	k, n = (int(x) for x in args.shard.split("/"))
	if not 1 <= k <= n:
		raise SystemExit("--shard must be k/n with 1 <= k <= n")
	if args.jobs < 1:
		raise SystemExit("--jobs must be at least 1")
	steps = shard(read_steps(), k, n)
	if args.only:
		wanted = [s for s in steps[1:] if any(o.lower() in (s.label + " " + s.args).lower() for o in args.only)]
		steps = steps[:1] + wanted
	if args.run_atoms:
		unknown = set(args.run_atoms) - {s.atom for s in steps[1:]}
		if unknown:
			raise SystemExit(f"no such check: {' '.join(sorted(unknown))}")
		steps = steps[:1] + [s for s in steps[1:] if s.atom in args.run_atoms]
	if args.atoms:
		print("\n".join(s.atom for s in steps[1:]))
		return 0
	if args.list:
		for s in steps:
			print(f"{s.kind:6} {s.seconds:5.0f}s  {s.label}")
		print(f"{len(steps)} checks, about {sum(s.seconds for s in steps):.0f}s")
		return 0

	print(f"== {len(steps)} Godot checks (shard {k}/{n}) with {args.godot}", flush=True)
	start = time.monotonic()
	results = run_steps(args.godot, steps, args.timeout, args.jobs)
	if args.junit:
		# The import is no check of its own: it is reported only when it fails.
		write_junit([r for r in results if r.step.kind != "import" or not r.ok], args.junit)
	failed = [r for r in results if not r.ok]
	total = time.monotonic() - start
	print(f"== {len(results) - len(failed)}/{len(results)} passed in {total:.0f}s (shard {k}/{n})", flush=True)
	for r in failed:
		print(f"FAILED: {r.step.label} ({r.note})", flush=True)
	return 1 if failed or len(results) < len(steps) else 0


if __name__ == "__main__":
	sys.exit(main())
