#!/usr/bin/env bash
# Build one release folder: the "Web Hosted" and "Linux Server" exports, the loading screen's pictures, precompressed
# files and the deploy scripts. Used by deploy/deploy.sh (on the Mac) and by .github/workflows/build.yml (in CI), so
# both ship the same thing.
#   deploy/build_release.sh <version> <output folder>
# Env: GODOT (Godot 4.7.2 editor binary; its export templates must be installed). See docs/DEPLOYMENT.md.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-$HOME/Downloads/Godot.app/Contents/MacOS/Godot}"
ver="${1:?usage: build_release.sh <version> <output folder>}"
stage="${2:?usage: build_release.sh <version> <output folder>}"

cd "$ROOT"
[[ -x "$GODOT" ]] || { echo "Godot not found at $GODOT (set GODOT=...)" >&2; exit 1; }
godot_version="$("$GODOT" --version)"
[[ "$godot_version" == 4.7.2.stable* ]] || { echo "Godot must be 4.7.2-stable (found $godot_version)" >&2; exit 1; }

mkdir -p "$stage/web" "$stage/server" "$stage/deploy/remote"
stage="$(cd "$stage" && pwd)"
echo "== release $ver"

echo "== export Web Hosted"
"$GODOT" --headless --path game --export-release "Web Hosted" "$stage/web/index.html" >"$stage/export-web.log" 2>&1 \
	|| { tail -20 "$stage/export-web.log"; exit 1; }
echo "== export Linux Server"
"$GODOT" --headless --path game --export-release "Linux Server" "$stage/server/uiters_server.x86_64" >"$stage/export-server.log" 2>&1 \
	|| { tail -20 "$stage/export-server.log"; exit 1; }
for f in index.html index.wasm index.pck index.js; do [[ -s "$stage/web/$f" ]] || { echo "missing web/$f" >&2; exit 1; }; done
[[ -s "$stage/server/uiters_server.pck" ]] || { echo "missing server pck" >&2; exit 1; }
rm -f "$stage"/export-*.log
# The loading screen of web/shell.html: its photo, wordmark and logo, and the title's key art it settles on.
mkdir -p "$stage/web/opening"
cp game/web/opening/hero.webp game/web/opening/wordmark.png game/web/opening/uit_logo.png "$stage/web/opening/"
cp game/assets/ui/title/ui_title_flag_yard_v01.png "$stage/web/opening/title.png"

echo "== precompress (brotli + gzip)"
for f in "$stage"/web/*.{wasm,pck,js,html}; do
	gzip -9 -k -n "$f"
	if command -v brotli >/dev/null; then brotli -q 11 -k "$f"; fi
done
echo "$ver" > "$stage/web/VERSION"
echo "$ver" > "$stage/VERSION"
cp deploy/compose.yaml deploy/Caddyfile "$stage/deploy/"
cp deploy/remote/*.sh "$stage/deploy/remote/"
du -sh "$stage/web" "$stage/server"
