---
name: godot-testing
description: Write, run or fix automated checks of University Pixel Life (UITers Simulator) - GDScript SceneTree suites (unit, signal, state, integration, server data, fuzz), headless import, builder freshness and Python checks. Use when code changes need a test, a suite fails or CI is red.
---

# Godot testing

Read: `docs/TESTING_STRATEGY.md`. What to run for a change: "Testing requirements" in `AGENTS.md`. Model suite:
`game/tests/gameplay_loop_test.gd`; helpers: `game/tests/support/scene_tree_test.gd`.

1. **Pick the layer:**
   - Pure `RefCounted` logic: unit test.
   - Signals: `record(signal)`, then assert order and count.
   - States: a transition table.
   - Gameplay loop: the shell `game.tscn` (level at `LevelHost/Main`) with `InputEventAction` and
     `await physics_frame`. Level-only checks may load `main.tscn`.
   - Server data: `var store := AccountStore.new()`, then `store.open(AccountStore.MEMORY)` (as `auth_test.gd` does).
   - A parser, score game or match state machine: also run `fuzz_rules_test` longer (`TESTING_STRATEGY.md`, "Fuzz"); a
     server request: `fuzz_server_test`.
2. **Write** `game/tests/<feature>_test.gd` extending `SceneTreeTest`, with a header comment holding the exact run
   command. Build your own fixtures.
3. **List it** in `game/tests/suites.txt` in the same change (`kind | seconds | arguments | label`); CI picks it up.
4. **Traps:**
   - A script error in an awaited function ends only that coroutine, and the suite can still look green. Run it through
     `tools/run_godot_suites.py`, which fails on `SCRIPT ERROR`, and end long async tests with a "ran to the end" check.
   - `rpc node checksum failed` in UI suites usually means a dev server is listening on port 9080.
   - Revert the `.import` files a headless import rewrote.
5. **A failure is real until shown otherwise:** `main` is all green. Never weaken or delete an assertion to pass.
   No GUT or GdUnit4 (PD-016).

Report: command, summary line, exit code, and the checks not run.
