#!/usr/bin/env bash
# Switch back to an earlier release (code only; the database is kept, see restore.sh). If that release does not start
# or fails its health check, the one that was live comes back.
# Usage: rollback.sh [version]   (default: the release before the current one)
set -euo pipefail
# shellcheck source=deploy/remote/common.sh
source "$(dirname "$0")/common.sh"
lock

cur="$(current_release)"
target="${1:-}"
[[ -z "$target" ]] || check_release_name "$target"
if [[ -z "$target" ]]; then
	target="$(list_releases | awk -v cur="$cur" '$0 == cur { print prev; exit } { prev = $0 }')"
fi
[[ -n "$target" ]] || die "no release before $cur"
[[ "$target" != "$cur" ]] || die "$target is already live"

if ! bring_up "$target"; then
	compose logs --tail 40 server caddy || true
	log "going back to $cur"
	bring_up "$cur" || log "$cur is not healthy either"
	purge_cdn
	die "$target did not start or failed its health check"
fi
purge_cdn
log "switched: $cur -> $target"
