# Technical Architecture — v0.1

## Gameplay layer: interaction, NPCs, dialogue, first quest (2026-11-05)

This implements [ARCHITECTURE_PROPOSAL.md](ARCHITECTURE_PROPOSAL.md) Phases B–E under the accepted
decisions in [PATTERN_DECISIONS.md](PATTERN_DECISIONS.md). The pattern rationale is in
[DESIGN_PATTERNS.md](DESIGN_PATTERNS.md), and current status and test results are in
[PROJECT_STATUS.md](PROJECT_STATUS.md). The generated `CampusPixelArt.tscn`, the campus layout and
all art are unchanged.

**Where it lives (PD-017).** Everything is added to the inherited `scenes/main/main.tscn`:
- `World/Locations`: a `CampusLocations` facade with `LocationTrigger` areas.
- `World/NPCs`: three `npc.tscn` instances, Y-sorted with the Player.
- `HUD/QuestHud`, `HUD/InteractionPrompt` and `HUD/DialogueBox`.
- `Gameplay` (`GameplayRoot`).

Builders never touch `main.tscn`. `scene_load_test.gd` asserts that the inherited paths
(`World`, `World/Player`, `HUD`, `SpawnPoint`, `Camera2D`) still exist.

**Modules.**

| Layer | Files | Role |
|---|---|---|
| Data (read-only `Resource`s) | `scripts/data/{dialogue_line,dialogue_data,npc_definition,quest_objective,quest_definition}.gd`; `data/{dialogue,npcs,quests}/*.tres`; `data/locations/loc_*.tres` (existing `CampusLocation`) | Content with stable IDs (`npc_*`, `quest_*`, `loc_*`) |
| Simulation (`RefCounted`, no nodes) | `scripts/state/game_state.gd`, `scripts/dialogue/dialogue_runner.gd`, `scripts/quest/quest_tracker.gd` | All mutable state lives in `GameState`. Rules live in `QuestTracker`. Conversation progress lives in `DialogueRunner`. |
| World components | `scripts/interaction/{interactable,interaction_detector}.gd`, `scenes/interaction/interactable.tscn`, `scripts/npc/npc.gd`, `scenes/npc/npc.tscn`, `scripts/world/{campus_locations,location_trigger}.gd` | Detection, NPC enum FSM (`IDLE`/`TALKING`, `state_changed`), and the location facade |
| UI (observes only) | `scripts/ui/{dialogue_box,interaction_prompt,quest_hud}.gd`, `scenes/ui/*.tscn` | Renders signals; `DialogueBox` turns `interact`/`ui_accept` into `advance()` |
| Composition root | `scripts/gameplay/gameplay_root.gd` | Creates the simulation objects and connects signals. It holds no rules (about 50 lines). |

**Flow.**
1. `InteractionDetector` (child of Player, layer 0 / mask 4) focuses the nearest `Interactable`
   (layer 4, physics layer 3 "interaction"). On `interact` (E) it emits `interaction_requested`.
2. `GameplayRoot` asks `QuestTracker.dialogue_for(subject_id)` for quest-specific lines and falls
   back to the interactable's default. It starts `DialogueRunner`, then freezes the Player
   (`Player.set_controls_enabled(false)`) and the detector.
3. On `DialogueRunner.finished`, it releases both and calls
   `QuestTracker.record_event(TALKED_TO, id)`.
4. `LocationTrigger.entered` is routed through `CampusLocations.location_entered` to
   `record_event(VISITED, id)`.
5. `QuestHud` observes `quest_started`/`quest_updated`/`quest_completed`.

**Changed existing files:**
- `player.gd`: `class_name Player` and `set_controls_enabled()`; movement is otherwise unchanged.
- `player.tscn`: adds the `InteractionDetector` child.
- `project.godot`: `interact` = E, and physics layer names player/world/interaction.
- `main.tscn`: the additions above.

The NPCs reuse `player_animation.gd` and the existing player frames with a tint. This is placeholder
presentation, not new art (`metadata/art_status = "placeholder"`). No autoload, plugin or network
dependency was added.

## Inspector-driven FenceRow — 2026-11-04

