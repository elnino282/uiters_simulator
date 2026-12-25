#!/usr/bin/env python3
"""One report for every kind of test: each runner writes <report dir>/<layer>.json with write_layer(), and merge() turns
them into results.json, junit.xml (one testsuite per layer) and summary.md, the failures first.

    python tools/test_report.py <report dir>        merge what the runners left there and print the summary

A layer file is {"layer", "started", "seconds", "seed", "checks": [{"name", "status", "seconds", "note", "log", "checks",
"failures", "known_bugs", "metrics"}]}; `status` is one of STATUSES. A flaky check failed once and passed when it was run again:
it is never counted as passed. A known bug (tests/known_bugs.json) is a bug of the game that a test proves is still there: the
check stays green and the report lists it. Standard library only.
"""
from __future__ import annotations

import json
import re
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
KNOWN_BUGS = ROOT / "tests/known_bugs.json"
STATUSES = ("passed", "failed", "error", "skipped", "flaky")
BAD = ("failed", "error", "flaky")
MERGED = ("results.json",)
LOG_TAIL = 6000
## What a test prints for a bug that is still there (SceneTreeTest.known_bug, tests/net, tests/e2e).
KNOWN_BUG_LINE = re.compile(r"KNOWN BUG (TB-\d+):")
# XML 1.0 allows no other control characters, and terminals colour their output.
_NOT_XML = re.compile(r"\x1b\[[0-9;]*m|[^\t\n\r\x20-\ud7ff\ue000-\ufffd\U00010000-\U0010ffff]")


def utf8_output() -> None:
	"""For the start of a tool: a Windows pipe is cp1252, which has no Vietnamese, and a print() that fails loses the report."""
	for stream in (sys.stdout, sys.stderr):
		if hasattr(stream, "reconfigure"):  # not a test's StringIO
			stream.reconfigure(encoding="utf-8", errors="replace")


def known_bugs_in(text: str) -> list[str]:
	return sorted(set(KNOWN_BUG_LINE.findall(text)))


def check(name: str, status: str, seconds: float = 0.0, note: str = "", log: str = "", checks: int | None = None,
		failures: int | None = None, known_bugs: list[str] | None = None, metrics: dict | None = None) -> dict:
	if status not in STATUSES:
		raise ValueError(f"status {status!r} is not one of {STATUSES}")
	return {"name": name, "status": status, "seconds": round(seconds, 2), "note": note, "log": log, "checks": checks,
			"failures": failures, "known_bugs": known_bugs or [], "metrics": metrics or {}}


