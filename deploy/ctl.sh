#!/usr/bin/env bash
# Operate the live stack from this Mac (G11). See docs/DEPLOYMENT.md.
#   deploy/ctl.sh status              what is live, players online, matches, health, resources, releases, backups
#   deploy/ctl.sh rollback [version]  previous release (or the given one); database is kept
#   deploy/ctl.sh backup              database backup now
#   deploy/ctl.sh restore <file>      database from backups/<file> (safety backup first)
#   deploy/ctl.sh logs [service]      last 100 lines and follow (server, caddy, cloudflared)
#   deploy/ctl.sh tunnel              open http://localhost:8060 -> staging (Ctrl-C to close)
#   deploy/ctl.sh mod <command>       moderation on the live database: reports, done, find, mute, unmute, ban, unban, rename,
#                                     discord-feed (prints the weekly leaderboard), discord-status
set -euo pipefail
HOST="${UITERS_HOST:-vps}"
R="apps/uiters/current/deploy/remote"
cmd="${1:-status}"; shift || true
args=""
[[ $# -gt 0 ]] && args="$(printf "%q " "$@")"

case "$cmd" in
	status | rollback | backup | restore)
		ssh "$HOST" "bash $R/$cmd.sh $args" ;;
	logs)
		ssh -t "$HOST" "source $R/common.sh && compose logs --tail 100 -f $args" ;;
	mod)
		# PD-084: the moderation CLI, run by the server binary beside the live server, on the same database.
		# The exported binary ignores --script, so the server's own --mod flag runs the command and quits.
		ssh "$HOST" "source $R/common.sh && compose exec -T server /app/uiters_server.x86_64 --headless -- --db /data/uiters.db --mod $args" ;;
	tunnel)
		if lsof -nP -iTCP:8060 -sTCP:LISTEN >/dev/null 2>&1; then
			echo "Port 8060 is already in use (a tunnel may already be open): try http://localhost:8060"; exit 1
		fi
		echo "Staging on http://localhost:8060 (Ctrl-C to close)"
		ssh -N -o ExitOnForwardFailure=yes -L 8060:127.0.0.1:8080 "$HOST" ;;
	*)
		sed -n '2,10p' "$0"; exit 1 ;;
esac
