---
name: network-change
description: Change the client/server protocol, an RPC, a server rule, a rate limit, a leaderboard check or the account database (schema, migration, saved progress) of the game. Use for any edit in game/scripts/net or in a minigame's net folder, for online play, server-side validation, NetProtocol.VERSION or AccountStore.SCHEMA_VERSION.
---

# Network, server and database changes

Read first: `docs/SECURITY.md` (what the server must check), the matching part of `docs/ARCHITECTURE.md` §3, and the
section of `docs/NETWORK_DEV.md` for the feature.

**Ask the owner before** raising `NetProtocol.VERSION` or `AccountStore.SCHEMA_VERSION`.

## Protocol

1. Raise `VERSION` (`game/scripts/net/net_protocol.gd`) when an `@rpc` is added, removed or changes its arguments, and
   add its one-line `## NN ...` note. RPC IDs depend on each script's whole list. `net_protocol_test` prints the new
   `RPC_FINGERPRINT`.
2. Raise it also when both sides must run the same rules and those rules change (flight, scoring, timing), or when a
   client needs a node an older server lacks. **No test catches this case.** Versions 30, 31 and 32 are examples.
3. Before merging, compare `VERSION` with `origin/main`: two branches have taken the same number before.
4. Tell the owner in the report: after the deploy, the installed Android app cannot join until a new APK is released
   (`docs/DEPLOYMENT.md`, "Releasing the APK").

## Server code

- Rules go in a pure `*_rules.gd` or in a `server_*.gd` helper that `NetServer` or `ServerMatchHub` creates. The wire
  nodes (`NetLobby`, `NetRoom`, match nodes) only relay.
- Take the sender from `multiplayer.get_remote_sender_id()`, never from an argument.
- Order of checks: size, then logged in and in the right room, then the rate limit, then type, range and known ID. Test
  that a bad request is refused.
- A new score source needs a `ScoreGame` that can tell an impossible result.
- Client presets leave out server-only scripts. A new one goes in the lists that `tests/test_export_presets.py` checks.

## Database

- Only `AccountStore` talks to SQLite; bind every value with `?`; use `transaction()` for several writes.
- Schema change: raise `SCHEMA_VERSION`, add the step to `_migrate()`, and test that an older file opens with its data.
- New personal data also belongs in `delete_account`, the cleanup and `game/web/privacy.html`.

## Verify

`net_protocol_test`, the suite of the feature, and `fuzz_server_test` for a new request (find them with `--only <text>
--list`). Two clients on one machine: `docs/NETWORK_DEV.md` §2. Update `ARCHITECTURE.md` §3 and `NETWORK_DEV.md`.
