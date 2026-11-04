# Phase 01 — run, edit and validate

> **Archived (repository cleanup, 2026-11-05).** Historical record kept for provenance. Paths, scenes, tests and results it describes may no longer exist: the legacy schematic campus (`main_legacy.tscn`, `CampusWorld`, `uit_entrance.tscn`, `ModularFence`) was removed and is recoverable from commit `7087b09`. Current docs: [docs/README.md](../../README.md).

Run **`res://scenes/main/main_legacy.tscn`** (F6; it was the F5 main scene until 2026-11-05 — `main.tscn` now shows the full pixel-art campus, see `FULL_CAMPUS_PIXEL.md`). The reusable
world alone is `res://scenes/world/campus_world.tscn`; it intentionally has no
player. Keep installed **Godot 4.7.2 Standard / Compatibility**.

WASD/arrows move the existing player. **M** opens/closes the campus directory;
**Escape** closes it. Start at the main-gate arrival apron, walk up through the
gate, visit A left/E right, then B/C and D/rear gate. Facility labels carry `*`
for provisional placement. Interiors and external street transitions are closed.

## One source for placement

1. Edit `data/campus/uit_layout.json`. `footprint_cells` is `[x,y,width,height]`
   in 16px cells, upper-left origin; all values are local game coordinates.
   Building scene paths, IDs, source references and confidence remain explicit.
2. Edit road/path/plaza rectangles in `terrain`. Outdoor spawn/arrival/plaza/green
   anchors are pixel coordinates under `anchors_px`. Prop `approach_px` identifies
   a clear destination; keep a full 13×14 player footprint and paved connection.
3. Run `python tools/build_uit_campus.py` from repository root. It validates data
   and writes `game/data/world/uit_campus_layout.tres`, `campus_terrain.tres`,
   `game/data/campus/uit_layout.json`, the inventory and `UIT_BLUEPRINT.png`.
4. Reload the world in Godot. Generated building/prop instances rebuild from
   their resources on scene load. Run checks below after placement changes.

`python tools/build_uit_campus.py --check` detects stale runtime resources/JSON
and inventory. Blueprint presence/size is checked rather than font pixels,
which differ across operating systems. The build uses the already-required
development Pillow dependency; there is no runtime Python or network dependency.

The Godot `.tres` files are editable Inspector resources, but are generated:
put permanent changes in JSON before compiling again. The terrain painter also
overwrites direct TileMapLayer painting on load. Edit terrain rectangles and
the existing TileSet atlas in Godot; bake layers before future freeform painting.

## Modular scenes and future art

Main still composes CampusWorld, Player and a CanvasLayer UI. Terrain now has
Ground, Roads, Pavements, Grass, GroundDetails and Decorations (perimeter fence)
TileMapLayers sharing the existing editable TileSet. Building roots retain their
top-left data origin while their presentation sorts at the front ground edge.
Nested Buildings/Props and Main participate in Y sorting.

`game/scenes/world/props/` contains independent tree, parking, sports_lawn,
sports_court, service, rear_gate and sign scenes inheriting `campus_prop.tscn`.
Their anchors/solids are separate from `Visuals`. Replace presentation children
with reviewed sprites while retaining `configure(entry)`, the stable ID and
Approach marker. Gate/front entrance and perimeter scenes are existing reusable
resources. No heavy plugin, new autoload, input-map edit or project-setting
change was needed.

Building `scene` paths can point to compatible custom scenes. JSON footprint
width/height compile to CampusBuildingPlacement and update collision/entry
together. Existing shell art derives from those dimensions. Exact shapes beyond
the shell's rectangular/recess contract need a compatible new scene. World
`get_location_anchors()` preserves the original eight-ID API; new facility
anchors are exposed by `Props.get_landmark_anchors()` independently.

Register future runtime PNGs in `docs/art/manifests/` before integrating them;
keep references under `game/references/` and production sources under
`game/art_source/`. Spatial evidence approval and art approval remain separate.

## Commands

From repository root, replace `godot` with the installed executable if needed:

```powershell
python tools/build_uit_campus.py --check
python tools/validate_repo.py
python -m unittest discover -s tests -v
godot --headless --path game --editor --quit
godot --headless --path game --quit-after 60
godot --headless --path game --fixed-fps 60 --script res://tests/player_day2_test.gd
godot --headless --path game --fixed-fps 60 --script res://tests/uit_entrance_test.gd
godot --headless --path game --fixed-fps 60 --script res://tests/campus_day3_test.gd
godot --headless --path game --fixed-fps 60 --script res://tests/campus_phase01_test.gd
godot --path game --fixed-fps 60 --disable-vsync --script res://tests/campus_phase01_test.gd -- --preview
```

Sandbox runs redirect process-local APPDATA and LOCALAPPDATA to
`game/.godot/validation_user`; ordinary desktop development does not require
that override. Godot can exit 0 after some script errors: review logs for
`ERROR`, `SCRIPT ERROR`, missing resources and invalid tiles as well as exit code.

See [validation record](PHASE01_VALIDATION.md) for executed results. Local preview
mode produces native viewport captures in `game/.godot/`: `day3_spawn.png`,
`day3_plaza.png`, `day3_overview.png`, `phase01_directory.png`.

## Remaining manual verification

1. Perform a human keyboard playthrough from front gate through every facility,
   enter each building recess and walk around tree trunks/parking structures.
2. Check rear/main gate gaps and perimeter stops; neither gate transitions to an
   external street. Walk all four edges and confirm camera never exposes void.
3. Open/close M map while moving; check the player dot and legibility at 1×/2×.
4. Check actor occlusion in front of and behind trees, buildings and gate props.
5. Review the blueprint against a current campus plan with a knowledgeable person.
6. Create/use a Web preset with matching 4.7.2 templates, include JSON resources
   (non-resource filter `data/campus/*.json`), export and serve over HTTP(S), then
   test in desktop browsers. No export preset or template was installed here.
7. Test macOS, browser performance and different display scaling. These are not
   certified by Windows headless physics or rendered screenshots.
