# Design patterns: GoF evaluation for University Pixel Life

Status: **accepted** (2026-11-05). The ADOPT NOW items are implemented in the gameplay layer (see
`ARCHITECTURE.md`, "Gameplay layer"). The examples below are the original proposal sketches; the
shipped code lives under `game/scripts/{interaction,gameplay,world,npc}/` and `game/tests/support/`. Decisions and their state
are tracked in [PATTERN_DECISIONS.md](PATTERN_DECISIONS.md). The evidence comes
from [REPOSITORY_AUDIT.md](archive/REPOSITORY_AUDIT.md). The target architecture is in
[ARCHITECTURE_PROPOSAL.md](ARCHITECTURE_PROPOSAL.md).

## How to read this

A pattern is used only when it solves a specific problem in this repository and
is simpler than the alternatives over the project's expected lifetime (see
"Pattern selection rules" in `AGENTS.md`). Godot features that resemble a GoF
pattern are named as such, along with how they differ. They are not presented
as textbook implementations.

| Recommendation | Meaning |
|---|---|
| **ADOPT NOW** | Use it in the next approved implementation slice (Week 1 P0: interaction, NPCs, dialogue, one quest), or keep using it where it already exists. |
| **ADOPT LATER** | Justified only once a documented trigger occurs. Do not build it in advance. |
| **NOT NEEDED** | Godot or GDScript already covers it, or no project requirement calls for it. |

Requirements used as evidence: [GDD.md](GDD.md) (P0 Week 1: 3 NPCs, E
interaction, dialogue, one quest, browser build; P1: clock, schedules,
save/load, 10–20 NPCs; P2: optional server-side AI dialogue) and
[ROADMAP.md](ROADMAP.md).

## Summary matrix

| # | Pattern | Category | Existing usage in repo | Godot equivalent | Recommendation | Priority |
|---|---|---|---|---|---|---|
| 1 | Factory Method | Creational | Implicit: style→scene lookup in `campus_props.gd`; static `from_metadata()` | `PackedScene.instantiate()` | ADOPT LATER | 11 |
| 2 | Abstract Factory | Creational | None | — | NOT NEEDED | — |
| 3 | Builder | Creational | **Explicit**: `CampusSceneBuilder`, `GateDemoBuilder`, `CampusPixelBuilder` + CLI directors | — | ADOPT NOW (keep; no new builders) | 4 |
| 4 | Prototype | Creational | Implicit: `Dictionary.duplicate(true)`, `resource_local_to_scene` | `PackedScene`, `Resource.duplicate()` | NOT NEEDED | — |
| 5 | Singleton | Creational | None (no autoloads, by rule) | Autoload | ADOPT LATER | 9 |
| 6 | Adapter | Structural | Implicit: `CampusLayoutImporter` + `CampusCoordinateConverter` adapt the 3D export | — | ADOPT LATER (dialogue provider) | 12 |
| 7 | Bridge | Structural | Implicit: logic/collision vs. replaceable visual child | Scene composition | NOT NEEDED (keep the convention) | — |
| 8 | Composite | Structural | Implicit: `FenceRow` composes pieces; the SceneTree itself | `Node` tree | NOT NEEDED | — |
| 9 | Decorator | Structural | None | — | NOT NEEDED | — |
| 10 | Facade | Structural | **Explicit**: `CampusWorld` API, `CampusReimport.load_inputs()` | — | **ADOPT NOW** | 3 |
| 11 | Flyweight | Structural | Implicit: shared `TileSet`, textures, `SpriteFrames` | Resource sharing, `TileMapLayer` | NOT NEEDED | — |
| 12 | Proxy | Structural | Loosely: `reference_overlay.gd` lazy disk load | `ResourceLoader` | ADOPT LATER (P2 only) | 13 |
| 13 | Chain of Responsibility | Behavioral | Implicit: `_unhandled_input` + `set_input_as_handled()` | Input propagation | NOT NEEDED | — |
| 14 | Command | Behavioral | None (input via `InputMap` actions) | `InputMap`, `Callable` | ADOPT LATER | 7 |
| 15 | Interpreter | Behavioral | None | `Expression` | NOT NEEDED | — |
| 16 | Iterator | Behavioral | Implicit: `Result.records_in()`, `for … in` | GDScript iteration | NOT NEEDED | — |
| 17 | Mediator | Behavioral | Implicit: `main.gd`, `campus_pixel_art.gd` composition glue | — | **ADOPT NOW** (composition root) | 2 |
| 18 | Memento | Behavioral | None | `var_to_str`, `ResourceSaver` | ADOPT LATER (save/load) | 8 |
| 19 | Observer | Behavioral | **Explicit**: typed `motion_updated` signal, `Resource.changed` | Signals | **ADOPT NOW** | 1 |
| 20 | State | Behavioral | Implicit: idle/walk selection in `player_animation.gd` | — | ADOPT LATER (enum FSM now) | 6 |
| 21 | Strategy | Behavioral | Anti-pattern instead: `match style` switches in `campus_prop*.gd` | `Callable`, Resource scripts | ADOPT LATER | 10 |
| 22 | Template Method | Behavioral | Implicit: `CampusPixelBuilder.build()` calls `super.build()` then adds steps | Virtual `_ready`/`_process` | **ADOPT NOW** (test harness base) | 5 |
| 23 | Visitor | Behavioral | None | — | NOT NEEDED | — |

