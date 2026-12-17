# Discord community tools (Đậu Đậu)

Two command-line tools for the UITERS Discord server, both Node.js:

- `setup.mjs` completes the server from [`config.json`](config.json): categories, channels, forums and tags, roles,
  onboarding, AutoMod, the patch-note webhook, sample scheduled events and the bot's Đậu Đậu server profile.
- `patch_note.mjs` posts a Đậu Đậu patch note to the patch-notes channel (#changelog on the UITERS server) after `deploy/deploy.sh` has put a release live.

Decision and limits: [PD-106](../../docs/PATTERN_DECISIONS.md). Deploy wiring: [DEPLOYMENT.md](../../docs/DEPLOYMENT.md)
section 10.

## Safety rules

- **Dry-run by default.** Without a flag, `setup.mjs` sends GET requests only: its client refuses every write before it
  reaches the network (`lib/discord.mjs` `readOnly`), and a test checks that a dry-run makes no write call.
- **Create only.** It creates what is missing and nothing else. It never renames, moves, re-permissions or deletes
  anything (there is no delete call in the code). A change to something that exists, such as missing tags on an
  existing forum, a server setting or an existing AutoMod rule, is printed as `PROPOSE` for an admin to do by hand.
  The one exception is the bot's own seed messages: `--apply-messages` edits them when config changed (below).
- **Idempotent.** Each config item has a stable `key`. An item is matched by (1) an `id` pinned in config, (2) the ID
  saved by an earlier apply (`state/<server>.json`), (3) its name (case-insensitive) with the right type and category.
  One fit → `SKIP`; none → `CREATE`; a name with another type, in another category, or on several items → `CONFLICT`,
  and nothing that depends on it is created. Running it again after an apply changes nothing.
- **No admin powers.** Every role is created with no permission; the config validator refuses a role with permissions.
  The bot needs no Administrator (it warns if it has it). Roles are never given to members.
- **No punishment.** AutoMod rules block the message and alert #admin-log. No timeout, kick or ban.
- **Secrets.** The token comes from `.env` and is never printed; every log line, report and snapshot is redacted, and
  webhook tokens are dropped from snapshots. Errors show the HTTP status and Discord's message only.
- **Snapshot first.** Every write run saves `snapshots/<server>-<time>.json` (chmod 600) before its first change.

Log levels: `CREATE`, `UPDATE` (the bot's own message differs from config), `SKIP`, `CONFLICT`, `PROPOSE`, `WARNING`,
`ERROR`, `MANUAL` (a step only an admin can do), `DONE` (applied), `INFO`. The summary line counts them. Exit code 0: clean; 1: an error; 2: conflicts or proposals
to review.

## Install

Node.js 22 or newer. From the repository root:

```bash
cd tools/discord && npm ci
```

`npm ci` installs the one dependency, `@discordjs/rest` (the official discord.js REST client: it waits out 429 rate
limits and retries 5xx). The tests and `patch_note.mjs` need no package.

## Developer Portal and bot permissions

1. <https://discord.com/developers/applications> → New Application (or the existing UITERS app).
2. **Bot**: Reset Token and copy it into `tools/discord/.env` (below). No privileged intent is needed (the tool uses
   REST only: no Presence, Server Members or Message Content intent).
3. **OAuth2 → URL Generator**: scope `bot`, permissions integer **17593058479152** (`node setup.mjs --help` prints
   it). That is: View Channels, Send Messages, Embed Links, Manage Channels, Manage Server, Manage Roles, Manage
   Webhooks, Change Nickname, Create Events. Not Administrator.
4. Open the URL, add the bot to the UITERS server.
5. **Role order**: in Server Settings → Roles keep the bot's role above the roles it creates (new roles start at the
   bottom, so this holds unless someone moves them). Onboarding can hand out only roles below the bot.

What each part needs: roles and onboarding Manage Roles; channels Manage Channels; onboarding and AutoMod Manage
Server; the webhook Manage Webhooks; events Create Events; the nickname Change Nickname. A missing permission is an
`ERROR` for the items that need it; the rest still run. Two parts read or act in single channels and need a permission
there, given by hand as a channel permission (they are not in the invite integer): reading its own seed messages
needs Read Message History (members have it by default), and publishing a patch note needs Manage Messages in the
patch-notes channel.

## Configure

```bash
cp tools/discord/.env.example tools/discord/.env   # then fill in DISCORD_BOT_TOKEN and DISCORD_GUILD_ID
```

`.env`, `state/`, `snapshots/`, `reports/` and `.webhook-patch-notes` are git-ignored (`tools/discord/.gitignore`).

`config.json` is the desired state. Notes:

- **Bind an existing item** by adding its `"id"` (Developer Mode → right-click → Copy ID). Use this for a `CONFLICT`
  such as a channel that exists in another category.
- **Keep roles few.** A role earns its place only if it changes what someone can do or see, or is pinged. The UITERS
  server keeps nine in `config.json` plus the bot's own role. Cohort, faculty and interest roles were dropped
  (2026-12-12, owner); favourite minigames open their channels through onboarding instead of a role.
- **Unverified facts**: a role with `"verified": false` (and its `source`) is not created, and its onboarding option is
  left out, until you confirm it and set `"verified": true`.
- **Messages** (`messages`): `{#ch_key}` in a description becomes a clickable mention of that channel. Keep a
  message's `title` stable: with the state file gone, the title is how the tool recognises its own message.
- **Events** are samples with `"approved": false`. Review the name, day, time and voice channel, set `"approved": true`,
  then run with `--apply-events`.
- **AutoMod** keyword lists avoid short Vietnamese words (Discord documents no accent folding, so Vietnamese phrases
  are listed with and without accents). The English preset rule (`am_presets`) is off (`"create": false`).

## Run

```bash
node tools/discord/setup.mjs                     # dry-run: read the server, print the plan, change nothing
node tools/discord/setup.mjs --snapshot-only     # save a snapshot and stop
node tools/discord/setup.mjs --apply             # create missing roles, channels, messages, onboarding, AutoMod, webhook
node tools/discord/setup.mjs --apply-messages    # post or edit the bot's own seed messages in channels that exist
node tools/discord/setup.mjs --apply-branding    # bot nickname and avatar in this server only
node tools/discord/setup.mjs --apply-events      # approved scheduled events
```

Always read the dry-run first. Flags combine. After an apply, run the dry-run again: it should show only `SKIP`,
`PROPOSE` and `MANUAL` lines.

What `--apply` does:

- **Roles**: Management (Founder, Developer, Moderator, Beta Tester), Community (UIT Student, Alumni, Guest) and
  Notifications (Game Updates, Tournament Ping), all created without permissions, not mentionable. An admin gives the
  management roles their permissions by hand.
- **Channels**: the categories of `config.json`. On the UITERS server the existing categories, channels and roles are
  pinned by `id` ("📢 THÔNG TIN", #changelog as the patch-notes channel, Beta Tester as the tester role, …) or matched
  by name (the forums `bao-loi` and `gop-y`, which an admin made by hand), so only the missing ones are created. A
  channel that exists with another type is a CONFLICT (a text channel cannot become a forum). A new category (Welcome in a fresh
  server) is read-only for @everyone; "🔒 QUẢN TRỊ" and
  #playtest are private (@everyone cannot view; the management roles and the bot can). A private channel is not
  created inside an existing category that @everyone can see. Announcement channels become text channels without
  Community; forums are not created without it.
- **Messages**: welcome, rules and guide embeds, only in channels this tool created, once each. In a channel that
  already exists nothing is posted or changed without `--apply-messages`: that flag edits the bot's own message (found
  by the saved ID, else by its embed title among the bot's last 50 messages there) when its text differs from config,
  and posts one when the bot has none. A message of anyone else is never touched; a channel whose messages the bot
  cannot read is left alone with a `WARNING`.
- **Onboarding**: three questions (who you are, favourite minigames, notifications), all skippable, written
  **switched off**. If the server already has onboarding, nothing is written and `reports/onboarding-proposal.json`
  holds the proposal.
- **AutoMod**: spam, mention spam (6) and a scam keyword rule, each blocking and alerting #admin-log.
- **Webhook**: "Đậu Đậu" in the patch-notes channel (`ch_patch_notes`), with the avatar. Its URL is written to `tools/discord/.webhook-patch-notes`
  (chmod 600), never printed: move the line into `.env` on the deploy machine, then delete that file.

## Đậu Đậu branding

`--apply-branding` sets the bot's **server** nickname to "Đậu Đậu" and its server avatar to the mascot portrait
`game/assets/ui/login/ui_portrait_dau_dau_v01.png` (88×88, scaled ×6 to 528×528 by whole pixels, nearest-neighbour,
so the pixel art is unchanged). The bot's global name and avatar are not touched. The dry-run shows the current
nickname and what would change. Embeds use UIT blue `#0954d3` and the footer "UITERS SIMULATOR · Đậu Đậu";
`config.json` `branding.tone` describes the voice (Vietnamese, friendly, "mình"/"bạn").

## Patch notes

`deploy/deploy.sh` runs `patch_note.mjs` after `activate.sh` succeeded, which means the release is live and passed its
health check (a failed check or a rollback stops the deploy before this point). It runs only for a CI-passed deploy,
not for `--skip-ci`. Its failure prints a line and never changes the release.

- Content: what is new for players, written by the team in Vietnamese (a few short bullets) in a file passed as
  `UITERS_PATCH_NOTES=notes.md deploy/deploy.sh` (`--notes` by hand). The note is Đậu Đậu's greeting, **Có gì mới** and
  those bullets, with the footer "UITERS SIMULATOR · Đậu Đậu". Nothing about code is posted: no pull request titles or
  numbers, decision IDs, release name or commit, and notes that mention a `#123`, a `PD-123` or a commit hash are
  refused. Without notes nothing is posted (`SKIP`).
- The webhook is read from `tools/discord/.env` of the checkout that deploys: a temporary worktree has none, so copy
  the file there first or post by hand afterwards.
- Ping: `config.json` `patch_notes.ping_role` names the one role the note mentions (Game Updates, which members pick
  in onboarding); `allowed_mentions` lets through that role only. The role's `id` must be pinned in `config.json` or
  saved by an apply (`state/`, read when `DISCORD_GUILD_ID` is set); without it the note pings nobody and says so.
- Publish: with `patch_notes.publish` the note is then sent to the servers that follow the channel. This step uses
  `DISCORD_BOT_TOKEN` and needs Đậu Đậu to have Manage Messages in that channel (the message is the webhook's).
  Without the token or the permission the note stays posted, a `WARNING` says to publish it by hand, and the exit
  code is still 0.
- One note per commit: the ledger `~/.config/uiters/discord_patch_notes.json` (chmod 600; `$UITERS_PATCH_LEDGER` to
  move it) records each SHA after Discord accepted the message.
- Not configured (`DISCORD_PATCH_WEBHOOK_URL` empty): a warning, exit 0.

By hand:

```bash
node tools/discord/patch_note.mjs --version <release> --sha <commit> --notes notes.md --dry-run
```

## Huy hiệu Discord (Linked Roles, PD-107)

Members who link Discord in the game (Cài đặt → Liên kết; **Huy hiệu Discord** comes with the link and ends with **Ngắt kết nối**) let the game server write five values to
their UITERS role connection: `year` (school year 1–4), `graduated`, `drl`, `best_elo` (highest minigame Elo) and
`first_played` (account creation). `role_metadata.mjs` registers them (`lib/role_metadata.mjs`; the keys must match
`game/scripts/net/discord_rules.gd`) on the application the game server signs players in with: the VPS's
`DISCORD_CLIENT_ID`, "UITERS SIMULATOR". It is not the community bot Đậu Đậu (`DISCORD_BOT_TOKEN`), which is a separate
application: metadata on the wrong one makes Discord refuse the badge scope with `invalid_scope` when a player links. The tool reads that application's bot token, `DISCORD_LINK_BOT_TOKEN` in `.env` (Developer Portal → UITERS
SIMULATOR → Bot → Reset Token; the bot needs no permissions), and prints the application's name before it writes:

```bash
node tools/discord/role_metadata.mjs            # dry-run: reads the application's list, writes nothing
node tools/discord/role_metadata.mjs --apply    # writes the five records (Discord replaces the whole list)
```

Then, by hand (Discord has no public API for these):

1. Developer Portal → UITERS SIMULATOR → General Information → **Linked Roles Verification URL**:
   `https://uiters.vinci-048.tech/`.
2. Add UITERS SIMULATOR to the server with no permissions
   (`https://discord.com/oauth2/authorize?client_id=<DISCORD_CLIENT_ID>&scope=bot&permissions=0`): Discord lists only
   applications in the server as role requirements.
3. Server Settings → Roles → a role → **Links** → add a requirement → **UITERS SIMULATOR**, then the condition. The roles of group `linked` in `config.json` are set up this way: Uiter đã xác thực (`year` ≥ 1), Uiter
   năm 2+ / 3+ / năm 4 (`year` ≥ 2, 3, 4), Tân cử nhân (`graduated`), Cao thủ (`best_elo` ≥ 1300). Discord assigns
   them itself; nobody can add or remove them by hand.

## Backup and restore

`snapshots/` holds the server as it was before each write run (channels with permissions, roles, onboarding, AutoMod
rules, webhooks without tokens, events). The tool never restores or deletes anything: use a snapshot to see what
changed and undo by hand. `state/<server>.json` lists what this tool created (`created`) and the IDs it matched.

## Tests

```bash
cd tools/discord && npm test
```

`test/fake_discord.mjs` is an in-memory server. The suites cover the read-only dry-run, a full apply and a second run
that writes nothing, matching without the state file, conflicts, forum tags and onboarding left alone, the AutoMod
slot limit, missing permissions, a server without Community, a failure halfway and the resume, redaction of the token
and webhook token, the config checks, events and branding gates, the avatar upscale, the patch note (ledger,
failure, 429, the ping of one role, publishing and its failures), seed messages in existing channels (edit the
bot's own, never another author's, nothing on the second run, unreadable channels) and the role-connection metadata (limits, keys matching the game, dry-run, one write). CI runs them in
the `assets` job.

## Troubleshooting

| Message | Meaning, fix |
|---|---|
| `HTTP 401 code 0` / cannot read the server | Wrong token: reset it in the Developer Portal and update `.env` |
| `HTTP 403 code 50001 Missing Access` | The bot is not in the server, or `DISCORD_GUILD_ID` is another server |
| `HTTP 403 code 50013 Missing Permissions` | The bot role lacks a permission (see above) or sits below a role it must manage |
| `could not read automod (HTTP 403 …)` | Manage Server is missing; that section is left alone |
| `HTTP 400 code 30013` / `30005` | Discord's 500-channel or 250-role limit |
| `HTTP 400 code 350000` / `350001` | Onboarding requirements: 7 default channels, 5 where everyone can talk |
| `CONFLICT … exists under …` | Same name in another category: move it by hand, or pin its `id` |
| `stopped here (N change(s) applied and saved)` | Fix the cause and run the same command again: it resumes |
| `WARNING the server is not a Community server` | Enable Community (Administrator only), then run again |

## Manual steps (the run lists them as `MANUAL`)

- Enable Community, if it is off (needs Administrator).
- Rules Screening: Discord has no public API for it. Server Settings → Access → Server Rules: turn it on and add the
  rules of `config.json` `messages.msg_rules`, one per line. Paste them: a Vietnamese Telex input method rewrites
  typed ASCII such as "looking" into "lôking".
- Review onboarding in Server Settings → Onboarding and switch it on.
- Set the rules channel, community updates channel and system channel (printed as `PROPOSE`).
- Forums: add the status tags the dry-run proposes (ticked "only moderators can apply"), a default reaction and the
  post guidelines; the texts are in [docs/COMMUNITY.md](../../docs/COMMUNITY.md).
- Give Đậu Đậu Manage Messages in the patch-notes channel (channel settings → Permissions), so notes can be published.
- Give the management roles their permissions; keep the bot role above the roles it hands out. On the UITERS server:
  Founder Administrator; Developer Manage Server, Channels, Roles, Webhooks and View Audit Log; Moderator Manage
  Messages, Manage Threads, Timeout Members and View Audit Log (no kick or ban).
- Server icon and the Developer Portal app icon, if wanted.
