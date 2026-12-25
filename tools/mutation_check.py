#!/usr/bin/env python3
"""Do the Godot suites notice a bug? Puts the small bugs of tests/mutations.json into a temporary copy of game/, one at a
time, and runs the suites named for each: at least one of them must fail. Run it when a suite of these rules is rewritten,
or now and then; it is not part of a pull request's checks (tests/test_mutation_check.py keeps the list valid there).

    python tools/mutation_check.py --godot /path/to/Godot                every mutation
    python tools/mutation_check.py --only chat --only pool --jobs 2      those whose id, file or suites contain the text
    python tools/mutation_check.py --list

Verdicts: `killed` (a suite failed: good), `survived` (every suite stayed green: the suites have a gap, or the mutation
changes nothing and must be replaced), `stale` (the old text is not in the file exactly once: update the list), `broken`
(the mutated script does not compile, which proves nothing) and `no baseline` (a suite fails without any mutation).
Everything but `killed` makes the exit code 1. The checkout is only read. The project must have been imported once
(game/.godot). Standard library only; Linux and macOS.
"""
from __future__ import annotations

import argparse
import json
import os
import queue
import re
import shutil
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import child_processes  # noqa: E402
import test_report  # noqa: E402
from run_godot_suites import read_steps  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
MUTATIONS = ROOT / "tests/mutations.json"
SUITES = ROOT / "game/tests/suites.txt"
KEYS = {"id", "file", "old", "new", "why", "suites"}
SUMMARY = re.compile(r"^\w+: \d+ checks, (\d+) failures$", re.M)
FAIL_LINE = re.compile(r"FAIL: (.+)")
NOT_COMPILED = re.compile(r"SCRIPT ERROR: (?:Parse|Compile) Error")
## Verdict → status in the report (tools/test_report.py).
STATUS = {"killed": "passed", "survived": "failed", "stale": "error", "broken": "error", "no baseline": "error"}


@dataclass
class Result:
	mutation: dict
	verdict: str
	note: str = ""
	seconds: float = 0.0
	output: str = ""


def read_mutations(path: Path) -> list[dict]:
	mutations = json.loads(path.read_text(encoding="utf-8"))["mutations"]
	seen: set[str] = set()
	for each in mutations:
		if set(each) != KEYS or not all(each.values()) or each["old"] == each["new"] or each["id"] in seen:
			raise SystemExit(f"{path}: {each.get('id', each)}: needs {sorted(KEYS)}, all filled in, a unique id and a real change")
		seen.add(each["id"])
	return mutations


def suite_arguments(path: Path) -> dict[str, list[str]]:
	"""Suite name ("auth_test") → its Godot arguments in suites.txt."""
	found = {}
	for step in read_steps(path):
		name = re.search(r"res://tests/(\w+)\.gd", step.args)
		if step.kind == "suite" and name:
			found[name[1]] = step.args.split()
	return found


def mutated(source: bytes, mutation: dict) -> bytes | None:
	"""The file with the bug in it; None when the old text is not there exactly once."""
	old = mutation["old"].encode()
	return source.replace(old, mutation["new"].encode()) if source.count(old) == 1 else None


def copy_game(source: Path, target: Path) -> None:
	# -c clones the files on APFS and makes a plain copy elsewhere. Never hard links: Godot may write inside its project.
	if sys.platform == "darwin":
		subprocess.run(["cp", "-Rc", str(source), str(target)], check=True)
	else:
		shutil.copytree(source, target, symlinks=True)


def run_suite(godot: str, game: Path, arguments: list[str], timeout: float) -> tuple[bool, str, str]:
	"""(green, why not, output). Each run has its own home, so that a failed one leaves nothing in user:// for the next."""
	with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as home:
		env = os.environ | {"HOME": home, "XDG_DATA_HOME": f"{home}/data", "XDG_CONFIG_HOME": f"{home}/config",
				"XDG_CACHE_HOME": f"{home}/cache"}
		log = Path(home) / "output.log"
		with log.open("wb") as out:
			code, _out = child_processes.run([godot, "--headless", "--path", str(game), *arguments], timeout, stdout=out,
					stderr=subprocess.STDOUT, env=env)
		output = log.read_text(encoding="utf-8", errors="replace")
	summary = SUMMARY.findall(output)
	failed = FAIL_LINE.search(output)
	if code is None:
		why = f"no end after {timeout:.0f} s"
	elif failed:
		why = failed[1]
	elif "SCRIPT ERROR" in output:
		why = output[output.index("SCRIPT ERROR"):].splitlines()[0]
	elif code != 0:
		why = f"exit {code}"
	elif not summary:
		why = "no summary line"
	elif int(summary[-1] or 0) > 0:
		why = f"{summary[-1]} failures"
	else:
		return True, "", output
	return False, why, output


