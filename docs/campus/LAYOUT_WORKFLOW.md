# Campus 2D prototype — layout workflow (Phase 02)

`game/scenes/campus/Campus2DPrototype.tscn` is generated from the Phase 01 3D export and can then be edited
by hand. It is a **separate validation scene** and a build input for `GatePixelArtDemo`/`CampusPixelArt`. It does not use
`docs/campus/uit_layout.json` (the research layout validated by `tools/build_uit_campus.py`); the schematic
`main_legacy.tscn` campus built from that file was removed in the 2026-11-05 cleanup.

## Open and play

1. Open `game/project.godot` in Godot 4.7.2.
2. Open `scenes/campus/Campus2DPrototype.tscn` and press **F6** (Run Current Scene). Or from the repo root:
   `godot --path game res://scenes/campus/Campus2DPrototype.tscn`.
3. Controls:

| Key | Action |
|---|---|
| WASD / arrows | Move (standard `move_*` actions; player spawns just inside gate B) |
| Mouse wheel, + / − | Zoom |
| F | Fit the whole campus / back to 1:1 |
| 1 | Zoom 1:1 |
| O | Toggle the reference overlay |
| [ / ] | Overlay opacity |
| G | See-through geometry, to compare with the overlay |
| L | Labels on/off |
| H | Show the confirmed 3D hitboxes |

The overlay is display only. It has no collision, never affects gameplay, and is absent in Web exports,
because `game/references/` is `.gdignore`d.

## Modules

| Module | File | Responsibility |
|---|---|---|
| Parse and validate | `scripts/campus/CampusLayoutImporter.gd` | Read the JSON files and check schema, ids, categories, rings and finite values. Reports errors, warnings and unsupported geometry |
| Convert | `scripts/campus/CampusCoordinateConverter.gd` + `campus_conversion_config.gd` | World ↔ 2D (see `COORDINATE_SYSTEM.md`) |
| Generate and reconcile | `scripts/campus/campus_scene_builder.gd` | Plan the diff, apply it, snapshot the result |
| Commands | `scripts/campus/campus_reimport.gd`, `campus_reimport_cli.gd`, `editor/*.gd` | Load inputs, back up, report |
| Placeholders | `scenes/campus/placeholders/{Building,Gate,Fence}Placeholder.tscn` + `campus_placeholder.gd` | Editable stand-ins |

## Re-import updated layout data

1. Re-export in the 3D project (Phase 01), then copy `campus_layout.json`, `campus_metadata.json` and
   `assets_manifest.json` into `game/data/campus_3d/`, and the PNG renders into `game/references/campus_3d/`.
   Update the hashes in `game/data/campus_3d/PROVENANCE.md` (`tests/test_campus_3d_data.py` checks them).
2. **Preview** (read-only). In the editor: Script Editor ▸ open `scripts/campus/editor/preview_campus_reimport.gd`
   ▸ File ▸ **Run** (Ctrl+Shift+X). Headless:
   `godot --headless --path game --script res://scripts/campus/campus_reimport_cli.gd -- --dry-run`.
   The diff lists `added`, `removed`, `moved`, `geometry_changed`, `locked`, `stale_kept`,
   `manual_drift_kept` and `manual_move_reset`. It is also written to `.tmp/campus_reimport_report.md`
   together with the import report (errors, warnings, unsupported geometry).
3. **Apply.** Run `scripts/campus/editor/apply_campus_reimport.gd` the same way. Headless: `-- --apply`.
   The scene file is first copied to `.tmp/campus_backups/<UTC time>/`, then updated and saved. If any
   validation error exists, nothing is changed.
4. Running it again reports "no changes" and writes nothing (idempotent).

There is no `@tool` auto-regeneration and no EditorPlugin. Regeneration happens only when you run one of
these commands. To restore, copy a backup over the scene or use git; Ctrl+Z does not cover the apply step.

## What is generated vs. yours

