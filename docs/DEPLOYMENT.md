# Deployment (G11): VPS `computerscience`

How the Web build and the game server run on the self-hosted VPS, and how to update, roll back, back up and go
public. Files: `deploy/`. Local network development stays in [NETWORK_DEV.md](NETWORK_DEV.md).

## 1. What runs where

```
MacBook (build)                         VPS computerscience (Ubuntu 24.04, 4 GB, Docker Compose)
  Godot 4.7.2 export                      ~/apps/uiters/
   "Web Hosted"   -> web/                   current -> releases/<ver>/{web,server,deploy,VERSION}
   "Linux Server" -> server/                data/uiters.db          (SQLite accounts, uid 1000)
  brotli + gzip precompress                 backups/*.db.zst        (daily 03:00 + before every deploy)
  rsync over ssh (host "vps") ───────────►  .env                    (chmod 600: COMPOSE_PROFILES, TUNNEL_TOKEN)

stack "uiters" (deploy/compose.yaml)
  caddy  127.0.0.1:8080 ─┬─ /        static Web build (br/gzip precompressed, Cache-Control: no-cache + ETag)
                         ├─ /ws      reverse proxy -> server:9080 (WebSocket)
                         └─ /healthz
  server  debian:bookworm-slim + exported dedicated server (release template) + godot-sqlite, read-only rootfs
  cloudflared (profile "public", off until go-public) -> http://caddy:80
```

- **Client → server address.** The "Web Hosted" preset adds the custom feature `hosted`; `project.godot` sets
  `uiters/network/server_url.hosted="same-origin"`, which `NetConfig` turns into `wss://<page host>/ws` (or `ws://` on an
  http page). `?server=` in the page URL still wins. The plain "Web" preset is unchanged for local development.
- **Server main scene.** The "Linux Server" preset exports in dedicated-server mode; `run/main_scene.dedicated_server`
  makes `scenes/net/server_main.tscn` the main scene and `run/flush_stdout_on_print.dedicated_server` keeps
  `docker logs` live. `--dev-login` is ignored in this release build.
- **Nothing is published beyond 127.0.0.1:8080.** Cockpit (9090), Portainer (tailnet 443), Tailscale serve, SSH and
  UFW are not touched. Public traffic only arrives through the Cloudflare Tunnel (outbound connection).
- **Limits:** server 1.5 CPU / 768 MB, caddy 0.5 / 128 MB, cloudflared 0.5 / 128 MB. Measured idle: server ≈ 49 MB,
  caddy ≈ 10 MB. `restart: unless-stopped`; health checks on both. Logs use the daemon default (`local`, 10 MB × 3).

## 2. One-time setup (done 2026-11-24)

- Mac: Godot 4.7.2 at `~/Downloads/Godot.app`; export templates 4.7.2 with `web_*` and `linux_*.x86_64`
  (official `Godot_v4.7.2-stable_export_templates.tpz`, SHA-512 checked). `brotli` (Homebrew) is optional.
- `~/.ssh/config` host `vps` with key login as `quynhdev` (docker group, no sudo needed).
- VPS: `~/apps/uiters` is created by the first deploy; the first deploy also adds the backup line to the user crontab.

## 3. Everyday commands (from the repository root on the Mac)

| Task | Command |
|---|---|
| Update (export, upload, activate, auto-rollback) | `deploy/deploy.sh` (clean tree; `--allow-dirty` to ship uncommitted work, version gets `-dirty`) |
| Status, resources, releases, backups | `deploy/ctl.sh status` |
| Roll back code to the previous release | `deploy/ctl.sh rollback` (or `deploy/ctl.sh rollback <version>`) |
| Backup the database now | `deploy/ctl.sh backup` |
| Restore the database | `deploy/ctl.sh restore uiters-<timestamp>-<label>.db.zst` (safety backup first) |
| Follow logs | `deploy/ctl.sh logs` or `deploy/ctl.sh logs server` |
| Open staging in a browser | `deploy/ctl.sh tunnel`, then <http://localhost:8060> |

