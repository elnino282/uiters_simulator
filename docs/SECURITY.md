# Security

What is protected, from whom, and the rules that keep it so. How the parts work is in [ARCHITECTURE.md](ARCHITECTURE.md)
§3; running them is in [DEPLOYMENT.md](DEPLOYMENT.md) and [NETWORK_DEV.md](NETWORK_DEV.md). This repository is public.

## Report a vulnerability

Use GitHub's [private report](https://github.com/elnino282/uiters_simulator/security/advisories/new), or write to the
contact address in the game's privacy page ([privacy.html](../game/web/privacy.html)). Please do not open a public issue.
The live site and the current `main` are what is maintained.

## Threat model

**Worth protecting:** player accounts and sessions, the personal data in the database, fair results on leaderboards and
Elo, the server's availability, and the deploy and admin access.

**Who may attack:** any player with a modified client, a visitor without an account, another website in the player's
browser, and a contributor's pull request. The client, the Web export and the APK are public, so nothing in them is a
secret or a proof.

**Trust boundaries:**

| From | To | What guards it |
|---|---|---|
| Internet | Game server | Cloudflare tunnel, then Caddy; the server publishes no port. Caddy refuses a foreign `Origin` on `/ws`. That protects browsers; it is not authentication |
| Client | Server | Same `NetProtocol.VERSION` before any RPC; then login; then every request is checked on the server. Clients never reach each other (`server_relay` is off) |
| Google | Server | ID token: signature, issuer, audience, expiry, verified email, one nonce per connection (`google_id_token.gd`, PD-109) |
| Discord | Server | Authorization code flow with the secret on the server, one-time state, a cookie for the browser that started it (PD-105, PD-108) |
| Admin page | Server | A Cloudflare client certificate, then Google login limited to a list; an empty list lets nobody in (PD-125) |
| Pull request | CI and `main` | CI has no secrets, pinned actions and checksums, gitleaks; `main` needs the owner's review and the `ci` check |

**Not in scope of the server's checks**, by decision or known limit: results against the computer are only checked for
plausibility and shown on no leaderboard, and the server does not know the campus walls. The full list is "Known limits"
in [NETWORK_DEV.md](NETWORK_DEV.md#known-limits) and [DEPLOYMENT.md](DEPLOYMENT.md#7-known-limits).

## Rules for a change

**Server and RPC** (steps: skill `network-change`)

- Every value from a client is untrusted: check its size first, then login and room, then the rate limit
  (`NetServer.may_query` or a `RateLimit`), then type, range, finite numbers and known IDs. Test the refusal.
- The sender is `multiplayer.get_remote_sender_id()`, never an argument.
- The server computes scores, ĐRL, Elo and positions. A client's claim needs a check that can reject it.
- Development flags (`--dev-login`, `--dev-mssv`, `--event-now`, `--admin-dev`) must stay ignored in release builds.

**Data**

- SQL only in `AccountStore`, every value bound with `?`. The database keeps a hash of a session token, never the token.
- Store as little as possible: no email address, and private messages only when a player reports them.
- New personal data also needs its deletion (`delete_account`), its retention (`server_cleanup.gd`) and
  `game/web/privacy.html`, which is the promise to players.
- Never send a student number, Google subject or token to another player or to the admin page.

**Admin**

- Every change goes through `AccountStore.audited()`. The admin site keeps no access log; do not add one.

**Secrets**

- Never commit or print `.env` files, tokens, webhook URLs, keystores, `.key` or `.p12` files, databases or backups. Their
  names, places and, where known, rotation are in [DEPLOYMENT.md](DEPLOYMENT.md) §10 "Secrets".
- The server reads secrets from its environment, never from the command line, and logs reasons, not values.
- The owner types secrets on the machine where they live. An agent does not ask for them.
- OAuth client IDs are not secrets.

**This repository**

- Do not describe an unfixed weakness in a public issue, pull request, commit or document. Tell the owner.
- New dependencies, container images and actions are pinned by digest, hash or commit.

`SEC-` and a letter with a number (for example SEC-H2) in code and documents marks a finding of an internal security audit;
the text beside it explains the fix.
