#!/usr/bin/env bash
# What is live, players online and matches under way, container state and resources, releases and backups.
set -euo pipefail
# shellcheck source=deploy/remote/common.sh
source "$(dirname "$0")/common.sh"

echo "live:     $(current_release)"
echo "served:   $(curl -fsS -m 3 "http://127.0.0.1:$HTTP_PORT/VERSION" 2>/dev/null || echo unreachable)"
echo "ci:       $(cat "$APP_DIR/current/CI" 2>/dev/null || echo "not recorded (an older release)")"
echo "profiles: $(grep -E '^COMPOSE_PROFILES=' "$APP_DIR/.env" 2>/dev/null | cut -d= -f2 || true)"
# Written by the server every 5 seconds (ServerMaintenance, OPS-03).
if status_fresh; then
	echo "players:  $(status_field online) online, $(status_field matches) match(es) and $(status_field lessons) lesson(s) under way"
else
	echo "players:  unknown (no recent data/status.json: the server is down or older than OPS-03)"
fi
echo
compose ps --format 'table {{.Service}}\t{{.Status}}\t{{.Ports}}'
echo
mapfile -t ids < <(compose ps -q)
docker stats --no-stream --format 'table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}' "${ids[@]}"
echo
echo "releases:"; list_releases | sed 's/^/  /'
echo "backups (newest 5):"
find "$APP_DIR/backups" -maxdepth 1 -name 'uiters-*.db.zst' -printf '  %f  %s bytes\n' | sort -r | head -5
du -sh "$APP_DIR/data" "$APP_DIR/releases" "$APP_DIR/backups" 2>/dev/null
