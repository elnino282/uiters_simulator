---
name: godot-testing
description: Write, run or fix automated checks for University Pixel Life — headless import, smoke, GDScript SceneTree suites (unit, signal, state-transition, integration, scene-load, server data), Python repository checks, builder freshness and Web export smoke. Use whenever code changes need verification, a test fails, CI is red, or someone asks whether something works.
---

# Godot testing

## Purpose
Produce real, reproducible evidence of behaviour, and report it exactly as it happened.

## Trigger conditions
"Add tests", "run the tests", "CI is failing", "does X still work", and any gameplay or
pipeline change before reporting it as done.

## Required context
`AGENTS.md` ("Testing requirements", "Definition of Done"); `docs/TESTING_STRATEGY.md`;
`game/tests/suites.txt` (the authoritative Godot check list, run by `tools/run_godot_suites.py` and CI
`validate.yml`) and `assets.yml`; the current
baseline in `docs/PROJECT_STATUS.md`; and `game/tests/gameplay_loop_test.gd` as the model suite.

## Inputs
The change under test, its acceptance criteria, and the path to the Godot 4.7.2 binary (the
`_console.exe` variant on Windows).

## Workflow
1. **Pick layers** (`TESTING_STRATEGY.md`):
   - Pure `RefCounted` logic → unit test.
   - Signals → capture with a lambda into an array, then assert order and count.
   - NPC/FSM → transition table test.
   - Gameplay loop → integration test on the shell `game.tscn` (level at `LevelHost/Main`) with `InputEventAction`
     and `await physics_frame`. Level-only checks (art, collision, World nodes) may load `main.tscn` directly.
   - Server data (accounts, scores, ĐRL) → a test on the server helper over `AccountStore.open(AccountStore.MEMORY)` (as `auth_test.gd` does).
2. **Write the suite:** `game/tests/<feature>_test.gd`, extending `SceneTreeTest`
   (`game/tests/support/scene_tree_test.gd`: `run_tests()`, `check()`, `check_eq()`, `record(signal)`,
   `ticks()`, `tap_action()`). Model it on `gameplay_loop_test.gd`. Add a header comment with the exact
   run command. Build your own fixtures. Print a summary line and exit non-zero on failure.
3. **Add to CI:** add a `suite` line to `game/tests/suites.txt` in the same change (kind, seconds, flags and
   `--script res://tests/<feature>_test.gd`, label); CI picks it up and balances it into a shard.
4. **Run by scope** (`AGENTS.md`, "Testing requirements"):
   1. The Python checks for touched tools or data (all of `assets.yml` for a broad change).
   2. A game change: `python tools/run_godot_suites.py --godot <Godot 4.7.2> --only <text> --list`, confirm it lists
      the suites you need besides "Import and parse" (a filter that matches nothing runs only the import and passes),
      then run it without `--list`.
   3. A broad change: the full `python tools/run_godot_suites.py --godot <Godot 4.7.2>` (import, smoke, Web export
      check, every suite and the builder `--check` / `--dry-run` commands, in the order of `game/tests/suites.txt`).

   Run long batches in the background and capture each summary line.
5. **Compare with the baseline:** the baseline is all green. Investigate every failure before
   reporting it. The runner fails any check whose output has a `SCRIPT ERROR`, even when Godot exits 0.
6. **Clean up:** revert `.import` churn caused by the headless import unless it was intended.
   Never commit `.godot/`.

## Rules
- Never claim a pass you did not observe. Name every check you skipped and why (for example
  "Web export not run: no export templates installed").
- Do not weaken or delete an assertion to make a suite pass. Fix the cause, or report it.
- Do not install GUT or GdUnit4 without an accepted decision (PD-016).

## Deliverables
New or updated suites, the CI entry, and a results table (command → summary line → exit code),
with a list of checks not run.
