#!/usr/bin/env python3
"""The one command for every test of the repository (docs/TESTING_STRATEGY.md). It runs layers, writes one report and exits 1
when anything failed, was flaky, or when nothing ran.

    python tools/test.py                    what this branch changes against origin/main (and what is not committed yet)
    python tools/test.py all                every layer a pull request must pass
    python tools/test.py nightly            the long ones: random fuzz, long multiplayer runs, every browser test, mutations
    python tools/test.py godot net e2e      these layers only
    python tools/test.py godot --only pool  only what matches (godot: label or script, net and e2e: test name, mutation: id, file
                                            or suite; python, node and fuzz run whole). A layer where nothing matches is skipped
    python tools/test.py doctor             what this machine can run, and what is missing
    ... --list                              what would run, without running it

Layers: python (repository checks), node (Discord tools), godot (game/tests/suites.txt), net (server and clients as separate
processes, tests/net), e2e (the Web build in a browser, tests/e2e), fuzz (the seeded fuzz suites with new seeds), mutation (do
the suites notice bugs?, tests/mutations.json). The report is in test-results/ (--report-dir): summary.md, junit.xml,
results.json and every log. Godot 4.7.2 comes from --godot, $GODOT, PATH or the usual folders of a Mac; the child processes run
in the Python of the repository's .venv, or in this one without it. The layer e2e builds the release from this checkout;
--web-dir tests one that is built already. Standard library only.
"""
from __future__ import annotations

import argparse
import contextlib
import os
import random
import re
import shutil
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import child_processes  # noqa: E402
import test_report  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
SUITES = ROOT / "game/tests/suites.txt"
E2E = ROOT / "tests/e2e"
GODOT_VERSION = "4.7.2.stable"
LAYERS = ("python", "node", "godot", "net", "e2e", "fuzz", "mutation")
PULL_REQUEST = ("python", "node", "godot", "net", "e2e")
NIGHTLY = ("fuzz", "net", "e2e", "mutation")
GODOT_LAYERS = ("godot", "net", "e2e", "fuzz", "mutation")
GODOT_PLACES = ("/Applications/Godot.app/Contents/MacOS/Godot", "~/Documents/Godot.app/Contents/MacOS/Godot",
		"~/Downloads/Godot.app/Contents/MacOS/Godot")
## Checks that every change of the game runs: all scripts compile, the game starts, every scene loads, the first quest works.
ALWAYS = ("tests/tools/parse_all.gd", "Smoke test", "tests/scene_load_test.gd", "tests/gameplay_loop_test.gd")
## The fuzz suites and their options in a random run: about a minute each. The pull request runs them with a fixed seed.
FUZZ = (("tests/fuzz_rules_test.gd", "--fuzz-rounds=15 --fuzz-seed={seed}"), ("tests/fuzz_server_test.gd", "--rounds 120 --seed {seed}"))
FUZZ_SEEDS = 4
## Between two seeds: fuzz_server_test.gd plays the rounds seed, seed + 1, …, and CI's seeds are the numbers of its runs.
FUZZ_STEP = 1000
FUZZ_TIMEOUT = 600
NODE_TIMEOUT = 300
## Documentation needs no test, but these have data that the Python checks read, or a page that one checks.
DOC_PATHS = r"docs/|.*\.md$"
CHECKED_DOCS = r"docs/(art|campus)/|docs/CAMPUS_REFERENCE\.md|game/data/.*\.md|\.claude/"
## The Discord tools, and what their tests read of the game.
NODE_PATHS = r"tools/discord/|game/scripts/net/discord_rules\.gd"
## Paths whose change also needs the slower layers.
NET_PATHS = r"game/(scripts/net/|scenes/net/|data/net/|tests/net_process/|tests/support/probe_server)|tests/net/"
E2E_PATHS = (r"game/(web/|scripts/(boot|net|main)/|scripts/ui/(login|room|character|connection)_screen|project\.godot|export_presets\.cfg)"
		r"|deploy/(build|version_web)\.sh|deploy/(build_outage|web_size)\.py|deploy/Caddyfile|tools/music_rights\.py"
		r"|tests/e2e/|game/tests/support/probe_server")
## The layers that --only filters, and what the --list of each says when a text matches nothing there: from its start, so that a
## list with another error is not taken for an empty one. Node may warn first, "(node:123) Warning: …" with a hint below it.
FILTERED = {"godot": r"--only .* matches no check", "net": r"$", "e2e": r"(?:\(node:\d+\) .*\n|\(Use `node .*\n|\s*\n)*Error: No tests found", "mutation": r"(?s)usage: .*error: no mutation matches"}