## Ranked recommendations

1. **Observer (Godot signals).** Interaction, dialogue and quest events. Uses the engine directly with no custom observer classes.
2. **Mediator as a scene composition root.** One `gameplay_root.gd` wires Player, interaction, dialogue, quest and UI, so systems never search the tree for each other.
3. **Facade over the main campus scene.** A stable world API (spawn, bounds, location anchors) keeps gameplay code out of generated node paths.
4. **Builder (existing).** Keep the offline scene builders and their ownership rules. Add no new builders.
5. **Template Method for GDScript tests.** One shared `SceneTree` test base for new tests replaces the duplicated check boilerplate.
6. **State.** Use an enum FSM in the NPC component now. Promote it to GoF state objects only when the trigger in §20 occurs.
7. **Command.** Data-authored dialogue/quest effects, once there is more than one kind of effect.
8. **Memento.** Versioned `GameState` snapshots for save/load in Sprint 02.
9. **Singleton.** At most one autoload (`GameState`), once state must survive scene changes.
10. **Strategy.** NPC movement/schedule behaviour, once a second behaviour exists.
11. **Factory Method.** An NPC spawner from roster data, once NPCs are no longer hand-placed.
12. **Adapter.** The `DialogueProvider` port for the optional server-side AI dialogue (P2).
13. **Proxy.** A caching/rate-limiting provider wrapper for P2 AI dialogue only.

---

## Creational

### 1. Factory Method — ADOPT LATER

1. **Purpose:** Defer the concrete type of a created object to a method or subclass.
2. **Existing usage:** Implicit and data-keyed rather than subclass-based. `campus_props.gd:29-30` builds `PROP_ROOT + style + ".tscn"` and instantiates it. `CampusSceneBuilder` picks `BUILDING_SCENE`/`GATE_SCENE`/`FENCE_SCENE` by category (`campus_scene_builder.gd:9-11`, `_apply_placeholder` at :378). `CampusCoordinateConverter.from_metadata()` (`CampusCoordinateConverter.gd:25`) and `CampusLayoutImporter.load_dir()` (`CampusLayoutImporter.gd:67`) are static creation methods (closer to "named constructors" than GoF Factory Method).
3. **Godot application:** A `NPCSpawner` that maps `NPCDefinition.scene` (or a role id) to a `PackedScene` and instantiates and configures it.
4. **System:** NPC population (Sprint 02: 10–20 NPCs with schedules).
5. **Benefits:** One place that sets up NPC definitions, schedules and anchors; stable IDs are enforced at spawn.
6. **Trade-offs:** For 3 hand-placed NPCs (Week 1), it adds indirection and hides the NPCs from the editor.
7. **Godot equivalent:** `PackedScene.instantiate()` already creates objects. Only the selection-and-configuration step is new.
8. **Recommendation:** ADOPT LATER. **Trigger:** NPCs are created from roster data instead of being placed in a scene, or the count goes above roughly 5.
9. **Evidence:** GDD P0 says "3 NPCs"; Sprint 02 says "profiles for 10-20 NPCs".
10. **Example:** Not justified yet.

### 2. Abstract Factory — NOT NEEDED

1. **Purpose:** Create families of related objects without naming their concrete classes.
2. **Existing usage:** None. The closest analogue is the placeholder family vs. the pixel-art family, which the builders choose deterministically (`campus_pixel_builder.gd:101-117` hides placeholders that have art).
3. **Godot application:** Theme families (placeholder vs. final art) or platform families.
4. **System:** Art integration.
5. **Benefits:** Swap whole families at once.
6. **Trade-offs:** Needs parallel class hierarchies, and this project has neither.
7. **Godot equivalent:** Art is swapped by replacing textures in stable scene/atlas slots (`ARCHITECTURE.md`, "Replace atlas visuals in the same slots"), and `Theme` covers UI.
8. **Recommendation:** NOT NEEDED.
9. **Evidence:** The asset pipeline swaps files, not object families (`docs/art/ASSET_PIPELINE.md`).
10. **Example:** None.

