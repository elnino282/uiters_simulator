# Design rationale

Why the gameplay layer is built the way it is. What exists is in [ARCHITECTURE.md](ARCHITECTURE.md);
the binding decisions (and their status) are in [PATTERN_DECISIONS.md](PATTERN_DECISIONS.md).

## Goals and constraints

- Deliver the P0 loop on the existing campus: **walk → notice NPC → press E → dialogue → receive
  goal → visit place → feedback**, without changing the campus layout, art or generated scenes.
- Keep data, simulation, world and UI separate. Prefer small component scenes, typed signals,
  `Resource` data and injected dependencies.
- Godot 4.7.2, Compatibility renderer, Web target. No plugins, network calls or new dependencies without an
  accepted decision. Accepted so far: the WebSocket game server, Google sign-in and `godot-sqlite` (PD-047, PD-048), the
  Android sign-in plugin (PD-100), Discord linking, badges and webhooks (PD-105, PD-107, PD-116), the outage Worker
  (PD-117), the admin API (PD-125) and the second socket address (PD-126).
- Out of scope: campus geometry, the 3D-to-2D pipeline and replacing approved art. Multiplayer (PD-047) and shared
  interiors (PD-049, PD-050) are in scope.
- Items stay a **minimal key-item bag** (PD-034): item IDs in `GameState`, no grid, stacks, use or trade. Anything
  beyond that needs a new decision.

## Dependency rules

1. Data → nothing. Simulation → data only. World and UI → simulation via signals or injected
   references. The composition roots (`GameShell` and `GameplayRoot` on the client, `NetServer` on the server) and their
   helpers (`*_wiring.gd`, `ServerMatchHub`) → everything.
   Nothing → a composition root (PD-002, PD-089 `Proposed`). Two UI scripts do: `TitleScreen` instantiates the shell as
   the way into the game, and `GateOpening.bind()` takes the `GameplayRoot`. Do not copy the second.
2. No `get_node("/root/...")`, no group lookups for system discovery, and no autoload: state that must
   outlive a level lives in the persistent `game.tscn` shell (PD-018).
3. Gameplay code never addresses builder-generated node paths (`Phase02/*`, `Ground`,
   `World/BuildingArt/*`, `World/Trees/*`). It goes through the `CampusLocations` facade.
4. Definitions (`.tres`) are never mutated at runtime. Mutable state lives in `GameState`.
5. Every stable ID (`npc_*`, `quest_*`, `loc_*`) is unique and validated by a test.

## Patterns in use

| Pattern | Where | Why | PD |
|---|---|---|---|
| Observer | Typed signals everywhere (`interaction_requested`, `finished`, `quest_updated`, `state_changed`…) | UI observes simulation and never owns it; signals are easy to assert in tests. Connect only in `.tscn` files, `GameShell`, `GameplayRoot` or their `*_wiring.gd` helpers; on the server in `NetServer`, `ServerMatchHub`, or a helper that connects its own wire node in `_init` (`ServerFriends`). No custom observer classes or event bus. | 001 |
| Mediator | `GameShell` and `GameplayRoot`, split into `*_wiring.gd` helpers | Few wiring points; systems never look each other up. Guardrail: no rules or state of its own, split by feature past about 150 lines. Both roots are past it, so a new feature goes in its own helper. | 002, 089 (Proposed) |
| Facade | `CampusLocations` (`World/Locations`) | Keeps gameplay out of generated node paths that change on rebuild. Must not grow into a world manager. | 003 |
| Builder | Offline campus builders + `*_cli.gd` directors | Deterministic, CI-checked scene generation. Keep as is; add no gameplay builders. | 004 |
| Template Method | `SceneTreeTest` test base | Removes duplicated test boilerplate. New tests only; migrate old ones when touched. | 005 |
| State (enum FSM) | `npc.gd` (`IDLE`/`TALKING`), `ModeController` (one gameplay mode at a time), `ClassSession` (the phases of a lesson) | Few states with little logic each do not justify state objects. The player uses `set_controls_enabled(bool)`, not an FSM. | 006, 033, 044, 111 |
| Strategy | `ScoreGame` (one per game in `ServerScores`); the input source of a match seat (player, computer, network) | The server checks every game's rounds in one way; a match core does not know who plays. | 045, 056, 108 |

