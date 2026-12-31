# Deployment (G11): VPS `computerscience`

How the Web build and the game server run on the self-hosted VPS, and how to update, roll back, back up and go
public. Files: `deploy/`. Local network development stays in [NETWORK_DEV.md](NETWORK_DEV.md).

## 1. What runs where

```
MacBook (build)                         VPS computerscience (Ubuntu 24.04, 4 GB, Docker Compose)
  Godot 4.7.2 export                      ~/apps/uiters/
   "Web Hosted"   -> web/                   current -> releases/<ver>/{web,admin,server,deploy,VERSION}
   "Linux Server" -> server/                data/uiters.db          (SQLite accounts, uid 1000; data/ chmod 700)
  brotli + gzip precompress                 backups/*.db.zst        (daily 03:00 + before every deploy; chmod 700/600)
  rsync over ssh (host "vps") ───────────►  .env                    (chmod 600: COMPOSE_PROFILES, TUNNEL_TOKEN, CF_*, DISCORD_*, ADMIN_*)
                                            data/status.json, data/maintenance.json  (the deploy's notice, §3)
                                            data/open_rooms.json  (open private rooms, opened again after a restart)
                                            data/position_holds.json  (where players stood, for a day; not backed up)
                                            data/measure/<day>.jsonl  (anonymous visits, PD-122; deleted after 90 days, not backed up)

stack "uiters" (deploy/compose.yaml)
  caddy  127.0.0.1:8080 ─┬─ /        static Web build (br/gzip precompressed; no-cache + ETag, release files immutable)
                         ├─ /ws      reverse proxy -> server:9080 (WebSocket; a foreign Origin gets 403)
                         ├─ /api/auth/discord/{start,callback} -> server:9081 (HTTP, Discord linking, PD-105)
                         ├─ /healthz        "ok" from Caddy itself
                         └─ /healthz/game   -> server:9081 /internal/health ({"discord":"on","http":"ok"}; 502 without the server)
  caddy  :8081 (not published) ─┬─ /  the admin page    └─ /api/admin/* -> server:9083 (PD-125, §11)
  server  debian:bookworm-slim + exported dedicated server (release template) + godot-sqlite, read-only rootfs
  cloudflared (profile "public", off until go-public) -> http://caddy:80, and http://caddy:8081 for the admin host
  networks: frontend = cloudflared + caddy, backend = caddy + server (the tunnel cannot reach the server directly)
```

- **Client → server address.** The "Web Hosted" preset adds the custom feature `hosted`; `project.godot` sets
  `uiters/network/server_url.hosted="same-origin"`, which `NetConfig` turns into `wss://<page host>/ws` (or `ws://` on an
  http page). `?server=` in the page URL has no effect in this export. The plain "Web" preset is unchanged for local
  development.
- **Server main scene.** The "Linux Server" preset exports in dedicated-server mode; `run/main_scene.dedicated_server`
  makes `scenes/net/server_main.tscn` the main scene and `run/flush_stdout_on_print.dedicated_server` keeps
  `docker logs` live. `--dev-login` is ignored in this release build. For a demo day, add `"--class-demo"` to the end of
  the `server` command in `compose.yaml` (every classroom lesson asks the demo set) and take it out afterwards.
- **Nothing is published beyond 127.0.0.1:8080.** Cockpit (9090), Portainer (tailnet 443), Tailscale serve, SSH and
  UFW are not touched. Public traffic only arrives through the Cloudflare Tunnel (outbound connection).
