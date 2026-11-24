#!/usr/bin/env bash
# Build on this Mac and ship one release to the VPS (G11). One command for every update:
#   deploy/deploy.sh                 export, compress, upload, activate (auto-rollback on a failed health check)
#   deploy/deploy.sh --allow-dirty   also from a working tree with uncommitted changes (version gets "-dirty")
# Env: GODOT (Godot 4.7.2 editor binary), UITERS_HOST (ssh host, default "vps"). See docs/DEPLOYMENT.md.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-$HOME/Downloads/Godot.app/Contents/MacOS/Godot}"
HOST="${UITERS_HOST:-vps}"
REMOTE_DIR="apps/uiters"   # relative to the remote home

allow_dirty=false
[[ "${1:-}" == "--allow-dirty" ]] && allow_dirty=true

cd "$ROOT"
[[ -x "$GODOT" ]] || { echo "Godot not found at $GODOT (set GODOT=...)" >&2; exit 1; }
godot_version="$("$GODOT" --version)"
[[ "$godot_version" == 4.7.2.stable* ]] || { echo "Godot must be 4.7.2-stable (found $godot_version)" >&2; exit 1; }

suffix=""
if [[ -n "$(git status --porcelain)" ]]; then
	$allow_dirty || { echo "Working tree has uncommitted changes (use --allow-dirty)" >&2; exit 1; }
	suffix="-dirty"
fi
ver="$(date -u +%Y%m%dT%H%M%SZ)-$(git rev-parse --short HEAD)$suffix"
stage="$ROOT/builds/release/$ver"
mkdir -p "$stage/web" "$stage/server" "$stage/deploy/remote"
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

echo "== upload to $HOST:~/$REMOTE_DIR/releases/$ver"
# Start from a hard-linked copy of the live release so unchanged files (the 73 MB server binary) are neither
# re-sent nor stored twice; rsync replaces changed files with new inodes, so the live release is untouched.
ssh "$HOST" "mkdir -p $REMOTE_DIR/releases && if [ -d $REMOTE_DIR/current/server ]; then cp -al $REMOTE_DIR/current/. $REMOTE_DIR/releases/$ver; fi"
rsync -a --checksum --delete "$stage/" "$HOST:$REMOTE_DIR/releases/$ver/"

echo "== activate"
ssh "$HOST" "bash $REMOTE_DIR/releases/$ver/deploy/remote/activate.sh $ver"
rm -rf "$stage"
echo "== done: $ver"