def try_mutation(godot: str, game: Path, mutation: dict, arguments: dict[str, list[str]], timeout: float) -> Result:
	path = game.parent / mutation["file"]
	source = path.read_bytes()
	changed = mutated(source, mutation)
	if changed is None:
		return Result(mutation, "stale", f"the old text is in {mutation['file']} {source.count(mutation['old'].encode())} times")
	start = time.monotonic()
	path.write_bytes(changed)
	outputs = []
	try:
		for suite in mutation["suites"]:
			green, why, output = run_suite(godot, game, arguments[suite], timeout)
			outputs.append(f"== {suite}\n{output}")
			if NOT_COMPILED.search(output):
				return Result(mutation, "broken", f"{suite}: {why}", time.monotonic() - start, output)
			if not green:
				return Result(mutation, "killed", f"{suite}: {why}", time.monotonic() - start, output)
	finally:
		path.write_bytes(source)
	return Result(mutation, "survived", f"{', '.join(mutation['suites'])} stayed green. {mutation['why']}",
			time.monotonic() - start, "".join(outputs))


def check_all(godot: str, mutations: list[dict], arguments: dict[str, list[str]], jobs: int, timeout: float) -> list[Result]:
	"""One copy of game/ for each worker: first every suite without a mutation, then the mutations."""
	with tempfile.TemporaryDirectory(prefix="mutation_check_", ignore_cleanup_errors=True) as tmp:
		copies: queue.Queue[Path] = queue.Queue()
		for index in range(jobs):
			(Path(tmp) / str(index)).mkdir()
			copy_game(ROOT / "game", Path(tmp) / str(index) / "game")
			copies.put(Path(tmp) / str(index) / "game")

		def baseline(suite: str) -> tuple[str, str]:
			game = copies.get()
			try:
				green, why, _output = run_suite(godot, game, arguments[suite], timeout)
			finally:
				copies.put(game)
			print(f"{'baseline' if green else 'BASELINE RED':12} {suite}  {why}", flush=True)
			return suite, why

		def attempt(mutation: dict) -> Result:
			reasons = [f"{suite}: {red[suite]}" for suite in mutation["suites"] if red[suite]]
			if reasons:
				result = Result(mutation, "no baseline", "; ".join(reasons))
			else:
				game = copies.get()
				try:
					result = try_mutation(godot, game, mutation, arguments, timeout)
				finally:
					copies.put(game)
			print(f"{result.verdict:12} {result.seconds:5.1f}s  {mutation['id']}  {result.note}", flush=True)
			return result

		with ThreadPoolExecutor(jobs) as pool:
			red = dict(pool.map(baseline, sorted({suite for each in mutations for suite in each["suites"]})))
			return list(pool.map(attempt, mutations))


def write_report(folder: Path, results: list[Result], seconds: float) -> None:
	checks = []
	for result in results:
		log = ""
		if result.verdict != "killed" and result.output:
			log = f"mutation/{result.mutation['id']}.log"
			(folder / "mutation").mkdir(parents=True, exist_ok=True)
			(folder / log).write_text(result.output, encoding="utf-8")
		checks.append(test_report.check(result.mutation["id"], STATUS[result.verdict], result.seconds,
				f"{result.verdict}: {result.note}", log))
	test_report.write_layer(folder, "mutation", checks, seconds)


def main(argv: list[str] | None = None) -> int:
	test_report.utf8_output()
	parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	parser.add_argument("--godot", default=os.environ.get("GODOT") or shutil.which("godot") or "godot")
	parser.add_argument("--only", action="append", default=[], help="the mutations whose id, file or suites contain this")
	parser.add_argument("--jobs", type=int, default=1, help="mutations at the same time, each in its own copy of game/")
	parser.add_argument("--timeout", type=float, default=300.0, help="seconds per suite; a suite that does not end has failed")
	parser.add_argument("--list", action="store_true", help="print the mutations and stop")
	parser.add_argument("--report-dir", type=Path, help="write mutation.json there (tools/test_report.py)")
	args = parser.parse_args(argv)
	if args.jobs < 1:
		parser.error("--jobs must be at least 1")

	mutations = read_mutations(MUTATIONS)
	if args.only:
		mutations = [each for each in mutations
				if any(text.lower() in " ".join([each["id"], each["file"], *each["suites"]]).lower() for text in args.only)]
	if not mutations:
		parser.error("no mutation matches --only")
	arguments = suite_arguments(SUITES)
	unknown = sorted({suite for each in mutations for suite in each["suites"]} - set(arguments))
	if unknown:
		parser.error(f"not in {SUITES.name}: {', '.join(unknown)}")
	if args.list:
		for each in mutations:
			print(f"{each['id']:26} {', '.join(each['suites'])}\n{'':26} {each['why']}")
		print(f"{len(mutations)} mutations")
		return 0

	child_processes.stop_with_sigterm()
	start = time.monotonic()
	results = check_all(args.godot, mutations, arguments, args.jobs, args.timeout)
	seconds = time.monotonic() - start
	if args.report_dir:
		write_report(args.report_dir, results, seconds)
	count = {verdict: sum(result.verdict == verdict for result in results) for verdict in STATUS}
	print(f"== {len(results)} mutations in {seconds:.0f}s: " + ", ".join(f"{n} {verdict}" for verdict, n in count.items()))
	return 0 if count["killed"] == len(results) else 1


if __name__ == "__main__":
	sys.exit(main())