### 3. Builder — ADOPT NOW (keep the existing builders; add none)

1. **Purpose:** Build a complex object step by step, separating construction from representation.
2. **Existing usage:** **Explicit and central.** `CampusSceneBuilder` plans and applies a reconcile (`campus_scene_builder.gd:111` `plan`, :153 `apply`). `GateDemoBuilder.build()` (`gate_demo_builder.gd:95`) paints ground, fences, props and bounds. `CampusPixelBuilder` extends it with buildings and trees (`campus_pixel_builder.gd:43-51`). The CLI scripts act as directors (`campus_pixel_cli.gd:14-26`, `gate_demo_cli.gd`, `campus_reimport_cli.gd`). `snapshot()` (`gate_demo_builder.gd:480`) makes the builds verifiable and idempotent (`--check` in CI).
3. **Godot application:** Offline/editor-time generation of `.tscn` content. It is never used at runtime.
4. **System:** Campus world generation.
5. **Benefits:** Deterministic, reviewable diffs; generated and hand-owned nodes are separated by meta tags; CI staleness checks.
6. **Trade-offs:** The builders are large (`campus_scene_builder.gd` 648 lines, `gate_demo_builder.gd` 528 lines). Coupling by inheritance: `CampusPixelBuilder` reuses `GateDemoBuilder.CONFIG_PATH`. Helpers are duplicated (`_clear`/`_own` in both builders).
7. **Godot equivalent:** None for this scope. `@tool` scripts and `EditorScript` are the hosts.
8. **Recommendation:** ADOPT NOW, meaning **keep as is** and document the ownership rules for agents. Do not add new builders for gameplay, and do not extend the 3D-to-2D conversion (see the exclusions in `AGENTS.md`).
9. **Evidence:** CI steps "Campus re-import is up to date", "Gate demo is up to date" and "Full campus scene is up to date" (`.github/workflows/validate.yml`).
10. **Example:** Already in the repo.

### 4. Prototype — NOT NEEDED

1. **Purpose:** Create objects by cloning a configured instance.
2. **Existing usage:** Implicit. `campus_prop.gd:13` uses `entry.duplicate(true)`. Tree props use `resource_local_to_scene` footprints (`scenes/campus/gate_demo/props/uit_tree_round.tscn`). Every `PackedScene.instantiate()` clones a serialized template.
3. **Godot application:** Per-instance runtime state copied from a shared `.tres` template.
4. **System:** NPC definitions, quest definitions.
5. **Benefits:** Engine-native and cheap.
6. **Trade-offs:** Mutating a shared `.tres` at runtime leaks state across instances, which is a common Godot bug.
7. **Godot equivalent:** `PackedScene`, `Resource.duplicate(deep)`, `resource_local_to_scene`.
8. **Recommendation:** NOT NEEDED as a pattern. **Rule instead:** definition resources (`NPCDefinition`, `QuestDefinition`) are read-only at runtime, and mutable state lives in `GameState` (ARCHITECTURE rule 1, "Simulation state must not be stored only in visual nodes").
9. **Evidence:** See above.
10. **Example:** None.

### 5. Singleton — ADOPT LATER

1. **Purpose:** One globally reachable instance.
2. **Existing usage:** None. `project.godot` has no `[autoload]`. `ARCHITECTURE.md` rule 5 says: "Avoid adding global autoloads until concrete cross-scene coordination exists."
3. **Godot application:** An autoload (`GameState`), which is a scene-tree node reachable by name rather than a strict GoF singleton. It can still be instantiated elsewhere, for example in tests.
4. **System:** Game state, save/load, scene transitions.
5. **Benefits:** State survives `change_scene_to_*`.
6. **Trade-offs:** Hidden dependencies, test coupling, and agents tend to pile unrelated logic into it.
7. **Godot equivalent:** Autoload.
8. **Recommendation:** ADOPT LATER. **Trigger:** the first scene change that must preserve state (interiors, title screen) or save/load (Sprint 02). Until then `GameState` is a `RefCounted` owned by the composition root and passed by injection. When promoted, allow **one** autoload that holds state only, never UI or gameplay logic.
9. **Evidence:** The game currently has a single main scene. Interiors are "closed" (`GDD.md`).
10. **Example:** Not justified yet.

## Structural

### 6. Adapter — ADOPT LATER

