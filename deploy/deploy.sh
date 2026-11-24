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

suffix=""
if [[ -n "$(git status --porcelain)" ]]; then
	$allow_dirty || { echo "Working tree has uncommitted changes (use --allow-dirty)" >&2; exit 1; }
	suffix="-dirty"
fi
ver="$(date -u +%Y%m%dT%H%M%SZ)-$(git rev-parse --short HEAD)$suffix"
stage="$ROOT/builds/release/$ver"
# The build itself is shared with CI (.github/workflows/build.yml).
GODOT="$GODOT" deploy/build_release.sh "$ver" "$stage"

echo "== upload to $HOST:~/$REMOTE_DIR/releases/$ver"
# Start from a hard-linked copy of the live release so unchanged files (the 73 MB server binary) are neither
# re-sent nor stored twice; rsync replaces changed files with new inodes, so the live release is untouched.
ssh "$HOST" "mkdir -p $REMOTE_DIR/releases && if [ -d $REMOTE_DIR/current/server ]; then cp -al $REMOTE_DIR/current/. $REMOTE_DIR/releases/$ver; fi"
rsync -a --checksum --delete "$stage/" "$HOST:$REMOTE_DIR/releases/$ver/"

echo "== activate"
ssh "$HOST" "bash $REMOTE_DIR/releases/$ver/deploy/remote/activate.sh $ver"
rm -rf "$stage"
echo "== done: $ver"