def write_layer(folder: Path, layer: str, checks: list[dict], seconds: float, seed: int | None = None) -> Path:
	folder.mkdir(parents=True, exist_ok=True)
	path = folder / f"{layer}.json"
	data = {"layer": layer, "started": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(time.time() - seconds)),
			"seconds": round(seconds, 1), "seed": seed, "checks": checks}
	# In one step: a runner that is killed while it writes leaves the file it had.
	draft = path.with_name(path.name + ".new")
	draft.write_text(json.dumps(data, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
	draft.replace(path)
	return path


def read_layers(folder: Path) -> list[dict]:
	layers = []
	for path in sorted(folder.glob("*.json")):
		if path.name in MERGED:
			continue
		try:
			data = json.loads(path.read_text(encoding="utf-8"))
		except ValueError as problem:
			data = {"layer": path.stem, "started": "", "seconds": 0.0, "seed": None,
					"checks": [check(path.name, "error", note=f"unreadable, was its runner killed? {problem}")]}
		if isinstance(data, dict) and "layer" in data and "checks" in data:
			layers.append(data)
	return layers


def _tail(folder: Path, log: str) -> str:
	path = folder / log
	if not log or not path.is_file():
		return ""
	return path.read_text(encoding="utf-8", errors="replace")[-LOG_TAIL:]


def junit(folder: Path, layers: list[dict]) -> ET.Element:
	top = ET.Element("testsuites")
	for layer in layers:
		checks = layer["checks"]
		suite = ET.SubElement(top, "testsuite", name=layer["layer"], tests=str(len(checks)),
				failures=str(sum(c["status"] in ("failed", "flaky") for c in checks)),
				errors=str(sum(c["status"] == "error" for c in checks)),
				skipped=str(sum(c["status"] == "skipped" for c in checks)), time=str(layer["seconds"]))
		for each in checks:
			case = ET.SubElement(suite, "testcase", classname=layer["layer"], name=_NOT_XML.sub("", each["name"]),
					time=str(each["seconds"]))
			note = _NOT_XML.sub("", each["note"])
			if each["status"] == "skipped":
				ET.SubElement(case, "skipped", message=note)
			elif each["status"] in BAD:
				tag = "error" if each["status"] == "error" else "failure"
				ET.SubElement(case, tag, message=note, type=each["status"]).text = \
						_NOT_XML.sub("", f"{note}\n\n{_tail(folder, each['log'])}")
	return top


def known_bug_titles() -> dict[str, dict]:
	if not KNOWN_BUGS.is_file():
		return {}
	return {bug["id"]: bug for bug in json.loads(KNOWN_BUGS.read_text(encoding="utf-8"))["bugs"]}


def _cell(text: str) -> str:
	return _NOT_XML.sub("", str(text)).replace("|", "\\|").replace("\n", " ")


def markdown(layers: list[dict]) -> str:
	every = [(layer["layer"], each) for layer in layers for each in layer["checks"]]
	bad = [(name, each) for name, each in every if each["status"] in BAD]
	skipped = [(name, each) for name, each in every if each["status"] == "skipped"]
	bad += [(layer["layer"], check("no check", "error", note="it reported no check")) for layer in layers if not layer["checks"]]
	verdict = "NOTHING RAN" if not every else ("FAILED" if bad else "PASSED")
	lines = [f"## Tests: {verdict}", "", "| Layer | Passed | Failed | Flaky | Skipped | Checks | Time |",
			"|---|---:|---:|---:|---:|---:|---:|"]
	for layer in layers:
		checks = layer["checks"]
		count = {status: sum(c["status"] == status for c in checks) for status in STATUSES}
		asserted = sum(c["checks"] or 0 for c in checks)
		lines.append(f"| {layer['layer']} | {count['passed']} | {count['failed'] + count['error']} | {count['flaky']} "
				f"| {count['skipped']} | {asserted or '–'} | {layer['seconds']:.0f} s |")
	for title, rows in (("Failed", bad), ("Skipped (not tested)", skipped)):
		if rows:
			lines += ["", f"### {title}", ""]
			lines += [f"- **{name}: {_cell(each['name'])}** ({each['status']}) {_cell(each['note'])}" for name, each in rows]
	lines += [line for layer in layers if layer.get("release") for line in ("", f"{layer['layer']} tested the release {_cell(layer['release'])}")]
	seeds = [f"{layer['layer']} {layer['seed']}" for layer in layers if layer.get("seed") is not None]
	if seeds:
		lines += ["", "Seeds: " + ", ".join(seeds)]
	found = sorted({bug for _name, each in every for bug in each["known_bugs"]})
	if found:
		titles = known_bug_titles()
		lines += ["", f"### Known bugs still in the game ({len(found)}, tests/known_bugs.json)", ""]
		lines += [f"- **{bug}** ({titles.get(bug, {}).get('severity', '?')}) {titles.get(bug, {}).get('title', 'not in the file')}"
				for bug in found]
	return "\n".join(lines) + "\n"


def merge(folder: Path) -> tuple[bool, str]:
	"""(ok, summary). Not ok when a check is bad or when nothing ran at all."""
	layers = read_layers(folder)
	every = [each for layer in layers for each in layer["checks"]]
	ok = bool(every) and all(layer["checks"] for layer in layers) and not any(each["status"] in BAD for each in every)
	summary = markdown(layers)
	(folder / "results.json").write_text(json.dumps({"ok": ok, "layers": layers}, ensure_ascii=False, indent="\t") + "\n",
			encoding="utf-8")
	ET.ElementTree(junit(folder, layers)).write(folder / "junit.xml", encoding="utf-8", xml_declaration=True)
	(folder / "summary.md").write_text(summary, encoding="utf-8")
	return ok, summary


def main() -> int:
	utf8_output()
	if len(sys.argv) != 2 or not Path(sys.argv[1]).is_dir():
		raise SystemExit(__doc__)
	ok, summary = merge(Path(sys.argv[1]))
	print(summary)
	return 0 if ok else 1


if __name__ == "__main__":
	sys.exit(main())
