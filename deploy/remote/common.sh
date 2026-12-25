#!/usr/bin/env bash
# Shared helpers for the scripts that run on the VPS. Sourced, not run.
# APP_DIR is ~/apps/uiters: current -> releases/<ver>, data/ and backups/ (chmod 700), .env (chmod 600).

# SEC-L6: what these scripts write (backups, the copy a restore unpacks, the lock) is readable by this user only.
umask 077

APP_DIR="${UITERS_APP_DIR:-$HOME/apps/uiters}"
HTTP_PORT="${UITERS_HTTP_PORT:-8080}"
# shellcheck disable=SC2034 # read by the scripts that source this file
KEEP_RELEASES=5
# shellcheck disable=SC2034
KEEP_BACKUPS=20
# The UID the server container runs as (compose.yaml `user`): it must own data/ to write the database there.
SERVER_UID=1000
# A release's name as deploy/deploy.sh makes it: <UTC timestamp>-<short commit>[-dirty].
RELEASE_NAME='^[0-9]{8}T[0-9]{6}Z-[0-9a-f]{4,40}(-dirty)?$'

log() { printf '[uiters %s] %s\n' "$(date +%H:%M:%S)" "$*"; }
die() { log "ERROR: $*"; exit 1; }

# One deploy, rollback or restore at a time.
lock() {
	mkdir -p "$APP_DIR"
	exec 9>"$APP_DIR/.lock"
	flock -n 9 || die "another deploy, rollback or restore is running"
}

ensure_env_file() {
	if [[ ! -f "$APP_DIR/.env" ]]; then
		(umask 077 && : > "$APP_DIR/.env")
	fi
	chmod 600 "$APP_DIR/.env"
}

compose() {
	ensure_env_file
	docker compose -p uiters --project-directory "$APP_DIR" \
		-f "$APP_DIR/current/deploy/compose.yaml" --env-file "$APP_DIR/.env" "$@"
}

# SEC-L9: refuse anything else (a path, "..") before it is used in a path.
check_release_name() {
	[[ "$1" =~ $RELEASE_NAME ]] || die "not a release name: $1 (expected <UTC timestamp>-<commit>, as deploy.sh makes it)"
}

# SEC-L6: data/ (the database, players' data) and backups/ readable by their owner only. data/ is changed only when the
# server's UID owns it, as on the VPS: otherwise the server could no longer write the database.
private_dirs() {
	mkdir -p "$APP_DIR/data" "$APP_DIR/backups"
	chmod 700 "$APP_DIR/backups"
	local owner
	owner="$(stat -c %u "$APP_DIR/data")"
	if [[ "$owner" == "$SERVER_UID" ]]; then
		chmod 700 "$APP_DIR/data"
	else
		log "WARNING: data/ belongs to UID $owner, not the server's $SERVER_UID: its permissions are left as they are"
	fi
}

current_release() {
	local target
	target="$(readlink "$APP_DIR/current" 2>/dev/null || true)"
	basename "${target:-none}"
}

# Releases sorted oldest -> newest (names start with a UTC timestamp).
list_releases() {
	find "$APP_DIR/releases" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort
}

switch_to() {
	local ver="$1"
	[[ -d "$APP_DIR/releases/$ver" ]] || die "no release $ver"
	ln -sfn "releases/$ver" "$APP_DIR/current.tmp"
	mv -Tf "$APP_DIR/current.tmp" "$APP_DIR/current"
	log "current -> $ver"
}

# Switch, recreate the server, then Caddy (which serves the Web files) once the new server is healthy, and check them:
# the old Caddy keeps serving the old Web build until the server it must match is up. Not left to `set -e`: a Compose
# error must reach the caller's way back too. cloudflared keeps running (NET-08): recreating it too dropped every
# player's tunnel connection and added its own reconnect to the outage. The last `up` only starts what is not running
# (cloudflared on a first deploy, when COMPOSE_PROFILES has "public") or what changed. The outage, from stopping the old
# server to a healthy new one, is logged.
# Tells the next start of the server that it was meant (ServerMaintenance.take_restart): no alert in #admin-log.
planned_restart() { date +%s > "$APP_DIR/data/restart.txt" && chmod 644 "$APP_DIR/data/restart.txt" || true; }

bring_up() {
	local started=$SECONDS
	switch_to "$1"
	planned_restart
	compose up -d --force-recreate --no-deps server || { log "docker compose up failed for $1"; return 1; }
	wait_healthy server || { log "server is $(container_health server)"; return 1; }
	compose up -d --force-recreate --no-deps caddy || { log "docker compose up failed for $1"; return 1; }
	compose up -d --remove-orphans || { log "docker compose up failed for $1"; return 1; }
	check_health "$1" || return 1
	log "outage: $((SECONDS - started))s from stopping the server to $1 healthy"
}

container_health() {
	local id
	id="$(compose ps -q "$1" 2>/dev/null)"
	[[ -n "$id" ]] || { echo missing; return; }
	docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "$id"
}

