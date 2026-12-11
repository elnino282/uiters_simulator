#!/usr/bin/env bash
# Copies the database backups of the VPS to this Mac, so that one disk failing loses no player's data (docs/DEPLOYMENT.md).
#   deploy/pull_backups.sh              copy the backups this Mac lacks, check the newest, then keep only the newest 20
#   deploy/pull_backups.sh --install    do that every day at 12:00 (launchd; a day the Mac slept runs when it wakes)
#   deploy/pull_backups.sh --uninstall
# Env: UITERS_HOST (ssh host, default "vps"), UITERS_BACKUPS (where they go, default ~/Backups/uiters).
set -euo pipefail
# launchd starts jobs with a bare PATH: zstd comes from Homebrew.
PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
source="${UITERS_BACKUP_SOURCE:-${UITERS_HOST:-vps}:apps/uiters/backups/}"
dest="${UITERS_BACKUPS:-$HOME/Backups/uiters}"
# The privacy page (game/web/privacy.html) promises "20 bản gần nhất"; the VPS keeps as many (KEEP_BACKUPS).
keep=20
label="com.uiters.pull-backups"
plist="$HOME/Library/LaunchAgents/$label.plist"

case "${1:-}" in
	--install)
		mkdir -p "$dest" "$(dirname "$plist")"
		# launchd runs a copy: the repository checkout may move or be a worktree that goes away.
		cp "$0" "$dest/pull_backups.sh"
		cat > "$plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
	<key>Label</key><string>$label</string>
	<key>ProgramArguments</key><array><string>/bin/bash</string><string>$dest/pull_backups.sh</string></array>
	<key>EnvironmentVariables</key><dict><key>UITERS_BACKUPS</key><string>$dest</string>
		<key>UITERS_HOST</key><string>${UITERS_HOST:-vps}</string></dict>
	<key>StartCalendarInterval</key><dict><key>Hour</key><integer>12</integer><key>Minute</key><integer>0</integer></dict>
	<key>StandardOutPath</key><string>$dest/pull.log</string>
	<key>StandardErrorPath</key><string>$dest/pull.log</string>
</dict></plist>
PLIST
		launchctl bootout "gui/$(id -u)" "$plist" 2>/dev/null || true
		launchctl bootstrap "gui/$(id -u)" "$plist"
		echo "Every day at 12:00 into $dest (log: $dest/pull.log). Try it now: launchctl kickstart gui/$(id -u)/$label"
		exit 0 ;;
	--uninstall)
		launchctl bootout "gui/$(id -u)" "$plist" 2>/dev/null || true
		rm -f "$plist"
		echo "Removed; the copies in $dest stay."
		exit 0 ;;
	"") ;;
	*) sed -n '2,7p' "$0"; exit 2 ;;
esac

mkdir -p "$dest"
chmod 700 "$dest"
rsync -a --ignore-existing --include 'uiters-*.db.zst' --exclude '*' "$source" "$dest/"
newest="$(find "$dest" -maxdepth 1 -name 'uiters-*.db.zst' | sort | tail -n 1)"
[ -n "$newest" ] || { echo "$(date '+%F %T') no backup in $dest"; exit 1; }
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
zstd -q -d "$newest" -o "$work/check.db"
if ! /usr/bin/env python3 -I -c 'import sqlite3, sys; sys.exit(sqlite3.connect(sys.argv[1]).execute("PRAGMA integrity_check").fetchone()[0] != "ok")' "$work/check.db"; then
	echo "$(date '+%F %T') BROKEN: $(basename "$newest") does not pass PRAGMA integrity_check"
	exit 1
fi
# Only after the newest passed: a broken pull deletes nothing. Names sort by their UTC timestamp, as on the VPS.
removed=0
while read -r old; do
	rm -f -- "$dest/$old"
	removed=$((removed + 1))
done < <(find "$dest" -maxdepth 1 -name 'uiters-*.db.zst' -exec basename {} \; | sort -r | tail -n +$((keep + 1)))
echo "$(date '+%F %T') ok: $(basename "$newest") is readable; removed $removed old, $(find "$dest" -maxdepth 1 -name 'uiters-*.db.zst' | wc -l | tr -d ' ') backups in $dest"
