# Architecture proposal: modular gameplay layer

Status: **accepted; Phases B–E implemented** (2026-11-05). [ARCHITECTURE.md](ARCHITECTURE.md) is the
record of what exists. Differences from this proposal:
- `DialogueLine` and `QuestObjective` became their own Resource types.
- The interactable is also a reusable scene (`scenes/interaction/interactable.tscn`).
- The NPC and interaction tests are combined in `npc_interaction_test.gd`.
- Quest-specific lines come from `QuestTracker.dialogue_for()`.
- `player.gd` gained `class_name Player`. Pattern
rationale is in [DESIGN_PATTERNS.md](DESIGN_PATTERNS.md), decisions in
[PATTERN_DECISIONS.md](PATTERN_DECISIONS.md), and evidence in
[REPOSITORY_AUDIT.md](archive/REPOSITORY_AUDIT.md).

## Goals and constraints

- Deliver the GDD Week 1 P0 loop: **walk → notice NPC → press E → dialogue →
  receive goal → visit place → feedback**, on the existing campus, without
  changing its layout, art or generated scenes.
- Keep rendering, simulation, data and UI separate (`AGENTS.md`, "Architectural principles"). Prefer
  small component scenes, typed signals, `Resource` data and injected
  dependencies. Add no autoload until a documented trigger occurs.
- Stay on Godot 4.7.2 with the Compatibility renderer and the Web target. Add no
  plugins, network calls or new dependencies.
- **Out of scope:** campus geometry, the 3D-to-2D conversion pipeline, art
  replacement, inventory, interiors and multiplayer.

## Where the gameplay layer attaches

`scenes/main/main.tscn` **inherits** the generated `scenes/campus/CampusPixelArt.tscn`.
The builders rewrite only nodes tagged `campus_generated`/`demo_generated` in
`CampusPixelArt.tscn` (`gate_demo_builder.gd:139-147`) and never touch
`main.tscn`. Gameplay nodes therefore go **into `main.tscn` as additions to the
inherited scene**:

```text
Main (inherits CampusPixelArt; root script campus_pixel_art.gd, unchanged)
├─ World (inherited, y_sort)              ← existing: Player, BuildingArt, Trees, FenceRows, GateAArtSet…
│  ├─ NPCs (new, hand-owned)              ← npc.tscn instances, Y-sorted with Player
│  └─ Locations (new, hand-owned)         ← LocationAnchor markers + LocationTrigger areas
├─ HUD (inherited CanvasLayer)
│  ├─ CampusMap (existing)
│  ├─ InteractionPrompt (new)
│  ├─ DialogueBox (new)
│  └─ QuestHud (new)
└─ Gameplay (new Node, gameplay_root.gd) ← composition root / mediator: wiring only
```

Risk: if a builder ever renames or removes `World` or `HUD` in
`CampusPixelArt.tscn`, these additions break. A regression test (Phase B) will
assert that the inherited paths exist and that the additions survive a rebuild
`--check`.

## Architecture diagram

```mermaid
flowchart TB
  subgraph Data["Data (Resources, read-only at runtime)"]
    NPCDef[NPCDefinition .tres]
    DlgData[DialogueData .tres]
    QuestDef[QuestDefinition .tres]
    LocRes[CampusLocation .tres<br/>existing]
  end

  subgraph Sim["Simulation (no visuals)"]
    GameState[GameState<br/>RefCounted: flags, quest progress]
    QuestTracker[QuestTracker<br/>RefCounted]
    DialogueRunner[DialogueRunner<br/>RefCounted]
  end

  subgraph World["World (scene nodes)"]
    Player[Player<br/>existing CharacterBody2D]
    Detector[InteractionDetector<br/>Area2D component]
    NPC[NPC scene<br/>npc.gd + enum FSM]
    Interactable[Interactable<br/>Area2D component]
    Locations[CampusLocations facade<br/>LocationAnchor + LocationTrigger]
  end

  subgraph UI["UI (CanvasLayer, observes only)"]
    Prompt[InteractionPrompt]
    DialogueBox[DialogueBox]
    QuestHud[QuestHud]
    Map[CampusMap<br/>existing]
  end

  Gameplay{{GameplayRoot<br/>composition root / mediator}}

  NPCDef --> NPC
  DlgData --> Interactable
  QuestDef --> QuestTracker
  LocRes --> Locations
  NPC --- Interactable
  Player --- Detector

  Detector -- "focus_changed / interaction_requested (signal)" --> Gameplay
  Locations -- "location_entered(id) (signal)" --> Gameplay
  Gameplay -- "start(dialogue)" --> DialogueRunner
  DialogueRunner -- "line_started / finished (signal)" --> DialogueBox
  DialogueRunner -- "finished(subject_id)" --> Gameplay
  Gameplay -- "record_event(kind, id)" --> QuestTracker
  QuestTracker --> GameState
  QuestTracker -- "quest_updated / completed (signal)" --> QuestHud
  Gameplay -- "set_controls_enabled" --> Player
  Gameplay -- "focus" --> Prompt
  Gameplay -- "get_location_anchor(id)" --> Locations
```

