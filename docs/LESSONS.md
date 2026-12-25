# Lessons

Mistakes that already cost time here and could happen again. Grep the area before working in it; do not read it as a
rulebook. Decisions are in [PATTERN_DECISIONS.md](PATTERN_DECISIONS.md), open bugs in
[PROJECT_STATUS.md](PROJECT_STATUS.md).

**Add a row** when a mistake cost real time, its cause is known, and the code alone would not warn the next person. One row:
what was seen, why, what to do, the evidence, and what guards it now. **When it happens a second time**, move it up: a
test, validator or hook if a machine can check it, else a line in the matching skill or `AGENTS.md`. **Remove a row** when a
guard makes the mistake impossible or the code it is about is gone.

| Area | What was seen | Why | Do this | Evidence | Guard |
|---|---|---|---|---|---|
| git | Merged work never reached `main` | A stacked pull request was merged into its base branch after that base had gone in | Retarget it to `main` before merging, then check that the commit is in `origin/main` | PR 88, 296, 314 | None at merge; `deploy/ci_gate.sh` refuses to deploy it |
| git | Two branches used the same PD number or `NetProtocol.VERSION` | Both took "the next number" | Look at `origin/main` and open pull requests, and again before merging | PD-104, PD-119, PD-123; c2d70d74 | None |
| git | A playtest shortcut stayed on a branch for days | It was committed "to revert before merging" | Keep shortcuts uncommitted | 32c15caa, 54b12d37 | None |
| git | A green pull request broke `main` | A signature changed and a test on the other side still used the old call | Search `game/`, tests included, for every caller, after merging `main` | PR 296, fixed in 297 | CI `ci` |
| export | Tables and lines were wrong on the live site only | Godot 4.7.2 drops packed-array values whose default is an array literal | Default to `PackedStringArray()` or a typed `Array[String]`, never `= []` | 0a1f86ed, PR 206 | `export_overrides_check.gd` |
| export | Badminton art was missing in exported builds | A JSON file read with `FileAccess` was in no `include_filter` | Add a runtime JSON file to each preset that reads it; server-only data only to `Linux Server` | c979eef2 | `tests/test_export_presets.py`, partly |
| export | A script-only fix shipped the old data | The export cache follows the `.tres`, not its script | Clear `game/.godot/exported` before a manual export | PR 206 | `deploy/build.sh` clears it |
| export | A moderation command started a second server | An exported binary ignores `--script` | Give the build its own user flag after `--` | 2821af5d | A test runs `--mod` |
| net | The installed Android app could not join | The server was deployed with a new protocol first | A new `VERSION` needs an APK release after the deploy | PR 357, 360, 365 | `android/publish.sh` checks the site, no reminder at deploy |
| net | The hosted page connected to 127.0.0.1 | `get_setting()` ignores feature-tag overrides | Use `get_setting_with_override()` | PR 91 | None known |
| net | Ghost players after coming back to a tab | A hidden Web tab stops the main loop while messages fill the buffer | Never rely on `_process` in a hidden tab | PR 281 | `net_test` |
| test | A run passed without testing anything | `--only` with no match runs just the import | Use `--list` first | PR 146 | None in the runner |
| test | A suite was green with checks skipped | A script error in an awaited function ends only that coroutine | Use `run_godot_suites.py`; end long tests with a "ran to the end" check | [TESTING_STRATEGY.md](TESTING_STRATEGY.md) | The runner fails on `SCRIPT ERROR` |
| test | `rpc node checksum failed` now and then | A development server listens on port 9080 | Stop your own server, or use another port; ask before stopping someone else's | PR 92, 97 | None |
| campus | The player was drawn behind chairs and props | The foot collider's top edge was below the Y-sort origin | After a change to the player's collider or origin, check the draw order against every prop | PR 277, 279 | `foot_box_sort_test` |
| ui | One tap counted twice | On touch, an emulated mouse event follows | Ignore `DEVICE_ID_EMULATION` where touch is handled | d4710fcd, f8eef8b0 | `dialogue_box_test`, `touch_ui_conversion_test`; a new control needs its own check |
| ui | The quest chip stretched on every platform | A safe-area helper reset the whole rect on each refresh | Layout helpers must be safe to call repeatedly; check desktop too | PR 161 | `android_platform_test` |
| ui | Boxes instead of arrows on the Web | The body font has no arrows | Draw them or use words | PR 135 | `scene_load_test`, `chat_panel_test` |
| art | Uncommitted art was overwritten by a "check" | `render_phase03_art.py --check` renders and writes before it compares | Run it only on a clean tree | [PROJECT_STATUS.md](PROJECT_STATUS.md) | None |
| docs | Skills and documents contradicted the code | Rules were copied from `AGENTS.md` into skills | Link, do not copy | PR 341, 342 | `tools/check_ai_config.py` finds dead paths only |