What `deploy.sh` does: checks Godot 4.7.2 → exports both presets into `builds/release/<ver>/` → precompresses
`.wasm/.pck/.js/.html` → copies `deploy/compose.yaml`, `Caddyfile` and `remote/*.sh` into the release → makes a
hard-linked copy of the live release on the VPS and rsyncs over it (only changed files travel) → runs
`remote/activate.sh`: DB backup, switch `current`, `docker compose up -d --force-recreate`, then a health check
(both containers healthy, `/healthz`, `index.html`, served `VERSION` equals the new version, WebSocket 101 on `/ws`).
If the check fails it switches back to the previous release and exits non-zero. It keeps the newest 5 releases and 20
database backups. A full run takes about 1.5 minutes; players are disconnected for a few seconds.

A rollback changes code only; the database stays. If a release changed the database in a way the old code cannot
read, restore the `pre-<version>` backup taken by that deploy.

## 4. Portainer and Cockpit

- Portainer (tailnet: `https://computerscience.tail4d737c.ts.net`) shows the stack `uiters` as a *limited* stack
  (created outside Portainer): containers, logs, stats, restart and console work; edit and redeploy go through
  `deploy/deploy.sh` so that releases, backups and rollback stay consistent.
- Cockpit (`https://computerscience.tail4d737c.ts.net:8443`) shows host CPU, memory, disk and the Docker service.

## 5. Go public (Cloudflare Tunnel)

**Current setup (2026-11-24).** Domain `vinci-048.tech` (registrar Namify/get.tech) uses Cloudflare nameservers
`brian.ns.cloudflare.com` / `tori.ns.cloudflare.com`; the two `google-site-verification` TXT records were
copied into the Cloudflare zone; the dead root A record (`35.197.138.227`) and `www` were removed on request. Remotely managed tunnel `uiters-vps`
routes `uiters.vinci-048.tech` → `http://caddy:80` (anything else → 404); DNS `uiters` is a proxied CNAME to
the tunnel. The token is only in `~/apps/uiters/.env` on the VPS.

**Edge cache.** Cache rule "uiters: cache Godot web build files at the edge" caches `.wasm/.pck/.js/.png` of
`uiters.vinci-048.tech` for 30 days at Cloudflare (browsers still revalidate: origin `no-cache` + strong ETag → 304
from the edge); `index.html` and `/ws` are not cached. Because file names do not change between releases, `activate.sh`
and `rollback.sh` purge the zone cache after a healthy switch, using `CF_ZONE_ID` and `CF_PURGE_TOKEN` (API token
`uiters-vps-cache-purge`: Zone → Cache Purge on `vinci-048.tech` only) from `.env`. Without them the purge is skipped
with a log line. Other zone settings: Always Use HTTPS on.

The steps below are how it was done, for a rebuild.


Needs: a domain on Cloudflare and the project owner's approval after staging.

1. Cloudflare dashboard → Zero Trust → Networks → Tunnels → create a tunnel (connector: Docker). Copy its token.
   Public hostname: `<sub>.<domain>` → service `HTTP` `caddy:80`.
2. On the VPS, in `~/apps/uiters/.env` (chmod 600, never in git):
   `COMPOSE_PROFILES=public` and `TUNNEL_TOKEN=<token>`. Then
   `ssh vps 'bash apps/uiters/current/deploy/remote/activate.sh $(basename $(readlink apps/uiters/current))'`
   (re-activates the live release with the tunnel service).
3. Google Cloud Console → the OAuth client in `uiters/auth/google_client_id` → add `https://<sub>.<domain>` to
   *Authorized JavaScript origins*. While the OAuth app is in *Testing*, only listed test users can sign in.
4. Check `https://<sub>.<domain>`: title screen, "Đã kết nối máy chủ", Google sign-in, two tabs in one room.