## Deferred patterns and their triggers

Build none of these before the trigger occurs; an interface with one implementation is forbidden.

| Pattern | Future design | Trigger | PD |
|---|---|---|---|
| Command | `Resource` effects (`StartQuestEffect`, `SetFlagEffect`…) with `apply(state)`, attached to dialogue endings or quest steps. **Trigger fired and answered without Command:** quest-step rewards are typed fields on `QuestObjective` (PD-032) | 2+ kinds of side effects authored in data (fired) | 007, 032 |
| Memento | **Not used.** There is no local save (PD-019 and PD-022 are superseded); account data lives on the server (PD-048) | Local save/load (no longer planned) | 019, 048 |
| Singleton | **Not adopted (PD-018).** State survives scene changes through the persistent `game.tscn` shell and `LevelHost`; no autoload | First scene change that must keep state, or save/load (fired) | 018 (was 009) |
| GoF State | One object per NPC state with enter/exit/update | More than about 4 states or per-state logic | 006 |
| Strategy (NPC movement) | `NPCMovementBehavior` resources (stationary, route, schedule) | A second movement behaviour | 010 |
| Factory Method | NPC spawner from per-level roster data; proposed as PD-023 | NPCs come from data, or more than about 5 (fired by the MVP cast) | 011, 023 |
| Adapter + Proxy | `DialogueProvider` port: local `.tres` provider; remote adapter behind a caching/rate-limit/offline-fallback wrapper. Never call a model API from the client. | P2 server-side AI dialogue approved | 012 |

## Covered by the engine or a convention (PD-013)

| Pattern | Use instead |
|---|---|
| Abstract Factory | Swap art in stable scene/atlas slots; `Theme` for UI |
| Prototype | `PackedScene`, `Resource.duplicate()`; rule 4 above prevents shared-state leaks |
| Bridge | Convention: logic/collision node + replaceable visual child; collision is never derived from art |
| Composite | The `Node` tree; quests use a flat objective list |
| Decorator | Child component nodes (no stats or buffs are planned) |
| Flyweight | Shared `TileSet`, textures and `SpriteFrames` (Resources are shared by default) |
| Chain of Responsibility | Input propagation: new keys are `InputMap` actions, the consumer calls `set_input_as_handled()` (PD-014) |
| Interpreter | Typed `Resource` conditions (e.g. `flag_id` + `expected`); `Expression` only if that is not enough |
| Iterator | GDScript `for … in` |
| Visitor | Server data goes through `GameState`/messages, not node traversal |

## Non-GoF practices the design relies on

- **Data-driven definitions** as `Resource`s with stable IDs (`NPCDefinition`, `DialogueData`,
  `QuestDefinition`, `CampusLocation`).
- **Component nodes** (`Interactable`, `InteractionDetector`, `player_animation.gd`, `pixel_camera.gd`).
  NPCs reuse `player_animation.gd` through `update_motion(direction, velocity)`.
- **Dependency injection** through `@export` node references and `bind(...)` / `configure(...)`.
- **Generated vs. hand-owned nodes**, separated by meta tags (`campus_generated`, `demo_generated`).
  Gameplay nodes never go into `CampusPixelArt.tscn`. Since G2a (PD-018) systems and the gameplay HUD live in the
  `game.tscn` shell, level nodes in level scenes (the inherited `main.tscn`), joined through each level's `LevelFacade`.
- **Separate interaction layer:** interaction areas use physics layer 3 and never block bodies (PD-015).

## Known risks

- A builder renaming `World` breaks the `main.tscn` additions; `scene_load_test.gd` guards this.
- Location and NPC positions are provisional game placements, recorded in `CAMPUS_REFERENCE.md`.
