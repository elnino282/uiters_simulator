#!/usr/bin/env python3
"""Runs the Godot checks listed in game/tests/suites.txt: the import, the smoke run, the Web export check, the builder
checks and every SceneTreeTest suite. CI runs them in 4 shards with --jobs 2; locally it runs them one at a time.

    python tools/run_godot_suites.py --godot /path/to/Godot          every check, in order
    python tools/run_godot_suites.py --jobs 2                        two suites at a time (CI)
    python tools/run_godot_suites.py --shard 2/4 --jobs 2            the second of four balanced shards (CI)
    python tools/run_godot_suites.py --only football --only badminton
    python tools/run_godot_suites.py --list [--shard 1/4 --jobs 2]
    python tools/run_godot_suites.py --only pool --repeat 20         hunt for a suite that fails sometimes
    python tools/run_godot_suites.py --rerun-failed --report-dir test-results
    python tools/run_godot_suites.py --jobs 3 --update-counts        after adding or removing checks

The Godot binary comes from --godot, else the GODOT environment variable, else `godot` on PATH (use the 4.7.2 editor;
the `_console.exe` variant on Windows). Every check runs even after one fails. A check fails when
  - Godot exits non-zero or takes longer than --timeout;
  - its output has a SCRIPT ERROR or a script that could not be loaded (Godot exits 0 after both);
  - import: an asset did not import (`valid=false` in its .import; Godot says so once and never again);
  - check: it does not print the text that suites.txt gives it in the fifth column;
  - suite: it prints no "<SUITE>: N checks, M failures" line, M is not 0 or a check failed after it, N is 0 or below
    game/tests/suite_counts.json (checks that no longer run). More checks than the file, or a suite that is not in it, are
    only noted.
A failed suite that passes with --rerun-failed, or some of the --repeat runs, is flaky, and flaky is not passed. A run that
took longer than --timeout is not run again by --rerun-failed: it would cost that time twice. Godot is then killed with every
program it started, as when this tool gets SIGTERM.
The import runs first in every shard. With --jobs, the other kinds still run alone, then the suites share the workers,
the longest first. Everything except the import and the export has an empty home folder of its own (user://).
--report-dir gets godot.json (with --shard godot-1of4.json) for tools/test_report.py and the full log of every run. The file
is written again after each check, so that a cancelled job keeps what it knows; a check that has not ended is an error in it.
On GitHub Actions each check's log is a collapsible group and a failure is an annotation.
Exit codes: 0 all passed, 1 something failed or was flaky, 2 an --only that matches nothing. Standard library only.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
from collections.abc import Callable
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass, field
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import child_processes  # noqa: E402
import test_report  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
LIST = ROOT / "game/tests/suites.txt"
## {"counts": {script: number of checks}, "varies": {script: why its number is a minimum}}
COUNTS = ROOT / "game/tests/suite_counts.json"
KINDS = ("import", "check", "suite", "export")
## The export presets a release ships (deploy/build.sh).
EXPORT_PRESETS = ("Web Hosted", "Linux Server")
# What "Web Hosted" fetches later (PD-121) and "Linux Server" leaves out: checked together with each of them.
WEB_PACK_PRESET = "Web Campus Audio"
## A suite's last line (SceneTreeTest).
SUMMARY = re.compile(r"^(\w+): (\d+) checks, (\d+) failures$", re.M)
SCRIPT_ERROR = "SCRIPT ERROR"
## Godot goes on, or exits 0, after each of these.
BROKEN = (SCRIPT_ERROR, "Can't load script", "Failed to load script")
FAILED_CHECK = "ERROR: FAIL: "
KNOWN_BUG = re.compile(r"^KNOWN BUG TB-\d+: .*$", re.M)
LEAKED = re.compile(r"(\d+) ObjectDB instances? w\w+ leaked at exit")
## Leaks are counted by themselves: "ERROR: 220 resources still in use at exit".
ERROR_LINE = re.compile(r"^(?:USER |SCRIPT )?ERROR: (?!.* at exit).*$", re.M)
## What a failed check shows outside GitHub Actions: the end of its log, and the lines above it that say why it failed.
LOG_TAIL = 4000
REASON = re.compile("FAIL: |" + "|".join(BROKEN))
REASONS_SHOWN = 40
ON_CI = os.environ.get("GITHUB_ACTIONS") == "true"
## Workers print a check's whole log at once, so two logs never mix, and write the report one at a time.
PRINT_LOCK = threading.Lock()


@dataclass
class Step:
	kind: str
	seconds: float
	args: str
	label: str
	index: int
	## Text that a `check` prints only when it did its work.
	expect: str = ""

	def script(self) -> str:
		"""The file of a res:// script in the arguments, which names the suite in suite_counts.json."""
		found = re.search(r"--script res://\S*?([^/\s]+\.gd)", self.args)
		return found[1] if found else ""


