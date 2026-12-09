#!/usr/bin/env bash
# What is live, container state and resources, releases and backups.
set -euo pipefail
# shellcheck source=deploy/remote/common.sh
source "$(dirname "$0")/common.sh"

echo "live:     $(current_release)"
echo "served:   $(curl -fsS -m 3 "http://127.0.0.1:$HTTP_PORT/VERSION" 2>/dev/null || echo unreachable)"
echo "ci:       $(cat "$APP_DIR/current/CI" 2>/dev/null || echo "not recorded (an older release)")"
echo "profiles: $(grep -E '^COMPOSE_PROFILES=' "$APP_DIR/.env" 2>/dev/null | cut -d= -f2 || true)"
echo
compose ps --format 'table {{.Service}}\t{{.Status}}\t{{.Ports}}'
echo
docker stats --no-stream --format 'table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}' $(compose ps -q)
echo
echo "releases:"; list_releases | sed 's/^/  /'
echo "backups (newest 5):"
find "$APP_DIR/backups" -maxdepth 1 -name 'uiters-*.db.zst' -printf '  %f  %s bytes\n' | sort -r | head -5
du -sh "$APP_DIR/data" "$APP_DIR/releases" "$APP_DIR/backups" 2>/dev/null
