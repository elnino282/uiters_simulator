#!/usr/bin/env bash
# Make an uploaded release live: backup the DB, switch `current`, recreate the stack, check health,
# and roll back to the previous release if either of the last two fails. Called by deploy/deploy.sh.
# Usage: activate.sh <version>
set -euo pipefail
# shellcheck source=deploy/remote/common.sh
source "$(dirname "$0")/common.sh"
lock

ver="${1:?usage: activate.sh <version>}"
[[ -d "$APP_DIR/releases/$ver" ]] || die "no release $ver"
mkdir -p "$APP_DIR/data" "$APP_DIR/backups"
prev="$(current_release)"

if [[ -f "$APP_DIR/data/uiters.db" ]]; then
	bash "$APP_DIR/releases/$ver/deploy/remote/backup.sh" "pre-$ver"
fi

# Switch, recreate the stack and check it. Not left to `set -e`: a Compose error must reach the rollback below too.
bring_up() {
	switch_to "$1"
	compose up -d --force-recreate --remove-orphans || { log "docker compose up failed for $1"; return 1; }
	check_health "$1"
}

if ! bring_up "$ver"; then
	compose logs --tail 40 server caddy || true
	if [[ "$prev" != none && "$prev" != "$ver" && -d "$APP_DIR/releases/$prev" ]]; then
		log "rolling back to $prev"
		bring_up "$prev" || log "previous release $prev is not healthy either"
		purge_cdn
	fi
	die "release $ver did not start or failed its health check"
fi
purge_cdn

# Daily DB backup at 03:00 (user crontab, idempotent).
cron_line="0 3 * * * bash $APP_DIR/current/deploy/remote/backup.sh daily >> $APP_DIR/backups/backup.log 2>&1"
if ! crontab -l 2>/dev/null | grep -qF "deploy/remote/backup.sh daily"; then
	(crontab -l 2>/dev/null || true; echo "$cron_line") | crontab -
	log "installed daily backup cron"
fi

# Keep the newest KEEP_RELEASES releases, never the current one or the one just replaced.
mapfile -t releases < <(list_releases)
count=${#releases[@]}
for ((i = 0; i < count - KEEP_RELEASES; i++)); do
	old="${releases[$i]}"
	if [[ "$old" != "$ver" && "$old" != "$prev" ]]; then
		rm -rf -- "${APP_DIR:?}/releases/$old"
		log "pruned release $old"
	fi
done
log "live: $ver (previous: $prev)"