`scenes/world/entrance/fence_row.tscn` adds a separate opt-in `@tool` composer.
Count N creates N span scenes and N+1 pillar scenes, each with independent
ground collision. Inspector setters coalesce deferred rebuilds; generated nodes
have no owner and never save as additional duplicate instances. The segment
presentation repeats/crops the existing texture at native resolution as spacing
changes. Root/piece Y sorting uses the existing ground-anchor convention.
No existing campus/modular-fence scene or texture is changed. See `FENCE_ROW.md`
for the standalone five-segment demo, pixel-grid constraints and validation.

## Approved fence prototype — 2026-11-04

UITEntrance now includes one reusable StaticBody2D modular fence at local
(-248,0), with a yellow pillar at each end of one white fence span. Ground-only
collision and Sprite2D presentation are separate children; the origin sorts
with Player through the existing Y-sort hierarchy. No runtime script or map
data change is needed. Approved PNGs are preserved; offline half-resolution
copies draw at unit scale with nearest filtering. See `UIT_FENCE_PLAYTEST.md`
for scene contracts, placement, captures, checks and remaining review items.

## Current Phase 01 extension

The earlier Day 3 sections below record the starting implementation. Phase 01
keeps Main/Player/camera/project settings and the eight-ID location API. Canonical
geography is now `data/campus/uit_layout.json`; `tools/build_uit_campus.py` compiles
the existing placement/terrain resources, runtime JSON, inventory and blueprint.
Building footprint overrides live in CampusBuildingPlacement as well as positions.

Terrain separates Ground, Roads, Pavements, Grass, GroundDetails and Decorations
(solid perimeter). All use the existing editable TileSet. The painter rebuilds
on load/resource edits; direct painted cells are overwritten. CampusWorld's
new Props child composes small reusable facility/tree/sign scenes from runtime
JSON; each separates Visuals, world-solid geometry and an Approach marker.
`Props.get_landmark_anchors()` exposes new facility IDs independently.

Main/CampusWorld/Buildings/Props use nested Y sorting. Building presentation
sorts at its front ground edge while the node/data origin stays top-left. A
separate Control script under `scripts/ui/` provides the M-key directory with a
player dot; Player and input-map settings remain unchanged. There is no autoload,
runtime Python, generation service or network dependency. JSON must be included
by the Web export non-resource filter. See
[Phase 01 guide](campus/PHASE01_RUN_AND_EDIT.md) for contracts and validation.

## Stack and constraints
Godot 4.7.2 Standard / GDScript, Compatibility renderer, desktop Web target. 640x360 canvas, 16px target grid. Primary test commands documented in AGENTS.md.

## Current scene tree
`Main (Node2D)` composes `CampusWorld`, the existing `Player` (`CharacterBody2D` with collision, animated sprite and pixel camera), and a separate `BlockoutHUD` (`CanvasLayer`). `CampusWorld` contains `Terrain` (Ground, Roads and Decorations `TileMapLayer`s), five inherited building scenes, and outdoor location markers. The displayed map is explicitly provisional; see `CAMPUS_REFERENCE.md` for identity evidence and spatial unknowns.

## Target modules (future)
- World: TileMapLayer outdoor layers, building scenes, region transition and POIs.
- Player: movement, animation, interaction detector.
- Time: deterministic in-game clock and day transitions.
- NPC: profile data, schedules, logic/state, presentation and pathfinding.
- Dialogue: deterministic content provider first; optional remote LLM adapter later.
- Quest: data-defined triggers and progress tracking.
- Academic: schedule, class attendance, grading and events.
- Save: versioned schema with migrations as needed.
- UI: HUD, journal, dialogue overlay.

## Rules
1. Simulation state must not be stored only in visual nodes.
2. NPC schedule and quest content should be data-driven with stable IDs.
3. No direct LLM calls from exported Godot client; backend keeps secrets and rate limits.
4. Offscreen NPCs simulate symbolic state; nearby ones render and pathfind.
5. Avoid adding global autoloads until concrete cross-scene coordination exists.
6. Favor small components, explicitly typed signals, and isolated testable logic.

## Day 1 implementation (historical)
`game/scenes/main/main.tscn`, `game/scripts/world/main.gd`: originally the abstract arena; replaced by Day 3 composition below.
`game/scenes/player/player.tscn`, `game/scripts/player/player.gd`: player scene, input, velocity and collision.
`game/project.godot`: rendering, project entry point, input map.