# Empty Cloudflare's cache after a release switch. The client no longer depends on it: the files index.html loads
# carry the version in their names (deploy/version_web.sh, OPS-01), so a failed purge only leaves old copies until
# the edge TTL ends. Needs CF_ZONE_ID and CF_PURGE_TOKEN (Zone → Cache Purge) in .env; skipped without them.
purge_cdn() {
	local zone token answer
	zone="$(grep -E '^CF_ZONE_ID=' "$APP_DIR/.env" 2>/dev/null | cut -d= -f2- || true)"
	token="$(grep -E '^CF_PURGE_TOKEN=' "$APP_DIR/.env" 2>/dev/null | cut -d= -f2- || true)"
	[[ -n "$zone" && -n "$token" ]] || { log "CDN purge skipped (no CF_ZONE_ID/CF_PURGE_TOKEN)"; return 0; }
	# SEC-L9: the token reaches curl on stdin (-H @-), never in its arguments, which every user of the host can read (ps).
	answer="$(curl -sS -m 20 -X POST "https://api.cloudflare.com/client/v4/zones/$zone/purge_cache" \
		-H @- -H "Content-Type: application/json" \
		--data '{"purge_everything":true}' 2>&1 <<<"Authorization: Bearer $token" || true)"
	if grep -q '"success":true' <<<"$answer"; then
		log "Cloudflare cache purged"
	else
		log "WARNING: Cloudflare cache purge FAILED (check CF_ZONE_ID and CF_PURGE_TOKEN in .env): ${answer:0:300}"
		log "WARNING: players still get this release (versioned file names); old files stay at the edge until their TTL"
	fi
}

# A whole-number field of the server's status.json (ServerMaintenance: at, online, matches, lessons), or nothing.
status_field() {
	sed -n "s/.*\"$1\": *\([0-9][0-9]*\).*/\1/p" "$APP_DIR/data/status.json" 2>/dev/null | head -1
}

# Whether the live server wrote its status in the last 20 seconds (it does every 5; an older release never does).
status_fresh() {
	local at
	at="$(status_field at)"
	[[ -n "$at" ]] && (($(date +%s) - at <= 20))
}

# Waits up to 60 seconds for these services' containers to be healthy; fails when one is not.
wait_healthy() {
	local service ok
	for _ in $(seq 1 60); do
		ok=1
		for service in "$@"; do
			[[ "$(container_health "$service")" == healthy ]] || { ok=0; break; }
		done
		((ok)) && return 0
		sleep 1
	done
	return 1
}

# Healthy containers, /healthz, the page, the served VERSION and a WebSocket upgrade on /ws.
check_health() {
	local ver="$1"
	wait_healthy server caddy || true
	[[ "$(container_health server)" == healthy ]] || { log "server is $(container_health server)"; return 1; }
	[[ "$(container_health caddy)" == healthy ]] || { log "caddy is $(container_health caddy)"; return 1; }
	local base="http://127.0.0.1:$HTTP_PORT"
	curl -fsS -m 5 "$base/healthz" >/dev/null || { log "/healthz failed"; return 1; }
	# Read the whole page first: in a pipe, grep -q stops at the match and curl then fails (23, pipefail) on a page
	# larger than the pipe's buffer.
	grep -q '<canvas' <<<"$(curl -fsS -m 5 "$base/" || true)" || { log "index.html not served"; return 1; }
	[[ "$(curl -fsS -m 5 "$base/VERSION")" == "$ver" ]] || { log "served VERSION is not $ver"; return 1; }
	# The upgraded connection stays open, so curl ends on its timeout (exit 28) after printing the status.
	local ws_code
	ws_code="$(curl -s -m 2 -o /dev/null -w '%{http_code}' --http1.1 \
		-H 'Connection: Upgrade' -H 'Upgrade: websocket' -H 'Sec-WebSocket-Version: 13' \
		-H 'Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==' "$base/ws" || true)"
	[[ "$ws_code" == 101 ]] || { log "WebSocket upgrade on /ws answered $ws_code"; return 1; }
	log "healthy: $ver"
}

# Discord linking's HTTP port (9081), through Caddy, when linking is enabled. The game runs without it, so a wrong answer
# is a warning only: it never fails a deploy.
check_discord_link() {
	grep -q '^DISCORD_LINK_ENABLED=1' "$APP_DIR/.env" 2>/dev/null || return 0
	local answer
	answer="$(curl -s -m 5 -w ' HTTP %{http_code}' "http://127.0.0.1:$HTTP_PORT/healthz/game" || true)"
	if grep -q '"discord":"on"' <<<"$answer"; then
		log "Discord linking: on"
	else
		log "WARNING: Discord linking is enabled in .env but /healthz/game answered: ${answer:0:200} (see the server log's discord_link line)"
	fi
}

# The admin page's API (PD-125) through Caddy's site :8081, when it is configured. No port of it is published, so the
# check runs inside the caddy container. Like Discord linking it is a warning only.
check_admin() {
	grep -q '^ADMIN_GOOGLE_CLIENT_ID=.' "$APP_DIR/.env" 2>/dev/null || return 0
	local origin answer
	origin="$(grep -E '^ADMIN_ORIGIN=' "$APP_DIR/.env" 2>/dev/null | tail -1 | cut -d= -f2- || true)"
	answer="$(compose exec -T caddy wget -q -T 5 -O - --header "Origin: $origin" --header "Content-Type: application/json" \
		--post-data '{}' http://127.0.0.1:8081/api/admin/nonce 2>&1 || true)"
	if grep -q '"nonce"' <<<"$answer"; then
		log "admin page: on"
	else
		log "WARNING: the admin page is configured in .env but does not answer: ${answer:0:200} (see the server log's admin page line)"
	fi
}
