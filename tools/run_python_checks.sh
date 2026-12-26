#!/usr/bin/env bash
# Every Python check of CI: the list below and each tests/test_*.py, every one in its own process, as many at a time as
# there are processors (PY_JOBS=n changes it). All of them run even after one fails, and the script then fails. Each
# prints one line as it ends; the logs follow at the end, on GitHub Actions all of them, elsewhere only of the failed.
# A check that takes longer than PY_TIMEOUT (300 s) is killed and fails, so that a test that hangs is named before CI ends the job.
# A file in which no test ran fails, and on GitHub Actions a skipped test too: CI must have every tool the tests need.
# With REPORT_DIR=<folder> it leaves python.json and the logs there for tools/test_report.py.
# Needs tools/requirements-dev.txt installed, in the Python named by PYTHON (else `python`, else `python3` of the PATH). Works in
# the Mac's bash 3.2.
set -euo pipefail
cd "$(dirname "$0")/.."
PYTHON="${PYTHON:-$(command -v python || command -v python3)}" || { echo "no Python on PATH: set PYTHON" >&2; exit 1; }
export PYTHON
checks=(
	"python tools/validate_repo.py"
	"python tools/check_ai_config.py"
	"python tools/build_uit_campus.py --check"
	"python tools/art/build_asset_index.py --check"
	"python tools/midi_to_beatmap.py --check"
	"python tools/audio/make_piano_samples.py --check"
	"python tools/audio/make_bb_sfx.py --check"
	"python tools/audio/make_ui_sfx.py --check"
	"python tools/audio/make_bd_sfx.py --check"
	"python tools/audio/make_pl_sfx.py --check"
	"python tools/audio/make_pp_sfx.py --check"
	"python tools/audio/make_cl_sfx.py --check"
	"python tools/audio/make_cl_music.py --check"
	"python tools/audio/make_gf_sfx.py --check"
	"python tools/audio/make_fb_sfx.py --check"
	"python tools/check_questions.py --check"
	"python game/art_source/toa_c_interior_v01/make_toa_c_kit.py --check"
	"python game/art_source/toa_b_interior_v01/make_toa_b_kit.py --check"
	"python game/art_source/toa_a_interior_v01/make_toa_a_kit.py --check"
	"python game/art_source/char_paperdoll_v04/make_paperdoll_v04.py --check"
	"python game/art_source/brand_logos_v01/make_brand_tiles.py --check"
	"python game/art_source/pingpong_room_v01/make_pingpong_room.py --check"
	"python game/art_source/uit_pilot_road_v03/build_pilot_road_scene.py --check"
	"python game/art_source/uit_campus_road_v03/build_campus_road_scene.py --check"
	"python tests/net/test_net_tools.py"
)
# The tests first: the longest check is one of them.
all=()
for file in tests/test_*.py; do
	if [ ! -e "$file" ]; then echo "no tests/test_*.py found"; exit 1; fi
	all+=("python -m unittest discover -s tests -p ${file##*/} -v")
done
all+=("${checks[@]}")

LOGS="$(mktemp -d)"
export LOGS
trap 'rm -rf "$LOGS"' EXIT
failed=0
# One command per bash: its log becomes <name>.<seconds>.ok or .FAIL. Always 1 on a failure, as a 255 would stop xargs.
# shellcheck disable=SC2016
printf '%s\0' "${all[@]}" | xargs -0 -n1 -P "${PY_JOBS:-$(getconf _NPROCESSORS_ONLN)}" bash -c '
	log="$(mktemp "$LOGS/XXXXXX")" || exit 1
	SECONDS=0
	echo "\$ $1" > "$log"
	if "$PYTHON" tools/child_processes.py "${PY_TIMEOUT:-300}" "$PYTHON" ${1#python } >> "$log" 2>&1; then result=ok; else result=FAIL; fi
	if grep -q "^Ran 0 tests in " "$log"; then
		echo "FAILED: no test ran" >> "$log"
		result=FAIL
	elif [ "${GITHUB_ACTIONS:-}" = true ] && grep -qE "^(OK|FAILED) \(.*skipped=" "$log"; then
		echo "FAILED: a skipped test on CI tests nothing: install what it needs" >> "$log"
		result=FAIL
	fi
	mv "$log" "$log.$SECONDS.$result"
	printf "%-4s %3ds  %s\n" "$result" "$SECONDS" "$1"
	[ "$result" = ok ]
' _ || failed=1

for log in "$LOGS"/*; do
	if [ "${GITHUB_ACTIONS:-}" = true ]; then
		echo "::group::${log##*.} $(head -n 1 "$log")"
		cat "$log"
		echo "::endgroup::"
	elif [ "${log##*.}" != ok ]; then
		cat "$log"
	fi
done
passed="$(find "$LOGS" -name '*.ok' | wc -l | tr -d ' ')"
tests="$(cat "$LOGS"/* | awk '/^Ran [0-9]+ tests? in / { n += $2 } END { print n + 0 }')"
skipped="$(cat "$LOGS"/* | sed -nE 's/^(OK|FAILED) \(.*skipped=([0-9]+).*/\2/p' | awk '{ n += $1 } END { print n + 0 }')"
if [ -n "${REPORT_DIR:-}" ]; then
	"$PYTHON" - "$LOGS" "$REPORT_DIR" "$SECONDS" <<'PYTHON' || failed=1
import re, sys
from pathlib import Path
sys.path.insert(0, "tools")
import test_report
logs, folder = Path(sys.argv[1]), Path(sys.argv[2])
(folder / "python").mkdir(parents=True, exist_ok=True)
checks = []
for path in sorted(logs.iterdir(), key=lambda p: p.read_text(encoding="utf-8", errors="replace")):
	_name, seconds, result = path.name.rsplit(".", 2)
	text = path.read_text(encoding="utf-8", errors="replace")
	command = text.splitlines()[0][2:]
	test = re.search(r"test_\w+\.py", command)
	name = test[0] if test else command[len("python "):]
	log = "python/" + re.sub(r"\W+", "-", name.lower()).strip("-") + ".log"
	(folder / log).write_text(text, encoding="utf-8")
	ran = sum(int(n) for n in re.findall(r"^Ran (\d+) tests? in ", text, re.M))
	ends = " ".join(re.findall(r"^(?:OK|FAILED) \((.*)\)$", text, re.M))
	count = {key: int(n) for key, n in re.findall(r"(failures|errors|skipped)=(\d+)", ends)}
	skipped, bad = count.get("skipped", 0), count.get("failures", 0) + count.get("errors", 0)
	status = "failed" if result != "ok" else ("skipped" if ran and skipped == ran else "passed")
	note = f"{ran} tests, {bad} failures, {skipped} skipped" if ran or test else ""
	late = re.search(r"^\((timed out after \d+ s)\)$", text, re.M)
	if late:
		note = late[1]
	checks.append(test_report.check(name, status, float(seconds), note, log, ran if test else None, bad if test else None,
			test_report.known_bugs_in(text)))
test_report.write_layer(folder, "python", checks, float(sys.argv[3]))
PYTHON
fi
echo "== $passed/${#all[@]} Python checks passed ($tests tests, $skipped skipped)"
if [ "$passed" -ne "${#all[@]}" ]; then failed=1; fi
exit "$failed"
