#!/usr/bin/env bash
# Build on this Mac (deploy/build.sh) and ship one release to the VPS (G11). One command for every update:
#   deploy/deploy.sh                     export, compress, upload, activate (auto-rollback on a failed health check)
#   deploy/deploy.sh --skip-ci "<why>"   an emergency: also a commit not in main, not passed, or uncommitted work
# Without --skip-ci the commit must be in origin/main and have passed CI (deploy/ci_gate.sh). The release's CI file
# says which it was, and `deploy/ctl.sh status` shows it.
# Env: GODOT (Godot 4.7.2 editor binary), UITERS_HOST (ssh host, default "vps"), UITERS_PATCH_NOTES (optional file:
# the Discord patch note's "Có gì mới", written for players; without it no note is posted). See docs/DEPLOYMENT.md.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-$HOME/Downloads/Godot.app/Contents/MacOS/Godot}"
HOST="${UITERS_HOST:-vps}"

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
stage="$ROOT/builds/release/$ver"
echo "== release $ver"
GODOT="$GODOT" bash "$ROOT/deploy/build.sh" "$stage" "$ver"
echo "$ci" > "$stage/CI"

# Upload and activate (auto-rollback on a failed health check), shared with .github/workflows/deploy.yml.
UITERS_HOST="$HOST" bash "$ROOT/deploy/ship.sh" "$stage" "$ver"
rm -rf "$stage"

# Live and healthy (activate.sh exits non-zero on a failed health check or a rollback, which stops this script above).
# Đậu Đậu's patch note in Discord, for a CI-passed release only; it can never fail the deploy (tools/discord/README.md).
if [[ -z "$skip_reason" ]]; then
	if command -v node >/dev/null 2>&1; then
		note_args=(--version "$ver" --sha "$sha")
		[[ -z "${UITERS_PATCH_NOTES:-}" ]] || note_args+=(--notes "$UITERS_PATCH_NOTES")
		echo "== patch note"
		node "$ROOT/tools/discord/patch_note.mjs" "${note_args[@]}" || echo "== patch note not sent (the release is live)" >&2
	else
		echo "== patch note skipped: node not found"
	fi
fi
echo "== done: $ver"
