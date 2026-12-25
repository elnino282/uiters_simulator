---
name: godot-testing
description: Write, extend or repair automated tests for University Pixel Life — GDScript SceneTree suites (unit, signal, state-transition, integration, scene-load, server data), multi-process network scenarios, browser tests of the Web build, fuzz and Python repository checks. Use when a feature or a fix needs a test, a test fails or is flaky, or CI is red. For the verdict whether a change works, use verify.
---

# Godot testing

## Purpose
Produce real, reproducible evidence of behaviour, and report it exactly as it happened.

## Trigger conditions
"Add tests", "this test is flaky", "CI is failing", and any new logic or fixed bug. To judge whether a change works before
calling it done, use the `verify` skill.

## Required context
`AGENTS.md` ("Testing requirements", "Definition of Done"); `docs/TESTING_STRATEGY.md`;
`game/tests/suites.txt` (the authoritative Godot check list, run by `tools/run_godot_suites.py` and CI's
`godot-tests`) and `tools/run_python_checks.sh` (CI's `python-tests`); the current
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
   `--script res://tests/<feature>_test.gd`, label) and its number of checks to `suite_counts.json`
   (`run_godot_suites.py --only <feature>_test --update-counts`); CI picks it up.
4. **Run by scope** (`AGENTS.md`, "Testing requirements"):
   1. The Python checks for touched tools or data.
   2. A game change: `python tools/run_godot_suites.py --godot <Godot 4.7.2> --only <text> --list`, confirm it lists
      the suites you need besides "Import and parse" (a filter that matches nothing is an error), then run it without `--list`.
   3. A broad change: the same, one `--only` run for each area it affects. The full run is CI's job: run it locally
      only when the user asks, and do not repeat a check that passed unless its code has changed since.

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
