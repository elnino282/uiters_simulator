# UIT campus layout evidence and blockout

> **Archived (repository cleanup, 2026-11-05).** Historical record kept for provenance. Paths, scenes, tests and results it describes may no longer exist: the legacy schematic campus (`main_legacy.tscn`, `CampusWorld`, `uit_entrance.tscn`, `ModularFence`) was removed and is recoverable from commit `7087b09`. Current docs: [docs/README.md](../../README.md).

Historical layout-correction record. **Phase 01 now owns permanent placement in
`data/campus/uit_layout.json` and compiles these `.tres` resources.** See
[current run/edit guide](PHASE01_RUN_AND_EDIT.md) and [research](../../campus/UIT_RESEARCH.md).
The original evidence and earlier validation below are preserved as history.

Reviewed 2026-11-04. This revision corrects **relative building placement** using
UIT's labeled 2026 exam diagrams. It is a schematic playable blockout, not a
survey, a current access guide, or final architectural art. No relevant issue
file was supplied; implementation follows the user's layout-correction request.

## Evidence and orientation

| Source | What was inspected | Use and limits |
| --- | --- | --- |
| [UIT exam guidance, 2026-03-31](https://www.uit.edu.vn/bai-viet/danhgianangluc2026-thi-sinh-luu-y-khi-tham-du-ky-thi-danh-gia-nang-luc-2026-tai-uit) | Rendered article and its two labeled campus diagrams | Primary source for A–E, gate A/main and gate B/secondary, broad circulation and landmark relationships. Event-specific, schematic, without a usable surveyed scale. Text-only fetching omitted the article body; browser inspection exposed the maps. |
| [Facilities overview, 2024-08-21](https://banqlcs.uit.edu.vn/so-do-tong-cac-toa-nha-truong-dai-hoc-cong-nghe-thong-tin) | Page and linked campus photographs | Context for buildings, paved areas and vegetation. Unlabeled oblique photography does not independently establish A–E positions. Capture dates and present conditions unknown. |
| [UIT 360 tour](https://tuyensinh.uit.edu.vn/uit-tour-360/) | Accessible tour location list | Corroborates front/rear entrance, A/E frontage, C, sports, service and parking locations. No panorama geometry was measured; the list alone does not prove adjacency or current access. |

Use the [bottom-main-gate diagram](https://www.uit.edu.vn/media/657461366_1425929469573053_2768421340059651027_n_dfb55234d9.jpg)
as the game's orientation. The [oblique diagram](https://www.uit.edu.vn/media/658974355_1425929439573056_5507253893703980182_n_aab0be5d2b.jpg)
shows the same labeled arrangement at another rotation; these are two depictions
in one article, not two independent surveys. Reference copies and hashes are in
`game/references/uit_layout/`. They are protected by `game/references/.gdignore`,
have unknown redistribution rights, and are not runtime textures.

**Left/right/up/down below refer to the bottom-gate diagram and game screen.**
Do not convert them into cardinal bearings. The compass graphic has not been
used to establish a geographic transform. Gate **A** is an entrance label,
distinct from building **A**; the same applies to gate **B** and building **B**.

## Verified relative relationships

| Feature | Relationship visible in the diagram | Implementation / confidence limit |
| --- | --- | --- |
| Main gate / cổng A | Bottom street edge; approach leads inward between the A and E side of campus | Existing `UITEntrance` and open prop passage retained. Relative approach supported; its exact position, opening width and prop arrangement remain provisional. |
| Building A | Left of the main approach and E; below B | Existing A shell relocated. Shape, size and south-facing recess are generic. |
| Building E | Right of A/main approach; below C | Existing E shell relocated; no floor or door claims. |
| Building B | Above A, left of C; curved form in source | Existing rectangular B shell relocated. Its silhouette is deliberately not presented as accurate architecture. |
| Building C | Right of B, above E, below D/secondary entrance | Existing long C shell relocated. Source axis/footprint is simplified. |
| Building D | Upper part beside secondary gate B, beyond C from the main entrance | Existing D shell relocated. No building-function inference. |
| Secondary gate / cổng B | Upper edge beside D | A paved approach is reserved at the upper side. No second gate sprite or outside transition added; present access status unknown. |
| Library label | Adjoins the left side of A in the diagram | Documented only; no new library building or asset. The tour also names libraries in A/E; these do not prove a separate current footprint. |
| Parking label | Along the lower-left campus edge, on the A side of the main gate | Lower-left road strip reserves this relationship. No parking structure or stall claims. |
| Canteen | Upper area between B and D, above/left of C | Documented only; exact footprint deferred. |
| Sports / flagpole labels | On the side of C toward the secondary entrance and outer right area | Documented only; no courts, dimensions or flagpole asset placed. |
| Broad lawn and paved circulation | Open area on the left of B; circulation links front A/E area, B/C and rear gate area | Walkable lawn and connected rectilinear paths stand in for this topology. Trees, borders, road classifications and widths are unverified. |

The source supports these broad relationships. It does not verify the exact
coordinates below, the rectangular fence, every possible pedestrian connection,
or the generic inner-door direction. Sports, canteen, library and parking art
should wait for footprint and current-condition review.

## Project inspection and correction

Before this revision the map placed C upper-left, B upper-right, D lower-left,
A across the lower middle and E lower-right. The closed road ring and central
plaza were game-only. That arrangement conflicted with the labeled map, most
clearly for C/D and A/B. Assets already existed for all five generic buildings,
the player, terrain atlas and entrance props; all are reused without edits.

The world remains **1280×896 game pixels / 80×56 cells**, with 16px tiles and a
640×360 viewport. Coordinates below are local game units only. Building origins
are their shell's upper-left; gate origin is its ground passage anchor.

| Node / stable location ID | Previous origin | Corrected origin | Existing shell size |
| --- | --- | --- | --- |
| BuildingA / `uit_building_a` | (416, 608) | (176, 608) | 28×8 tiles |
| BuildingB / `uit_building_b` | (896, 176) | (432, 176) | 12×12 tiles |
| BuildingC / `uit_building_c` | (192, 208) | (880, 352) | 20×8 tiles |
| BuildingD / `uit_building_d` | (192, 576) | (1024, 80) | 10×7 tiles |
| BuildingE / `uit_building_e` | (896, 544) | (944, 624) | 12×9 tiles |
| UITEntrance / `uit_entrance` metadata | (640, 800) | (640, 800) | Existing props unchanged |

Arrival stays (648,808). Game-only plaza moves to (776,488), green to (272,432).
Their `blockout_` IDs are preserved and do not assert named real landmarks.
The inherited Main instance translation (139,-121) is also preserved.

## Composition and editing contract

- `game/data/world/uit_campus_layout.tres` is the canonical composition resource:
  source URL, terrain resource, typed building scene/name/position/evidence
  entries, entrance position and outdoor anchor positions. Add a compatible
  building entry here to expand the campus without recreating existing assets.
- `CampusWorld` instantiates existing building PackedScenes into `Buildings` in
  both editor and runtime. Generated children have no saved owner. Edit the
  resource, not generated node transforms; reloading reconstructs them. Scene
  paths, unique node names and location IDs remain stable.
- Each building scene retains its identity resource, art component, footprint,
  three collision rectangles and `Entrance` marker. Compatible additions need
  that same contract. No player/simulation logic moves into layout data.
- `campus_terrain.tres` remains the canonical tile layout. Rectangles are in
  cells; placements are in pixels. `campus_paths.tscn` and
  `campus_decorations.tscn` isolate reusable TileMapLayers. The terrain painter
  fills Ground/Roads/Decorations once when ready or data changes. Direct painted
  cells are overwritten; atlas slots and existing art stay stable.
- `CampusLocation.placement_verified` stays false because exact geometry and
  entrances remain provisional. Per-placement evidence records the narrower
  relative verification. Do not flip the boolean just for matching the diagram.

The old perimeter road ring is replaced with a main approach, central connector,
B/C spurs, upper approach near D and a lower-left parking-side strip. Paved
approaches reach every recessed building anchor, including E from below.
Rectilinear turns, the plaza and all widths are gameplay accommodations.

## Movement, camera and collisions

Player controller, animation, pixel camera, project settings, image files and
entrance prop scenes are unchanged. Player remains layer 1/mask 2; buildings,
gate bases and perimeter remain layer 2/mask 0. Ground/paths are non-solid,
shrubs walkable. Generic buildings have closed interiors and 48px-wide recessed
approaches. The existing entrance's 116px collider gap stays passable.

Camera limits still come from terrain extents and support translated campus
instances. Whole-pixel follow, nearest filtering, integer viewport scaling and
Compatibility rendering remain. The fence is a closed game boundary: reaching
either approach does not imply a walkable external map or a currently open
real gate. Building render order remains the existing unsorted group; detailed
roof/actor occlusion is deferred.

## Validation and manual playtest

Run from repository root, using the pinned Godot 4.7.2 executable:

```powershell
godot --headless --path game --editor --quit
godot --headless --path game --quit-after 60
godot --headless --path game --fixed-fps 60 --script res://tests/campus_day3_test.gd
godot --headless --path game --fixed-fps 60 --script res://tests/uit_entrance_test.gd
godot --headless --path game --fixed-fps 60 --script res://tests/player_day2_test.gd
godot --path game --fixed-fps 60 --disable-vsync --script res://tests/campus_day3_test.gd -- --preview
python tools/validate_repo.py
python -m unittest discover -s tests -v
```

In this sandbox the executable is
`C:/Users/Admin/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe`.
Set both process-local `APPDATA` and `LOCALAPPDATA` to
`game/.godot/validation_user` as described in `docs/REPOSITORY_SETUP.md`.
Setting only APPDATA initially produced an editor safe-save error; rerunning
with both set completed cleanly. No security/editor setting was weakened.

Recorded 2026-11-04:

| Check | Result |
| --- | --- |
| Godot editor import/parse | Exit 0, final run clean |
| Headless 60-frame smoke | Exit 0, clean |
| Campus physics regression | 337 checks passed: relative ordering, nonoverlap, full-player clearance, paved connectivity, actual controller routes, all building sides/recesses, perimeter, camera, translated reuse and instance-local placement edits/removal/addition |
| Entrance regression | 35 checks, zero failures: open gap, actual traversal both ways, solid prop bases, translated reuse |
| Player regression | 78 checks passed |
| Compatibility preview | 4 capture checks passed; overview and spawn images visually inspected |
| Repository/asset validator | Passed |
| Python validator tests | 16 passed |

Captures/logs are local artifacts under `game/.godot/`: `day3_overview.png`,
`day3_spawn.png`, `day3_plaza.png`, and `layout_*.log`. They are native Godot
validation artifacts, not a new Forge map-bundle/export or generated art package.

Forge capability check: art source is `existing`; no generation route was used.
The final `game/.godot/layout_doctor.json` reports `overall WARN`, zero FAIL,
one WARN and eight MISSING optional capabilities. The warning is:
`python.path`: `other python.exe on PATH: ~/AppData/Local/Microsoft/WindowsApps/python.exe`.
The tool provides no numerical threshold or affected source file; its report
file is the path above. Validation used the installed Python 3.14.4 interpreter.
Missing optional media/API tools do not block editing native Godot layout data.
An initial `encoding.stdout` failure was resolved with `PYTHONUTF8=1` before
the final capability check; no tools were installed.

Manual review steps:

1. Launch `godot --path game`. Confirm the 2026-map notice and clear arrival.
2. Walk up through the white gates, back down, then to A left and E right.
3. Continue inside to B on the left, C on the right, then D by the upper
   approach. Enter each paved recess; check walls stop the player cleanly.
4. Walk central paving, the left lawn, parking-side strip and all fence edges.
   Check for snagging and camera exposure outside the world.
5. Compare the overview with the bottom-gate official diagram for relationships.
   Do not judge placeholder rectangles as final building footprints.

Untested: human keyboard playthrough after correction, macOS, browser export,
target-browser performance and final art/occlusion review. Automated input tests
and rendered captures do not replace these checks.

## Remaining uncertainties and next task

Confirm current campus changes since the March map, actual building footprints,
door sides, relative scale, accessible routes, gate opening conditions, external
street transitions, fence geometry, parking/canteen/library/sports extents and
photo reuse rights. No metres, coordinates, floor counts or exhaustive campus
inventory are inferred. The article's related-news list also advertises a later
construction item; its footprint was not reviewed or added.

Next task: owner review of this relative blockout against current campus evidence,
then verify footprints and public entrances before detailed building art.

## Files changed by this correction

The checkout already contained substantial uncommitted work. The following list
is this correction's scope, rather than the full `git status` output. No commit,
push or deployment was performed.

| Files | Change |
| --- | --- |
| `docs/campus/UIT_LAYOUT.md` | New evidence record, inspection, coordinates, validation and playtest |
| `docs/CAMPUS_REFERENCE.md`, `docs/GDD.md`, `docs/ARCHITECTURE.md` | Current relative-verification status and composition contract; historical notes retained |
| `game/scripts/data/campus_layout.gd`, `campus_building_placement.gd` and generated `.uid` sidecars | Typed composition resources |
| `game/data/world/uit_campus_layout.tres` | New canonical scene placements and evidence |
| `game/data/world/campus_terrain.tres` | Revised circulation, provisional plaza and shrub cells |
| `game/data/locations/building_a.tres` through `building_e.tres` | Notes distinguish verified relative ordering from unverified exact geometry |
| `game/scripts/world/campus_world.gd` | Compose modular building scenes and apply anchor data in editor/runtime |
| `game/scenes/world/campus_world.tscn` | Reference composition resource instead of hardcoded building instances |
| `game/scenes/world/campus_terrain.tscn`, new `campus_paths.tscn`, new `campus_decorations.tscn` | Reusable path/decor layer instances with existing atlas |
| `game/scenes/ui/campus_blockout_hud.tscn` | Notice identifies verified map relationships and provisional geometry |
| `game/tests/campus_day3_test.gd` | Relative-order/nonoverlap and data-edit/recomposition coverage |
| `game/references/uit_layout/exam2026_bottom_gate.jpg`, `exam2026_oblique.jpg`, `sources.json` | Official reference copies, URLs, hashes, rights/review status; not imported or shipped |
