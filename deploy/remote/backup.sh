#!/usr/bin/env bash
# Online, consistent copy of the accounts database (SQLite backup API from the host's python3,
# safe while the server runs), compressed with zstd. Keeps the newest KEEP_BACKUPS files.
# Usage: backup.sh [label]
set -euo pipefail
# shellcheck source=deploy/remote/common.sh
source "$(dirname "$0")/common.sh"

label="${1:-manual}"
db="$APP_DIR/data/uiters.db"
[[ -f "$db" ]] || die "no database at $db"
mkdir -p "$APP_DIR/backups"
out="$APP_DIR/backups/uiters-$(date -u +%Y%m%dT%H%M%SZ)-$label.db"

python3 -I - "$db" "$out" <<'PY'
import sqlite3, sys
src = sqlite3.connect(f"file:{sys.argv[1]}?mode=ro", uri=True)
dst = sqlite3.connect(sys.argv[2])
src.backup(dst)
ok = dst.execute("PRAGMA integrity_check").fetchone()[0]
dst.close(); src.close()
sys.exit(0 if ok == "ok" else f"integrity_check: {ok}")
PY
zstd -q -19 --rm "$out"
chmod 600 "$out.zst"
log "backup: $out.zst"

find "$APP_DIR/backups" -maxdepth 1 -name 'uiters-*.db.zst' -printf '%f\n' | sort -r \
	| tail -n +$((KEEP_BACKUPS + 1)) | while read -r old; do rm -f -- "$APP_DIR/backups/$old"; done