1. **Purpose:** Convert one interface into another that clients expect.
2. **Existing usage:** Implicit. `CampusLayoutImporter` (parse/validate the 3D JSON export) plus `CampusCoordinateConverter` (Three.js X/Z → Godot 2D, `CampusCoordinateConverter.gd:1-8`) adapt an external format into Godot 2D. This pipeline is frozen by the task's exclusions.
3. **Godot application:** A `DialogueProvider` port. `LocalDialogueProvider` reads `.tres` content; a later `RemoteDialogueProvider` adapts an HTTP backend response into the same `DialogueLine` shape.
4. **System:** Dialogue (P2 AI NPC).
5. **Benefits:** Deterministic local dialogue stays authoritative, and the remote path can be swapped in and tested in isolation.
6. **Trade-offs:** With only one provider, the interface is speculative.
7. **Godot equivalent:** None. GDScript has duck typing, so the "interface" is a documented method set or a base class.
8. **Recommendation:** ADOPT LATER. **Trigger:** P2 server-side AI dialogue is approved (`ARCHITECTURE.md`: "deterministic content provider first; optional remote LLM adapter later"). Never call a model API from the client (`AGENTS.md`, "Coding conventions").
9. **Evidence:** GDD "AI-enabled NPC: optional server-based dialogue in a later phase".
10. **Example:** Not justified yet.

### 7. Bridge — NOT NEEDED (keep the convention)

1. **Purpose:** Decouple an abstraction from its implementation so the two can vary independently.
2. **Existing usage:** The convention already exists. `building_visual.gd:3` says "Replace this presentation component with licensed art without touching physics". `campus_building.gd` owns collision while `$Visuals` draws. `campus_prop.gd` and `campus_prop_visual.gd` are split the same way. `player.gd` emits motion and `player_animation.gd` presents it.
3. **Godot application:** Logic node + presentation child.
4. **System:** All world objects, Player, NPC.
5. **Benefits:** Art replacement without regressions in collision.
6. **Trade-offs:** None, as long as it stays a convention rather than a class hierarchy.
7. **Godot equivalent:** Scene composition (child nodes) already provides the separation.
8. **Recommendation:** NOT NEEDED as a GoF structure. Keep the rule "collision/logic never derived from art; visuals are replaceable children" (`docs/campus/FULL_CAMPUS_PIXEL.md`: "Collision … never derived from art").
9. **Evidence:** See above.
10. **Example:** None.

### 8. Composite — NOT NEEDED

1. **Purpose:** Treat individual objects and compositions uniformly in a tree.
2. **Existing usage:** The `Node` tree is a composite. `FenceRow` composes N segments and N+1 pillars (`fence_row.gd:44-54`).
3. **Godot application:** Scene trees; possibly nested quest objectives.
4. **System:** World, quests.
5. **Benefits:** Uniform traversal.
6. **Trade-offs:** A custom composite on top of the SceneTree duplicates the engine. Nested quest objectives are not required (GDD: "one quest").
7. **Godot equivalent:** `Node` / `SceneTree`.
8. **Recommendation:** NOT NEEDED. Quests use a flat, ordered objective list.
9. **Evidence:** See above.
10. **Example:** None.

### 9. Decorator — NOT NEEDED

1. **Purpose:** Add responsibilities to an object dynamically by wrapping it.
2. **Existing usage:** None.
3. **Godot application:** Stat or buff modifiers, layered dialogue filters.
4. **System:** None in scope. There are no stats, items or buffs in the GDD.
5. **Benefits:** n/a.
6. **Trade-offs:** Wrapping chains are hard to debug in GDScript.
7. **Godot equivalent:** Child component nodes add behaviour by composition.
8. **Recommendation:** NOT NEEDED.
9. **Evidence:** The GDD non-goals include inventory. No stat system is planned.
10. **Example:** None.

### 10. Facade — ADOPT NOW

1. **Purpose:** Provide a simple interface to a complex subsystem.
2. **Existing usage:** **Explicit in the legacy world** (removed in the 2026-11-05 cleanup; line references are to `7087b09`). `campus_world.gd:51-72` exposes `get_world_rect()`, `configure_camera()` and `get_location_anchors()`, and `main.gd:4-8` uses only that API. `CampusReimport.load_inputs()` (`campus_reimport.gd:21`) is a facade over config, importer and converter.
3. **Godot application:** A small world API on the current main campus (`CampusPixelArt`): `get_spawn_point()`, `get_world_rect()`, `get_location_anchor(id)` and `get_location_anchors()`.
4. **System:** World ↔ gameplay (NPC homes, quest "visit place" targets, player spawn, camera bounds).
5. **Benefits:** Gameplay code stops depending on generated node paths that can change on rebuild. Today `campus_pixel_art.gd:43-53` reaches into `$Phase02/ReviewLayer`, `DemoOverlay/MissingFenceArt` and `$Phase02/Gate/*/Adjust/Generated/Label`.
6. **Trade-offs:** One small script and a hand-owned `Locations` node. It must not grow into a world manager.
7. **Godot equivalent:** None. `%UniqueName` access helps inside one scene but does not give a cross-system contract.
8. **Recommendation:** **ADOPT NOW.** The new main campus has no location anchors ("Old features not ported: location anchors", `docs/campus/FULL_CAMPUS_PIXEL.md`), yet the Week 1 quest needs "visit place" targets. Anchor positions are provisional game data and must be flagged as such in `CAMPUS_REFERENCE.md`.
9. **Evidence:** See above.
10. **Example (proposed, not in repo):**

