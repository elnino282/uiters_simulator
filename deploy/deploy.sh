#!/usr/bin/env bash
# Build on this Mac (deploy/build.sh) and ship one release to the VPS (G11). One command for every update:
#   deploy/deploy.sh                     export, compress, upload, activate (auto-rollback on a failed health check)
#   deploy/deploy.sh --skip-ci "<why>"   an emergency: also a commit not in main, not passed, or uncommitted work
# Without --skip-ci the commit must be in origin/main and have passed CI (deploy/ci_gate.sh). The release's CI file
# says which it was, and `deploy/ctl.sh status` shows it.
# Env: GODOT (Godot 4.7.2 editor binary), UITERS_HOST (ssh host, default "vps"), UITERS_PATCH_NOTES (optional file:
# the Discord patch note's "Có gì mới", written for players; without it no note is posted; checked before the build),
# UITERS_PATCH_NOTES_NO_PING=1 (post it without mentioning the Game Updates role). See docs/DEPLOYMENT.md.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-$HOME/Downloads/Godot.app/Contents/MacOS/Godot}"
HOST="${UITERS_HOST:-vps}"
REMOTE_DIR="apps/uiters"   # relative to the remote home

skip_reason=""
if [[ "${1:-}" == "--skip-ci" ]]; then
	skip_reason="${2:-}"
	[[ -n "$skip_reason" && $# -eq 2 ]] || { echo 'usage: deploy/deploy.sh [--skip-ci "<why>"]' >&2; exit 1; }
elif [[ $# -gt 0 ]]; then
	echo 'usage: deploy/deploy.sh [--skip-ci "<why>"]' >&2
	exit 1
fi

cd "$ROOT"
[[ -x "$GODOT" ]] || { echo "Godot not found at $GODOT (set GODOT=...)" >&2; exit 1; }
godot_version="$("$GODOT" --version)"
[[ "$godot_version" == 4.7.2.stable* ]] || { echo "Godot must be 4.7.2-stable (found $godot_version)" >&2; exit 1; }

suffix=""
if [[ -n "$(git status --porcelain)" ]]; then
	[[ -n "$skip_reason" ]] || { echo 'Working tree has uncommitted changes: commit them (or --skip-ci "<why>")' >&2; exit 1; }
	suffix="-dirty"
fi
# SEC-L10: git ignores game/override.cfg (.gitignore), so `git status` cannot see it, but Godot applies it over every
# project setting, in the export too. (The other ignored files under game/ are caches, builds and the Android build.)
if [[ -e game/override.cfg ]]; then
	[[ -n "$skip_reason" ]] || { echo 'game/override.cfg exists and the export would apply it: remove it (or --skip-ci "<why>")' >&2; exit 1; }
	suffix="-dirty"
fi
sha="$(git rev-parse HEAD)"
if [[ -n "$skip_reason" ]]; then
	ci="skipped: $skip_reason (${sha:0:7}$suffix)"
	echo "== CI gate skipped: $skip_reason"
elif gate="$(bash "$ROOT/deploy/ci_gate.sh" "$sha")"; then
	ci="passed: $sha"
	echo "== $gate"
else
	echo "Not deploying: $gate" >&2
	echo 'An emergency only: deploy/deploy.sh --skip-ci "<why>"' >&2
	exit 1
fi
ver="$(date -u +%Y%m%dT%H%M%SZ)-$(git rev-parse --short HEAD)$suffix"

# The patch note is posted at the very end, once the release is live. A note that could not be posted then (its text, a
# missing or malformed webhook URL, the ledger) stops the deploy here instead, before the build. --skip-ci posts none, so it checks none.
note_args=(--version "$ver" --sha "$sha")
[[ -z "${UITERS_PATCH_NOTES:-}" ]] || note_args+=(--notes "$UITERS_PATCH_NOTES")
[[ "${UITERS_PATCH_NOTES_NO_PING:-}" != 1 ]] || note_args+=(--no-ping)
if [[ -z "$skip_reason" && -n "${UITERS_PATCH_NOTES:-}" ]]; then
	echo "== patch note check"
	node "$ROOT/tools/discord/patch_note.mjs" "${note_args[@]}" --check || {
		echo "Not deploying: fix the patch note, or unset UITERS_PATCH_NOTES to deploy without one" >&2
		exit 1
	}
fi

stage="$ROOT/builds/release/$ver"
mkdir -p "$stage/deploy/remote"
echo "== release $ver"
GODOT="$GODOT" bash "$ROOT/deploy/build.sh" "$stage" "$ver"
cp deploy/compose.yaml deploy/Caddyfile "$stage/deploy/"
cp deploy/remote/*.sh "$stage/deploy/remote/"
echo "$ci" > "$stage/CI"

echo "== upload to $HOST:~/$REMOTE_DIR/releases/$ver"
# Start from a hard-linked copy of the live release so unchanged files (the 73 MB server binary) are neither
# re-sent nor stored twice; rsync replaces changed files with new inodes, so the live release is untouched.
# The Web files have the version in their names (deploy/version_web.sh): --fuzzy sends only the difference from the
# live release's copy, which --delete-after keeps until the transfer is over.
ssh "$HOST" "mkdir -p $REMOTE_DIR/releases && if [ -d $REMOTE_DIR/current/server ]; then cp -al $REMOTE_DIR/current/. $REMOTE_DIR/releases/$ver; fi"
rsync -a --checksum --fuzzy --delete-after "$stage/" "$HOST:$REMOTE_DIR/releases/$ver/"

echo "== activate"
ssh "$HOST" "bash $REMOTE_DIR/releases/$ver/deploy/remote/activate.sh $ver"
rm -rf "$stage"

# Live and healthy (activate.sh exits non-zero on a failed health check or a rollback, which stops this script above).
# Đậu Đậu's patch note in Discord, for a CI-passed release only; it can never fail the deploy (tools/discord/README.md).
if [[ -z "$skip_reason" ]]; then
	if command -v node >/dev/null 2>&1; then
		echo "== patch note"
		node "$ROOT/tools/discord/patch_note.mjs" "${note_args[@]}" || echo "== patch note not confirmed: see the line above (the release is live)" >&2
	else
		echo "== patch note skipped: node not found"
	fi
fi
echo "== done: $ver"
