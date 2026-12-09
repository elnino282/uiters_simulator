#!/bin/sh
# Films trailer shots with Godot's Movie Maker at 1920x1080, 60 fps (docs/TRAILER.md).
#   tools/trailer/capture.sh <shot> <seconds> [extra args for trailer_capture.gd]
# The window size and the MJPEG quality are project settings the Movie Maker reads at start, so the script puts a
# temporary game/override.cfg in place and removes it when it ends. Output: trailer_out/raw/<name>.avi
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
GODOT="${GODOT:-$HOME/Downloads/Godot.app/Contents/MacOS/Godot}"
SHOT="$1"; SECONDS_="$2"; shift 2
NAME="${TRAILER_NAME:-$SHOT}"
SIZE="${TRAILER_SIZE:-1920x1080}"
# The piano shot's song ("Khát Vọng 20"); a --song among the extra args comes first and wins.
SONG="${TRAILER_SONG:-song_khat_vong}"
W="${SIZE%x*}"; H="${SIZE#*x}"
OVERRIDE="$ROOT/game/override.cfg"
if [ -e "$OVERRIDE" ]; then echo "game/override.cfg already exists; not touching it" >&2; exit 1; fi
trap 'rm -f "$OVERRIDE"' EXIT INT TERM
cat > "$OVERRIDE" <<CFG
[display]
window/size/window_width_override=$W
window/size/window_height_override=$H
[editor]
movie_writer/mjpeg_quality=0.97
CFG
mkdir -p "$ROOT/trailer_out/raw"
"$GODOT" --path "$ROOT/game" --fixed-fps 60 --write-movie "$ROOT/trailer_out/raw/$NAME.avi" \
	--script res://tests/tools/trailer/trailer_capture.gd -- --shot "$SHOT" --seconds "$SECONDS_" "$@" --song "$SONG" 2>&1 \
	| grep -E "TRAILER|SCRIPT ERROR|ERROR: .*gd|recording movie in|frames at" | tee "$ROOT/trailer_out/raw/$NAME.log" \
	| grep -v "TRAILER EVENT" || true
