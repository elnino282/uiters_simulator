#!/usr/bin/env bash
# Make an uploaded release live: tell the players a minute ahead and let the matches being played end, backup the DB,
# switch `current`, recreate the stack, check health, and roll back to the previous release if either of the last two
# fails. Called by deploy/deploy.sh.
# Usage: activate.sh <version>
# Env (tests): UITERS_NOTICE_SECONDS (60), UITERS_MATCH_WAIT (300).
set -euo pipefail
# shellcheck source=deploy/remote/common.sh
source "$(dirname "$0")/common.sh"
lock

ver="${1:?usage: activate.sh <version>}"
check_release_name "$ver"
[[ -d "$APP_DIR/releases/$ver" ]] || die "no release $ver"
private_dirs
prev="$(current_release)"

# OPS-03: the live server (ServerMaintenance) reads data/maintenance.json every 5 seconds: it tells every player and
# starts no new match or lesson. The wait covers that check too, so each player is told NOTICE_SECONDS ahead; then
# matches and lessons under way get up to MATCH_WAIT more seconds to end (and be saved). Without a recent status.json
# (no server, or a release older than the notice) or with nobody online, there is no one to tell.
NOTICE_SECONDS="${UITERS_NOTICE_SECONDS:-60}"
MATCH_WAIT="${UITERS_MATCH_WAIT:-300}"
NOTICE_TEXT="Trận và tiết học mới tạm dừng; mất kết nối thì tải lại trang."
notice="$APP_DIR/data/maintenance.json"
trap 'rm -f "$notice" "$notice.tmp"' EXIT
count() { local value; value="$(status_field "$1")"; echo "${value:-0}"; }
busy() { status_fresh && (($(count matches) + $(count lessons) > 0)); }
if ! status_fresh; then
	log "no recent status from a live server: no notice to players"
elif [[ "$(status_field online)" == 0 ]]; then
	log "nobody online: no notice to players"
else
	wait_s=$((NOTICE_SECONDS + 5))
	printf '{"at": %d, "text": "%s"}\n' "$(($(date +%s) + wait_s))" "$NOTICE_TEXT" > "$notice.tmp"
	chmod 644 "$notice.tmp"
	mv -f "$notice.tmp" "$notice"
	log "players told: the update starts in ${wait_s}s ($(status_field online) online)"
	sleep "$wait_s"
	waited=0
	while busy && ((waited < MATCH_WAIT)); do
		[[ "$waited" -gt 0 ]] || log "waiting for $(count matches) match(es) and $(count lessons) lesson(s) to end"
		sleep 5
		waited=$((waited + 5))
	done
	! busy || log "matches or lessons still under way after ${MATCH_WAIT}s: going on"
fi

if [[ -f "$APP_DIR/data/uiters.db" ]]; then
	bash "$APP_DIR/releases/$ver/deploy/remote/backup.sh" "pre-$ver"
fi

if ! bring_up "$ver"; then
	compose logs --tail 40 server caddy || true
	if [[ "$prev" != none && "$prev" != "$ver" && -d "$APP_DIR/releases/$prev" ]]; then
		log "rolling back to $prev"
		bring_up "$prev" || log "previous release $prev is not healthy either"
		purge_cdn
	fi
	die "release $ver did not start or failed its health check"
fi
check_discord_link
check_admin
purge_cdn

# Daily DB backup at 03:00 (user crontab, idempotent).
cron_line="0 3 * * * bash $APP_DIR/current/deploy/remote/backup.sh daily >> $APP_DIR/backups/backup.log 2>&1"
if ! grep -qF "deploy/remote/backup.sh daily" <<<"$(crontab -l 2>/dev/null || true)"; then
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
