#!/usr/bin/env bash
# Switch back to an earlier release (code only; the database is kept, see restore.sh).
# Usage: rollback.sh [version]   (default: the release before the current one)
set -euo pipefail
# shellcheck source=deploy/remote/common.sh
source "$(dirname "$0")/common.sh"
lock

cur="$(current_release)"
target="${1:-}"
if [[ -z "$target" ]]; then
	target="$(list_releases | awk -v cur="$cur" '$0 == cur { print prev; exit } { prev = $0 }')"
fi
[[ -n "$target" ]] || die "no release before $cur"
[[ "$target" != "$cur" ]] || die "$target is already live"

switch_to "$target"
compose up -d --force-recreate --remove-orphans
check_health "$target" || die "$target is not healthy after rollback"
purge_cdn
log "switched: $cur -> $target"