```gdscript
# game/scripts/world/campus_locations.gd: on a hand-owned Node2D "Locations" (never builder-generated)
class_name CampusLocations
extends Node2D
## Read-only world API for gameplay. Children are LocationAnchor markers with stable CampusLocation ids.

func get_location_anchor(location_id: StringName) -> Marker2D:
	for anchor: Node in get_children():
		if anchor is Marker2D and anchor.location != null and anchor.location.location_id == location_id:
			return anchor
	push_error("Unknown location id: %s" % location_id)
	return null
```

It reuses the existing `location_anchor.gd` and `CampusLocation` resource unchanged.

### 11. Flyweight — NOT NEEDED

1. **Purpose:** Share intrinsic state among many fine-grained objects.
2. **Existing usage:** Engine-level. One `TileSet` serves 34,488 ground cells in `CampusPixelArt` (`docs/campus/FULL_CAMPUS_PIXEL.md`). 58 trees share two textures. Players share `player_frames.tres`. Note: `campus_building.gd:46-51` deliberately creates **unique** shapes per instance so that differently sized buildings stay independent.
3. **Godot application:** Share `SpriteFrames` and `NPCDefinition` across NPC instances.
4. **System:** Rendering, NPCs.
5. **Benefits:** Memory, important on the Web target.
6. **Trade-offs:** Shared resources must not be mutated per instance (see Prototype).
7. **Godot equivalent:** Resources are reference-counted and shared by default. `TileMapLayer` is the flyweight for tiles.
8. **Recommendation:** NOT NEEDED as custom code.
9. **Evidence:** See above.
10. **Example:** None.

### 12. Proxy — ADOPT LATER (P2 only)

1. **Purpose:** A surrogate that controls access to another object (lazy, remote or protective).
2. **Existing usage:** Loosely. `reference_overlay.gd:33-46` loads its image lazily from disk and degrades to "absent" on Web. That is a guard more than a full proxy.
3. **Godot application:** A `CachedDialogueProvider` wrapping the remote provider: it caches responses, enforces rate limits and falls back to local lines when offline.
4. **System:** P2 AI dialogue.
5. **Benefits:** Cost, latency and offline safety on Web.
6. **Trade-offs:** No value until a remote provider exists.
7. **Godot equivalent:** `ResourceLoader.load_threaded_request()` covers lazy asset loading.
8. **Recommendation:** ADOPT LATER. **Trigger:** the remote dialogue provider exists (combined with Adapter, §6).
9. **Evidence:** GDD "no AI calls per frame; deterministic game state remains authoritative".
10. **Example:** Not justified yet.

## Behavioral

### 13. Chain of Responsibility — NOT NEEDED

1. **Purpose:** Pass a request along a chain until a handler handles it.
2. **Existing usage:** Godot input propagation. `campus_map_overlay.gd:17-24` and `campus_pixel_map.gd:60-67` consume M/Esc with `set_input_as_handled()`. Scene glue uses `_unhandled_input` (`campus_pixel_art.gd:32`).
3. **Godot application:** UI consumes input before gameplay (dialogue box swallows `interact` while open).
4. **System:** Input, UI and dialogue focus.
5. **Benefits:** Already provided by the engine.
6. **Trade-offs:** A custom chain would duplicate `_input` → `_gui_input` → `_shortcut_input` → `_unhandled_key_input` → `_unhandled_input`.
7. **Godot equivalent:** Input event propagation.
8. **Recommendation:** NOT NEEDED. **Rule instead:** new gameplay and UI keys go through `InputMap` actions (`interact`, `toggle_map`), not `physical_keycode` literals, and the handler that consumes an event calls `set_input_as_handled()`. Existing debug keys are hard-coded (`KEY_M`, `KEY_P`, `KEY_O`, `KEY_F`) and collide across scenes (M = map in `CampusPixelArt`, M = missing-art lines in `gate_pixel_art_demo.gd:40`).
9. **Evidence:** See above.
10. **Example:** None.

### 14. Command — ADOPT LATER