@dataclass
class Result:
	step: Step
	## passed, failed or flaky (failed in some runs only).
	status: str
	seconds: float
	note: str
	checks: int | None = None
	failures: int | None = None
	known_bugs: list[str] = field(default_factory=list)
	metrics: dict[str, int] = field(default_factory=dict)
	log: str = ""
	timed_out: bool = False

	@property
	def ok(self) -> bool:
		return self.status == "passed"


@dataclass
class Settings:
	godot: str
	timeout: float = 300.0
	jobs: int = 1
	repeat: int = 1
	rerun_failed: bool = False
	report_dir: Path | None = None
	## Suite script to the number of checks it must at least make; None: do not compare (--update-counts).
	counts: dict[str, int] | None = field(default_factory=dict)
	## Called with each check's result as soon as it is known, by one worker at a time.
	finished: Callable[[Result], None] = lambda _result: None


def read_steps(path: Path = LIST) -> list[Step]:
	steps: list[Step] = []
	for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
		if not line.strip() or line.lstrip().startswith("#"):
			continue
		parts = [p.strip() for p in line.split("|")]
		if len(parts) not in (4, 5) or parts[0] not in KINDS:
			raise SystemExit(f"{path}:{number}: expected `kind | seconds | arguments | label [| expected text]` with kind in {KINDS}")
		steps.append(Step(parts[0], float(parts[1]), parts[2], parts[3], len(steps), "".join(parts[4:])))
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


def own_env(home: str) -> dict[str, str]:
	"""The environment of a Godot whose user:// (and editor settings) live in `home`: Linux, macOS and Windows names."""
	return os.environ | {"HOME": home, "XDG_DATA_HOME": f"{home}/data", "XDG_CONFIG_HOME": f"{home}/config",
			"XDG_CACHE_HOME": f"{home}/cache", "APPDATA": f"{home}/appdata"}


def run(command: list[str], timeout: float, env: dict[str, str] | None = None) -> tuple[int, str]:
	code, out = child_processes.run(command, timeout, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env)
	return child_processes.TIMED_OUT if code is None else code, out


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


def invalid_imports(game: Path) -> list[str]:
	"""The assets whose import failed, of the folders Godot imports."""
	found = []
	for folder, folders, files in os.walk(game):
		if ".gdignore" in files:
			folders.clear()
			continue
		folders[:] = [name for name in folders if not name.startswith(".")]
		for name in files:
			if name.endswith(".import"):
				path = Path(folder) / name
				if re.search(r"^valid=false$", path.read_text(encoding="utf-8", errors="replace"), re.M):
					found.append(path.relative_to(game).as_posix().removesuffix(".import"))
	return sorted(found)


def judge(step: Step, code: int, out: str, counts: dict[str, int] | None) -> Result:
	"""The verdict on one run of Godot, from its exit code and its output."""
	problems = [f"exit {code}"] if code != 0 else []
	problems += [f"{out.count(text)} {text}" for text in BROKEN if text in out]
	remarks = []
	summary = SUMMARY.findall(out)
	checks, failures = (int(summary[-1][1]), int(summary[-1][2])) if summary else (None, None)
	if failures:
		problems.append("failures in the summary")
	elif FAILED_CHECK in out:
		# A test function that nobody awaited goes on after the summary.
		problems.append("a check failed that the summary does not count")
	if step.kind == "import":
		bad = invalid_imports(ROOT / "game")
		if bad:
			problems.append(f"{len(bad)} assets did not import: {', '.join(bad[:5])}")
	elif step.kind == "check":
		if not step.expect:
			problems.append("suites.txt gives it no expected text (fifth column)")
		elif step.expect not in out:
			problems.append(f"it did not print `{step.expect}`")
	elif step.kind == "suite":
		known = None if counts is None else counts.get(step.script())
		if checks is None:
			problems.append("no summary line")
		elif checks == 0:
			problems.append("it checked nothing")
		elif counts is not None and known is None:
			remarks.append(f"not in {COUNTS.name}")
		elif known is not None and checks < known:
			problems.append(f"only {checks} of the {known} checks of {COUNTS.name} ran")
		elif known is not None and checks > known:
			remarks.append(f"{checks - known} more than {COUNTS.name}")
	note = f"{checks} checks, {failures} failures" if summary else ""
	if problems:
		note = "; ".join(problems) + (f" ({note})" if note else "")
	elif remarks:
		note += f" ({'; '.join(remarks)})"
	leaked = LEAKED.findall(out)
	return Result(step, "failed" if problems else "passed", 0.0, note, checks, failures,
			list(dict.fromkeys(KNOWN_BUG.findall(out))),
			{"objectdb_leaked": int(leaked[-1]) if leaked else 0, "error_lines": len(ERROR_LINE.findall(out))})


