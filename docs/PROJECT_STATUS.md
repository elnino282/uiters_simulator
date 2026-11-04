# Project status

Updated 2026-11-05. Keep this page short and current. History belongs in
`ARCHITECTURE.md` and the playtest docs.

## Where the project stands

- **Playable:** the full pixel-art campus (`scenes/main/main.tscn` inherits the generated
  `CampusPixelArt.tscn`) plus the **first gameplay loop**:
  - three NPCs, an E interaction and dialogue;
  - one quest, "Ngày đầu đến trường", made of talk → visit → talk → return;
  - a quest HUD and an interaction prompt.

  See [GAMEPLAY_LOOP_PLAYTEST.md](GAMEPLAY_LOOP_PLAYTEST.md).
- **Architecture:** the GoF-based proposal is accepted, with the review outcome recorded in
  [PATTERN_DECISIONS.md](PATTERN_DECISIONS.md). Phases B0–E are implemented, as described in
  [ARCHITECTURE.md](ARCHITECTURE.md) ("Gameplay layer").
- **Not started:** save/load, clock and schedules, NPC movement, interiors, and a browser test of the Web build.

## Test results (local, Windows, Godot 4.7.2, 2026-11-05)

All 24 CI steps pass locally.

| Group | Results |
|---|---|
| Python | `validate_repo.py`, `build_uit_campus.py --check`, asset index `--check`, `unittest` (31/31) |
| Godot basics | Import/parse, smoke, scene loading (106 checks) |
| New gameplay suites | Dialogue runner (54), quest tracker (44), NPC + interaction (26), gameplay loop on the main scene (55) |
| Existing suites | Player (78), entrance (37), Day 3 (349), Phase 01 (45), FenceRow (840), modular fence (47), Phase 02 (741), gate demo (97), pixel campus (140) |
| Builder freshness | Re-import dry-run, gate demo, pixel campus: all "no changes" |

Not run:
- the Web export (the preset exists, but the 4.7.2 Web export templates are not installed);
- a manual keyboard playtest by a person;
- the GitHub Actions run (nothing has been pushed).

### Fixed on this branch (from the audit)
- R1: regenerated `uit_campus_layout.tres`; restored the legacy entrance `FenceRow2` to y = 32.
  Day 3 and Phase 01 are green again.
- R2: `uit_fence_test.gd` now tests the `ModularFence` module on an isolated fixture. It no longer
  hangs and is in CI.

## Phased roadmap

| Phase | Status | Content |
|---|---|---|
| A | Done | Audit, pattern evaluation, proposal, governance, skills |
| B0 | Done | Green baseline (R1, R2) |
| B | Done | `SceneTreeTest` base, scene-load test, `interact` action, physics layer names, Web export preset |
| C | Done | `Interactable`, `InteractionDetector`, `InteractionPrompt`, `CampusLocations`/`LocationTrigger`, `GameplayRoot` |
| D | Done | `NPCDefinition`, `npc.tscn` (enum FSM), `DialogueData`/`DialogueLine`, `DialogueRunner`, `DialogueBox`, 3 NPCs |
| E | Done (pending manual + browser playtest) | `GameState`, `QuestDefinition`/`QuestObjective`, `QuestTracker`, `QuestHud`, one quest |
| **Next** | — | Install the Web templates, run a browser smoke test, a manual playtest; then Sprint 02 |
| F (Sprint 02) | Deferred | Save/load (Memento PD-008), clock and schedules (Strategy PD-010, GoF State), roster spawning (Factory Method PD-011), possibly one autoload (PD-009). Each enters only when its trigger is met. |
| G (P2) | Deferred | Optional server-side AI dialogue (Adapter/Proxy PD-012) |

Optional cleanup, in its own PRs and only on request:
- a shared debug-key component for the three glue scripts;
- InputMap actions for debug keys;
- `class_name` for `prototype_camera.gd`, `reference_overlay.gd`, `campus_pixel_map.gd` and `player_animation.gd`;
- a single `GRID_SIZE` constant;
- the future of the legacy stack.

## Risks

| Risk | Mitigation |
|---|---|
| Web performance of a 4,763-node main scene plus runtime JSON parsing in the map | Browser smoke test next; measure before optimizing |
| A builder renaming `World`/`HUD` breaks the gameplay additions | `scene_load_test.gd` asserts the inherited paths |
| `GameplayRoot` grows into a god object | About 150-line limit (currently about 50); split by feature |
| NPC/location placement read as campus claims | Provisional flags in data and `CAMPUS_REFERENCE.md` |
| NPC art is a tinted player placeholder | Replace through `pixel-art-integration` once approved art exists |
| The headless smoke test exits 0 even on script errors | The gameplay loop suite asserts the wiring explicitly |

## Assumptions

- "No 3D-to-2D conversion" means no **new** conversion work. The existing pipeline is untouched.
- The pixel campus is the long-term world. The legacy scene is kept with its suites.
- Godot 4.7.2 stays pinned. No GUT or GdUnit4 release for 4.7.2 was verified (PD-016).
- Claude Code reads `.claude/skills/`. Codex reads them through `AGENTS.md`.

## Open items for the owner

1. Install the Godot 4.7.2 Web export templates (Editor → Manage Export Templates), or allow the agent
   to download them, then run the browser smoke test.
2. Do a manual playtest of [GAMEPLAY_LOOP_PLAYTEST.md](GAMEPLAY_LOOP_PLAYTEST.md) and give feedback on
   NPC positions, dialogue text and pacing.
3. Review the defaults applied in `PATTERN_DECISIONS.md` ("Review outcome"). Each can be superseded.