| Data | Owner | Re-import behaviour |
|---|---|---|
| Layer children with meta `campus_generated` (named by stable id) | Importer | Created, updated or removed |
| Placeholder root transform | Importer (from data) | Rewritten. An editor drag is detected and folded into `manual_offset` |
| `<placeholder>/Adjust/Generated/*` (footprint, outline, roof outline, hitbox, label) | Importer | Rebuilt |
| `<placeholder>/Adjust/Collision/*` | Importer | Rebuilt, unless `use_custom_collision` is on |
| `manual_offset`, `manual_rotation_degrees` (applied to `Adjust`) | **You** | Never changed |
| `<placeholder>/Adjust/Art/*` | **You** | Never changed. A placeholder with art is never deleted, only flagged `campus_stale` |
| `lock_import` | **You** | The whole object is skipped |
| `ManualOverrides/*` and any node without `campus_generated` | **You** | Never read or written |
| Plain generated surfaces (ground, roads, pavement, vegetation, details, review) | Importer | Fully regenerated. Put hand edits in `ManualOverrides` instead |
| `ReferenceOverlay` transform, `DebugMarkers/SpawnPoint`, `DebugMarkers/FrameOutline`, `PrototypeBounds` | Importer | Rewritten from metadata |
| `ReferenceOverlay` opacity/visibility, root `geometry_opacity` | **You** | Kept |

Matching uses the stable ids from Phase 01 (`building_04`, `gate_b`, `road_<hash>`…). Building and gate ids
come from the 3D site code and never change. Derived ids are hashes of the source geometry, so a geometry
change in the 3D model can show up as "removed" plus "added".

## Adjust one building by hand

1. Select it in the 2D view (e.g. `Buildings/building_04`, Tòa E).
2. Either drag it, or set **Manual Offset** / **Manual Rotation Degrees** in the Inspector. Both survive re-import.
3. Hand-made graphics go under `Adjust/Art` (editable children are enabled on every placeholder).
4. For hand-made collision, enable **Use Custom Collision**, then edit `Adjust/Collision`.
5. To freeze it completely, enable **Lock Import**.

## Layers and collision

| Layer | Content | Collision |
|---|---|---|
| GroundLayer | lawn, courts/plazas, court markings, unidentified ground | none |
| PavementLayer, RoadLayer | pavement, walkways, roads (polygons with real holes) | none (walkable) |
| Buildings | 7 × BuildingPlaceholder | ground footprint, layer 2 (outer rings; courtyard holes are not collidable) |
| Gate | gate_a, gate_b placeholders + gate structures | none (gates stay open) |
| Fences | 5 × FencePlaceholder | 6 px rectangles along the Phase 01 polylines, layer 2 |
| Vegetation, Details, ReviewLayer | trees, plants, lamps, site furniture, unidentified structures | none |
| PrototypeBounds | 64 px walls around the image frame | layer 2. **Not campus data**: Phase 01 fences don't enclose the whole campus |

**TileMapLayer.** Every road and boundary in the 3D data is diagonal or curved. Rasterising them into the
existing 16 px `campus_tileset.tres` would distort the layout, so Phase 02 keeps exact polygons.
Tile conversion is Phase 03 work.

**Gate and fence scenes.** The gate pieces and `FenceRow` are not instanced here (the legacy `uit_entrance.tscn` was removed
in the 2026-11-05 cleanup). Both are horizontal-only (FenceRow does not support rotation or scaling), while both 3D gates and all
fences lie on ~45° edges. The placeholders mark the exact gate anchors and fence lines. Reusing the
real assets is a Phase 03 art and orientation decision.

## Validation commands (repo root)

```sh
godot --headless --path game --fixed-fps 60 --script res://tests/campus_2d_prototype_test.gd
godot --headless --path game --script res://scripts/campus/campus_reimport_cli.gd -- --dry-run   # must say "no changes"
python -m unittest tests.test_campus_3d_data -v
godot --path game --script res://tests/tools/capture_campus_prototype.gd   # needs a GPU window
python tools/compose_campus_phase02.py
```