- **Container hardening (SEC-L8).** No container runs as root: server and caddy as UID 1000, cloudflared as its image's
  `nonroot` (65532). All three have a read-only root filesystem, `cap_drop: [ALL]` and `no-new-privileges`. Caddy still
  listens on :80 inside its container (the tunnel's ingress is `http://caddy:80`): the namespaced sysctl
  `net.ipv4.ip_unprivileged_port_start: 0` lets it bind without a capability. With `admin off` and `auto_https off` it
  keeps nothing, so `/data` and `/config` are tmpfs (owned by 1000) instead of volumes. Both networks are ordinary
  bridges with internet access: the server calls Google and Discord.
- **WebSocket origin.** Caddy answers 403 to an upgrade on `/ws` whose `Origin` header is neither
  `https://<Host>` nor `http://<Host>` (Host as sent, with its port: `localhost:8060` on the staging tunnel). A request
  without `Origin` passes: the Android app and the health check send none.
- **Limits:** server 1.5 CPU / 768 MB / 512 processes, caddy and cloudflared 0.5 / 128 MB / 256 processes each
  (`deploy.resources.limits.pids`). Measured idle: server ≈ 49 MB,
  caddy ≈ 10 MB. `restart: unless-stopped`; health checks on both. Logs: `compose.yaml` sets the `local` driver with
  10 MB × 3 for every container (`x-logging`), whatever the daemon default; the privacy page promises at most 30 MB.
- **Images are pinned by digest** (`<tag>@sha256:<index digest>`; the tag is for readers). A digest changes only by a
  merged pull request: Dependabot (`.github/dependabot.yml`, every Monday) opens one when an image of `compose.yaml` has a
  new digest or tag, and CI runs on it like on any other. Merging changes nothing live until the next deploy. Debian's
  `bookworm-slim` image lags its security updates: on 2026-12-12 the newest one (the pinned digest) still had 16 HIGH
  CVEs with fixed packages in Debian (glibc, util-linux, PAM), so the server image takes them only when Debian
  publishes a new image.
- **Client IP.** Caddy's `{client_ip}` (access log, `X-Real-IP` for the Discord callback) is `Cf-Connecting-Ip`, which
  Cloudflare overwrites on every request, read only from a private-range peer (the cloudflared container) in strict
  mode. `X-Forwarded-For`, whose left-most value a visitor can set, is not read. Without the header (staging over the
  SSH tunnel) it is the peer address.
- **Response headers of the static site:** `Cache-Control: no-cache`, except the release files `index.<version>.wasm`,
  `.pck` and `.js…` (§3), which never change under their name: `public, max-age=31536000, immutable` (PERF-06, so a
  reload reads them from the browser's disk cache); `X-Content-Type-Options: nosniff`,
  `Referrer-Policy: strict-origin-when-cross-origin`, `Content-Security-Policy: frame-ancestors 'none'`,
  `X-Frame-Options: DENY`, `Strict-Transport-Security: max-age=31536000` (browsers ignore it on plain-HTTP staging),
  `Permissions-Policy: camera=(), microphone=(), geolocation=(), payment=()` (the game uses fullscreen, the clipboard,
  vibration and gamepads, which stay allowed) and `Cross-Origin-Opener-Policy: same-origin-allow-popups` (Google sign-in
  runs in popup mode). The CSP is only `frame-ancestors`: a full policy needs `'unsafe-eval'` for Godot's
  `JavaScriptBridge.eval` and Google sign-in's hosts, and must be trialled as `Content-Security-Policy-Report-Only`
  first. No COEP: the Web export has threads off. The Discord callback sets its own headers in the game server.
- **Files on the VPS (SEC-L6).** `deploy/remote/common.sh`, sourced by every remote script, sets `umask 077`, so the
  backups, a restore's unpacked copy and the lock are readable by `quynhdev` only. `activate.sh` makes `backups/` and
  `data/` mode 700 on every deploy; `data/` only when it belongs to UID 1000, the server container's user (`quynhdev`
  must be that UID, or the server could not write the database; otherwise it logs a warning and leaves `data/` as it is).
  A backup that fails (copy, `PRAGMA integrity_check` or zstd) leaves no uncompressed copy behind. Backups are not
  encrypted.

### Supply chain (SEC-L10)

- **Python tools.** `tools/requirements-dev.in` holds the ranges, edited by hand; `tools/requirements-dev.txt` is generated
  from it with every version pinned and the SHA-256 of every wheel and sdist, and CI installs it with
  `pip install --require-hashes`. After changing the `.in` (or to take newer versions), regenerate the lock and commit
  both:

  ```bash
  uv pip compile --generate-hashes --universal --python-version 3.11 tools/requirements-dev.in -o tools/requirements-dev.txt
  ```

  `--universal` keeps one file for macOS, Linux and Windows, from Python 3.11 (CI) up.
- **godot-sqlite binaries.** `tools/godot_sqlite_bin.sha256` lists the SHA-256 of every file under
  `game/addons/godot-sqlite/bin` (v4.9, with the upstream release link); `tools/validate_repo.py` fails when one differs,
  is missing or is not listed. When updating the addon, take the files from the upstream release and replace the hash
  lines (the command is in the file's header).
- **No local override in a release.** `deploy.sh` refuses to deploy while `game/override.cfg` exists: git ignores it, so
  the uncommitted-work check does not see it, but Godot applies it over the project settings in the export. With
  `--skip-ci` it goes on and the release name ends in `-dirty`.

### Build from CI

`deploy/build.sh <stage_dir> <version>` is the build half of `deploy.sh`: the "Web Hosted" export (precompressed), the
"Linux Server" export and `VERSION`. It first runs `tools/music_rights.py` (Python 3) and stops if a piano song's rights
are not verified ([PIANO.md](PIANO.md) §3). `deploy.sh` calls it before uploading. The **Release build** workflow
(`.github/workflows/build.yml`) runs the same script for every `v*` tag (or by hand from the Actions tab) and keeps the result as the artifact
`uiters-<version>` for 3 days; it downloads the Godot editor and export templates and checks their SHA-512 on every run
(no `actions/cache`, so no cache entry can stand in for them). On a pull request CI (`godot-tests`) exports both packs, so an export problem shows up before the merge.
CI's `web-export` job (`.github/workflows/ci.yml`) runs `deploy/build.sh` too, beside the tests: on each push to
`main`, and on a pull request that can change the build. It keeps the result as the artifact `release` for 3 days (it
may exist for a commit whose tests failed: only the `ci` check says that a commit passed),
without `.br` files (`UITERS_NO_BROTLI=1`: CI's builds are never deployed). `deploy/build.sh` runs brotli on each file in
its own process, then `deploy/web_size.py`: it writes the compressed sizes into `index.html` for the loading screen and
stops a release whose first load is over `BUDGET` (§6; CI's builds are held to the gzip number). Deploying is still `deploy/deploy.sh` from the Mac.

## 2. One-time setup

- Mac: Godot 4.7.2 at `~/Downloads/Godot.app`; export templates 4.7.2 with `web_*` and `linux_*.x86_64`
  (official `Godot_v4.7.2-stable_export_templates.tpz`, SHA-512 checked). `brotli` (Homebrew) is optional.
- `~/.ssh/config` host `vps` with key login as `quynhdev` (docker group, no sudo needed).
- A build with a newer `AccountStore.SCHEMA_VERSION` migrates the database in place on its first start (every row is
  kept). The deploy's own backup runs first; keep it until the new build is checked.
- VPS: `~/apps/uiters` is created by the first deploy; the first deploy also adds the backup line to the user crontab.

## 3. Everyday commands (from the repository root on the Mac)

| Task | Command |
|---|---|
| Update (export, upload, activate, auto-rollback) | `deploy/deploy.sh` on a commit of `main` that passed CI (an emergency: `--skip-ci "<why>"`) |
| Status, resources, releases, backups | `deploy/ctl.sh status` |
| Roll back code to the previous release | `deploy/ctl.sh rollback` (or `deploy/ctl.sh rollback <version>`, a release name as `deploy.sh` makes it: `<UTC timestamp>-<commit>[-dirty]`); a release that fails its health check gives way to the one that was live |
| Copy the backups to this Mac | `deploy/pull_backups.sh` (`--install`: every day at 12:00 by launchd; `--uninstall`) |
| Backup the database now | `deploy/ctl.sh backup` |
| Restore the database | `deploy/ctl.sh restore uiters-<timestamp>-<label>.db.zst` (safety backup first); only a plain file directly in `backups/` with that name is accepted, no other path |
| Follow logs | `deploy/ctl.sh logs` or `deploy/ctl.sh logs server` |
| Moderation (PD-084): reports, mutes, bans | `deploy/ctl.sh mod reports` · `mod find <name>` · `mod mute <account> <hours>` · `mod ban <account> <days> [harassment\|offensive\|spam\|cheating]` (the reason the player reads) · `mod done <report>` · `mod rename <account>` · `mod wipe-scores <account> [game]` (`unmute`, `unban`) · `mod discord-feed` (prints the weekly Discord leaderboard, PD-116) · `mod discord-status` (linked accounts, badges on and failing, last leaderboard week, open reports) |
| Open staging in a browser | `deploy/ctl.sh tunnel`, then <http://localhost:8060> (no Google sign-in: the release OAuth client allows only the public site, [NETWORK_DEV.md](NETWORK_DEV.md)) |

What `deploy.sh` does: refuses a commit that is not in `origin/main` or has not passed CI (`deploy/ci_gate.sh`:
the newest GitHub Actions `ci` check a success, or both `mac/assets` and `mac/headless` from `tools/ci_local.sh`, read
with `gh`; only a `ci` check made by the GitHub Actions app counts, only statuses created by the repository's owner
count, and the newest of each context decides), uncommitted work and a `game/override.cfg` →
checks Godot 4.7.2 → tests the Discord patch note when `UITERS_PATCH_NOTES` is set (§10) → exports both presets into `builds/release/<ver>/` → renames the files the page loads to
`index.<ver>.wasm/.pck/.js…` and points `index.html` at them (`deploy/version_web.sh`, OPS-01), the campus sounds'
`index.<ver>.campus_audio.pck` among them, which the running game fetches by itself (PD-121) → precompresses
`.wasm/.pck/.js/.html` (with the privacy page `game/web/privacy.html`, the credits page `game/web/credits.html`, the
home-screen manifest `game/web/manifest.webmanifest` and its `icons/`) → copies `deploy/compose.yaml`, `Caddyfile` and `remote/*.sh` into the release, and writes its `CI` file (`passed: <commit>` or
`skipped: <why>`, shown by `deploy/ctl.sh status`) → makes a
hard-linked copy of the live release on the VPS and rsyncs over it (only changed files travel; `--fuzzy` sends a renamed
Web file as its difference from the live one) → runs `remote/activate.sh`: the players' notice (below), DB backup, switch `current`, `docker compose up -d --force-recreate --no-deps server`, and once the new server is healthy the same for `caddy`, which serves the new Web build (until then the old Caddy keeps serving the old one, so a client never meets an older server; cloudflared keeps running, so the tunnel is not cut; a last `up -d` starts only what is not running), then a health check
(both containers healthy, `/healthz`, `index.html`, served `VERSION` equals the new version, WebSocket 101 on `/ws`).
With `DISCORD_LINK_ENABLED=1` it then asks `/healthz/game` for the linking port (§9 "Health"); a wrong answer is a `WARNING`
in the log, never a failed deploy.
If `docker compose` or the check fails it starts the previous release again and exits non-zero
(`tests/test_deploy_activate.py`, Linux only). It keeps the newest 5 releases and 20
database backups. A full run takes about 1.5 minutes, plus the notice; players are disconnected for a few seconds (the health checks run every second while a container starts; the log line `outage: Ns` gives the time from stopping the server to the new one healthy) and the game reconnects by itself (NET-08).

**The players' notice (OPS-03).** The server writes `data/status.json` every 5 seconds (players online, matches and lessons
under way; `deploy/ctl.sh status` prints it). When it is recent and someone is online, `activate.sh` writes
`data/maintenance.json` (`{"at": <unix>, "text": …}`) and waits 65 seconds: within 5 seconds every player reads "Máy chủ
cập nhật sau 60 giây. …" (a toast and a chat line, over the announcement channel), and no new match or lesson starts
(a lobby stays open; a lesson's countdown waits). Then it waits for the matches and lessons under way to end, at most 5 more minutes, so their results are
saved, and goes on. The file is removed when `activate.sh` ends; a server started after its time ignores it. Without a
recent status (the server is down, or the live release is older than the notice) or with nobody online there is no wait.
`rollback.sh` gives no notice.

**Planned restarts (PD-128).** `common.sh` writes the time to `data/restart.txt` before a deploy, a rollback or a restore restarts the
server; the server reads and removes it at its start. Without it the start counts as unplanned and is posted to `#admin-log`: also after a
reboot of the VPS or a `docker compose restart` by hand.

**After a deploy a reload is enough (OPS-01).** `index.html` is revalidated on every load and names this release's files,
so a reloaded tab gets the new client whatever the browser or Cloudflare cached, even when the purge failed (logged as a
`WARNING` with Cloudflare's answer; the deploy still goes on).

A rollback changes code only; the database stays. If a release changed the database in a way the old code cannot
read, restore the `pre-<version>` backup taken by that deploy. After restoring an older database some players may have to
unlink and link Discord again to get their badges back: Discord replaced their stored tokens since that backup.

## 4. Portainer and Cockpit

- Portainer (HTTPS on the tailnet name of the SSH host `vps`) shows the stack `uiters` as a *limited* stack
  (created outside Portainer): containers, logs, stats, restart and console work; edit and redeploy go through
  `deploy/deploy.sh` so that releases, backups and rollback stay consistent.
- Cockpit (the same name, port 8443) shows host CPU, memory, disk and the Docker service.

## 5. Go public (Cloudflare Tunnel)

**Current setup.** Domain `vinci-048.tech` (registrar Namify/get.tech) uses Cloudflare nameservers
`brian.ns.cloudflare.com` / `tori.ns.cloudflare.com`; the two `google-site-verification` TXT records were
copied into the Cloudflare zone; the root name and `www` have no record. Remotely managed tunnel `uiters-vps`
routes `uiters.vinci-048.tech` → `http://caddy:80` and `admin.vinci-048.tech` → `http://caddy:8081` (§11; anything
else → 404); DNS `uiters` is a proxied CNAME to the tunnel. The token is only in `~/apps/uiters/.env` on the VPS.

**Edge cache.** Cache rule "uiters: cache Godot web build files at the edge" caches `.wasm/.pck/.js/.png` of
`uiters.vinci-048.tech` for 30 days at Cloudflare (browsers revalidate `index.html` and the unversioned files: origin
`no-cache` + strong ETag → 304 from the edge; the versioned release files they keep, `immutable`); `index.html` and `/ws` are not cached. The files `index.html` loads carry the release in their names (§3),
so the purge is no longer needed for players to get a new release; `activate.sh` and `rollback.sh` still purge the zone
cache after a healthy switch, to drop the old copies, using `CF_ZONE_ID` and `CF_PURGE_TOKEN` (API token
`uiters-vps-cache-purge`: Zone → Cache Purge on `vinci-048.tech` only) from `.env`. Without them the purge is skipped
with a log line. The token reaches `curl` on its standard input (`-H @-`), never on its command line, which `ps` shows. Other zone settings: Always Use HTTPS on.

The site is public at `https://uiters.vinci-048.tech`. The steps below rebuild this setup.

1. Cloudflare dashboard → Zero Trust → Networks → Tunnels → create a tunnel (connector: Docker). Copy its token.
   Public hostname: `<sub>.<domain>` → service `HTTP` `caddy:80`.
2. On the VPS, in `~/apps/uiters/.env` (chmod 600, never in git):
   `COMPOSE_PROFILES=public` and `TUNNEL_TOKEN=<token>`. Then
   `ssh vps 'bash apps/uiters/current/deploy/remote/activate.sh $(basename $(readlink apps/uiters/current))'`
   (re-activates the live release with the tunnel service).
3. Google Cloud Console → the release OAuth client in `uiters/auth/google_client_id` ("Uiters Web") → add `https://<sub>.<domain>` to
   *Authorized JavaScript origins*. Audience, Branding and the privacy page: [NETWORK_DEV.md](NETWORK_DEV.md).
4. Check `https://<sub>.<domain>`: title screen, "Đã kết nối máy chủ", Google sign-in, two tabs in one room.

To go private again: remove `COMPOSE_PROFILES=public` from `.env` and re-activate (step 2).

### Game entry during an outage (PD-117)

The hosted release includes automatic recovery for game download failures. Covering **first visits while the
VPS or tunnel is down** also requires publishing the separate Worker. The VPS deploy and rollback scripts
leave Cloudflare Workers untouched.

1. From the repository root, run `python deploy/build_outage.py`. This builds `builds/outage/worker.mjs`
   with both pictures embedded. It makes no network calls. Preview the layout by opening
   [outage.html](../game/web/outage.html). Run `python -m unittest discover -s tests -p test_web_outage.py -v`
   with Node.js 22+ on PATH to exercise the generated module against simulated origins.
2. After approval for a public release, use an authenticated Wrangler CLI for the zone. Check
   `wrangler deploy --dry-run --config deploy/wrangler.toml`, then publish with
   `wrangler deploy --config deploy/wrangler.toml`. Rebuild and republish when the dialogue, images or Worker
   change. Keep the existing Tunnel DNS record. The two [Worker routes](https://developers.cloudflare.com/workers/configuration/routing/routes/)
   match HTTPS `/` and `/index.html` on the game host. A `#match=…` fragment stays in the browser. Query strings
   bypass these exact routes, as do `/ws`, Discord callbacks, health checks and game files.
3. Check the two entry URLs while healthy. A GET should load the usual game. To test failures safely, use a
   staging host with the same routes and an origin returning 502. Expect HTTP 503, `Cache-Control: no-store`,
   and the maintenance message. On a phone, portrait should show only the rotate prompt. Turn to landscape
   to see the dialogue without a button. Restore the origin with a match link open. The page should reload
   automatically on the next successful check and keep the fragment. Separately, block the versioned JS,
   WASM or PCK in browser developer tools on a staging release. Keep it blocked through a check, verify the
   download failure message stays on screen and unblock it. The game should start without a manual reload.
4. To disable the fallback, remove the two Worker routes in Cloudflare and keep the tunnel. To restore an
   older screen, rebuild and publish the Worker from the previous approved revision.

The Worker waits up to 10 seconds for origin headers. A failed fetch or 5xx response triggers the dialogue,
except for Cloudflare challenges. The dialogue checks for recovery every 10 seconds after the previous
check finishes (12-second timeout). A client that cannot reach Cloudflare at all can still see the browser's
own error page. A running Web build with only the game server down uses the existing in-game connection screen.

## 6. Checks done

- Containers healthy; `index.wasm` served as `application/wasm` with `Content-Encoding: br` (39.5 MB → 6.9 MB;
  gzip 10.1 MB for clients without brotli); a repeat request answers 304.
- Browser (Chromium, through the SSH tunnel): title screen without console errors, client connects through `/ws`,
  login screen shows Google's button only (no dev field: release server).
- **First load** (`deploy/build.sh` on 2026-12-25; `deploy/web_size.py` prints it for every release):

  | File | Unpacked | brotli | gzip |
  |---|---|---|---|
  | `.wasm` (Godot's own template) | 39.5 MB | 6.90 MB | 10.05 MB |
  | `.pck` | 17.6 MB | 7.87 MB | 9.45 MB |
  | `.js` | 0.3 MB | 0.06 MB | 0.07 MB |
  | Together | 57.4 MB | **14.83 MB** | **19.57 MB** |
  | Budget | | 15.35 MB | 20.10 MB |
  | `.campus_audio.pck`, fetched while the game runs (PD-121) | 7.4 MB | sent as it is | sent as it is |

  Ogg music does not shrink on the way: 7.1 MB of it is in the second pack, and the opening song is 2.7 MB of the first.
  The product target of 12 MB is not met yet: PD-121 names what can move next. The Web presets
  export scripts as plain tokens (`script_export_mode=1`): compressed one by one (mode 2) they cost 0.9 MB more after brotli.
  Textures are lossless WebP at quality 100, method 3 (`textures/webp_compression/*` in `project.godot`; the pixels do not change, and
  method 6 would add about 95 s of CPU to a clean import). Godot
  does not re-import when these settings change: a machine whose `game/.godot/imported` is older than the settings ships about
  0.15 MB more until that folder is deleted once (the editor closed) and `godot --headless --path game --import` has run.
- Manual rollback and roll-forward; a deliberately broken release was rolled back automatically.
- Backup is a consistent SQLite copy (`PRAGMA integrity_check` = ok); restore round-trip worked.
- Cockpit, Portainer (local and tailnet), SSH and Tailscale answered after every deploy; port 8080 is closed on the LAN.

Public access through the tunnel works (`/VERSION` answers on the public hostname). Not checked yet: Google sign-in,
rooms and chat between two tabs on the public site, frame rate on a visible browser window.

## 7. Known limits

- A tab left open across a deploy keeps the old client. When the deploy raised `NetProtocol.VERSION` (PD-082) that
  tab is refused and told to reload; a deploy that changes no RPC leaves the old client running until reloaded. One
  reload gets the new client (§3).
- The VPS is a laptop on home Wi-Fi: uptime depends on power and Wi-Fi (lid close is ignored, it runs on AC).
- `deploy/ctl.sh mod` runs the server binary inside the running container as `-- --db /data/uiters.db --mod <command>`:
  the binary runs the command and quits before it listens. (An exported build ignores `--script`: run that way it
  started a second server that could not listen and never quit.) A ban stops the next login, mutes the player at
  once and disconnects a player who is online at the server's next ban check (`ModerationRules.BAN_CHECK_SECONDS`).
- Backups are made on the VPS's own disk. `deploy/pull_backups.sh --install`, done on the owner's Mac, copies them there
  every day at 12:00 (`~/Backups/uiters`, log `pull.log`; a Mac that takes over the deploys needs its own `--install`),
  checks the newest with `PRAGMA integrity_check` and, only if it passes, keeps the newest 20 there, as the privacy page
  promises. It needs the Mac awake once a day with Tailscale up. Nothing alerts when the nightly backup or the copy
  fails: look at the newest file's date in `~/Backups/uiters` and at `deploy/ctl.sh status` now and then.

## 8. Android

Both Android presets use a centered UIT emblem over a separate white layer for the adaptive launcher icon.
Regenerate the layers with `python game/web/opening/make_assets.py --android`.

### Debug APK (USB testing, without Google sign-in)

- **Export preset (`game/export_presets.cfg`, `[preset.4]` `"Android"`):** `arm64-v8a`, `INTERNET` permission, immersive
  landscape (`window/handheld/orientation=4`, `keep_screen_on.mobile=true`, `import_etc2_astc=true`), excluding `tests/*`,
  `scenes/tests/*`, and `addons/godot-sqlite/*`. Signing keys and passwords are never stored in `export_presets.cfg`;
  debug builds use the local Godot Editor debug keystore (`debug.keystore`).
- **Server URL:** `ws://127.0.0.1:9080`, for a local `--dev-login` server over USB. Without `--dev-login`, `LoginScreen`
  offers `"Xem thử trường (không lưu)"` offline exploration.
- **Local build & USB install (Windows):**
  ```powershell
  adb reverse tcp:9080 tcp:9080
  godot --headless --path game --editor --quit
  godot --headless --path game --export-debug "Android" ../builds/android/uiters_debug.apk
  adb install -r builds/android/uiters_debug.apk
  ```

### App with Google sign-in (PD-100)

`android/build.sh [debug|release]` unpacks Godot's Gradle template into `game/android/` (ignored by git), builds the
sign-in library and exports the preset `Android Hosted` to `builds/android/uiters_hosted_<type>.apk`. The app plays on
`wss://uiters.vinci-048.tech/ws`, so the site must run a server with the same `NetProtocol.VERSION`.

Before the build, which takes minutes, the script checks Godot's version, the JDK, the Android SDK and, for a release,
the keystore and its password; after it, it reads the APK's signature, version and SHA-256 back and writes them with
the commit and the protocol version to `<apk>.build`. The preset compresses the engine library
(`gradle_build/compress_native_libraries`): the APK is about 40 MB to download instead of 87, and takes about 25 MB
more on the phone once installed.

- **Once per machine:** JDK 17 (`brew install openjdk@17`; the script finds Homebrew's, or set `JAVA_HOME`), the
  Android SDK (`ANDROID_HOME`), the Godot 4.7.2 export templates, and both SDK paths in Godot's Editor Settings →
  Export → Android. Gradle fetches the SDK packages and libraries it needs. Set `GODOT` when `godot` is not on PATH.
- **Library versions:** `androidx.credentials` 1.6.0 and `googleid` 1.1.1; `googleid` 1.2 needs a newer Kotlin than
  Godot 4.7.2's template. `build.gradle` and `addons/uiters_signin/plugin.gd` must name the same versions.
- **Signing key (owner only, never in git):** create it once and keep a copy somewhere safe; losing it means no update
  can be installed over the old app. `keytool` asks for the password itself:

  ```bash
  keytool -genkeypair -v -keystore ~/uiters-release.keystore -alias uiters -keyalg RSA -keysize 4096 -validity 10000
  ```

  A release build reads `GODOT_ANDROID_KEYSTORE_RELEASE_PATH` (default `~/uiters-release.keystore`), `_USER` (the
  alias, default `uiters`) and `_PASSWORD`; without the last one the script asks for the password, which is neither
  shown nor kept.
- **OAuth client (owner only):** Google Auth Platform → Clients → create one of type Android with the package
  `com.uiters.simulator` and the SHA-1 that `keytool -list -v` prints for the key. "Uiters Android (release)" holds the
  SHA-1 of the owner's release key and "Uiters Android (debug)" that of the Godot debug keystore on the owner's Mac; a
  debug keystore on another machine, or a new release key, needs its own client. Without one Google's sheet closes by itself and the game says the
  sign-in failed. Google may take from minutes to a few hours to apply a new client.
- **Emulator:** an AVD with a Google Play system image signs in like a phone; add a Google account in the sheet the
  first time.
- **Before handing the app out:** on a real phone, sign in with a UIT and a non-UIT account, cancel once, close and
  reopen the app (no login screen), log out, sign in with another account.

### Releasing the APK

The app is handed out as an APK on the repository's GitHub Releases, not through Google Play. The newest one is always
`https://github.com/elnino282/uiters_simulator/releases/latest/download/uiters-simulator.apk`: an installed app that
is older than the server says "Game vừa có bản mới" and its button **Tải bản mới** opens that address
(`ConnectionWiring.ANDROID_UPDATE_URL`).

**When.** After every deploy that changes `NetProtocol.VERSION`: from then on the installed app cannot play until its
player installs a build of the new version. A deploy that keeps the version needs no release.

1. Raise `version/code` by one and set `version/name` (`x.y.z`) in both Android presets of `game/export_presets.cfg`;
   merge that into `main`. Android installs an APK over the app only when its `version/code` is not lower.
2. On `main` at the commit the site runs (or a later one with the same protocol version), with nothing changed
   locally:

   ```bash
   android/build.sh release
   ```

3. Try the APK (`adb install -r builds/android/uiters_hosted_release.apk`, the checklist above), then:

   ```bash
   android/publish.sh --dry-run
   android/publish.sh
   ```

   It creates the tag `android-v<version/name>` and the release with `uiters-simulator.apk` and its `.sha256`. It
   refuses an APK that is not the release build of the checked-out commit, a commit outside `origin/main`, a signing
   key other than the owner's (the app could not be installed over the old one and Google would refuse the sign-in),
   a protocol version the public site does not speak (`--skip-server-check` when the site is being deployed right
   after), and a version whose tag exists. Tags `android-v*` do not start the Release build workflow, which listens
   to `v*`.

Every release marked as the latest must carry `uiters-simulator.apk`, or **Tải bản mới** finds nothing.

Google Play would be a separate milestone: an AAB, Play App Signing (its SHA-1 also needs an OAuth client), the store's
data-safety form, and a Web page where an account can be deleted without the app.

## 9. Discord account linking (PD-105)

The game server answers Discord's redirect itself on port 9081 inside the stack (never published); Caddy routes only
`/api/auth/discord/start`, `/api/auth/discord/callback` and the health check `/healthz/game` there, sets `X-Real-IP`
(the visitor's address, §1 "Client IP") and drops `code`, `state` and `t` from its access log, as well as the `Location`
header of the answers (the redirect to Discord carries the state). Design and limits: [ARCHITECTURE.md](ARCHITECTURE.md)
§3 "Discord account linking", PD-105.

**Turn it on.** In `~/apps/uiters/.env` on the VPS (chmod 600, never in git; the names are in `deploy/.env.example`):

```
DISCORD_LINK_ENABLED=1
DISCORD_CLIENT_ID=1580716894455857164
DISCORD_CLIENT_SECRET=<from the Developer Portal, typed on the VPS only>
DISCORD_REDIRECT_URI=https://uiters.vinci-048.tech/api/auth/discord/callback
```

Then re-activate the live release (section 5, step 2). `docker logs uiters-server-1 | grep discord_link` shows
`discord_link: on, HTTP callback port 9081`, or `off (<reason>)` naming what is missing (never a value). The redirect must
match one listed in the Developer Portal → OAuth2 → Redirects exactly. To turn it off, set `DISCORD_LINK_ENABLED=` and
re-activate: the Settings row greys out and the game is otherwise unchanged.

**Huy hiệu Discord (PD-107).** Add a key made on the VPS (never copied anywhere else) and re-activate:

```
DISCORD_TOKEN_KEY=<the output of: openssl rand -base64 32>
```

The start line then says `roles: on`. Once, from the Mac: `node tools/discord/role_metadata.mjs` (dry-run), then
`--apply`, which registers the five values on the application the server signs players in with (`DISCORD_CLIENT_ID`,
UITERS SIMULATOR; the tool uses its bot token `DISCORD_LINK_BOT_TOKEN`, never Đậu Đậu's). In the Developer Portal →
that application → General Information set the Linked Roles Verification URL to `https://uiters.vinci-048.tech/` (the
player gets the badges by linking in the game). Add the application to the Discord server with no permissions, then Server
Settings → Roles → a role → Links → add the UITERS SIMULATOR requirement (steps: `tools/discord/README.md`). Changing or losing the key
turns every player's badges off (their stored tokens no longer open); they unlink and link again.

**Turn the badges off.** Without the key linking goes on, but the server can no longer clear what Discord holds: a player who
unlinks or deletes the account after that leaves the values and the grant on Discord. So, in this order:

1. `deploy/ctl.sh mod discord-status`: how many accounts have badges on.
2. While the key is still set, ask those players to press **Ngắt kết nối** (Cài đặt → Liên kết), until the count is 0.
3. Set `DISCORD_TOKEN_KEY=` and re-activate. Whoever linked in the meantime links again after the badges come back.

The same holds for `DISCORD_LINK_ENABLED=`. For a short pause leave the rows alone: they are kept, and the badges go on when
the same key is back.

**Check before going live.** A release build accepts only an `https://` redirect, so the staging tunnel
(`deploy/ctl.sh tunnel`, `http://localhost:8060`) cannot finish a link. Check the whole flow locally first
([NETWORK_DEV.md](NETWORK_DEV.md) §12), deploy with `DISCORD_LINK_ENABLED` empty, check the game as usual, then turn it on.

**Cloudflare.** The cache rule of section 5 matches only `.wasm/.pck/.js/.png`, Cloudflare does not cache a path without
an extension by default, and every callback answer is `Cache-Control: no-store`, so no extra rule is needed. Cloudflare
does not keep request logs on this plan.

**Rotate the secret** (it leaked, or someone left the Team): Developer Portal → the application → OAuth2 → Reset Secret;
put the new value in `.env` on the VPS; re-activate. Links already made and their badges stay; links in progress fail with
"Phiên liên kết đã hết hạn" and the player presses Thử lại. While the server has a wrong or old secret, Discord refuses the
badge updates: the server keeps every badge row, logs `ServerDiscordRoles: Discord refused the app's credentials` and tries
again after 60 minutes or a restart. Only a grant Discord calls revoked (`invalid_grant`: the player removed the app) ends a
player's badges. Do it quickly all the same: a player who unlinks meanwhile leaves the values on Discord. The other
secrets: §10 "Secrets".

**Health.** `curl https://uiters.vinci-048.tech/healthz/game` (Caddy passes it to `/internal/health` on 9081) answers
`{"discord":"on","http":"ok"}`: the game server is running, and linking is on. It is a 502 when the server or its HTTP
port is down, while `/healthz` stays `ok` because Caddy answers that one itself; an outside check must use
`/healthz/game` (PD-119) with GET: a HEAD request (`curl -I`) gets a 405 from a healthy server.
`"discord":"off"` means a missing setting, named in the start line. `activate.sh` checks it on every deploy (§3). Every
10 minutes the server logs a `discord_link_stats` line (started, linked, failed by reason, p95 time).

**Rollback.** `deploy/ctl.sh rollback` is safe: an older build ignores the `discord_links` and `discord_role_sync`
tables and the env vars (its Settings has no row); `activate.sh` backed the database up before the release. If an older
build deletes an account or unlinks, the next newer start removes the leftover link and badge rows. Badges stay on
Discord as last pushed until the newer build runs again.

## 10. Discord community server, patch notes (PD-106) and the server's own posts (PD-116)

The UITERS Discord server is set up with `tools/discord/setup.mjs` from `tools/discord/config.json`: a dry-run by
default, create-only and idempotent; it needs a bot token in `tools/discord/.env` on the Mac, never on the VPS. Bot
permissions, flags, manual steps and troubleshooting: [tools/discord/README.md](../tools/discord/README.md). How the
community is run day to day (owner and moderators): [COMMUNITY.md](COMMUNITY.md).

**Patch notes.** After `activate.sh` succeeds (live, health check passed, no rollback) `deploy/deploy.sh` runs
`tools/discord/patch_note.mjs` for a CI-passed deploy (not `--skip-ci`). The note says only what is new for players:
`UITERS_PATCH_NOTES=<file>` holds those Vietnamese bullets, and without it nothing is posted. With it, `deploy.sh` first
runs `patch_note.mjs --check` before the build (the text, the webhook, the ledger; nothing is sent) and stops when it
fails: fix the note, or unset the variable to deploy without one. `UITERS_PATCH_NOTES_NO_PING=1` posts the note without
mentioning anyone, for a second release on the same day. Pull request titles, numbers, the release and the commit are
never posted (the tool refuses notes that mention them). The webhook URL is `DISCORD_PATCH_WEBHOOK_URL` in
`tools/discord/.env` of the deploying checkout (a temporary worktree has none, so the check stops a deploy with notes
there). The note mentions the Game Updates role only and is then published to the servers that follow the channel
(`config.json` `patch_notes`; publishing uses `DISCORD_BOT_TOKEN` from the same `.env` and needs the bot's Manage
Messages permission in that channel; when it cannot publish, the note stays posted and a warning says to publish it by
hand). One note per commit SHA, and the same text only once (ledger `~/.config/uiters/discord_patch_notes.json`). A
failure at this point prints the tool's reason and `== patch note not confirmed: see the line above (the release is
live)`, and the deploy still succeeds. When the reason is `patch note result UNKNOWN` (a timeout), look in #changelog
before sending it again with `--resend`. `deploy/ctl.sh rollback` sends nothing.

**The server's own posts (PD-116).** The game server posts the week's leaderboard (from Monday 08:00 Vietnam time)
and, for the moderators, a notice of new in-game reports and a reminder while reports are open (after a start, then once a
day from 09:00) through two Discord webhooks. Each is optional and off until its URL is in `~/apps/uiters/.env` on the VPS;
the live server has both. To set one up:

1. In Discord, make one webhook in `#leaderboard` and one in the private `#admin-log` (channel → Edit Channel →
   Integrations → Webhooks → New Webhook; give it the Đậu Đậu name and avatar) and copy each URL. A webhook URL is a
   secret: paste it into the VPS file only.
2. Add `DISCORD_FEED_WEBHOOK_URL=<leaderboard URL>` and `DISCORD_MOD_WEBHOOK_URL=<admin-log URL>` to
   `~/apps/uiters/.env`, then activate the release again (`deploy/deploy.sh`, or `deploy/ctl.sh rollback <current
   release>` to restart with the new environment).
3. `deploy/ctl.sh logs server` shows `discord_feed: on (leaderboard on, reports on)`. `deploy/ctl.sh mod discord-feed`
   prints the leaderboard the server would post now, without sending it.

A week in which nobody played posts nothing. The notice of reports says how many and why, never who: read them with
`deploy/ctl.sh mod reports`. A post that fails is tried again after 10 minutes. When Discord answers 401 or 404 (the
webhook was deleted) that feed stops until a restart, and the log says which variable needs a new URL. `deploy/ctl.sh
mod discord-status` shows the last week done and the open reports, not whether a feed stopped.

**Secrets** (all of them, not only Discord's). No value belongs in git, chat or a log. "Re-activate" is section 5, step 2.

| Secret | Where it lives | How to rotate | What breaks meanwhile |
|---|---|---|---|
| `DISCORD_CLIENT_SECRET` (UITERS SIMULATOR) | VPS `~/apps/uiters/.env` | §9 "Rotate the secret" | New links fail and badge updates pause; links and badge rows stay |
| `DISCORD_TOKEN_KEY` | VPS `.env` only, never copied anywhere else | New `openssl rand -base64 32`, re-activate; only if it leaked | Every stored badge token: those players unlink and link again. Losing the VPS disk loses it too |
| `DISCORD_FEED_WEBHOOK_URL` (#leaderboard) | VPS `.env` | Delete the webhook in the channel's Integrations, make a new one, paste its URL, re-activate | The weekly leaderboard |
| `DISCORD_MOD_WEBHOOK_URL` (#admin-log) | VPS `.env` | The same | Report notices and reminders, server alerts; the reports stay in the database, the alerts on the admin page |
| `DISCORD_PATCH_WEBHOOK_URL` (#changelog) | Mac `tools/discord/.env` | The same, without re-activating | Patch notes: a deploy with notes stops at the check while the variable is empty. With the old URL still there the check passes (it tests the URL's form only), the release goes live and the note fails: send it by hand |
| `DISCORD_BOT_TOKEN` (Đậu Đậu) | Mac `tools/discord/.env` | Developer Portal → Đậu Đậu → Bot → Reset Token | `setup.mjs` and publishing patch notes; the game server does not use it |
| `DISCORD_LINK_BOT_TOKEN` (UITERS SIMULATOR) | Mac `tools/discord/.env` | Developer Portal → UITERS SIMULATOR → Bot → Reset Token | `role_metadata.mjs` only |
| `TUNNEL_TOKEN` (tunnel `uiters-vps`) | VPS `.env` | Rotation: not documented, ask the owner | All public access, to the game and the admin page: the tunnel is the only way in |
| `CF_PURGE_TOKEN` (`uiters-vps-cache-purge`, used with `CF_ZONE_ID`) | VPS `.env` | Rotation: not documented, ask the owner | The cache purge after a deploy or rollback, with a `WARNING` in the log; players still get the new release (§5) |
| Android release keystore and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` | The owner's machine (§8) | Not to be replaced: an app signed with another key cannot be installed over the old one (§8) | Android releases |
| `admin.key` and its `.p12` (admin page certificate) | The admin's own devices (§11) | §11 "Renewal" and "Lost device" | The admin page on that device |

When someone with Administrator or Manage Webhooks leaves: remove the role first, then replace the three webhooks, and
reset whatever else that person could read (a portal Team member the client secret and both tokens; a user of the VPS
everything in its `.env`).

## 11. Admin page (PD-125)

`https://admin.vinci-048.tech` → Cloudflare (a client certificate is required) → the tunnel → `caddy:8081` → the page
(`./current/admin`) and `/api/admin/*` → `server:9083`. Neither port is published on the VPS. There are two locks: Cloudflare
blocks every device without a certificate it issued, then the page's Google login lets in only the listed accounts. The game
does not depend on the page: questions and challenges already published keep working with it off.

Cloudflare Access would do the first lock with a login instead, but it asks for a payment method even on its free plan.

**Turn it on** (the owner; the order matters, so that the page is never public without the first lock):

1. Google Cloud console → Clients → Create client → Web application, name "Uiters Admin", authorised JavaScript origin
   `https://admin.vinci-048.tech`, no redirect URI. Copy the client ID (it is public; the client secret is not used).
2. Cloudflare → `vinci-048.tech` → Security → Security rules → Custom rules → Create rule → Edit expression, action **Block**:

   ```text
   (http.host eq "admin.vinci-048.tech" and (not cf.tls_client_auth.cert_verified or cf.tls_client_auth.cert_revoked))
   ```

   Keep the `http.host` part: without it the rule blocks the players too.
3. Speed → Settings → Protocol Optimization → **HTTP/3 off**. Chrome sends no client certificate over HTTP/3, so the rule
   blocks it even with the certificate installed. The switch is for the whole zone: the game's files are then served over HTTP/2.
4. Networking → Tunnels → `uiters-vps` → Routes → Add route → Published application: `admin.vinci-048.tech`, no path, service
   `http://caddy:8081`. Open the address: Cloudflare must answer "Sorry, you have been blocked". If anything else shows,
   remove the route and check step 2.
5. SSL/TLS → Client Certificates → Hosts → Edit: add `admin.vinci-048.tech`. Then make and install a certificate (below).
6. In `~/apps/uiters/.env` on the VPS: `ADMIN_GOOGLE_CLIENT_ID` and `ADMIN_ORIGIN=https://admin.vinci-048.tech`, with
   `ADMIN_GOOGLE_SUB_HASHES` empty. Re-activate (section 5, step 2; players are disconnected for a few seconds).
   The log says `admin page: on`.
7. Open the page, choose the certificate, press the Google button. The login is refused and shows your code. Put it in
   `ADMIN_GOOGLE_SUB_HASHES` and re-activate once more. (A code already known, for example from a local login, can go in at
   step 6 and saves this second restart.)

**Make and install a certificate** (macOS; the private key never leaves the Mac):

1. Create the key and the request:

   ```bash
   mkdir -p -m 700 ~/uiters-admin-cert && cd ~/uiters-admin-cert && umask 077 && /usr/bin/openssl req -new -newkey rsa:2048 -nodes -keyout admin.key -out admin.csr -subj '/CN=UITERS Admin'
   ```

2. Cloudflare → SSL/TLS → Client Certificates → Add Certificate → "Use my private key and CSR": paste `admin.csr`, validity
   1 year. Save the certificate it shows as `admin.pem` in the same folder, then Continue → Save.
3. Put both in the login keychain:

   ```bash
   security import ~/uiters-admin-cert/admin.key -k ~/Library/Keychains/login.keychain-db -T "/Applications/Google Chrome.app"
   security import ~/uiters-admin-cert/admin.pem -k ~/Library/Keychains/login.keychain-db
   ```

   Keychain Access calls it "not trusted", because macOS does not know Cloudflare's CA for this account. That is expected:
   leave its trust settings alone.
4. Quit Chrome completely (Cmd+Q), open the page, choose "UITERS Admin" and allow the use of the key with the Mac's password.

For another device, export both files as a `.p12` with a password (`openssl pkcs12 -export`) and install that there. Never
send or commit `admin.key` or the `.p12`.

**Check from a terminal:** without the certificate the answer is 403, with it 200.

```bash
curl -s -o /dev/null -w '%{http_code}\n' https://admin.vinci-048.tech/
curl -s -o /dev/null -w '%{http_code}\n' --cert ~/uiters-admin-cert/admin.pem --key ~/uiters-admin-cert/admin.key https://admin.vinci-048.tech/
```

**"Sorry, you have been blocked" with the certificate installed:** look at the request in Security → Analytics → Events. HTTP
version HTTP/3: step 3 was undone, or the browser still has the old DNS answer (wait 5 minutes, restart it). HTTP/2: the
browser sent no certificate; Chrome remembers a cancelled choice until it is restarted.

**Renewal.** The certificate in use ends on 2027-12-24. After that only the admin page is blocked; the game is not affected.
Make and install a new one (above): no deploy and no restart. **Lost device:** revoke its certificate on the same Cloudflare
page; the rule refuses revoked ones.

**Another admin:** a certificate of their own and a second code after a comma in `ADMIN_GOOGLE_SUB_HASHES`. There are no
roles: every admin can do everything. **Remove one:** revoke the certificate and remove the code, then re-activate, which
also ends every session.

**Turn it off:** empty `ADMIN_GOOGLE_CLIENT_ID` and re-activate; remove the tunnel route, and only then the rule of step 2.
`deploy/ctl.sh mod` does the moderation without the page and writes the same audit.

**Published content lives in the database**, so it is in the backups, and a restore brings back the questions and
challenges of that day. After the first publication an edit of `data/minigames/classroom/questions/*.json` or
`data/daily/daily_challenges.tres` no longer reaches the players until the page goes back to the packaged version. A
rollback to a release before schema 12 uses the packaged files; the revisions stay for the next newer release.

**Numbers and health (PD-128).** `data/health/` holds 30 days of the server's own samples and its grouped errors, `data/measure/` the anonymous visits; neither is in
the backups. A rollback to a release before schema 13 leaves `player_days` as it is; the days until the next newer release are missing. Alerts need
`DISCORD_MOD_WEBHOOK_URL` (§10); without it they are on the page only.

**Logs.** The `:8081` site has no access log, because its requests carry the page's session token: do not add `log` to that
site. After a deploy `check_admin` asks the API for a nonce from inside the caddy container; a wrong answer is a `WARNING`.

## 12. The game socket's second address (PD-126)

```
player ── wss://play.vinci-048.tech/ws ──► Cloudflare Pages Function (deploy/play/_worker.js)
                                             └─► https://uiters.vinci-048.tech/ws ─► tunnel ─► caddy ─► server
player ── wss://uiters.vinci-048.tech/ws ──► tunnel ─► caddy ─► server        (when it opened first, or the other does not open)
```

The Function carries the game socket only; the page, the downloads, sign-in and Discord stay on the site. It holds no
secret. `_routes.json` lets only `/ws` reach it, so other requests do not count against the free plan's 100,000 Function
requests a day; an open socket counts once, whatever it carries. `deploy.sh` and the rollback leave it untouched: publish
it again only when `deploy/play/` changes.

**Publish**, after approval, from the repository root with an authenticated Wrangler:

1. `python -m unittest tests.test_play_proxy -v`
2. `wrangler pages deploy deploy/play --project-name uiters-play-4 --branch main` (the first time it asks to create the
   project). Check `https://uiters-play-4.pages.dev/ws`: 426 for a plain request; a WebSocket opens and gets the server's
   answer.
3. Measure the project's addresses before giving it the name. Cloudflare gives each project two IPv4 and two IPv6
   addresses, and Viettel's route differs from one address to the next: `curl https://<project>.pages.dev/cdn-cgi/trace`
   from a Viettel line must say `colo=SIN` (the tunnel is there; `HKG` is a detour), and connecting to each address must
   lose nothing in the evening. A project that fails keeps its addresses: use one with another name. Do not time it with
   WebSocket pings, which Cloudflare answers itself; the close handshake and the game's own ping go to the server.
4. Once: the Pages project → Custom domains → `play.vinci-048.tech`, then make its CNAME in the zone **DNS only** (grey
   cloud). Proxied, the name gets the zone's own addresses and gains nothing.
5. Only then deploy a client that knows the address (`uiters/network/fast_url` in `project.godot`). Before the name
   exists such a client loses a moment on it and uses the site's `/ws`.

**Turn it off:** delete the CNAME `play`; clients use the site's `/ws` from their next connection. Open sockets stay until
they close, so to end those too, delete the Pages deployment. **Roll back the Function:** Pages project → Deployments →
the previous one → Rollback.

**Limits.** To the zone and to Caddy's log, every socket the Function hands over comes from Cloudflare's address, not the
player's. So the rate-limit rule for `/ws` (30 in 10 seconds) counts all players of this address together: when more
connect at the same moment (a class starting, a deploy) the rest get a 429 and go on by the site's address.
Cloudflare also answers the server's WebSocket pings (`NetServer.HEARTBEAT_INTERVAL`) in the player's place, so the
server notices a player whose network vanished only when Cloudflare gives that connection up, and the figure may stand in
the room until then. A login from elsewhere still takes the session over (NET-07). When Cloudflare updates its runtime it
may close long-lived sockets; the game picks the connection up (NET-08).

## 13. The Web build is closed to the public

The site answers every page and game file with a "tạm đóng" notice (HTTP 503). The Android app keeps working: the game
server, the tunnel and the second address (§12) still run.

The notice is the Cloudflare Worker `uiters-web-closed` ([closed_worker.mjs](../deploy/closed_worker.mjs)) on the route
`uiters.vinci-048.tech/*`. These routes have no Worker, so they still reach the tunnel: `/ws*`, `/api/*` (Discord linking),
`/healthz*`, `/privacy.html*` and `/credits.html*`.

- A Cloudflare custom rule, "web closed: refuse game sockets from browsers", blocks `/ws` on both addresses for a request with
  an `Origin`. The app sends none.
- `deploy/deploy.sh` still updates the server, which the app needs, and does not open the site: the Worker answers first.
- `android/publish.sh` reads the live release from the site's page, so it needs `--skip-server-check` while the site is
  closed. Compare the protocol versions by hand first.
- **Open again:** remove the route `uiters.vinci-048.tech/*` in Cloudflare (Workers Routes of the zone), then the five routes
  without a Worker, the Worker itself and the custom rule. Put the browser link back in the README, the GitHub repository
  page and `tools/discord/config.json`.
