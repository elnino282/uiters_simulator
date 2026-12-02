---
name: gameplay-feature
description: Implement one vertical gameplay slice in University Pixel Life (interaction, dialogue, quest, game state, HUD, server-saved progress, input action) end to end with tests and docs. Use when the user asks to add or change player-facing behaviour. For NPC-specific work use npc-development; for structural decisions use godot-architecture first.
---

# Gameplay feature slice

## Purpose
Ship one small, verifiable piece of player-facing behaviour that fits the proposed
architecture, without touching the campus layout or art.

## Trigger conditions
"Add E interaction", "show dialogue", "add a quest step", "HUD for X", "reward the player",
"new input action", or any change to the GDD core loop.

## Required context
`AGENTS.md` (the "How to work" reading table: the feature spec, its `docs/GDD.md` section and its area in
`docs/ARCHITECTURE.md`); `docs/PATTERN_DECISIONS.md` (only `Accepted` rows); `docs/PROJECT_STATUS.md`; the existing
scripts in the affected domain; `scenes/main/game.tscn` (shell) and `scenes/main/main.tscn` (campus level).

## Inputs
The feature request, acceptance criteria (write them yourself if missing and confirm them),
and the affected stable IDs.

## Workflow
1. **Scope:** write 3–6 acceptance criteria and list affected files. Anything outside the
   requested slice is a separate task.
2. **Place it:**
   - Data → `game/scripts/data/*.gd` plus `game/data/<domain>/*.tres`.
   - Pure logic → a `RefCounted` in `game/scripts/<domain>/`.
   - World component → `game/scenes/<domain>/`.
   - UI → `game/scenes/ui/` and `game/scripts/ui/`.
   - Wiring → a `*_wiring.gd` helper created by its composition root: `GameShell` (`scripts/main/game_shell.gd`) for
     shell, online and minigame systems, `GameplayRoot` (`scripts/gameplay/gameplay_root.gd`) for level-bound
     guidance. Node exports need `node_paths` in the `.tscn` header.
3. **Contracts first:** declare typed signals and public methods. Keep game rules out of
   UI and out of the composition root.
4. **Tests next:** write the pure-logic and signal tests (godot-testing skill) before or
   alongside the code.
5. **Implement** with typed GDScript and tabs. Use `InputMap` actions for new keys (add them
   to `project.godot` via the editor's Input Map, or carefully by hand). Keep each script small.
6. **Integrate** systems and gameplay HUD in the shell `scenes/main/game.tscn`; level content (locations, NPCs,
   doors) in the level scene (campus: the inherited `scenes/main/main.tscn`), exposed to the shell through its
   `LevelFacade` (PD-018). Never edit the generated `CampusPixelArt.tscn`, and never address its generated node paths.
7. **Document:** update `docs/ARCHITECTURE.md` (what now exists), add or extend a playtest
   checklist in `docs/`, and update `docs/PROJECT_STATUS.md`.

## Verification
- The new suites pass. The other checks follow the scope rules in `AGENTS.md` ("Testing requirements"): the related
  suites through `--only` (confirmed with `--list`), or the full `python tools/run_godot_suites.py` for a broad change.
- The import exits 0.
- Manual playtest steps are written. If you could not run them, say so.
- `git diff` reviewed: no unrelated files, no `.import` churn, no generated-scene edits.

## Deliverables
Code, tests, a CI entry for each new suite, docs, and the report format from `AGENTS.md`
(summary, files, tests, untested items, risks, next task).