## Day 2 player and presentation
- `player.gd` keeps `Input.get_vector()` and `move_and_slide()`. `move_speed` is exported in pixels per second. The 13x14 collision shape and collision layers/masks remain unchanged.
- After physics movement, the typed `motion_updated(direction, actual_velocity)` signal feeds the scene-connected `player_animation.gd` component on `AnimatedSprite2D`. Animation never reads keyboard input or moves the body.
- Facing follows movement intent, defaults to down, and persists on release. Horizontal input wins equal diagonal components. Walk playback uses actual displacement, so a fully blocked player idles facing the obstacle; sliding still walks.
- `assets/player/player_frames.tres` contains all eight idle/walk animations. Idle is a single looping pose; walking cycles three distinct poses at 8 fps. The original 16x24 SVG atlas imports at native size with nearest filtering and no mipmaps. No external art dependency is required.
- `pixel_camera.gd` runs after the controller using physics priority 100. Its top-level transform follows the rounded player position and explicitly updates camera scroll. Physics positions retain full precision. Camera smoothing is disabled to keep the character and scenery on the same pixel grid.
- Configure the existing Camera2D **Zoom** property (default `Vector2(1, 1)`) and native **Limit Left/Top/Right/Bottom** properties in the player scene or a world instance. The standalone player retains unbounded limits; Day 3 supplies bounds from its terrain. Use equal, positive integer zoom values for crisp art. See the [Camera2D reference](https://docs.godotengine.org/en/4.5/classes/class_camera2d.html).
- Project stretch now renders the fixed 640x360 viewport at integer window scales, with pixel transform snapping. Extra window space is letterboxed. This replaces Day 1's fractional `canvas_items` scaling to avoid uneven pixel sizes. Pixel stepping at 60 physics ticks per second is intentional; interpolated/subpixel camera easing is outside Day 2.
- No autoload, NPC, quest, world geometry, or network system was added.

## Day 3 outdoor campus blockout

- `scenes/world/campus_world.tscn` is a reusable, player-independent world. `campus_world.gd` exposes `get_world_rect()`, `configure_camera(camera)` and `get_location_anchors()`. The location dictionary belongs to each instance, with eight stable IDs. Scenes support translation at unit scale and zero rotation; rotating/scaling the campus is outside the blockout contract.
- `main.gd` only composes: place Player at `blockout_arrival`, then supply camera limits. No controller/animation/camera component or project setting was changed for Day 3. World size is **1280x896 game pixels / 80x56 cells**, not a real-world scale.
- `scenes/world/campus_terrain.tscn` owns three TileMapLayers sharing `assets/world/campus_tileset.tres`. `data/world/campus_terrain.tres` is the canonical terrain layout: grid size, road/path/plaza rectangles and shrub cells. `campus_terrain.gd` paints deterministic cells once on ready and when the resource changes, including in the editor. There is no per-frame map generation. **Direct tile painting is overwritten on rebuild**; edit the layout resource during blockout. A later art phase can bake painted layers if freeform editing is needed.
- Atlas slots 0–6 are grass, detailed grass, paving, road, plaza, fence, shrub. The original SVG imports at native resolution without mipmaps. Replace atlas visuals in the same slots to preserve the map. Ground and Roads disable collision; Decorations enables it, with only the outer fence tile solid. Shrubs are walkable low decoration. Tile navigation is disabled until an NPC movement design exists.
- `scenes/world/buildings/campus_building.tscn` is the common shell; `building_a.tscn` through `building_e.tscn` supply independent metadata, provisional tile footprints and roof colors. Their world placement is now authored in `data/world/uit_campus_layout.tres` (see the layout correction below). All dimensions/placements are provisional, with no real building functions or floor counts inferred.
- `campus_building.gd` derives three unique rectangle shapes per instance: solid mass and two front wings. A 48px-wide, 32px-deep recessed apron is reachable from the path. The closed inner facade ends movement; there are no interiors or transition triggers. The `Entrance` Marker2D sits inside the apron and is the building's future destination anchor. `building_visual.gd` and the nameplate render independently of physics.
- `scripts/data/campus_location.gd` and `data/locations/*.tres` store identity, stable ID, verification flags, source and notes separately from visuals. Building identities `uit_building_a`–`uit_building_e` are verified, but `placement_verified` remains false. Outdoor `blockout_arrival`, `blockout_plaza`, `blockout_green` are game-only anchors, also provisional. Metadata contains no geometry or runtime simulation state.
- Collision convention remains player layer **1**, mask **2**; buildings/fence layer **2**, mask **0**. Perimeter tiles form a continuous closed ring. Camera limits include the full fenced terrain and are independent from player collision.
- `scenes/ui/campus_blockout_hud.tscn` displays controls and a persistent provisional-layout notice. No NPCs, quest logic, autoload, paid/external runtime dependency, or network calls are added. URLs are inert source metadata.

## UIT entrance — 2026-11-04

`scenes/world/entrance/uit_entrance.tscn` composes four static props at local
(640,800) in CampusWorld: two white gate segments share one texture, plus booth
and sign. Appearance follows selected A; placement is game-only. The 116px
collider gap remains open; the existing perimeter remains closed. This adds no
outside-world transition or navigation destination. Identity/provenance is a
separate `data/locations/uit_entrance.tres` resource referenced as scene metadata.

Forge reduces existing prop images offline by 1/2 with box sampling then shared
palette quantization. Runtime sign/booth/gate canvases are 128x80, 64x80, 128x48;
Sprite2D offsets are (-64,-72), (-32,-72), (-64,-40). StaticBody2D roots sit at
ground anchors; footprints are 120x10, 54x34, 108x6, on layer 2/mask 0. All
sprites have native unit size; right gate mirrors the left, including its tiny
lighting highlights. No animation or runtime entrance script is introduced.

Main, CampusWorld and UITEntrance enable nested Y sorting to sort the sibling
Player against individual prop origins. Terrain stays at z=-1. Existing
Buildings remain an unsorted group; their occlusion is not retrofitted here.
Nearest filtering, lossless import and no mipmaps preserve native pixels.
Three PNGs total 9,517 bytes; raw RGBA8 storage is estimated at 84 KiB, excluding
driver/import overhead. Four sprites/three textures do not justify a new atlas
pipeline. No FPS or browser performance claim is made without target profiling.
Full-resolution sources are .gdignore protected and not runtime dependencies.

Day 3 tests now transform grid queries, path points, camera bounds and reuse
comparisons correctly for the already-translated CampusWorld in Main. Its
authored position (139,-121) is preserved. See `UIT_ENTRANCE_PLAYTEST.md`.

## Validation limits
Headless editor validates script and resource import, and headless runtime performs a limited smoke test. Neither proves that movement and browser export function; playtest and browser smoke checks remain mandatory.

`game/tests/player_day2_test.gd` additionally exercises keyboard events, diagonal displacement, facing, wall blocking/sliding, and camera configuration. Its optional `--visual` mode uses the real renderer to check animation playback and screen-space player stability over fractional diagonal movement. Manual checks and platform limits are in `docs/DAY2_PLAYTEST.md`.

The Day 2 regression now instantiates an isolated player/rectangle fixture rather than depending on the replaced arena. `game/tests/campus_day3_test.gd` loads the real Main scene, checks all resource references/IDs and collision layers, queries the full player shape for navigable cells, verifies paved approaches, physically walks the existing controller between all destinations, pushes against each building and all boundary directions/corners, and checks camera coverage and translated world reuse. AStarGrid2D exists only in that test. Optional `--preview` produces gameplay/overview images with the Compatibility renderer; it does not run the physics suite. Current manual instructions and results are in `DAY3_PLAYTEST.md`.

## UIT relative-layout correction — 2026-11-04

`CampusLayout` / `CampusBuildingPlacement` resources separate composition from
building assets. `data/world/uit_campus_layout.tres` references the terrain data
and an extensible typed array of existing building PackedScenes, unique node
names, local pixel positions and evidence notes. It also holds the entrance and
three outdoor anchor positions. `CampusWorld` is now a tool script that composes
these buildings on ready and resource changes, without saved generated children,
new autoloads or per-frame generation. Existing runtime node paths and location
IDs remain stable. Compatible building scenes expose location, footprint_cells,
Walls and Entrance. Do not hand-edit generated node transforms.

Roads and Decorations are separate reusable TileMapLayer scenes inside Terrain;
the existing deterministic painter and atlas slots remain. Layout follows the
2026 official bottom-gate diagram's relative A–E ordering. Exact geometry remains
provisional, so metadata placement_verified is not promoted. Terrain dimensions,
Main translation, player/animation/camera logic and entrance art/colliders are
unchanged. See `campus/UIT_LAYOUT.md` for the evidence, editing contract, modified
files and validation. The campus regression also checks official relative order,
nonoverlap and instance-local data edits/removal/addition.
