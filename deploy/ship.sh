#!/usr/bin/env bash
# Upload one built release (deploy/build.sh) to the VPS and make it live (deploy/remote/activate.sh: player notice, DB
# backup, server then Caddy, health check, rollback to the live release when that fails, keep the newest 5).
#   deploy/ship.sh <stage_dir> <version>
# deploy/deploy.sh calls it from the Mac, .github/workflows/deploy.yml from GitHub Actions. Env: UITERS_HOST (ssh host,
# default "vps"). Exits non-zero when the release did not go live.
set -euo pipefail

stage="${1:?usage: deploy/ship.sh <stage_dir> <version>}"
ver="${2:?usage: deploy/ship.sh <stage_dir> <version>}"
HOST="${UITERS_HOST:-vps}"
REMOTE_DIR="apps/uiters"   # relative to the remote home

[[ -f "$stage/VERSION" && "$(cat "$stage/VERSION")" == "$ver" ]] || { echo "$stage is not the build of $ver" >&2; exit 1; }
[[ -f "$stage/deploy/remote/activate.sh" ]] || { echo "$stage has no deploy/remote/activate.sh" >&2; exit 1; }

echo "== upload to $HOST:~/$REMOTE_DIR/releases/$ver"
# Start from a hard-linked copy of the live release so unchanged files (the 73 MB server binary) are neither
# re-sent nor stored twice; rsync replaces changed files with new inodes, so the live release is untouched.
# The Web files have the version in their names (deploy/version_web.sh): --fuzzy sends only the difference from the
# live release's copy, which --delete-after keeps until the transfer is over.
ssh "$HOST" "mkdir -p $REMOTE_DIR/releases && if [ -d $REMOTE_DIR/current/server ]; then cp -al $REMOTE_DIR/current/. $REMOTE_DIR/releases/$ver; fi"
rsync -a --checksum --fuzzy --delete-after "$stage/" "$HOST:$REMOTE_DIR/releases/$ver/"

echo "== activate"
ssh "$HOST" "bash $REMOTE_DIR/releases/$ver/deploy/remote/activate.sh $ver"
