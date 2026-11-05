# Repository audit: 2026-11-05

> **Archived (repository cleanup, 2026-11-05).** Historical record kept for provenance. Paths, scenes, tests and results it describes may no longer exist: the legacy schematic campus (`main_legacy.tscn`, `CampusWorld`, `uit_entrance.tscn`, `ModularFence`) was removed and is recoverable from commit `7087b09`. Current docs: [docs/README.md](../README.md).

> **Follow-up (same day):** R1 and R2 are fixed on this branch, and the gameplay layer has been added.
> The current state is in `PROJECT_STATUS.md`. The audit below is kept as the point-in-time record.

Scope: a read-only audit of branch `claude/pixel-life-gof-audit-6b7f5d` at commit `887eb24`
(clean tree). No production scene, script or asset was modified. Checks were run
locally on Windows 11 with `Godot_v4.7.2-stable_win64_console.exe` (reported version
`4.7.2.stable.official.ed1daf0bf`) and Python 3.14.

## 1. Repository structure

| Path | Role | Size / notes |
|---|---|---|
| `game/` | Godot project (`project.godot`) | 515 tracked files in the repo, 146 PNG |
| `game/scenes/{main,player,world,campus,ui,tests}/` | Scenes by domain | 3 generated campus scenes = 5.2 MB of `.tscn` |
| `game/scripts/{player,world,data,ui,campus}/` | GDScript by domain | 38 scripts, 3,132 lines. The largest are `campus_scene_builder.gd` (648) and `gate_demo_builder.gd` (528). |
| `game/data/` | Resources (`.tres`) and runtime JSON | `campus/`, `campus_3d/`, `locations/`, `world/` |
| `game/assets/` | Approved/draft runtime art | Registered in `docs/art/manifests/` |
| `game/references/`, `game/art_source/` | `.gdignore`'d sources | Not exported |
| `game/tests/` | GDScript `SceneTree` suites + capture tools | 9 suites, 3 capture tools |
| `tools/`, `tests/` | Python pipeline + `unittest` | Offline only |
| `docs/` | GDD, architecture log, campus research, art pipeline, playtests | 27 Markdown files before this audit |
| `prompts/` | Historical agent prompts | 3 files |
| `.github/workflows/` | `validate.yml` (Godot), `assets.yml` (Python) | Pinned Godot 4.7.2 download |

## 2. Engine and project settings (`game/project.godot`)

- `config/features = ("4.7", "GL Compatibility")`. The renderer is `gl_compatibility` for both desktop and mobile.
- Viewport 640×360, window override 1280×720, `stretch/mode="viewport"`, `scale_mode="integer"`,
  `snap_2d_transforms_to_pixel=true`, default texture filter nearest (0).
- Main scene: `res://scenes/main/main.tscn`.
- Input actions: only `move_left/right/up/down` (WASD + arrows). There is **no** `interact` action.
- There is **no `[autoload]`** section, **no `addons/`** and **no editor plugins**.
- There is **no `export_presets.cfg`**, and the dev machine has no Godot export templates (the user
  data `export_templates/` folder is empty). Web export is therefore unverified.

## 3. Scenes, scripts, resources and signals

### Runtime scene graph (current main scene)
`main.tscn` **inherits** the generated `scenes/campus/CampusPixelArt.tscn` (4,763 nodes,
2.4 MB; 34,488 ground cells, 7 building drafts, 58 trees, 16 lamps, 12 fence rows).
The root script is `scripts/campus/campus_pixel_art.gd`. Children: `ReferenceOverlay`,
`Ground` (TileMapLayer), `Phase02/*` (placeholders + collision), `World` (y-sorted: `Player`,
`BuildingArt`, `Trees`, `FenceRows`, `DataProps`, `GateAArtSet`), `Camera2D`
(`prototype_camera.gd`), `HUD/CampusMap` (`campus_pixel_map.gd`) and `SpawnPoint`.

### Legacy and review scenes (kept, still tested)
- `scenes/main/main_legacy.tscn`: `CampusWorld` (`campus_world.gd`), the terrain painter, props,
  `UITEntrance`, the Player and `BlockoutHUD`. Tested by the Day 3, Phase 01, entrance and fence suites.
- `scenes/campus/Campus2DPrototype.tscn` (Phase 02) and `GatePixelArtDemo.tscn` (Phase 03), both generated.