def shown(out: str) -> str:
	"""The end of a failed check's log, after the lines further up that say what failed."""
	if len(out) <= LOG_TAIL:
		return out
	above = [line for line in out[:-LOG_TAIL].splitlines() if REASON.search(line)]
	more = len(above) - REASONS_SHOWN
	return "\n".join(above[:REASONS_SHOWN] + ([f"(and {more} more)"] if more > 0 else []) + ["[...]", out[-LOG_TAIL:]])


def run_step(settings: Settings, step: Step, env: dict[str, str] | None = None, attempt: int = 1) -> Result:
	start = time.monotonic()
	if step.kind == "export":
		code, out = export_check(settings.godot, settings.timeout)
	else:
		code, out = run(godot_command(settings.godot, step.args), settings.timeout, env)
	result = judge(step, code, out, settings.counts)
	result.timed_out = code == child_processes.TIMED_OUT
	result.seconds = time.monotonic() - start
	if settings.report_dir:
		name = re.sub(r"[^a-z0-9]+", "-", (step.script().removesuffix(".gd") or step.label).lower())[:60].strip("-")
		result.log = f"godot/{step.index + 1:03}-{name}{f'-run{attempt}' if attempt > 1 else ''}.log"
		path = settings.report_dir / result.log
		path.parent.mkdir(parents=True, exist_ok=True)
		path.write_text(out, encoding="utf-8")
	word = "ok  " if result.ok else "FAIL"
	with PRINT_LOCK:
		if ON_CI:
			print(f"::group::{word} {step.label}", flush=True)
			print(out, flush=True)
			print("::endgroup::", flush=True)
			if not result.ok:
				print(f"::error title=Godot check failed::{step.label}: {result.note}", flush=True)
		elif not result.ok:
			print(shown(out), flush=True)
		print(f"{word} {result.seconds:6.1f}s  {step.label}  {result.note}", flush=True)
	return result


def run_check(settings: Settings, step: Step) -> Result:
	"""A step with every run it needs: a suite --repeat times, or once more after a failure with --rerun-failed. The result
	is the first failed run, or else the last run."""
	runs: list[Result] = []
	wanted = settings.repeat if step.kind == "suite" else 1
	while len(runs) < wanted:
		# The export needs the installed templates and the import the editor's own settings; the others get a user:// that
		# no earlier run and no developer has written to.
		home = "" if step.kind in ("import", "export") else tempfile.mkdtemp()
		try:
			runs.append(run_step(settings, step, own_env(home) if home else None, len(runs) + 1))
		finally:
			if home:
				shutil.rmtree(home, ignore_errors=True)
		if settings.rerun_failed and step.kind == "suite" and wanted == 1 and not runs[0].ok and not runs[0].timed_out:
			wanted = 2
	failed = [r for r in runs if not r.ok]
	result = failed[0] if failed else runs[-1]
	result.seconds = sum(r.seconds for r in runs)
	result.known_bugs = list(dict.fromkeys(line for r in runs for line in r.known_bugs))
	if len(runs) > 1:
		result.note = f"{len(failed)} of {len(runs)} runs failed" + (f": {result.note}" if failed else f", {result.note}")
	if failed and len(failed) < len(runs):
		result.status = "flaky"
	with PRINT_LOCK:
		settings.finished(result)
	return result


def run_steps(settings: Settings, steps: list[Step]) -> list[Result]:
	"""Runs the steps and returns their results in list order; only the import's result if it fails."""
	first = run_check(settings, steps[0])
	if not first.ok:
		print("The import failed; the other checks would not mean anything.", flush=True)
		return [first]
	if settings.jobs == 1:
		return [first] + [run_check(settings, step) for step in steps[1:]]
	results = [first] + [run_check(settings, step) for step in steps[1:] if step.kind != "suite"]
	suites = sorted((s for s in steps[1:] if s.kind == "suite"), key=lambda s: (-s.seconds, s.index))
	with ThreadPoolExecutor(settings.jobs) as pool:
		results += pool.map(lambda step: run_check(settings, step), suites)
	return sorted(results, key=lambda r: r.step.index)


def read_counts() -> dict[str, dict]:
	return json.loads(COUNTS.read_text(encoding="utf-8")) if COUNTS.is_file() else {"varies": {}, "counts": {}}


