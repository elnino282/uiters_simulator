---
name: verify
description: Proves whether a change to UITers Simulator really works — picks the checks the git diff needs, runs them with one command, exercises the changed behaviour in the real game (headless server and clients, Web build in a browser) and reports PASS, FAIL, BLOCKED or SKIP with evidence. Use before committing, before saying a change is done or a bug is fixed, or when asked to verify, confirm or double-check something.
argument-hint: "[what to prove, or an area such as pool, login, net]"
---

# Verify

## Purpose
Say truthfully whether a change works, with evidence someone else can repeat. Writing or repairing suites is `godot-testing`;
this skill gives the verdict.

## Verdicts
Give each claim one, and the change the worst of them (FAIL, then BLOCKED, then PASS):

| Verdict | Only when |
|---|---|
| **PASS** | You saw the changed behaviour happen in the running game (or, for tooling, ran the tool), and the checks of its scope passed. |
| **FAIL** | What you saw contradicts the claim, or a check failed. A flaky check is a FAIL with its rate, never a retry kept quiet. |
| **BLOCKED** | It could not be observed: something is missing (`doctor` says what), or only a real phone, a real Google account or production would show it. Quote the command and its error. |
| **SKIP** | Nothing can run: documentation only. Say why. |

The claim holds but helps the player less than it sounds (a limit elsewhere cuts it short): PASS, with that limit in the first
sentence. A text or document that now says something false goes under "Bugs found"; it is a FAIL when a player reads it.

Green suites alone are not a PASS for something a player sees: they prove what somebody thought of before this change.

## Rules
- Never change the game, an assertion, a timeout, `suites.txt`, `suite_counts.json` or `known_bugs.json` to get a green result. A
  verifier changes nothing but throwaway files; the fix is a separate step.
- "No failures" is not a pass if nothing ran. Quote the summary line with its number of checks.
- A new failure is the change's until you show that it also fails without it (step 6).
- Local only: never `uiters.vinci-048.tech` or any other production address, no deploy, no real account or token.
- `python` below is the project's: `.venv/bin/python`. A worktree or a fresh clone has none; use the main checkout's by its full
  path (`git worktree list` shows where), or any Python 3.11+ with `tools/requirements-dev.txt`.
- Use a free port, a scratch database and a scratch `HOME`. Port 9080 is the developer's own server. Stop only what you started.

## Workflow
1. **Claims.** Write 1 to 5 sentences that can turn out false, from the request and the diff: "a player who loses the connection
   in a pool match comes back to the same table within 20 s". Include one thing that must *not* have changed.
2. **Scope.** See what the diff needs, then what this machine lacks:
   ```bash
   python tools/test.py --list
   python tools/test.py doctor
   ```
   Without `origin/main`, or for a branch that left another one: `--base <ref>`. It lists the layers and suites and names every changed game file that no suite covers: exercise those by hand (step 4). Add
   what the table below asks for and the list misses.
3. **Run it**, in the background when it is long (a change under `scripts/net/` takes about 10 minutes). Do not add throwaway
   tests or edit files while it runs: it would pick them up. The exit code decides; the report is `test-results/summary.md`, the logs lie
   beside it.
   ```bash
   python tools/test.py
   ```
   Narrower while you look for something: `python tools/test.py godot --only pool`. The full set is `all`: CI runs it on the
   pull request, so run it here only when the user asks.
4. **Exercise the change** in the real game, as in [references/live.md](references/live.md): do what the player does, then one
   thing that should go wrong (drop the connection, press twice, send nonsense, leave half-way, come back). Read the server's
   log for `SCRIPT ERROR` and `ERROR`, and the database for what should have been saved.
5. **Known bugs.** The summary lists the bugs of `tests/known_bugs.json` that are still there: not this change's fault, but
   say so when a claim touches one. "Looks fixed" is a failure on purpose: the fix has to turn it into a normal check.
6. **Compare with the old code.** To say "nothing else changed", run the same throwaway try on both and compare what you see. For a
   bug fix, the new test must fail on the old code; for a surprising failure, find out
   whether it is older than the change. Do both in a throwaway worktree, never by editing this one:
   ```bash
   git worktree add --detach "$(mktemp -d)/base" "$(git merge-base origin/main HEAD)"
   ```
   Copy the new test into it, import the project once (`godot --headless --path game --editor --quit`), run it, then
   `git worktree remove --force` it.
7. **Clean up.** Stop your processes, remove the throwaway worktree, revert `*.import` churn, and check that `git status` is
   what it was at the start.
8. **Report**, verdict first.

## What each area needs

<!-- areas: tests/test_verify_skill.py checks that every filter below still finds a suite -->
| Changed | Checks (`python tools/test.py …`) | Exercise |
|---|---|---|
| A minigame | `godot --only <name>_`, `godot --only minigame_` | One round to its end, one left half-way; the saved row and the ĐRL |
| Sign-in, sessions, accounts, database | `godot --only auth_`, `godot --only account_`, `net` | New account, second visit with the saved session, server restarted in between |
| RPC, rooms, movement, chat | `godot --only net_`, `net` | Two clients in one room, one drops and returns; protocol version (PD-082) |
| A limit, a time or another number | The layers of its area | Just below, just above, and with the real client's own schedule and field; every text, colour and other rule that uses or repeats the number (`grep` the old value) |
| A parser or anything a client sends | `godot --only fuzz_`, `fuzz` | Nonsense, wrong types, too long, too often |
| ĐRL, quests, daily, wardrobe | `godot --only drl_`, `godot --only daily_`, `godot --only quest` | The reward once, not twice; still there after a new login |
| Screens, HUD, theme | `godot --only ui_`, `godot --only hud_`, `godot --only shell_` | A capture at 640x360 and a phone size (needs a window) |
| Web page, boot, export, input | `python`, `e2e` | The Web build in a browser |
| Campus, levels, scenes | `godot --only scene_load`, `godot --only campus`, `godot --only interior` | Walk there; collisions and doors |
| Tools, data, manifests | `python` | Run the tool itself |

## Report
```
VERDICT: PASS | FAIL | BLOCKED | SKIP — one sentence

| Claim | How it was tried (command or action) | What was seen | Verdict |

Checks: <summary lines with their numbers> · report: test-results/summary.md
Not verified: <what, and why>
Bugs found: <steps, evidence, file:line; or none>
```

## When this file is wrong
Fix a command here only when it failed because it is out of date, and say so in the report. Facts about the tests belong in
`docs/TESTING_STRATEGY.md`.