### Script groups
| Group | Files | Runtime? |
|---|---|---|
| Player | `player.gd` (input + `move_and_slide`), `player_animation.gd`, `pixel_camera.gd` | Yes |
| Legacy world | `campus_world.gd`, `campus_terrain.gd`, `campus_building.gd`, `building_visual.gd`, `campus_props.gd`, `campus_prop.gd`, `campus_prop_visual.gd`, `location_anchor.gd`, `main.gd` | Yes (legacy scene) |
| Reusable world | `fence_row.gd`, `fence_segment.gd` (`@tool`) | Yes |
| Data resources | `campus_layout.gd`, `campus_building_placement.gd`, `campus_location.gd`, `campus_terrain_layout.gd` | Yes |
| Campus pipeline | `CampusLayoutImporter.gd`, `CampusCoordinateConverter.gd`, `campus_conversion_config.gd`, `campus_scene_builder.gd`, `gate_demo_builder.gd`, `campus_pixel_builder.gd`, `campus_reimport.gd`, `*_cli.gd`, `editor/*.gd` | Offline/editor. The importer and converter are **also used at runtime** by `campus_pixel_map.gd:23-25`. |
| Scene glue | `campus_pixel_art.gd`, `gate_pixel_art_demo.gd`, `campus_2d_prototype.gd`, `prototype_camera.gd`, `reference_overlay.gd`, `campus_placeholder.gd` | Yes |
| UI | `campus_map_overlay.gd` (legacy), `campus_pixel_map.gd` (current) | Yes |

### Signals and connections
- One custom signal: `player.gd:4` `motion_updated(direction, actual_velocity)`, connected in
  `player.tscn:32` to `AnimatedSprite2D.update_motion`.
- `Resource.changed` → editor rebuilds: `campus_world.gd:11,32`, `campus_terrain.gd:21`,
  `campus_building.gd:16`. These are emitted from the setters in `scripts/data/*.gd`.
- No other custom signals. There are no groups used for lookup and no `/root/` paths.

### Physics layers
Player: layer 1, mask 2. All world solids: layer 2, mask 0. Layer 3 and above are unused.

## 4. Gameplay and NPC implementation

- **Implemented:** eight-direction movement, four-facing idle/walk animation, whole-pixel camera,
  collision, Y-sort, an M-key campus map, debug toggles (O/[/]/P/N/L/F/wheel) and a reusable FenceRow.
- **Not implemented:** NPCs, interaction, dialogue, quests, game state, save/load, time and
  inventory. There are no stubs either. `location_anchor.gd:2` says "deliberately no NPC/quest behavior".