def update_counts(results: list[Result], listed: set[str]) -> None:
	"""Writes the counts of the suites that passed; the others keep theirs, and a suite that left suites.txt goes."""
	data = read_counts()
	old = data["counts"]
	new = {r.step.script(): r.checks for r in results if r.step.kind == "suite" and r.ok}
	for script in data["varies"]:
		if script in new and script in old:
			new[script] = min(new[script], old[script])
	data["counts"] = {script: count for script, count in sorted((old | new).items()) if script in listed}
	COUNTS.write_text(json.dumps(data, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
	changed = sum(old.get(script) != count for script, count in data["counts"].items())
	print(f"{COUNTS.name}: {len(data['counts'])} suites, {changed} changed", flush=True)


def write_report(settings: Settings, results: list[Result], layer: str, seconds: float) -> None:
	checks = [test_report.check(r.step.label, r.status, r.seconds, r.note, r.log, r.checks, r.failures,
			test_report.known_bugs_in("\n".join(r.known_bugs)), r.metrics) for r in results]
	test_report.write_layer(settings.report_dir, layer, checks, seconds)


def main() -> int:
	test_report.utf8_output()
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("--godot", default=os.environ.get("GODOT") or shutil.which("godot") or "godot")
	ap.add_argument("--shard", default="1/1",
			help="k/n: run the k-th of n balanced shards (the balance depends on --jobs: give every shard the same)")
	ap.add_argument("--only", action="append", default=[], help="run the checks whose label or arguments contain this")
	ap.add_argument("--jobs", type=int, default=1, help="suites to run at the same time")
	ap.add_argument("--list", action="store_true", help="print the checks and stop")
	ap.add_argument("--timeout", type=float, default=300.0, help="seconds per Godot run")
	ap.add_argument("--repeat", type=int, default=1, help="run each suite this many times")
	ap.add_argument("--rerun-failed", action="store_true", help="run a failed suite once more, to tell flaky from broken")
	ap.add_argument("--report-dir", type=Path, help="write a report and the full logs there")
	ap.add_argument("--update-counts", action="store_true", help=f"write the number of checks of each suite to {COUNTS.name}")
	args = ap.parse_args()

	k, n = (int(x) for x in args.shard.split("/"))
	if not 1 <= k <= n:
		raise SystemExit("--shard must be k/n with 1 <= k <= n")
	if args.jobs < 1 or args.repeat < 1:
		raise SystemExit("--jobs and --repeat must be at least 1")
	steps = read_steps(LIST)
	listed = {s.script() for s in steps if s.kind == "suite"}
	if args.only:
		def matching(text: str) -> list[Step]:
			return [s for s in steps[1:] if text.lower() in (s.label + " " + s.args).lower()]
		for text in args.only:
			if not matching(text):
				print(f"--only {text} matches no check of {LIST.name}", file=sys.stderr)
				return 2
		wanted = {s.index for text in args.only for s in matching(text)}
		steps = steps[:1] + [s for s in steps[1:] if s.index in wanted]
	steps = shard(steps, k, n, args.jobs)
	if args.list:
		for s in steps:
			print(f"{s.kind:6} {s.seconds:5.0f}s  {s.label}")
		alone = sum(s.seconds for s in steps if s.kind != "suite")
		together = [s.seconds for s in steps if s.kind == "suite"]
		seconds = alone + max(sum(together) / args.jobs, *together, 0)
		print(f"{len(steps)} checks, about {seconds:.0f}s with --jobs {args.jobs}")
		return 0

	settings = Settings(args.godot, args.timeout, args.jobs, args.repeat, args.rerun_failed, args.report_dir,
			None if args.update_counts else read_counts()["counts"])
	print(f"== {len(steps)} Godot checks (shard {k}/{n}) with {args.godot}", flush=True)
	child_processes.stop_with_sigterm()
	start = time.monotonic()
	layer = "godot" if n == 1 else f"godot-{k}of{n}"
	known = {s.index: Result(s, "error", 0.0, "not finished: the run was stopped before its end") for s in steps}

	def finished(result: Result) -> None:
		known[result.step.index] = result
		write_report(settings, list(known.values()), layer, time.monotonic() - start)
	if args.report_dir:
		settings.finished = finished
		write_report(settings, list(known.values()), layer, 0.0)
	results = run_steps(settings, steps)
	total = time.monotonic() - start
	if args.report_dir:
		write_report(settings, results, layer, total)
		print(f"Report: {args.report_dir / layer}.json", flush=True)
	if args.update_counts:
		update_counts(results, listed)
	bugs = [(line, r.step.label) for r in results for line in r.known_bugs]
	for line, label in bugs:
		print(f"{line}  [{label}]", flush=True)
	if bugs:
		count = len({test_report.known_bugs_in(line)[0] for line, _label in bugs})
		print(f"== {count} known bugs are still in the game (tests/known_bugs.json)", flush=True)
	bad = [r for r in results if not r.ok]
	print(f"== {len(results) - len(bad)}/{len(results)} passed in {total:.0f}s (shard {k}/{n})", flush=True)
	for r in bad:
		print(f"{r.status.upper()}: {r.step.label} ({r.note})", flush=True)
	return 1 if bad or len(results) < len(steps) else 0


if __name__ == "__main__":
	sys.exit(main())
