#!/usr/bin/env bash
# Every Python check of CI: the list below and each tests/test_*.py, every one in its own process, as many at a time as
# there are processors (PY_JOBS=n changes it). All of them run even after one fails, and the script then fails. Each
# prints one line as it ends; the logs follow at the end, on GitHub Actions all of them, elsewhere only of the failed.
# Needs tools/requirements-dev.txt installed. Works in the Mac's bash 3.2.
set -euo pipefail
cd "$(dirname "$0")/.."
checks=(
	"python tools/validate_repo.py"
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
# One command per bash: its log becomes <name>.ok or <name>.FAIL. Always 1 on a failure, as a 255 would stop xargs.
# shellcheck disable=SC2016
printf '%s\0' "${all[@]}" | xargs -0 -n1 -P "${PY_JOBS:-$(getconf _NPROCESSORS_ONLN)}" bash -c '
	log="$(mktemp "$LOGS/XXXXXX")" || exit 1
	SECONDS=0
	echo "\$ $1" > "$log"
	if $1 >> "$log" 2>&1; then result=ok; else result=FAIL; fi
	mv "$log" "$log.$result"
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
echo "== $passed/${#all[@]} Python checks passed ($tests tests)"
if [ "$passed" -ne "${#all[@]}" ]; then failed=1; fi
exit "$failed"
