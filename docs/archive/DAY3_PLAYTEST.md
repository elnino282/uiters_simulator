# Sprint 01 — Day 3 campus blockout

> **Archived (repository cleanup, 2026-11-05).** Historical record kept for provenance. Paths, scenes, tests and results it describes may no longer exist: the legacy schematic campus (`main_legacy.tscn`, `CampusWorld`, `uit_entrance.tscn`, `ModularFence`) was removed and is recoverable from commit `7087b09`. Current docs: [docs/README.md](../README.md).

## What is implemented

An explorable **provisional** 80x56-cell outdoor campus (1280x896 game pixels, 16px tiles). Buildings A–E have separately stored identity evidence, reusable scenes, solid walls, and accessible recessed entrance aprons. A paved loop and pedestrian network connect the arrival area, plaza and buildings. The lawn is walkable. A closed tile fence blocks all map edges; the existing Day 2 camera follows within terrain bounds.

The official supplied page was accessible, but its photographs do not establish labeled A–E geography. Building identities were confirmed from other official UIT pages; **positions, sizes, appearance, entrances, paths, planting and perimeter remain unverified**. The HUD labels the layout provisional throughout play. Screen-up is not north and pixels have no real-world scale. See [CAMPUS_REFERENCE.md](../CAMPUS_REFERENCE.md) for the pre-implementation checklist, sources, rights and confidence register.

## Commands

From the repository root using **Godot 4.7.2 Standard**:

```sh
godot --headless --path game --editor --quit
godot --headless --path game --quit-after 60
godot --headless --path game --fixed-fps 60 --script res://tests/campus_day3_test.gd
godot --headless --path game --fixed-fps 60 --script res://tests/player_day2_test.gd
godot --path game --fixed-fps 60 --disable-vsync --script res://tests/player_day2_test.gd -- --visual
godot --path game --fixed-fps 60 --disable-vsync --script res://tests/campus_day3_test.gd -- --preview
godot --path game
```

`--fixed-fps 60` supplies deterministic frame timing and lets automated movement finish quickly; it is not a production setting. `--preview` only captures images; run the separate headless campus suite for physics validation. The preview requires an actual renderer, so do not combine it with `--headless`.

If the executable is absent from PATH, replace `godot` with its full path. The installed executable used here is `C:/Users/Admin/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe`; in PowerShell prefix a quoted executable path with `&`. When capturing logs, use an absolute `--log-file` path within `game/.godot/`.

## Validation results on the installed Windows engine

| Check | Result |
| --- | --- |
| Engine version | `4.7.2.stable.official.ed1daf0bf` |
| Headless editor import/parse | Exit 0, no script/resource errors on final run |
| Headless Main smoke, 60 process frames | Exit 0, no errors |
| Day 3 physics/configuration regression | Exit 0, **302 checks passed** |
| Day 2 controller/animation regression | Exit 0, **78 checks passed** |
| Day 2 real-renderer regression | Exit 0, **104 checks passed** |
| Day 3 Compatibility/OpenGL previews | Exit 0, **4 capture/completion checks passed**; spawn, plaza and full-world images inspected visually |

Day 3 checks include scene/resource loading, five unique building identities plus three outdoor IDs, tile size and populated layers, collision layers/masks, full player-shape clearance at spawn and all entrance markers, fence coverage across every edge cell, continuous paved routes to every building and the plaza, actual controller travel through all eight destinations, blocking on each building's left/right/rear/front wing/inner entry facade, all four map edges and four diagonal corners, camera bounds/pixel following, and independently translated CampusWorld instances. Test-only AStarGrid2D finds routes through actual collision queries; it is not an NPC system in the game.

The real renderer was Compatibility/OpenGL 3.3 on NVIDIA GeForce RTX 3060. Images and logs are ignored generated artifacts:

- `game/.godot/day3_spawn.png`, `day3_plaza.png`, `day3_overview.png`
- `game/.godot/day3_import.log`, `day3_smoke.log`, `day3_tests.log`
- `game/.godot/day3_player_regression.log`, `day3_player_visual.log`, `day3_preview.log`

Initial sandboxed editor/render runs could not write the engine's normal per-user settings/cache directories. Final import and rendered checks ran successfully with normal local-directory access. No engine upgrade or project workaround was introduced. Successful final logs were checked for script, resource, rendering and leak errors.

## Manual playtest (still to be performed by a person)

All directions below refer to the provisional game map, not real campus geography.