Arrows labelled "(signal)" are Observer connections, made in scene files or in
`GameplayRoot`. Every other arrow is a direct method call from the mediator. No
system holds a reference to a sibling system.

## Systems

### Player Controller (existing, small additions)

| Aspect | Proposal |
|---|---|
| Responsibilities | Input → velocity → `move_and_slide()` (unchanged, `player.gd`). Presentation via `motion_updated` (unchanged). **New:** `set_controls_enabled(enabled: bool)` so dialogue can freeze movement. |
| Owns | Its body, collision (layer 1 / mask 2, unchanged), animation component, the `InteractionDetector` child (new). |
| Depends on | `InputMap` actions only. Knows nothing about NPCs, dialogue or quests. |
| Patterns | Observer (existing signal). Not State: a boolean is enough. |
| Interactions | `GameplayRoot` toggles controls. The detector reports nearby interactables. |
| Files | `scripts/player/player.gd` (+1 method), `scripts/interaction/interaction_detector.gd`, `scenes/player/player.tscn` (+detector child). |
| Notes | The player's own `Camera2D` is disabled in the main scene (`campus_pixel_art.gd:16-18`), which uses `prototype_camera.gd`. Leave this as is. |

### Interaction

| Aspect | Proposal |
|---|---|
| Responsibilities | `Interactable` (Area2D component): `subject_id`, `prompt`, optional `dialogue`, `signal interacted(actor)`. `InteractionDetector` (Area2D on the player): tracks overlapping interactables, chooses the nearest, emits `focus_changed(target)` and, on the `interact` action, `interaction_requested(target)`. |
| Owns | Detection only. No dialogue or quest logic. |
| Depends on | A new physics layer for interaction areas, so they never block movement (proposed: layer 3, "interaction"). A new `interact` InputMap action (E). |
| Patterns | Observer. Engine input propagation (no custom Chain of Responsibility). |
| Interactions | NPCs, signs and doors include an `Interactable`. `GameplayRoot` routes requests. `InteractionPrompt` shows the focus. |
| Files | `scripts/interaction/interactable.gd`, `scripts/interaction/interaction_detector.gd`, `scenes/interaction/interactable.tscn`. |

### NPC Behavior

| Aspect | Proposal |
|---|---|
| Responsibilities | `npc.gd` (CharacterBody2D): holds an `NPCDefinition`, faces the speaker, runs an **enum FSM** (`IDLE`, `TALKING`) with `state_changed(from, to)`. Presentation reuses the existing `player_animation.gd` component (it only needs `update_motion(direction, velocity)`) with the NPC's own `SpriteFrames`. |
| Owns | Its body, presentation and FSM. Not its dialogue progress (that belongs to `DialogueRunner`) or relationship data (that belongs to `GameState`). |
| Depends on | `NPCDefinition` (id, display name, `SpriteFrames`, default dialogue, home `location_id`). |
| Patterns | Enum FSM now. GoF **State** later (more than 4 states or schedules). **Strategy** later for movement behaviours. **Factory Method** later for roster spawning. Flyweight via shared `SpriteFrames` (engine). |
| Interactions | Contains an `Interactable`. Its spawn position comes from `CampusLocations.get_location_anchor(home)`, or it is placed by hand in Week 1. |
| Files | `scenes/npc/npc.tscn`, `scripts/npc/npc.gd`, `scripts/data/npc_definition.gd`, `data/npcs/<npc_id>.tres`. |
| Art | Placeholder only until approved art exists. Use the existing player frames with a `modulate` tint, or the Agent Sprite Forge workflow **only when the user requests art** (`AGENTS.md`). |

### Dialogue

| Aspect | Proposal |
|---|---|
| Responsibilities | `DialogueData` (Resource): ordered `lines` (`speaker_id`, `text`). `DialogueRunner` (RefCounted, pure logic): `start(data, subject_id)`, `advance()`, `is_active()`, signals `line_started(line)` and `finished(subject_id)`. `DialogueBox` (Control): renders lines, consumes `interact`/`ui_accept` while open, calls `runner.advance()`. |
| Owns | The runner owns progress through one conversation. The box owns presentation only. |
| Depends on | Data only. No branching or conditions in Week 1. |
| Patterns | Observer. **Command** later (data-authored effects). **Adapter + Proxy** later (P2 remote provider). Not Interpreter. |
| Interactions | Started by `GameplayRoot`. Completion is routed to `QuestTracker`. |
| Files | `scripts/data/dialogue_data.gd`, `scripts/dialogue/dialogue_runner.gd`, `scripts/ui/dialogue_box.gd`, `scenes/ui/dialogue_box.tscn`, `data/dialogue/<id>.tres`. |
| Text | Vietnamese text must render on Web. `campus_pixel_map.gd:79` already passes Vietnamese text to the fallback font, but glyph coverage in a Web export has not been verified. |

### Quest System