class Problem(Exception):
	"""Something this machine lacks: the layer is an error, never a silent skip."""


# --- what there is ---

def find_godot(given: str = "") -> str:
	for place in (given, os.environ.get("GODOT", ""), shutil.which("godot") or "", *GODOT_PLACES):
		path = os.path.expanduser(place)
		if path and os.access(path, os.X_OK) and godot_version(path).startswith(GODOT_VERSION):
			return path
		if place and place in (given, os.environ.get("GODOT", "")):
			raise Problem(f"{place} is not Godot {GODOT_VERSION}")
	raise Problem(f"no Godot {GODOT_VERSION}: use --godot or set GODOT")


def answer(*command: str) -> str:
	"""What a command prints; nothing when it is missing, fails or hangs."""
	try:
		done = subprocess.run(command, cwd=ROOT, capture_output=True, text=True, timeout=60)
	except (OSError, subprocess.TimeoutExpired):
		return ""
	return done.stdout.strip() if done.returncode == 0 else ""


def godot_version(path: str) -> str:
	return answer(path, "--version")


def child_python() -> str:
	"""The Python of every child process: the repository's .venv (shared by every worktree), which has tools/requirements-dev.txt,
	else this one. Never a bare `python`: many machines have none on PATH."""
	common = answer("git", "rev-parse", "--path-format=absolute", "--git-common-dir")
	for place in ("bin/python", "Scripts/python.exe"):
		venv = Path(common).parent / ".venv" / place
		if common and venv.exists():
			return str(venv)
	return sys.executable


def doctor(godot: str) -> int:
	rows: list[tuple[str, bool, str]] = []
	try:
		rows.append(("Godot", True, find_godot(godot)))
	except Problem as problem:
		rows.append(("Godot", False, str(problem)))
	child = child_python()
	version = answer(child, "-c", "import sys; print(*sys.version_info[:3], sep='.')")
	rows.append(("Python 3.11 or later", bool(version) and [int(n) for n in version.split(".")] >= [3, 11], f"{version} {child} (layers python, net)"))
	have = answer(child, "-c", "import PIL, numpy, mido, fontTools; print('all')") == "all"
	rows.append(("Python packages", have, "tools/requirements-dev.txt (layer python)"))
	version = answer("node", "--version")
	rows.append(("Node 22 or later", bool(version) and int(version.lstrip("v").split(".")[0]) >= 22, version or "not found (layers python, node, e2e)"))
	rows.append(("Playwright", (E2E / "node_modules/@playwright/test").is_dir(), "cd tests/e2e && npm ci && npx playwright install --only-shell chromium (layer e2e)"))
	templates = [Path.home() / place / "4.7.2.stable" for place in ("Library/Application Support/Godot/export_templates",
			".local/share/godot/export_templates")]
	rows.append(("Export templates", any((place / "web_nothreads_release.zip").exists() for place in templates), "Godot 4.7.2 Web template (layer e2e, or --web-dir)"))
	rows.append(("Import of the project", (ROOT / "game/.godot").is_dir(), "the layer godot imports it first"))
	for name, ok, detail in rows:
		print(f"{'ok  ' if ok else 'MISS'} {name:22} {detail}")
	return 0 if all(ok for _name, ok, _detail in rows) else 1


# --- what a change needs ---

def changed_files(base: str) -> list[str]:
	"""Files that differ from where this branch left `base`, committed or not, new ones too."""
	def git(*args: str) -> list[str]:
		done = subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True)
		if done.returncode != 0:
			raise Problem(f"git {' '.join(args)}: {done.stderr.strip()}")
		return done.stdout.split("\0")
	start = "".join(git("merge-base", base, "HEAD")).strip()
	files = git("diff", "--name-only", "--no-renames", "-z", start) + git("ls-files", "-o", "--exclude-standard", "-z")
	return sorted({f for f in files if f})


def suite_scripts() -> list[str]:
	return re.findall(r"res://(tests/\w+_test\.gd)", SUITES.read_text(encoding="utf-8"))