1. **Purpose:** Encapsulate a request as an object (queue, log, undo, data-driven).
2. **Existing usage:** None. Player input already goes through `InputMap` actions (`player.gd:9`).
3. **Godot application:** Data-authored effects on `Resource` subclasses, for example `StartQuestEffect`, `SetFlagEffect` and `GiveItemEffect`, with `apply(state: GameState)`. They are attached to dialogue endings or quest steps.
4. **System:** Dialogue → quest/state side effects.
5. **Benefits:** Content authors add behaviour in `.tres` files without new code paths. Effects can be unit-tested against a bare `GameState`.
6. **Trade-offs:** For one quest started by one NPC, a direct `quest_tracker.start(id)` call in the composition root is simpler.
7. **Godot equivalent:** `Callable` covers in-code commands. There is no data-authored equivalent.
8. **Recommendation:** ADOPT LATER. **Trigger:** dialogue or quest content needs two or more kinds of side effects authored in data. No undo is required.
9. **Evidence:** GDD core loop "interact → receive goal → … → receive feedback".
10. **Example:** Not justified yet.

### 15. Interpreter — NOT NEEDED

1. **Purpose:** Define a grammar and evaluate sentences in it.
2. **Existing usage:** None.
3. **Godot application:** Dialogue/quest condition strings.
4. **System:** Dialogue branching.
5. **Benefits:** Expressive content.
6. **Trade-offs:** A custom DSL costs parser, tests, error reporting and tooling.
7. **Godot equivalent:** The `Expression` class, or typed condition resources.
8. **Recommendation:** NOT NEEDED. If conditions appear, use typed `Resource` conditions (for example `flag_id` + `expected`). Use `Expression` only if a real need exceeds that.
9. **Evidence:** The GDD calls for canned or contextual dialogue only.
10. **Example:** None.

### 16. Iterator — NOT NEEDED

1. **Purpose:** Sequential access without exposing representation.
2. **Existing usage:** `CampusLayoutImporter.Result.records_in(categories)` (used in `campus_pixel_builder.gd:28,81`) and plain `for … in`.
3. **Godot application:** n/a.
4. **System:** n/a.
5. **Benefits:** Provided by the language.
6. **Trade-offs:** n/a.
7. **Godot equivalent:** GDScript `for`, plus the custom iterator protocol (`_iter_init`/`_iter_next`/`_iter_get`) if ever needed.
8. **Recommendation:** NOT NEEDED.
9. **Evidence:** See above.
10. **Example:** None.

### 17. Mediator — ADOPT NOW (as the scene composition root)

1. **Purpose:** Centralize how a set of objects interact so that they do not reference each other.
2. **Existing usage:** Implicit and good. `main.gd:4-8` (legacy, removed 2026-11-05) only composes: it places Player, configures the camera and configures the map. `campus_pixel_art.gd:15-29` does the same for the current main scene.
3. **Godot application:** `gameplay_root.gd` on a `Gameplay` node in `main.tscn`. It holds references to Player, InteractionDetector, DialogueBox, QuestTracker, GameState and the world facade, and connects their signals. Systems expose signals and methods only.
4. **System:** Interaction ↔ Dialogue ↔ Quest ↔ UI ↔ Player controls.
5. **Benefits:** No `get_node("/root/...")`, no global event bus, a single wiring point that is easy for agents to find, and every system can be tested with fakes.
6. **Trade-offs:** It can grow into a god object. **Guardrail:** it only wires and routes; it holds no rules or state of its own. Split by feature if it grows beyond about 150 lines.
7. **Godot equivalent:** None. Signals are the transport; the mediator decides the connections.
8. **Recommendation:** **ADOPT NOW.** It is preferred over an `EventBus` autoload because there is one gameplay scene and ARCHITECTURE rule 5 applies.
9. **Evidence:** See above.
10. **Example (proposed, not in repo):**

```gdscript
# game/scripts/gameplay/gameplay_root.gd: wiring only; no game rules live here
extends Node

@export var player: CharacterBody2D
@export var detector: InteractionDetector
@export var dialogue_box: DialogueBox
@export var locations: CampusLocations

var state := GameState.new()
var dialogue := DialogueRunner.new()
var quests := QuestTracker.new(state)

func _ready() -> void:
	detector.interaction_requested.connect(_on_interaction_requested)
	dialogue_box.bind(dialogue)
	dialogue.finished.connect(_on_dialogue_finished)

func _on_interaction_requested(target: Interactable) -> void:
	if target.dialogue == null:
		return
	player.set_controls_enabled(false)
	dialogue.start(target.dialogue, target.subject_id)

func _on_dialogue_finished(subject_id: StringName) -> void:
	player.set_controls_enabled(true)
	quests.record_event(&"talked_to", subject_id)
```