To go private again: remove `COMPOSE_PROFILES=public` from `.env` and re-activate (step 2).

## 6. Checks done on staging (2026-11-24)

- Containers healthy; `index.wasm` served as `application/wasm` with `Content-Encoding: br` (39.5 MB → 6.9 MB;
  gzip 10.1 MB for clients without brotli); a repeat request answers 304.
- Browser (Chromium, through the SSH tunnel): title screen without console errors, client connects through `/ws`,
  login screen shows Google's button only (no dev field: release server). First load ≈ 10.4 MB, wasm ≈ 1.9 s.
- Manual rollback and roll-forward; a deliberately broken release was rolled back automatically.
- Backup is a consistent SQLite copy (`PRAGMA integrity_check` = ok); restore round-trip worked.
- Cockpit, Portainer (local and tailnet), SSH and Tailscale answered after every deploy; port 8080 is closed on the LAN.

Not checked yet: Google sign-in, rooms and chat between two tabs (needs a UIT test account), frame rate on a visible
browser window, public access through the tunnel.

## 7. Known limits

- No client/server version check: a tab left open across a deploy keeps the old client until reloaded.
- The VPS is a laptop on home Wi-Fi: uptime depends on power and Wi-Fi (lid close is ignored, it runs on AC).
- Backups live on the same disk. Copy them off the machine from time to time:
  `rsync -a vps:apps/uiters/backups/ ~/Backups/uiters/`.

## 8. Build in CI, deploy with one button (2026-11-25; not switched on yet)

Two workflows share `deploy/build_release.sh` with `deploy/deploy.sh`, so CI and the Mac build the same release.

- **`.github/workflows/build.yml` ("Build release"):** on every push to `main` (and by hand). Downloads the pinned
  editor and the 4.7.2 export templates (SHA-512 checked, cached), exports both presets, precompresses, and uploads one
  artifact, `uiters-release` (a tar, kept 14 days). It never touches the VPS: a merge that breaks the export shows up
  here.
- **`.github/workflows/deploy.yml` ("Deploy to the VPS"):** only by hand (Actions → Deploy to the VPS → Run workflow)
  or when a `v*` tag is pushed. Never after a merge on its own: a deploy disconnects every player for a few seconds.
  It takes the artifact of the newest successful build of that commit (or of the run given as `build_run_id`), makes a
  hard-linked copy of the live release, rsyncs over it and runs `deploy/remote/activate.sh`, exactly like the second
  half of `deploy.sh`: database backup, switch, health check, automatic rollback.
- **Where it runs:** on a self-hosted runner on the VPS itself, label `uiters-vps`. The VPS is not reachable from the
  Internet over SSH, and this way GitHub holds no SSH key: the runner connects out to GitHub. Workflows that run on it
  are started only by the owner (no `pull_request` trigger); keep it that way, the runner's user is in the `docker`
  group.

One-time setup, by the owner:

1. GitHub → repository → Settings → Actions → Runners → New self-hosted runner (Linux x64). Run the shown commands on
   the VPS as `quynhdev`, add the label `uiters-vps` when `config.sh` asks, then `sudo ./svc.sh install quynhdev` and
   `sudo ./svc.sh start` (or run `./run.sh` in tmux without sudo).
2. Settings → Environments → New environment `staging`. On a paid plan, add yourself as a required reviewer so
   every deploy waits for a click; on the free plan a private repository cannot require reviewers, and the manual
   start is the only gate.
3. The VPS needs `rsync`, `python3`, `curl` and `tar` (all used by the scripts already there).
4. First run: start "Build release" on `main`, then "Deploy to the VPS" on `main`. Check `deploy/ctl.sh status`.

`deploy/deploy.sh` from the Mac keeps working and stays the fallback. Not tested yet: both workflows on GitHub (the
build script was run on the Mac only), the Linux export in CI, the self-hosted runner.