def suites_for(files: list[str], root: Path = ROOT, suites: list[str] | None = None) -> tuple[list[str], list[str]]:
	"""(suites, files that none covers) for a change of the game: the changed suites, and those that name a changed file, or its
	class, themselves or through a file of tests/support. A changed file that no suite names is looked up by its area
	(minigames/pool → pool_…)."""
	# What --only can find of a row: its label and arguments, not the text that it expects.
	rows = SUITES.read_text(encoding="utf-8").splitlines() if suites is None else []
	listed = "\n".join(" ".join(row.split("|")[2:4]) for row in rows if not row.startswith("#"))
	suites = suite_scripts() if suites is None else suites
	game = root / "game"
	texts = {suite: (game / suite).read_text(encoding="utf-8") for suite in suites if (game / suite).is_file()}
	support = {path: path.read_text(encoding="utf-8") for path in sorted((game / "tests/support").glob("*.gd"))}
	for suite, text in texts.items():
		for path, body in support.items():
			name = re.search(r"^class_name (\w+)", body, re.M)
			if path.name in text or (name and re.search(rf"\b{name[1]}\b", text)):
				texts[suite] += body
	wanted: set[str] = set()
	uncovered: list[str] = []
	for file in files:
		if not file.startswith("game/") or file.startswith(("game/art_source/", "game/references/")) or file.endswith((".uid", ".md", ".import")):
			continue
		inside = file.removeprefix("game/")
		if inside in texts:
			wanted.add(inside)
			continue
		path = root / file
		if re.fullmatch(r"tests/\w+_test\.gd", inside):
			if path.is_file():
				uncovered.append(file)
			continue
		# What a layer of its own covers: python the list, net the players of tests/net.
		if re.match(r"tests/(suites\.txt|suite_counts\.json|net_process/)", inside):
			continue
		names = [re.escape(inside)]
		if inside.startswith("tests/fixtures/"):
			names.append(re.escape(Path(inside).parent.as_posix()))
		if path.suffix == ".gd" and path.is_file():
			found = re.search(r"^class_name (\w+)", path.read_text(encoding="utf-8"), re.M)
			if found:
				names.append(rf"\b{found[1]}\b")
		naming = {suite for suite, text in texts.items() if re.search("|".join(names), text)}
		if not naming:
			parts = Path(inside).parts
			area = parts[2] if len(parts) > 3 and parts[1] == "minigames" else (parts[1] if len(parts) > 2 else "")
			naming = {suite for suite in texts if area and Path(suite).name.startswith(area)}
		if re.search(rf"[ /]{re.escape(path.name)}\b", listed):
			# A builder or another script that suites.txt runs by itself.
			naming.add(path.name)
		if not naming:
			uncovered.append(file)
		wanted |= naming
	return sorted(wanted), uncovered


def plan_changed(files: list[str]) -> tuple[list[str], list[str], list[str]]:
	"""(layers, suites, game files that no suite covers) for these changed files. Nothing for documentation only."""
	layers: list[str] = []
	code = [f for f in files if not f.endswith(".md")]
	if any(re.match(CHECKED_DOCS, f) or not re.match(DOC_PATHS, f) for f in files):
		layers.append("python")
	if any(re.match(NODE_PATHS, f) for f in code):
		layers.append("node")
	suites: list[str] = []
	uncovered: list[str] = []
	if any(f.startswith("game/") and not f.startswith(("game/art_source/", "game/references/")) for f in code):
		layers.append("godot")
		suites, uncovered = suites_for(code)
	if any(re.match(NET_PATHS, f) for f in code):
		layers.append("net")
	if any(re.match(E2E_PATHS, f) for f in code):
		layers.append("e2e")
	return layers, suites, uncovered


# --- running ---

def run(command: list[str], env: dict[str, str] | None = None, cwd: Path = ROOT) -> int:
	print("$ " + " ".join(str(part) for part in command), flush=True)
	process = subprocess.Popen([str(part) for part in command], cwd=cwd, env=os.environ | (env or {}))
	try:
		return process.wait()
	except KeyboardInterrupt:
		# Ctrl+C reached the runner too: let it end its programs.
		with contextlib.suppress(subprocess.TimeoutExpired):
			process.wait(20)
		raise
	finally:
		child_processes.end(process)


def only_options(texts: list[str]) -> list[str]:
	return [part for text in texts for part in ("--only", text)]


def fuzz_cases(seed: int) -> list[tuple[str, str]]:
	"""(script, options) of every fuzz run. The seeds of two runs never share a round, also when `seed` is only one more."""
	return [(script, options.format(seed=(seed * FUZZ_SEEDS + index) * FUZZ_STEP)) for script, options in FUZZ for index in range(FUZZ_SEEDS)]