### 18. Memento — ADOPT LATER (Sprint 02 save/load)

1. **Purpose:** Capture and restore an object's state without breaking encapsulation.
2. **Existing usage:** None. There is no save system.
3. **Godot application:** `GameState.to_snapshot() -> Dictionary` (including a `schema_version`) and `GameState.restore(snapshot)`. `SaveService` writes JSON to `user://` (IndexedDB on Web).
4. **System:** Save/Load.
5. **Benefits:** Versioned, testable round-trips; scene nodes are never serialized directly.
6. **Trade-offs:** Migration code per schema version.
7. **Godot equivalent:** `JSON`, `var_to_str` and `ResourceSaver` can persist data but do not define what the snapshot contains.
8. **Recommendation:** ADOPT LATER. **Trigger:** Sprint 02 save/load. **Do now (cheap):** keep all mutable gameplay state in `GameState` (plain typed data) from day one so the snapshot is trivial later.
9. **Evidence:** GDD P1 "save/load"; ARCHITECTURE "Save: versioned schema with migrations as needed".
10. **Example:** Not justified yet.

### 19. Observer — ADOPT NOW

1. **Purpose:** Notify dependents automatically when a subject changes.
2. **Existing usage:** **Explicit.** The typed `signal motion_updated(direction, actual_velocity)` (`player.gd:4,12`) is connected in the scene to `player_animation.gd` (`player.tscn:32`). `Resource.changed` / `emit_changed()` drive editor rebuilds (`campus_layout.gd`, `campus_world.gd:11,32`, `campus_terrain.gd:21`; legacy files, removed 2026-11-05).
3. **Godot application:** Typed signals: `Interactable.interacted(actor)`, `InteractionDetector.focus_changed(target)` / `interaction_requested(target)`, `DialogueRunner.line_started(line)` / `finished(subject_id)`, `QuestTracker.quest_updated(quest_id)` / `quest_completed(quest_id)`, `NPC.state_changed(from, to)`.
4. **System:** All gameplay ↔ UI communication.
5. **Benefits:** UI observes simulation and never owns it. Signals can be asserted in tests by connecting a lambda and counting calls.
6. **Trade-offs:** Connections made in many places are hard to trace. **Rule:** connect in the scene file or in the composition root (§17), never from deep inside unrelated nodes.
7. **Godot equivalent:** Signals are the engine's built-in Observer. Use them directly; do not write observer base classes.
8. **Recommendation:** **ADOPT NOW** (extend the existing usage).
9. **Evidence:** See above.
10. **Example (proposed, not in repo):**

```gdscript
# game/scripts/interaction/interactable.gd: component Area2D placed on an NPC, sign, door…
class_name Interactable
extends Area2D

signal interacted(actor: Node2D)

@export var subject_id: StringName          ## stable id, e.g. &"npc_minh"
@export var prompt: String = "Talk"
@export var dialogue: DialogueData            ## optional; null = no dialogue

func interact(actor: Node2D) -> void:
	interacted.emit(actor)
```

### 20. State — ADOPT LATER (enum FSM now)

1. **Purpose:** Let an object change its behaviour when its internal state changes, with one object per state.
2. **Existing usage:** Implicit and minimal. `player_animation.gd:11-24` derives idle/walk and facing from motion. No FSM exists.
3. **Godot application:** NPC behaviour (idle, walk route, talking, scheduled travel). Player control mode (free vs. in dialogue).
4. **System:** NPC behaviour, Player controller.
5. **Benefits:** Clear transitions and testable `state_changed`.
6. **Trade-offs:** GoF state objects (one class or node per state) are heavy for 2–3 states. Week 1 NPCs need only `IDLE` and `TALKING`.
7. **Godot equivalent:** None built in. `AnimationTree` state machines cover animation only.
8. **Recommendation:** ADOPT LATER for GoF State. **Now:** a typed `enum` + `_transition_to(state)` + `signal state_changed(from, to)` inside the NPC component, with tested transitions. Player gets `set_controls_enabled(bool)`, not an FSM. **Trigger for promotion:** more than about 4 states, or states with their own enter/exit/update logic and data (Sprint 02 schedules and routes).
9. **Evidence:** GDD "Background NPC: routes / schedule" in P1.
10. **Example (proposed, not in repo):**

```gdscript
enum Mode { IDLE, TALKING }
signal state_changed(from: Mode, to: Mode)
var mode: Mode = Mode.IDLE

func _transition_to(next: Mode) -> void:
	if next == mode:
		return
	var previous := mode
	mode = next
	state_changed.emit(previous, next)
```

### 21. Strategy — ADOPT LATER

