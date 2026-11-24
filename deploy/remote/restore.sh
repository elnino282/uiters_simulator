#!/usr/bin/env bash
# Replace the live database with a backup. Takes a safety backup first and stops the server while
# swapping the file. Usage: restore.sh <backups/uiters-...db.zst>
set -euo pipefail
# shellcheck source=deploy/remote/common.sh
source "$(dirname "$0")/common.sh"
lock

file="${1:?usage: restore.sh <backup .db.zst>}"
[[ -f "$file" ]] || file="$APP_DIR/backups/$file"
[[ -f "$file" ]] || die "no backup $1"
db="$APP_DIR/data/uiters.db"

[[ -f "$db" ]] && bash "$(dirname "$0")/backup.sh" pre-restore
compose stop server
zstd -q -d -f "$file" -o "$db.restore"
rm -f "$db-wal" "$db-shm"
mv -f "$db.restore" "$db"
compose start server
check_health "$(current_release)" || die "server is not healthy after restore"
log "restored $(basename "$file")"
