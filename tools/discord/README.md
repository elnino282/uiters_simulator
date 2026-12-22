# Discord community tools (Đậu Đậu)

Three command-line tools for the UITERS Discord server, all Node.js:

- `setup.mjs` completes the server from [`config.json`](config.json): categories, channels, forums and tags, roles,
  onboarding, AutoMod, the patch-note webhook, sample scheduled events and the bot's Đậu Đậu server profile.
- `patch_note.mjs` posts a Đậu Đậu patch note to the patch-notes channel (#changelog on the UITERS server) after `deploy/deploy.sh` has put a release live.
- `role_metadata.mjs` registers the Linked Roles values (Huy hiệu Discord, below).

Decision and limits: [PD-106](../../docs/PATTERN_DECISIONS.md). Deploy wiring: [DEPLOYMENT.md](../../docs/DEPLOYMENT.md)
section 10.

## Safety rules

- **Dry-run by default.** Without a flag, `setup.mjs` sends GET requests only: its client refuses every write before it
  reaches the network (`lib/discord.mjs` `readOnly`), and a test checks that a dry-run makes no write call.
- **Create only.** It creates what is missing and nothing else. It never renames, moves, re-permissions or deletes
  anything (there is no delete call in the code). Where something that exists differs from `config.json`, the run prints
  a `PROPOSE` line for an admin to do by hand ("Drift report" below).
  The one exception is the bot's own seed messages: `--apply-messages` edits them when config changed (below).
- **Idempotent.** Each config item has a stable `key`. An item is matched by (1) an `id` pinned in config, (2) the ID
  saved by an earlier apply (`state/<server>.json`), (3) its name (case-insensitive) with the right type and category.
  One fit → `SKIP`; none → `CREATE`; a name with another type, in another category, or on several items → `CONFLICT`,
  and nothing that depends on it is created. Running it again after an apply changes nothing. A write is sent once: after
  a timeout or a 5xx the run stops with `unknown result`, and the next dry-run shows whether the change was made.
- **No admin powers.** Every role is created with no permission; the config validator refuses a role with permissions.
  The bot needs no Administrator (it warns if it has it). Roles are never given to members.
- **No punishment.** AutoMod rules alert #admin-log and, unless config has `"block": false`, block the message. No timeout,
  kick or ban.
- **Secrets.** The token comes from `.env` and is never printed; every log line, report and snapshot is redacted, and
  webhook tokens are dropped from snapshots. Errors show the HTTP status, Discord's message and the refused fields only.
- **Snapshot first.** Every write run saves `snapshots/<server>-<time>.json` (chmod 600) before its first change.

Log levels: `CREATE`, `UPDATE` (the bot's own message differs from config), `SKIP`, `CONFLICT`, `PROPOSE`, `WARNING`,
`ERROR`, `MANUAL` (a step only an admin can do, listed while the server still needs it), `DONE` (applied), `INFO`. The
summary line counts them. Exit code 0: clean, everything the drift report compares (below) was read and matches config;
1: an error; 2: conflicts or proposals to review, a part of the server that could not be read (a `WARNING` names it), or a
dry-run that planned a change.

## Install

Node.js 22 or newer. From the repository root:

```bash
cd tools/discord && npm ci
```

`npm ci` installs the one dependency, `@discordjs/rest` (the official discord.js REST client: it waits out 429 rate
limits; reads are retried after a 5xx, writes never). `patch_note.mjs` and the tests need no package; the tests of the
REST client are skipped without it.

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

Discord lets the bot set in a channel permission only the bits it holds itself, in the server or in the **parent
category**. So once a category denies @everyone a permission without allowing it to the bot, the bot can no longer write
that permission in the existing channels inside. An admin sets such permissions by hand, which has no such limit. Discord
does not say whether creating a channel there has the same limit: the `CREATE` line warns, and if Discord refuses
(`HTTP 403 code 50013`), an admin creates the channel by hand and pins its `id`.

## Configure

```bash
cp tools/discord/.env.example tools/discord/.env   # then fill in DISCORD_BOT_TOKEN and DISCORD_GUILD_ID
```

`.env`, `state/`, `snapshots/`, `reports/` and `.webhook-patch-notes` are git-ignored (`tools/discord/.gitignore`).

`config.json` is the desired state. Notes:

- **Bind an existing item** by adding its `"id"` (Developer Mode → right-click → Copy ID). Use this for a `CONFLICT`
  such as a channel that exists in another category. An item matched by name or saved ID only is a `PROPOSE` to pin it:
  after a rename in Discord the tool would otherwise create a second one.
- **Permissions** (`overwrites`): `target` is `@everyone`, `@bot` or a role key. A channel without its own list takes its
  category's; a channel with one must repeat what it keeps (#changelog adds Manage Messages for the bot). An overwrite on
  the bot's role counts as one on the bot. `"administrator": true` marks a management role that may hold Administrator.
- **Linked roles** (group `linked`) name their `condition`, the requirement an admin sets in the role's Links tab.
- **Accepted differences**: `"accepted": { "<what>": "why" }` on a role, category, channel, AutoMod rule or `onboarding`
  turns that difference into a `SKIP`, so a server that is as wanted exits 0. `lib/config.mjs` `ACCEPTABLE` lists what
  can be accepted; permissions cannot, change `config.json` instead.
- **Keep roles few.** A role earns its place only if it changes what someone can do or see, or is pinged. The UITERS
  server keeps 15 in `config.json` (four management, three community, six linked, two notification) plus the bot's own
  role. There are no cohort, faculty or interest roles (owner).
- **Unverified facts**: a role with `"verified": false` (and its `source`) is not created, and its onboarding option is
  left out, until you confirm it and set `"verified": true`.
- **Messages** (`messages`): `{#ch_key}` in a description becomes a clickable mention of that channel. Keep a
  message's `title` stable: with the state file gone, the title is how the tool recognises its own message.
- **Events** are samples with `"approved": false`. Review the name, day, time and voice channel, set `"approved": true`,
  then run with `--apply-events`.
- **AutoMod** keyword lists avoid short Vietnamese words (Discord documents no accent folding, so Vietnamese phrases
  are listed with and without accents). `"block": false` makes a rule that only alerts,
  to watch real matches before it blocks (`am_vietnamese`); `"create": false` keeps a rule off, and the dry-run then proposes
  a decision when the server has one that is on.

## Run

```bash
node tools/discord/setup.mjs                     # dry-run: read the server, print the plan, change nothing
node tools/discord/setup.mjs --snapshot-only     # save a snapshot and stop
node tools/discord/setup.mjs --apply             # create missing roles, channels, messages, onboarding, AutoMod, webhook
node tools/discord/setup.mjs --apply-messages    # post or edit the bot's own seed messages in channels that exist
node tools/discord/setup.mjs --apply-branding    # bot nickname and avatar in this server only
node tools/discord/setup.mjs --apply-events      # approved scheduled events
```

Always read the dry-run first. Flags combine. After an apply, run the dry-run again: no `CREATE` or `UPDATE` line should
be left for the parts you applied.

### Drift report

Every run compares what exists with `config.json` and prints one `PROPOSE` line per difference, with the place to change
it. Nothing of this is ever written:

- **Roles**: name, colour, "Display role members separately", Administrator on a management role that does not declare
  it, any moderation or management permission on @everyone, on the other roles of config and on roles that config does not
  know (on another bot's role only Administrator), and a linked role without a Links requirement.
- **Categories and channels**: name, topic (post guidelines of a forum), missing forum tags, a permission config declares
  that is missing, another role or member that is allowed what config denies @everyone, a moderation or management
  permission that config does not allow there, and a deny on @everyone that config does not declare.
- **AutoMod**: switched off, not blocking (or blocking when config only alerts), no alert to the configured channel, other actions, the mention limit and raid
  protection, missing keywords. Discord allows one spam, one preset and one mention rule: that rule is compared whatever
  its name (Discord's own "Block Mention Spam", for example).
- **Onboarding**: questions, answers, their roles and channels, and the default channels.
- The rules, community updates and system channels of `guild_proposals`.

Not compared: channels, webhooks and bots that config does not know, other channel permissions that config does not
declare (an ordinary permission allowed, a deny on a role or member, anything extra for Đậu Đậu, a moderation permission
of another bot's role), AutoMod exemptions, slowmode, and the server's verification level, 2FA and media filter.

What `--apply` does:

- **Roles**: Management (Founder, Developer, Moderator, Beta Tester), Community (UIT Student, Alumni, Guest) and
  Notifications (Game Updates, Tournament Ping), all created without permissions, not mentionable. An admin gives the
  management roles their permissions by hand.
- **Channels**: the categories of `config.json`. On the UITERS server the existing categories, channels and roles are
  all pinned by `id` ("📢 THÔNG TIN", #changelog as the patch-notes channel, Beta Tester as the tester role, …), so only
  what is missing is created. A channel that exists with another type is a CONFLICT (a text channel cannot become a forum).
  "📢 THÔNG TIN" and #leaderboard are read-only for @everyone, threads included; Developer can post in "📢 THÔNG TIN".
  "🔒 QUẢN TRỊ" and #playtest are private (@everyone cannot view; the management roles and the bot can). A new channel
  without its own `overwrites` copies the live permissions of its category; its `CREATE` line says what @everyone can do
  there and warns when the category differs from config. A private channel is not created inside an existing category that
  @everyone can see. Announcement channels become text channels without
  Community; forums are not created without it.
- **Messages**: welcome, rules and guide embeds, only in channels this tool created, once each. In a channel that
  already exists nothing is posted or changed without `--apply-messages`: that flag edits the bot's own message (read by
  its saved ID, else found by its embed title among the channel's last 50 messages) when its text differs from config,
  and posts one when the bot has none. A message of anyone else is never touched; a channel whose messages the bot
  cannot read is left alone with a `WARNING`.
- **Onboarding**: two questions (who you are, notifications), both skippable, written **switched off**. If the server already has onboarding, nothing is written: the drift report names the differences and
  `reports/onboarding-proposal.json` holds the whole proposal.
- **AutoMod**: spam, mention spam (6), scam keywords and Discord's preset word lists, each created blocking and alerting
  #admin-log, and a Vietnamese keyword rule that only alerts (`"block": false`). A rule that exists keeps its settings (the drift report compares them).
- **Webhook**: "Đậu Đậu" in the patch-notes channel (`ch_patch_notes`), with the avatar. Its URL is written to `tools/discord/.webhook-patch-notes`
  (chmod 600), never printed: move the line into `.env` on the deploy machine, then delete that file. After an `unknown
  result` on this step the webhook may exist without that file: copy its URL from the channel's Integrations settings.

## Đậu Đậu branding

`--apply-branding` sets the bot's **server** nickname to "Đậu Đậu" and its server avatar to the mascot portrait
`game/assets/ui/login/ui_portrait_dau_dau_v01.png` (88×88, scaled ×6 to 528×528 by whole pixels, nearest-neighbour,
so the pixel art is unchanged). The bot's global name and avatar are not touched. The dry-run shows the current
nickname and what would change. A server avatar that is already there is kept, unless `state/` records that the tool set
another one. Embeds use UIT blue `#0954d3` and the footer "UITERS SIMULATOR · Đậu Đậu";
`config.json` `branding.tone` describes the voice (Vietnamese, friendly, "mình"/"bạn").

## Patch notes

`deploy/deploy.sh` runs `patch_note.mjs` after `activate.sh` succeeded, which means the release is live and passed its
health check (a failed check or a rollback stops the deploy before this point). It runs only for a CI-passed deploy,
not for `--skip-ci`. Its failure prints a line and never changes the release. When notes are given, `patch_note.mjs --check`
runs before the build, so a problem with the note shows up before anything is deployed.

- Content: what is new for players, written by the team in Vietnamese (a few short bullets) in a file passed as
  `UITERS_PATCH_NOTES=notes.md deploy/deploy.sh` (`--notes` by hand). The note is Đậu Đậu's greeting, **Có gì mới** and
  those bullets, with the footer "UITERS SIMULATOR · Đậu Đậu". Nothing about code is posted: no pull request titles or
  numbers, decision IDs, release name or commit, and notes that mention a `#123`, a `PD-123` or a commit hash are
  refused. Without notes nothing is posted (`SKIP`).
- The webhook is read from `tools/discord/.env` of the checkout that deploys: a temporary worktree has none, so copy
  the file there first or post by hand afterwards.
- `--check` makes every test of a real run and posts nothing: the notes (content and length), the release and commit
  arguments, the webhook URL's form (Discord is not asked), the ledger (writable, text not posted before). It exits 1 on any problem, a missing webhook or
  missing notes included.
- Ping: `config.json` `patch_notes.ping_role` names the one role the note mentions (Game Updates, which members pick
  in onboarding); `allowed_mentions` lets through that role only. The role's `id` must be pinned in `config.json` or
  saved by an apply (`state/`, read when `DISCORD_GUILD_ID` is set); without it the note pings nobody and says so.
  `--no-ping` leaves the mention out of one note (`UITERS_PATCH_NOTES_NO_PING=1` for `deploy/deploy.sh`).
- Publish: with `patch_notes.publish` the note is then sent to the servers that follow the channel. This step uses
  `DISCORD_BOT_TOKEN` and needs Đậu Đậu to have Manage Messages in that channel (the message is the webhook's).
  Without the token or the permission the note stays posted, a `WARNING` says to publish it by hand, and the exit
  code is still 0.
- One note per commit: the ledger `~/.config/uiters/discord_patch_notes.json` (chmod 600; `$UITERS_PATCH_LEDGER` to
  move it) records each SHA with the SHA-256 of the text. A second call for a SHA that was sent is a `SKIP`; the same text
  for another SHA is refused (exit 1), so old notes are not announced twice.
- Unknown result: after a timeout, a dropped connection or a 5xx the note may be out. The run says `UNKNOWN` (exit 1) and
  the ledger keeps the note as pending: a rerun is refused. Look in #changelog; only if the note is not there, run again
  with `--resend`, which overrides every ledger refusal.
- Not configured (`DISCORD_PATCH_WEBHOOK_URL` empty): a warning, exit 0 (an error with `--check`).

By hand:

```bash
node tools/discord/patch_note.mjs --version <release> --sha <commit> --notes notes.md --dry-run   # print the payload
node tools/discord/patch_note.mjs --version <release> --sha <commit> --notes notes.md --check     # test, post nothing
node tools/discord/patch_note.mjs --version <release> --sha <commit> --notes notes.md [--no-ping] [--resend]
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
3. Server Settings → Roles → a role → **Links** → add a requirement → **UITERS SIMULATOR**, then the condition. The roles
   of group `linked` in `config.json` and their `condition`:

   | Role | Condition |
   |---|---|
   | Năm 1, 2, 3, 4 (trong game) | `year` equal to 1, 2, 3, 4 |
   | Tân cử nhân | `graduated` is true |
   | Cao thủ | `best_elo` at least 1300 |

   `year` is registered as "equal to" (type 3), because the roles are exact years: with "at least" a year-4 player would
   hold all four. Run `role_metadata.mjs --apply` before setting the conditions when the dry-run still shows a change.
   Discord assigns these roles itself; nobody can add or remove them by hand. It also marks them as managed by an
   integration, which the tool expects of a linked role and reports as a `CONFLICT` for any other.

Check with the `setup.mjs` dry-run: a linked role without a requirement is a `PROPOSE` line naming its condition. The tool
sees only that a requirement exists, not which one, nor whether UITERS SIMULATOR is still in the server: one real account
that received a role is the final test.

## Backup and restore

`snapshots/` holds the server as it was before each write run (channels with permissions, roles, onboarding, AutoMod
rules, webhooks without tokens, events). The tool never restores or deletes anything: use a snapshot to see what
changed and undo by hand. `state/<server>.json` holds what this tool created (`created`, `ids`), the seed messages it posted
and the avatar it set; items it only matched are not in it, which is why `config.json` pins their IDs.

## Tests

```bash
cd tools/discord && npm test
```

`test/fake_discord.mjs` is an in-memory server. The suites cover the read-only dry-run, a full apply and a second run
that writes nothing, matching without the state file, conflicts, forum tags and onboarding left alone, the AutoMod
slot limit, missing permissions, a server without Community, a failure halfway and the resume, redaction of the token
and webhook token, the config checks, events and branding gates, the avatar upscale, the patch note (ledger,
unknown results, `--check`, failure, 429, the ping of one role, publishing and its failures), the drift report (a
matching server is clean, one proposal per difference, accepted differences), the REST client against a localhost server
(a write is sent once), seed messages in existing channels (edit the bot's own, never another author's, nothing on the
second run, unreadable channels) and the role-connection metadata (limits, keys matching the game, dry-run, one write). CI runs them in the `python-tests` job, without the npm package.

## Troubleshooting

| Message | Meaning, fix |
|---|---|
| `HTTP 401 code 0` / cannot read the server | Wrong token: reset it in the Developer Portal and update `.env` |
| `HTTP 403 code 50001 Missing Access` | The bot is not in the server, or `DISCORD_GUILD_ID` is another server |
| `HTTP 403 code 50013 Missing Permissions` | The bot role lacks a permission (see above) or sits below a role it must manage |
| `could not read automod (HTTP 403 …)` | Manage Server is missing; that section is left alone and not compared (exit 2) |
| `HTTP 400 code 30013` / `30005` | Discord's 500-channel or 250-role limit |
| `HTTP 400 code 350000` / `350001` | Onboarding requirements: 7 default channels, 5 where everyone can talk |
| `… unknown result …` | A timeout or a 5xx on a write: run the dry-run, which finds what was created, then apply again |
| `patch note result UNKNOWN` | Look in #changelog; run again with `--resend` only if the note is not there |
| `HTTP 400 code 50035 Invalid Form Body (field: …)` | Discord refused that field: fix the text in `config.json` or the notes |
| `CONFLICT … exists under …` | Same name in another category: move it by hand, or pin its `id` |
| `stopped here (N change(s) applied and saved)` | Fix the cause and run the same command again: it resumes |
| `WARNING the server is not a Community server` | Enable Community (Administrator only), then run again |

## Manual steps (the run lists them as `MANUAL` or `PROPOSE` while they are open)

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
  Founder Administrator (`"administrator": true` in `config.json`); Developer Manage Server, Channels, Roles, Webhooks and View Audit Log; Moderator Manage
  Messages, Manage Threads, Timeout Members and View Audit Log (no kick or ban).
- Server icon and the Developer Portal app icon, if wanted.