class Run:
	def __init__(self, args: argparse.Namespace, layers: list[str], suites: list[str] | None, nightly: bool) -> None:
		self.args = args
		self.layers = layers
		self.suites = suites
		self.nightly = nightly
		self.folder = Path(args.report_dir).resolve()
		self.seed = args.seed if args.seed is not None else (random.SystemRandom().randrange(1, 2**31) if nightly else 1)
		## What --only gives each layer of FILTERED (_filter).
		self.only = {layer: list(args.only) for layer in FILTERED}

	def everything(self) -> int:
		unmatched = self._filter()
		if self.args.list:
			return self._list(unmatched)
		if self.folder.exists():
			# Only what this tool made: a wrong --report-dir must never lose anything.
			# (A direct run of Playwright or tests/net/run.py writes to the default one, without a results.json.)
			if self.folder != ROOT / "test-results" and any(self.folder.iterdir()) and not (self.folder / "results.json").exists():
				raise SystemExit(f"{self.folder} is not empty and is no report of this tool")
			shutil.rmtree(self.folder)
		self.folder.mkdir(parents=True)
		(self.folder / "results.json").write_text("{}\n", encoding="utf-8")
		codes = {}
		for layer in unmatched:
			test_report.write_layer(self.folder, layer, [test_report.check(f"{layer} did not run", "skipped",
					note=f"nothing matches --only {' or '.join(self.args.only)}")], 0.0)
		for layer in self.layers:
			start = time.monotonic()
			print(f"\n=== {layer}", flush=True)
			problem = ""
			try:
				codes[layer] = getattr(self, layer)()
			except (Problem, OSError, ValueError) as found:
				# A missing or broken tool ends its layer, not the report of the others.
				problem, codes[layer] = str(found) if isinstance(found, Problem) else repr(found), 1
			# A runner that failed without saying so in its report must not look green.
			told = [each for data in test_report.read_layers(self.folder) if data["layer"].split("-")[0] == layer for each in data["checks"]]
			if problem or not told or (codes[layer] != 0 and not any(each["status"] in test_report.BAD for each in told)):
				note = problem or (f"exit {codes[layer]}" if codes[layer] else "it reported no check")
				test_report.write_layer(self.folder, f"{layer}-runner", [test_report.check(f"{layer} ran", "error", note=note)],
						time.monotonic() - start)
		ok, summary = test_report.merge(self.folder)
		print("\n" + summary)
		print(f"Report: {self.folder}")
		return 0 if ok and not any(codes.values()) else 1

	def _filter(self) -> list[str]:
		"""Asks each layer that --only filters what matches, and takes out of the run, and returns, those where nothing does. A
		text that matches in no layer at all is a mistake."""
		chosen = [layer for layer in self.layers if layer in FILTERED]
		if not self.args.only or not chosen:
			return []
		for layer in chosen:
			self.only[layer] = [text for text in self.args.only if self._matches(layer, text)]
		for text in self.args.only:
			if not any(text in self.only[layer] for layer in chosen):
				raise SystemExit(f"--only {text} matches nothing in {', '.join(chosen)}")
		unmatched = [layer for layer in chosen if not self.only[layer]]
		self.layers = [layer for layer in self.layers if layer not in unmatched]
		return unmatched

	def _matches(self, layer: str, text: str) -> bool:
		if layer == "e2e" and not self._has_playwright():
			return True  # The layer itself says what is missing.
		done = subprocess.run(self._listing(layer, [text]), cwd=E2E if layer == "e2e" else ROOT, stdout=subprocess.PIPE,
				stderr=subprocess.STDOUT)
		# A list that fails for another reason, such as a test file with a mistake, counts as a match: running it then shows the error.
		return done.returncode == 0 or re.match(FILTERED[layer], done.stdout.decode("utf-8", "replace").strip()) is None

	def _listing(self, layer: str, only: list[str]) -> list[str]:
		"""The command that prints what a layer of FILTERED would run, and fails when that is nothing."""
		if layer == "e2e":
			# The reporters of the configuration would write a report.
			return [*self._playwright(only), "--list", "--reporter=list"]
		return [*{"godot": self._godot, "net": self._net, "mutation": self._mutation}[layer](only), "--list"]

	def _list(self, unmatched: list[str]) -> int:
		codes = []
		for layer in self.layers:
			if layer in FILTERED and (layer != "e2e" or self._has_playwright()):
				print(f"\n=== {layer}", flush=True)
				codes.append(subprocess.run(self._listing(layer, self.only[layer]), cwd=E2E if layer == "e2e" else ROOT).returncode)
		for layer in unmatched:
			print(f"\n{layer}: nothing matches --only {' or '.join(self.args.only)}")
		print("\nLayers: " + (", ".join(self.layers) or "none (nothing that a test covers has changed)"))
		return max(codes, default=0)

	def python(self) -> int:
		python = child_python()
		return run(["bash", "tools/run_python_checks.sh"], {"PYTHON": python, "REPORT_DIR": str(self.folder),
				"PATH": f"{Path(python).parent}{os.pathsep}{os.environ['PATH']}"})

	def node(self) -> int:
		if shutil.which("node") is None:
			raise Problem("node is not installed")
		start = time.monotonic()
		log = self.folder / "node.log"
		with log.open("w", encoding="utf-8") as out:
			code, _out = child_processes.run(["node", "--test", "--test-reporter=tap", *sorted(str(f) for f in (ROOT / "tools/discord/test").glob("*.test.mjs"))],
					NODE_TIMEOUT, cwd=ROOT, stdout=out, stderr=subprocess.STDOUT)
		text = log.read_text(encoding="utf-8", errors="replace")
		numbers = {name: int(value) for name, value in re.findall(r"^# (tests|pass|fail) (\d+)$", text, re.M)}
		count, failed = numbers.get("tests", 0), numbers.get("fail", 0)
		# Node's own `# skipped` does not count a describe() that is skipped whole.
		skipped = len(re.findall(r"^ *(?:not )?ok \d+ .* # SKIP\b", text, re.M))
		ok = code == 0 and count > 0 and failed == 0 and not (skipped and os.environ.get("GITHUB_ACTIONS") == "true")
		seconds = time.monotonic() - start
		note = f"{count} tests, {failed} failures, {skipped} skipped"
		if code is None:
			note = f"no end after {NODE_TIMEOUT} s, {note}"
		elif skipped and not ok:
			note += " (CI needs their package: npm ci in tools/discord)"
		print(f"node: {note}")
		test_report.write_layer(self.folder, "node", [test_report.check("Discord tools", "passed" if ok else "failed", seconds, note, log.name,
				count, failed)], seconds)
		return 0 if ok else 1

	def _godot(self, only: list[str]) -> list[str]:
		if not only and self.suites is not None:
			only = [*ALWAYS, *self.suites]
		return [child_python(), "tools/run_godot_suites.py", "--jobs", str(self.args.jobs), *only_options(only)]

	def godot(self) -> int:
		return run([*self._godot(self.only["godot"]), "--godot", find_godot(self.args.godot), "--report-dir", str(self.folder)])

	def _net(self, only: list[str]) -> list[str]:
		return [child_python(), "tests/net/run.py", "--profile", "long" if self.nightly else "quick", *only_options(only)]

	def net(self) -> int:
		return run([*self._net(self.only["net"]), "--godot", find_godot(self.args.godot), "--seed", str(self.seed),
				"--report-dir", str(self.folder)])

	def _has_playwright(self) -> bool:
		return (E2E / "node_modules/@playwright/test").is_dir() and shutil.which("npx") is not None

	def _playwright(self, only: list[str]) -> list[str]:
		grep = ["--grep", "|".join(only)] if only else ([] if self.nightly else ["--grep", "@pr"])
		# The whole path: on Windows it is npx.cmd, which a bare name does not find.
		return [shutil.which("npx") or "npx", "playwright", "test", *grep]

	def e2e(self) -> int:
		if not self._has_playwright():
			raise Problem("cd tests/e2e && npm ci && npx playwright install --only-shell chromium")
		# A UITERS_WEB_DIR left in the shell would test an old release: only --web-dir counts. Empty is unset (support/setup.mjs).
		web = str(Path(self.args.web_dir).resolve()) if self.args.web_dir else ""
		if os.environ.get("UITERS_WEB_DIR", "") not in ("", web):
			print("UITERS_WEB_DIR is ignored: --web-dir names a release to test")
		return run(self._playwright(self.only["e2e"]), {"GODOT": find_godot(self.args.godot), "UITERS_REPORT_DIR": str(self.folder),
				"UITERS_WEB_DIR": web}, E2E)

	def fuzz(self) -> int:
		"""Every fuzz suite with FUZZ_SEEDS new seeds, --jobs at a time. A failure prints the command that repeats it."""
		godot = find_godot(self.args.godot)
		start = time.monotonic()
		cases = fuzz_cases(self.seed)
		with ThreadPoolExecutor(self.args.jobs) as pool:
			checks = list(pool.map(lambda case: self._fuzz_one(godot, *case), cases))
		test_report.write_layer(self.folder, "fuzz", checks, time.monotonic() - start, self.seed)
		return 1 if any(each["status"] in test_report.BAD for each in checks) else 0

	def _fuzz_one(self, godot: str, script: str, options: str) -> dict:
		command = [godot, "--headless", "--path", "game", "--fixed-fps", "60", "--script", f"res://{script}", "--", *options.split()]
		log = self.folder / "fuzz" / f"{Path(script).stem}-{re.sub(r'[^0-9]+', '-', options).strip('-')}.log"
		log.parent.mkdir(exist_ok=True)
		start = time.monotonic()
		with tempfile.TemporaryDirectory() as home, log.open("w", encoding="utf-8") as out:
			code, _out = child_processes.run(command, FUZZ_TIMEOUT, cwd=ROOT, stdout=out, stderr=subprocess.STDOUT, env=os.environ | {"HOME": home})
		text = log.read_text(encoding="utf-8", errors="replace")
		result = re.findall(r"^\w+: (\d+) checks, (\d+) failures$", text, re.M)
		count, failures = (int(result[-1][0]), int(result[-1][1])) if result else (0, 0)
		ok = code == 0 and count > 0 and failures == 0 and "SCRIPT ERROR" not in text
		name = f"{script} {options}"
		end = f"no end after {FUZZ_TIMEOUT} s" if code is None else f"exit {code}"
		note = f"{count} checks" if ok else f"{end}, {failures} failures. Again: godot " + " ".join(command[1:])
		print(f"{'ok  ' if ok else 'FAIL'} {name}: {note}", flush=True)
		return test_report.check(name, "passed" if ok else "failed", time.monotonic() - start, note, str(log.relative_to(self.folder)),
				count, failures, test_report.known_bugs_in(text))

	def _mutation(self, only: list[str]) -> list[str]:
		return [child_python(), "tools/mutation_check.py", "--jobs", str(self.args.jobs), *only_options(only)]

	def mutation(self) -> int:
		return run([*self._mutation(self.only["mutation"]), "--godot", find_godot(self.args.godot), "--report-dir", str(self.folder)])