1. **Purpose:** Encapsulate interchangeable algorithms behind one interface.
2. **Existing usage:** None. The opposite smell existed: `match style` type switches in `campus_prop.gd:41-53` (legacy, removed 2026-11-05) (collision per style) and `campus_prop_visual.gd:13-45` (drawing per style). These belong to the legacy scene; refactoring them is not justified now.
3. **Godot application:** `NPCMovementBehavior` resources (stationary, patrol route, schedule-driven) chosen per NPC in the Inspector; `DialogueProvider` (see Adapter).
4. **System:** NPC behaviour, dialogue.
5. **Benefits:** New behaviours without touching the NPC script; configured per `.tres`.
6. **Trade-offs:** With one behaviour (stationary), the abstraction is empty, which the adoption rules forbid.
7. **Godot equivalent:** `Callable` for small cases; `Resource` with a script for Inspector-configurable strategies.
8. **Recommendation:** ADOPT LATER. **Trigger:** a second NPC movement behaviour (Sprint 02 "simple schedules").
9. **Evidence:** See above.
10. **Example:** Not justified yet.

### 22. Template Method — ADOPT NOW (test harness base only)

1. **Purpose:** Define an algorithm's skeleton in a base class and let subclasses fill in steps.
2. **Existing usage:** Implicit. `CampusPixelBuilder.build()` calls `super.build()` and then adds steps (`campus_pixel_builder.gd:43-51`). Godot's virtual callbacks (`_ready`, `_physics_process`) are template hooks. **Duplication found:** 8 of the 9 GDScript test files re-declare the same `checks`/`failures` counters, `_check()`, `_initialize() → call_deferred(&"_run")` and the exit logic (`game/tests/*.gd`).
3. **Godot application:** `game/tests/support/scene_tree_test.gd`: a `SceneTree` base that owns `_initialize`, counting, `check()`, `check_eq()`, signal-capture helpers and `quit(code)`. Subclasses implement `run_tests()`.
4. **System:** Testing.
5. **Benefits:** New tests are shorter and uniform, so agents write consistent tests with less code. No dependency or plugin is added.
6. **Trade-offs:** Existing tests must not be rewritten for style alone. Migrate opportunistically.
7. **Godot equivalent:** None. GUT and GdUnit4 provide this but need plugin approval and verified 4.7.2 support (see [TESTING_STRATEGY.md](TESTING_STRATEGY.md)).
8. **Recommendation:** **ADOPT NOW** for **new** tests. Do not use it for runtime glue: the three runtime-glue scripts (`campus_pixel_art.gd`, `gate_pixel_art_demo.gd`, `campus_2d_prototype.gd`) duplicate debug-key handling, but two of them are review/demo scenes; consolidate them only in an approved cleanup task.
9. **Evidence:** See above.
10. **Example (proposed, not in repo):**

```gdscript
# game/tests/support/scene_tree_test.gd
class_name SceneTreeTest
extends SceneTree

var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	call_deferred(&"_main")

func _main() -> void:
	await run_tests()
	print("%s: %d checks, %d failures" % [suite_name(), checks, failures])
	quit(0 if failures == 0 else 1)

func run_tests() -> void:  ## override
	pass

func suite_name() -> String:  ## override
	return get_script().resource_path.get_file()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
```

### 23. Visitor — NOT NEEDED

1. **Purpose:** Add operations to a stable class hierarchy without changing the classes.
2. **Existing usage:** None. The closest analogue is `snapshot()` walking nodes (`gate_demo_builder.gd:480`, `campus_scene_builder.gd:598`) with `is`-checks, which is adequate.
3. **Godot application:** Save serialization over heterogeneous nodes.
4. **System:** Save/load.
5. **Benefits:** n/a. GDScript has no method overloading, so double dispatch is clumsy.
6. **Trade-offs:** High ceremony. Save goes through `GameState` data, not node traversal.
7. **Godot equivalent:** `is` checks and duck typing.
8. **Recommendation:** NOT NEEDED.
9. **Evidence:** See above.
10. **Example:** None.

---

## Non-GoF practices this design relies on

These practices are not GoF patterns, but the architecture depends on them:

- **Data-driven definitions as `Resource`s** (`NPCDefinition`, `DialogueData`, `QuestDefinition`), following the existing `CampusLocation`, `CampusLayout` and `CampusConversionConfig` resources.
- **Component nodes** (`Interactable`, `InteractionDetector`), following the existing `player_animation.gd` and `pixel_camera.gd` components.
- **Dependency injection** through `@export` node references and `configure(...)`/`bind(...)` calls, following `CampusMap.configure(world, player)` (`main.gd:8`).
- **Generated vs. hand-owned nodes** with meta tags (`campus_generated`, `demo_generated`), following the builder contracts.