1. Open `game/project.godot` in Godot 4.7.2 and press F5. Confirm the title, persistent **PROVISIONAL LAYOUT** notice, controls footer and animated player on the arrival apron below Building A. Check debugger/output for errors.
2. Walk up from spawn into A's yellow-edged entry apron. You can enter the 48px opening and stand in its recess. The closed inner door stops you. Walk into the adjacent front wings and side/rear walls; none should allow overlap or passage. Releasing WASD/arrows retains the facing animation.
3. Return to the lower road. Walk left to the narrow paved path beside A's left edge, then follow it up to the plaza. Repeat by the right side of A. Both paths must permit travel without sticking on building corners. Hold diagonals into a wall to verify sliding and animation still work.
4. From the plaza, follow the horizontal promenade left, then the upward spur to C. Repeat to the right and upward to B. Return to the lower loop and use the downward-zone spurs to D (left) and E (right). Walk into each recessed entrance and around every building. Interiors do not open; there is no interaction prompt on Day 3.
5. Walk across the lawn between D and the plaza. Low shrub decorations are deliberately non-solid. Return to the plaza/arrival area without teleporting or reloading. There should be no isolated zone.
6. Follow the broad outer road around the map. Leave the road and press against the fence on every side and at all four corners, including diagonally. The entire player collider must remain inside. There is deliberately no exit/gate transition yet.
7. Watch the camera on long walks and at every outer edge. It follows on the pixel grid, then stops at the map bounds with no area beyond the fence visible. Near edges the player can move away from screen center. At 1280x720 and a non-integer window size, art remains crisp and unused window space is letterboxed.
8. Stop and run again. Spawn and all scene references should remain valid. Inspect the debugger/output again for errors.
9. For level editing, open `scenes/world/campus_world.tscn`: inspect five building instances, three outdoor Marker2Ds and Terrain's Ground/Roads/Decorations TileMapLayers. Enable **Debug > Visible Collision Shapes** while playing to inspect the three rectangles per building and continuous fence collision. Verify the entrance recesses are empty.

## Editing and future integration

- Move whole building instances in `campus_world.tscn` on the 16px grid; edit each inherited building scene's footprint to resize its shell. Placement and footprint are deliberately outside metadata resources.
- Edit terrain rectangles/shrub cells in `data/world/campus_terrain.tres`. `@tool` scripts preview the blockout in the editor; reopening the scene rebuilds it as well. Direct tile painting is replaced when the resource is repainted. Keep all roads, paths and aprons connected after edits.
- Replace `assets/world/campus_placeholder.svg` / TileSet atlas visuals or the building's `Visuals` component for a later art pass. Keep collisions, destination markers and stable IDs. The original placeholder assets have no external art dependency.
- Read `CampusWorld.get_location_anchors()` to obtain the instance-local `Dictionary[StringName, Marker2D]`. Keys are `uit_building_a` through `uit_building_e`, `blockout_arrival`, `blockout_plaza`, `blockout_green`. Building anchors are at the accessible recessed aprons; outdoor markers sit on walkable surfaces. There is no navigation mesh or NPC/quest/time system yet.

## Day 3 file manifest

Modified existing files:

- `game/scenes/main/main.tscn`, `game/scripts/world/main.gd`: compose world, player, spawn/camera setup and HUD.
- `game/tests/player_day2_test.gd`: preserve controller checks using an isolated arena fixture.
- `README.md`, `docs/GDD.md`, `docs/ARCHITECTURE.md`, `docs/CAMPUS_REFERENCE.md`, `docs/DAY2_PLAYTEST.md`: current behavior, architecture, evidence and historical-checklist clarification.

Added files (plus engine-generated script `.uid` companions):

- `game/scenes/world/campus_world.tscn`, `campus_terrain.tscn`
- `game/scenes/world/buildings/campus_building.tscn`, `building_a.tscn`, `building_b.tscn`, `building_c.tscn`, `building_d.tscn`, `building_e.tscn`
- `game/scripts/world/campus_world.gd`, `campus_terrain.gd`, `campus_building.gd`, `building_visual.gd`, `location_anchor.gd`
- `game/scripts/data/campus_location.gd`, `campus_terrain_layout.gd`
- `game/data/world/campus_terrain.tres`
- `game/data/locations/building_a.tres`, `building_b.tres`, `building_c.tres`, `building_d.tres`, `building_e.tres`, `arrival.tres`, `plaza.tres`, `green.tres`
- `game/assets/world/campus_placeholder.svg`, its `.import` settings, `campus_tileset.tres`
- `game/scenes/ui/campus_blockout_hud.tscn`, `game/tests/campus_day3_test.gd`, `docs/DAY3_PLAYTEST.md`

The working tree already contained uncommitted Day 2 changes when Day 3 started. They were retained. Day 3 does not change `project.godot`, player scenes/controller/animation/camera code or the Day 2 player art. No commit, push, deployment or asset deletion was performed.

## Remaining checks, risks and next task

- Human manual playtest above, macOS and a served Web build remain untested. The project still has no Web export preset/templates configured. Compatibility rendering is retained; do not treat a Windows headless pass as browser validation.
- The rectangular fence, five simplified footprints and uniform front-facing entry aprons are game-only blockout choices. A current labeled plan/field review is required before any claim of geographic accuracy or an exhaustive inventory of real major buildings. Photo reuse permissions remain unknown; official photos are not shipped.
- Placeholder art and limited decoration are intentional. Freeform tile painting, interiors, map transitions and navigation baking are outside Day 3.
- **Next implementation task:** Day 4 NPC interaction/dialogue, using the stable destination markers after the gameplay/accuracy review. Do not add an academic or quest system as part of this blockout.