def main() -> int:
	test_report.utf8_output()
	child_processes.stop_with_sigterm()
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("what", nargs="*", default=["changed"], help="changed (default), all, nightly, doctor, or layers: " + ", ".join(LAYERS))
	ap.add_argument("--only", action="append", default=[], help="only the checks that contain this text")
	ap.add_argument("--base", default="origin/main", help="`changed` compares with where the branch left this")
	ap.add_argument("--godot", default="", help="the Godot 4.7.2 editor binary")
	ap.add_argument("--jobs", type=int, default=max(2, min(4, (os.cpu_count() or 2) // 2)), help="Godot suites at the same time")
	ap.add_argument("--seed", type=int, help="seed of the random tests (nightly: a new one each time)")
	ap.add_argument("--report-dir", default=str(ROOT / "test-results"))
	ap.add_argument("--web-dir", default="", help="layer e2e: test this release (its folder with index.html) instead of building one")
	ap.add_argument("--list", action="store_true", help="print what would run and stop")
	args = ap.parse_args()
	what = args.what
	if what == ["doctor"]:
		return doctor(args.godot)
	suites: list[str] | None = None
	if what == ["changed"]:
		try:
			files = changed_files(args.base)
		except Problem as problem:
			raise SystemExit(str(problem))
		layers, suites, uncovered = plan_changed(files)
		print(f"{len(files)} changed files need: {', '.join(layers) or 'no test'}")
		for file in uncovered:
			if file.startswith("game/tests/") and file.endswith("_test.gd"):
				print(f"{file} is not in suites.txt: nothing runs it")
			else:
				print(f"no suite names {file}: write one, or say in the pull request why not")
		if not layers:
			return 0
	elif what in (["all"], ["nightly"]):
		layers = list(PULL_REQUEST if what == ["all"] else NIGHTLY)
	elif all(layer in LAYERS for layer in what):
		layers = [layer for layer in LAYERS if layer in what]
	else:
		ap.error(f"unknown: {' '.join(what)}")
	return Run(args, layers, suites, what == ["nightly"]).everything()


if __name__ == "__main__":
	sys.exit(main())
