#!/usr/bin/env bash
# Replace the live database with a backup. Takes a safety backup first and stops the server while
# swapping the file. Usage: restore.sh uiters-<timestamp>-<label>.db.zst   (a file directly in backups/)
set -euo pipefail
# shellcheck source=deploy/remote/common.sh
source "$(dirname "$0")/common.sh"
lock

# SEC-L9: only a backup this stack made: a plain file directly in backups/, named as backup.sh names it. A path is
# accepted only when it points into backups/ itself.
arg="${1:?usage: restore.sh uiters-<timestamp>-<label>.db.zst}"
name="${arg##*/}"
[[ "$name" =~ ^uiters-[A-Za-z0-9._-]+\.db\.zst$ ]] || die "not a backup name: $arg (uiters-<timestamp>-<label>.db.zst)"
if [[ "$arg" == */* && "$(cd -- "${arg%/*}/" 2>/dev/null && pwd -P)" != "$(cd -- "$APP_DIR/backups" 2>/dev/null && pwd -P)" ]]; then
	die "$arg is not in $APP_DIR/backups"
fi
file="$APP_DIR/backups/$name"
[[ -f "$file" && ! -L "$file" ]] || die "no backup $name in $APP_DIR/backups"
db="$APP_DIR/data/uiters.db"

[[ -f "$db" ]] && bash "$(dirname "$0")/backup.sh" pre-restore
planned_restart
compose stop server
zstd -q -d -f "$file" -o "$db.restore"
rm -f "$db-wal" "$db-shm"
mv -f "$db.restore" "$db"
compose start server
check_health "$(current_release)" || die "server is not healthy after restore"
log "restored $(basename "$file")"