- The new main campus has **no location anchors** (`docs/campus/FULL_CAMPUS_PIXEL.md`, "Old
  features not ported"). The legacy scene has eight (`campus_world.gd:66-72`).

## 5. Reusable components

| Component | Evidence | Reuse value |
|---|---|---|
| `player_animation.gd` | Only needs `update_motion(direction, velocity)`, with no input or physics (`player_animation.gd:2`) | Can drive NPC presentation unchanged |
| `pixel_camera.gd` / `prototype_camera.gd` | Whole-pixel follow; the second adds zoom and fit | Camera |
| `FenceRow` | Inspector-driven, transient generated children (`fence_row.gd`) | World building |
| `CampusLocation` + `location_anchor.gd` | Stable IDs plus verification flags | Quest/NPC anchors on the new campus |
| Prop scenes `scenes/campus/gate_demo/props/*.tscn` | Root at ground anchor, separate footprint, `asset_id` meta | Template for future props/NPCs |
| `CampusPlaceholder` | Generated vs. manual ownership contract (`campus_placeholder.gd:5-10`) | Builder pattern |

## 6. Duplicated logic

1. **Test boilerplate:** 8 of 9 suites re-declare `checks`/`failures`, `_check()`,
   `_initialize() → call_deferred(&"_run")` and the exit logic (`grep "func _check" game/tests` → 8 files).
2. **Scene-glue `_ready` and debug keys:** `campus_pixel_art.gd:15-53`, `gate_pixel_art_demo.gd:13-48` and
   `campus_2d_prototype.gd:29-63` each disable the player camera, spawn, set up `prototype_camera` and handle O/[/]/P/L.
3. **Map overlays:** `campus_map_overlay.gd:17-29` and `campus_pixel_map.gd:60-72` have identical M/Esc toggle and
   `_process` redraw code.
4. **Two follow cameras:** `pixel_camera.gd` and `prototype_camera.gd` both round to whole pixels in
   `_physics_process`. The player's own camera is disabled in the main scene (`campus_pixel_art.gd:16-18`).
5. **Builder helpers:** `_clear`/`_own` exist in both `campus_scene_builder.gd:216,224` and `gate_demo_builder.gd:150,156`.
6. **Grid constant:** `TILE_SIZE := 16` (`campus_building.gd:6`, `campus_terrain.gd:6`), `CELL := 16`
   (`gate_demo_builder.gd:24`) and literal `* 16`/`16.0` (`campus_props`, `campus_prop.gd:15-16`, `campus_world.gd:53`, `campus_map_overlay.gd:33`).
7. **JSON loading:** `FileAccess.get_file_as_string` + `JSON.parse_string` appears in `campus_props.gd:18`
   (validated), `campus_map_overlay.gd:13` (not validated) and `campus_pixel_builder.gd:58` (not validated).
8. **Two prop systems:** the legacy `campus_prop.gd` with `match style` switches (`:41-53`, and
   `campus_prop_visual.gd:13-45`), and the newer per-asset prop scenes.
9. **Two tilesets:** `assets/world/campus_tileset.tres` (legacy) and `assets/tiles/uit_campus_tileset_v01.tres`.

Most of these items belong to legacy or review scenes. Only items 1 and 2 affect upcoming work. None
justify a refactor before the gameplay slice (see `PATTERN_DECISIONS.md`).

## 7. Existing design patterns (explicit or implicit)

| Pattern | Where | Kind |
|---|---|---|
| Builder (+ CLI directors) | `campus_scene_builder.gd`, `gate_demo_builder.gd`, `campus_pixel_builder.gd`, `*_cli.gd` | Explicit |
| Observer | `motion_updated` signal; `Resource.changed` rebuilds | Explicit (engine) |
| Facade | `campus_world.gd:51-72`; `CampusReimport.load_inputs()` | Explicit |
| Mediator / composition root | `main.gd`, `campus_pixel_art.gd` | Implicit |
| Adapter | `CampusLayoutImporter` + `CampusCoordinateConverter` (3D export → 2D) | Implicit |
| Template Method | `CampusPixelBuilder.build()` → `super.build()` + steps | Implicit |
| Factory (data-keyed) | `campus_props.gd:29-30`; placeholder scene by category | Implicit |
| Bridge-like logic/visual split | `campus_building.gd` + `building_visual.gd`; `player.gd` + `player_animation.gd` | Convention |
| Composite | `FenceRow`; the SceneTree | Engine |
| Flyweight | Shared TileSet, textures, SpriteFrames | Engine |
| Iterator | `Result.records_in()` | Language |

The full evaluation of all 23 patterns is in [DESIGN_PATTERNS.md](../DESIGN_PATTERNS.md).

## 8. Coupling, dependencies and maintenance risks

| # | Risk | Evidence | Severity |
|---|---|---|---|
| R1 | **Main CI suites fail on HEAD.** Commit `4281c51` saved the generated `uit_campus_layout.tres` from the editor (dropped the generator header and explicit anchors, added UIDs). It also moved the entrance `FenceRow2` from `(319, 32)` back to `(321, -2)`, undoing the fix recorded in `CI_TROUBLESHOOTING.md`. | `git show 4281c51 -- game/data/world/uit_campus_layout.tres game/scenes/world/entrance/uit_entrance.tscn`. See the results in §9. | High |
| R2 | **Orphaned test hangs.** `uit_fence_test.gd` looks up `UITEntrance/TestFence`, which no longer exists in `uit_entrance.tscn`. The script errors before `quit()`, and the process never exits. It is not in CI. | `grep -c TestFence game/scenes/world/entrance/uit_entrance.tscn` → 0 | Medium |
| R3 | **Gameplay glue depends on generated node paths** that a rebuild may change. | `campus_pixel_art.gd:43-53` (`Phase02/ReviewLayer`, `Phase02/Gate/*/Adjust/Generated/Label`, `DemoOverlay/MissingFenceArt`) | Medium |
| R4 | **Runtime depends on offline pipeline code and JSON.** The M map parses `data/campus_3d/*.json` and runs the converter at runtime. A Web export must include `*.json` (no preset exists yet), and startup cost is unmeasured. | `campus_pixel_map.gd:23-25` | Medium |
| R5 | **Web performance unmeasured** for a main scene with 4,763 nodes and 34,488 cells (2.4 MB `.tscn`). | `docs/campus/FULL_CAMPUS_PIXEL.md`; no export preset | Medium |
| R6 | **Hard-coded keycodes with conflicting meanings across scenes.** M = map in `CampusPixelArt` but "missing art" in the gate demo. F, P, L and O are also used. A future E/interact action has to coexist with them. | `campus_pixel_art.gd:35-53`, `gate_pixel_art_demo.gd:40` | Low |
| R7 | **Untyped `@onready` references** because helper scripts lack `class_name`. | `campus_pixel_art.gd:8-11` comment | Low |
| R8 | **Mixed indentation:** 4 spaces in `player.gd`, `player_animation.gd`, `pixel_camera.gd`, `world/main.gd` and `tests/player_day2_test.gd`; tabs elsewhere. | `grep '^    [^ ]'` | Low |
| R9 | **The architecture doc is a chronological log** with prepended dated sections, so agents struggle to find the current truth. README status still says "Phase 01". | `docs/ARCHITECTURE.md`, `README.md` "Project status" | Low |
| R10 | **Builder inheritance coupling:** `CampusPixelBuilder` reuses `GateDemoBuilder.CONFIG_PATH`/`CELL`, and the CLI references `GateDemoBuilder.CONFIG_PATH`. | `campus_pixel_builder.gd:2`, `campus_pixel_cli.gd:14` | Low |
| R11 | **Line-ending noise:** with `core.autocrlf=true`, a headless import leaves 25 `*.import` files listed as modified with **zero content diff** (`git diff --numstat` lists none). | `git status` after import | Low |
| R12 | **Two parallel world stacks** (legacy `CampusWorld` and the generated pixel campus), both kept under CI. This doubles the maintenance surface. | §3 | Strategic |

There are **no unnecessary dependencies**: no plugins, autoloads, network calls or runtime Python.
Python needs only `Pillow` and `jsonschema` (`tools/requirements-dev.txt`), and only offline.

## 9. Tests, CI and baseline results

All results below were run locally on this checkout. "CI" says whether the check is in `.github/workflows`.

| Check | CI | Result |
|---|---|---|
| `python tools/validate_repo.py` | yes | **pass** (exit 0) |
| `python tools/build_uit_campus.py --check` | yes | **FAIL**: stale `game/data/world/uit_campus_layout.tres`, `docs/campus/UIT_LANDMARKS.json` (R1) |
| `python tools/art/build_asset_index.py --check` | yes | **pass** |
| `python -m unittest discover -s tests` | yes | **FAIL**: 31 tests, 1 failure (`test_deliverables_match_canonical_data`, R1) |
| `godot --headless --path game --editor --quit` | yes | **pass** (exit 0, no errors printed) |
| `godot --headless --path game --quit-after 60` | yes | **pass** (exit 0) |
| `tests/player_day2_test.gd` | yes | **pass**: 78 checks |
| `tests/uit_entrance_test.gd` | yes | **pass**: 37 checks, 0 failures |
| `tests/campus_day3_test.gd` | yes | **FAIL**: 3/349 (Building E paved route, recessed entry, inner facade; R1) |
| `tests/campus_phase01_test.gd` | yes | **FAIL**: 45 checks, 1 failure (paved route to `uit_parking_e`; R1) |
| `tests/fence_row_test.gd` | yes | **pass**: 840 checks |
| `tests/campus_2d_prototype_test.gd` | yes | **pass**: 741 checks |
| `tests/gate_pixel_art_demo_test.gd` | yes | **pass**: 97 checks |
| `tests/campus_pixel_art_test.gd` | yes | **pass**: 140 checks |
| `tests/uit_fence_test.gd` | **no** | **HANGS**: never exits (R2). The process had to be abandoned. |
| `campus_reimport_cli.gd -- --dry-run` | yes | **pass**: "no changes" |
| `gate_demo_cli.gd -- --check` | yes | **pass**: up to date |
| `campus_pixel_cli.gd -- --check` | yes | **pass**: up to date |
| Web export | no | **not run**: no preset, no templates |
| Manual keyboard playtest | no | **not run** in this audit |

Every check covering the current main scene (pixel campus, gate demo, Phase 02, fence row, player)
passes. The failures are confined to the legacy schematic campus and its canonical data, and their
probable cause is one commit (R1). GitHub Actions results for `887eb24` were not checked.

## 10. Documentation and Git status

- Git: the branch was clean at the start. The worktree is based on `main` at `887eb24`. Nothing has been committed or pushed by this audit.
- Docs are thorough on campus evidence, art provenance and playtests, but lack a current-state
  summary and any design for gameplay systems. This audit adds `PROJECT_STATUS.md`,
  `ARCHITECTURE_PROPOSAL.md`, `DESIGN_PATTERNS.md`, `PATTERN_DECISIONS.md` and `TESTING_STRATEGY.md`.
- Two style guides coexist: `docs/ART_STYLE_GUIDE.md` (12 lines) and `docs/art/STYLE_GUIDE.md` (canonical per AGENTS.md).
