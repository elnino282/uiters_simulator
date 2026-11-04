# Phase 02 validation — 3D-derived 2D campus prototype

> **Archived (repository cleanup, 2026-11-05).** Historical record kept for provenance. Paths, scenes, tests and results it describes may no longer exist: the legacy schematic campus (`main_legacy.tscn`, `CampusWorld`, `uit_entrance.tscn`, `ModularFence`) was removed and is recoverable from commit `7087b09`. Current docs: [docs/README.md](../../README.md).

Date: 2026-11-05 · Godot 4.7.2 (Windows, Compatibility) · branch `feat/campus-2d-prototype`
Input: Phase 01 export `2026-11-04T18:35:54.342Z`, schema 1.0.0 (`game/data/campus_3d/PROVENANCE.md`)
Conversion: 256 px/unit, origin = image frame, rotation 0 (`campus_conversion.tres`)

## Result

| Check | Result |
|---|---|
| `campus_2d_prototype_test.gd` | **741 checks, 0 failures** |
| Re-import dry run on the saved scene | "no changes" (scene matches data) |
| Re-import applied twice | 1st: 620 added. 2nd: no changes, file untouched |
| `python -m unittest tests.test_campus_3d_data` | 3 tests pass (hashes, single export run, unverified flags) |
| `python tools/validate_repo.py` | pass |
| Headless import `--editor --quit` | exit 0 |
| Smoke `--quit-after 60` (main scene) | exit 0 |
| player_day2 / uit_entrance / fence_row | pass (78 / 37 / 840 checks) |
| campus_day3 / campus_phase01, `build_uit_campus.py --check`, `test_campus_layout` | **fail, pre-existing**: identical on a clean checkout of `4281c51` without Phase 02 files (see below) |

### What the Phase 02 test covers

- **Schema:** the real data validates (620 records: 7 buildings, 2 gates, 5 fences, 60 roads, 44 pavement,
  16 walkways, 59 lawns, 58 trees, 16 lamps…). These mutations are rejected: wrong schema version,
  missing field, duplicate id, unknown category, empty id, degenerate ring, mirrored outer ring, NaN, and
  mixed export runs. A non-+Y world-up is also rejected.
- **Converter:**
  - Image-frame corner maps to (0, 0); determinant > 0 (no mirroring).
  - Round-trip error < 1e-4 units; distances scale by exactly ppu.
  - φ = −θ, and rotation matches the 3D yaw direction.
  - Image ↔ 2D round-trips; a rotated or rescaled config stays invertible.
- **Determinism and ids:**
  - Two fresh imports give identical snapshots. A second apply adds no nodes and changes nothing.
  - Each node name equals its stable id; 620 unique names.
  - All 7 buildings are `BuildingPlaceholder` instances.
- **Manual edits survive re-import with updated data**, in a fixture where building_04 and building_03 move,
  and one tree and building_06 are removed:
  - Manual offset and rotation, art under `Adjust/Art`, `ManualOverrides` children and custom collision are kept.
  - A locked building is skipped.
  - An editor drag is folded into `manual_offset`.
  - A removed building that has art is kept as stale; a removed generated tree is deleted.
  - The preview reports moved, removed, stale, locked and drift entries.
  - Running the update a second time is idempotent.
- **Footprints:**
  - Each building's area in px² matches data area × ppu² within 0.5%; winding is preserved.
  - Position = converted data position; rotation = −rotationY.
  - Every building has collision.
  - Pairwise building distances keep the same scale (max relative deviation < 1e-5).
- **Gates:** `gate_a` and `gate_b` sit exactly on their converted anchors, and both keep their gate-structure children.
- **Paved connectivity:** 157 road/pavement/walkway adjacencies are identical between the converted data and
  the generated scene. One ring is excluded: `road_2703eb4c`, which is self-intersecting in the Phase 01
  data and is drawn as a repaired piece. It is display-only, reported, and its source data is unchanged.
- **Collision and movement:**
  - Every building interior is solid; every fence line blocks.
  - The spawn point (inside gate B) is free.
  - A 16 px flood fill from the spawn reaches all 7 buildings and both gates.
  - 99.2% of 19,496 road samples are walkable. The 0.8% blocked are road edges overlapped by fence lines and
    building footprints (building_06, building_04, building_01, building_07).
  - Pressing `move_up` for 1 s moves the player more than 60 px into the campus.

## Comparison screenshots (`docs/campus/phase02/`)

| File | Content |
|---|---|
| `comparison_side_by_side.png` | Phase 01 `campus_topdown.png` (left) vs Godot `Campus2DPrototype` (right), same world frame |
| `comparison_blend.png` | 50/50 blend; edges coincide without ghosting (no manual alignment applied) |
| `prototype_full.png` | Godot capture, 2048 px wide |
| `prototype_overlay.png` | In-game reference overlay at full opacity under see-through geometry |
| `prototype_gate_a.png`, `prototype_gate_b.png` | Gate areas with overlay: fence lines stop at both gates, leaving the openings passable |

Regenerate: `godot --path game --script res://tests/tools/capture_campus_prototype.gd` (needs a GPU window),
then `python tools/compose_campus_phase02.py`.

## Known limitations and open issues

1. **Scale and north are unverified.** 256 px/unit is a game choice, not a survey; image top is −Z, not north.
   Both are configurable; the docs and metadata say UNVERIFIED.
2. **Holes:** fills show real holes (keyhole bridging), but collision uses outer rings only. Any open courtyard
   inside a building footprint is therefore solid.
3. **`road_2703eb4c`** is self-intersecting after Phase 01 simplification; it is drawn as one repaired piece.
4. **335 records need review** (from Phase 01): unidentified structures and ground surfaces, site furniture,
   courts/plazas, vegetation and gate structures. They have no collision and are shown in ReviewLayer or with
   placeholder colours.
5. **Perimeter:** Phase 01 fences cover only parts of the boundary. The player is kept in the image frame by
   `PrototypeBounds`, which is game-only, not campus data. The open sides of the campus are therefore walkable.
6. **Gate and fence art:** the existing `uit_entrance.tscn` / `FenceRow` are horizontal-only and were not reused
   (unchanged). The gates are open markers; their barrier geometry is unclassified (`gate_structure`).
7. **Entrances:** building entrances are not in the 3D data. Footprints are closed solids; the player reaches
   building edges, not interiors.
8. **Labels** are plain `Label` nodes for editor/debug use; they become tiny at "fit" zoom.
9. **Not tested here:**
   - Interactive keyboard playtest in a window (movement is tested headlessly).
   - Running the two EditorScripts from the editor GUI (they parse; the shared CLI path is tested).
   - Web export: JSON under `game/data/campus_3d/` would need the export non-resource filter, and the overlay is absent by design.

### Pre-existing failures (not caused by Phase 02)

Reproduced on a clean worktree of `4281c51` that does not contain any Phase 02 file:
- **`campus_day3_test.gd` (3/349):**
  - "Continuous paved route from spawn to uit_building_e"
  - "Recessed entry is accessible: BuildingE"
  - "Closed inner facade blocks beyond entry: BuildingE"
- **`campus_phase01_test.gd` (1/45):** "Paved route to uit_parking_e"
- **`build_uit_campus.py --check` and `tests/test_campus_layout.py`:** `game/data/world/uit_campus_layout.tres`
  (and `docs/campus/UIT_LANDMARKS.json`) are stale relative to `data/campus/uit_layout.json`.

These belong to the production campus pipeline and were left untouched, as Phase 02 requires.