| Aspect | Proposal |
|---|---|
| Responsibilities | `QuestDefinition` (Resource): `quest_id`, title, ordered objectives (`kind` enum: `TALK_TO`, `VISIT`; `target_id`). `QuestTracker` (RefCounted): `start(quest)`, `record_event(kind, id)`, signals `quest_started`, `quest_updated`, `quest_completed`. Progress is stored in `GameState`. |
| Owns | Quest rules. Never touches nodes. |
| Depends on | `GameState`, `QuestDefinition`. Location and NPC IDs must exist (validated in tests). |
| Patterns | Observer. Not Composite (flat objectives). Not Interpreter. **Command** later. |
| Interactions | Fed by `GameplayRoot` from dialogue completion and `LocationTrigger` entries. Observed by `QuestHud`. |
| Files | `scripts/data/quest_definition.gd`, `scripts/quest/quest_tracker.gd`, `data/quests/<quest_id>.tres`, `scripts/world/location_trigger.gd`. |

### Game State

| Aspect | Proposal |
|---|---|
| Responsibilities | Plain typed data: `flags: Dictionary[StringName, bool]`, quest progress, met NPCs. `to_snapshot()` and `restore()` come later. |
| Owns | All mutable gameplay state (ARCHITECTURE rule 1). |
| Depends on | Nothing. |
| Patterns | DI now (owned by `GameplayRoot`, passed in). **Singleton** (one autoload) later, when state must survive a scene change. **Memento** later for save/load. |
| Files | `scripts/state/game_state.gd`. |

### Save/Load (Sprint 02, design only)

`SaveService` writes `GameState.to_snapshot()` as JSON with `schema_version` to
`user://save_v1.json` (backed by IndexedDB on Web). Migrations are keyed by
version, and the round-trip must be covered by tests. Scene nodes are never
serialized. **Patterns:** Memento. Not Visitor.

### Inventory: not planned

There is no inventory requirement in the GDD or roadmap ("inventory" is a Day 1
non-goal). Do not add one without a design change.

### UI

| Aspect | Proposal |
|---|---|
| Responsibilities | `InteractionPrompt`, `DialogueBox`, `QuestHud` and the existing `CampusMap`. They render state and emit user intent; they own no simulation state. |
| Depends on | Signals plus `bind(...)`/`configure(...)` injection (as `CampusMap.configure(area, player)` already does). |
| Patterns | Observer. Engine input propagation for focus. |
| Input | New UI and gameplay keys use `InputMap` actions (`interact`, later `toggle_map`) instead of `physical_keycode` literals. Existing debug keys stay unchanged until an approved cleanup task. |
| Files | `scripts/ui/*.gd`, `scenes/ui/*.tscn` (the existing directories). |

### Composition root (`GameplayRoot`)

This is the only place that knows every system. It holds `@export` references
and creates `GameState`, `QuestTracker` and `DialogueRunner`. It connects
signals and routes events. It holds **no rules or state of its own**, and it is
split by feature if it grows beyond about 150 lines (see `DESIGN_PATTERNS.md` §17).

### World facade (`CampusLocations`)

A hand-owned `World/Locations` node. Its children are `LocationTrigger` areas that hold existing
`CampusLocation` resources. As implemented it exposes `get_location_anchor(id)`, `get_location_ids()`
and `location_entered(id)` (the proposal's `get_location_anchors()` and reuse of the legacy
`location_anchor.gd` were not needed). Anchor positions are **provisional game placements**,
recorded as such in `CAMPUS_REFERENCE.md`, and make no claim about real campus
locations.

## Proposed file organization

These additions follow the existing `<kind>/<domain>/` convention
(`docs/art/ASSET_PIPELINE.md` "Ownership and directories"). No existing file
moves.

```text
game/
  scenes/  npc/npc.tscn · interaction/interactable.tscn · ui/{dialogue_box,interaction_prompt,quest_hud}.tscn
  scripts/ gameplay/gameplay_root.gd
           interaction/{interactable,interaction_detector}.gd
           npc/npc.gd
           dialogue/dialogue_runner.gd
           quest/quest_tracker.gd
           state/game_state.gd
           world/{campus_locations,location_trigger}.gd
           data/{npc_definition,dialogue_data,quest_definition}.gd
           ui/{dialogue_box,interaction_prompt,quest_hud}.gd
  data/    npcs/*.tres · dialogue/*.tres · quests/*.tres
  tests/   support/scene_tree_test.gd · dialogue_runner_test.gd · quest_tracker_test.gd
           npc_interaction_test.gd · gameplay_loop_test.gd · scene_load_test.gd
```

## Dependency rules (for review and agents)

1. Data → nothing. Simulation → data only. World and UI → simulation via signals
   or injected references. `GameplayRoot` → everything. Nothing → `GameplayRoot`.
2. No `get_node("/root/...")`, no `get_tree().get_first_node_in_group()` for
   system lookup, and no new autoload before decision PD-009 is approved.
3. Gameplay code never addresses builder-generated node paths (`Phase02/*`,
   `Ground`, `World/BuildingArt/*`, `World/Trees/*`). It uses the facade.
4. Definitions (`.tres`) are never mutated at runtime. Mutable state goes in
   `GameState`.
5. Every new stable ID (`npc_*`, `quest_*`, `loc_*`) is unique and is validated by
   a test.
