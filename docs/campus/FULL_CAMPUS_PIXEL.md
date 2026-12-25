# Full pixel-art campus (main scene)

`game/scenes/campus/CampusPixelArt.tscn` shows the **whole UIT campus** from the Phase 01 3D layout in the
Phase 03 pixel-art style. It is the generated base: the campus level the game loads, `scenes/main/main.tscn`, inherits
it and draws most of it over with its own ground, buildings, trees and fences.

The old schematic campus moved to `scenes/main/main_legacy.tscn`; it and its Day 3, Phase 01
and entrance tests were removed in the 2026-11-05 repository cleanup (recoverable from `7087b09`).

All art in the base is **code-drawn draft art** (no image model). It stands in for reviewed, hand-made art.

## What is shown

| Layer | Generated base | Source | What `main.tscn` shows |
|---|---|---|---|
| Ground | 34,488 16 px tiles (asphalt / pavement / grass, seam-proven Wang set) | Phase 01 road, pavement, walkway, court and lawn polygons | the lawns and courts of `CampusGroundV02` (PD-031) and the v03 road overlays over the tiles, plus the grounds of the Tòa A forecourt, Sân cờ, the pitch, the courts, the parking and Gate B |
| Buildings | 7 code-drawn 3/4 drafts (Tòa A–E, Nhà ăn, Canteen, formerly Café Vối) | Real ground footprints. Facade 32 px per floor; floors estimated from 3D height (E 12, B 9, A/C 3, Nhà ăn/Café 2, D 1) | Their own art: `World/{ToaA,ToaB,ToaC,LinkCE,ToaD,ToaE,NhaAn,CafeVoi}`. The base drafts are hidden |
| Trees | 58 tree props on the data tree positions | Phase 01 tree records | 13 of them, plus the trees of `World/{Landscape,GateFrontage,ToaAForecourt,Boundary}` |
| Street lamps | 16 lamps on their data positions | Phase 01 lamp nodes | The same, plus the lamps of those areas |
| Gate A | Existing gate leaves, booth and sign (`GateAArtSet`) | Phase 03 slice | The same, plus the barrier and checkpoint of `World/GateA` |
| Gate B | Phase 02 marker | Position provisional ±30 m (C-06) | Closed gate, piers, booth, sign and dressing (`GateBArtSet`), from panorama 53 |
| Fences | 12 FenceRow chunks on runs within ±10° of horizontal | Phase 01 fence lines. Sloped runs are split into steps that stay within 12 px of the line; the exact data collision is kept under stepped runs | Hidden; `World/GateFrontage` draws the street fence |
| Courts, markings, shrubs, site furniture | Phase 02 coloured placeholders | No art in the base | Court and pitch markings, hedges, beds, benches, bins, notice boards and signs; the placeholders are hidden |
| Collision | Building footprints, fences, gate pieces, bounds | Phase 02 data (never derived from art) | The same, except two fence bodies turned off, plus the added props and `World/Boundary` |

Screenshots of `main.tscn`: `docs/campus/full_pixel/` (`campus_full.png`, gate and centre crops) and the map tab of the
game's menu (`map_menu.png`).

## Controls

| Key | Action |
|---|---|
| WASD / arrows | Walk (spawn just inside Gate A) |
| M | Campus map |
| Wheel, + / − | Zoom (debug builds only) |
| F | Fit / 1:1 (debug builds only) |
| O | 3D reference overlay (debug builds only); `[ ]` changes its opacity |
| P | Unidentified-structure placeholders (debug builds only) |
| N | Fence segments still missing art (debug builds only) |
| L | Gate labels (debug builds only) |

## Rebuild after data or art changes

```sh
python tools/art/render_phase03_art.py                                              # tiles, props, building drafts, TileSet, index
godot --headless --path game --script res://scripts/campus/campus_pixel_cli.gd       # regenerate the scene (backs up first)
godot --headless --path game --script res://scripts/campus/campus_pixel_cli.gd -- --check
godot --headless --path game --fixed-fps 60 --script res://tests/campus_pixel_art_test.gd
godot --path game --script res://tests/tools/capture_campus_pixel.gd                 # screenshots of main.tscn (needs a window)
godot --path game --script res://tests/tools/capture_map_menu.gd -- <out dir>        # the map tab (map_menu.png)
```

**Code:**
- `scripts/campus/campus_pixel_builder.gd` extends `GateDemoBuilder` (same frame as the gate demo:
  `data/campus_3d/gate_demo_conversion.tres`).
- Building drafts come from `tools/art/render_building_drafts.py`, which writes
  `data/campus_3d/building_sprites.json`.
- `World/GateAArtSet` is hand-editable and kept across rebuilds.

## Guidance waypoints

The quest arrow points in one of 8 directions straight at its target, which can lead into a hedge or a corner. A
door can carry hand-placed waypoints instead (`LevelExit.guide_route`, MAP-01): while a quest step points at the
door, the arrow points at the nearest waypoint the player has not passed; within 40 px
(`ObjectivePointer.WAYPOINT_REACH`) a waypoint and every one before it count as passed. After the first waypoint,
a player who bypasses the nearest waypoint on the side towards the next leg also passes it. The door gets its "!"
once all are behind. Meetings and the play-spot tour ignore them. The only route today leads the first quest from
gate A to the Tòa A door (`World/GuideRoutes/ToaADoor` in `main.tscn`).

To place or move one:
- Add `Marker2D` children, in walking order, to a `Node2D` under `World/GuideRoutes` in the hand-owned
  `scenes/main/main.tscn` (never in the generated `CampusPixelArt.tscn`), and set the door's **Guide Route** to that
  node. Positions are main-scene pixels; record them in [../CAMPUS_REFERENCE.md](../CAMPUS_REFERENCE.md) as game-only.
- Put each one where the walk from the previous one is a clear straight line in one of the 8 directions (the
  player holds the keys the arrow shows: a diagonal for a direction 22.5° to 67.5° from the horizontal), at least
  about 20 px from trees, lamps and hedges.
- Check with `python tools/run_godot_suites.py --only guide_route`: a bot holds the arrow's keys from three spots at
  the guard and must reach the "Vào tòa A" prompt within 25 s without standing still for 1 s.

## Known limits

- **The base's building drafts are generic:** no real facade detail, and floor counts are estimates. `main.tscn` hides them
  behind each building's own art.
- **Y-sort uses one pivot per building** (its front-most footprint point), so occlusion along long diagonal
  facades can be imperfect.
  Tòa B is the exception (PD-024): `main.tscn` hides its draft and draws a base layer plus one upper sprite per block.
  Tòa E too (PD-025): a base layer plus upper strips along the long axis, south-east rows, the spiral stair and the columns.
  Tòa C too (PD-026): a base layer plus upper strips along the long axis and rows on the west end.
  Tòa D too (PD-028): a base layer, the porch, upper strips along the long axis and rows on the visible short end.
  Nhà ăn too (PD-029): a base layer and 16 px upper screen columns; its walkway roof fades (PD-027).
  Café Vối too (PD-030): a base layer and 16 px upper screen columns; its umbrellas and tarp fade (PD-027).
  Tòa A too (PD-118): no base layer; the picture is cut into 63 screen columns of 16 px.
- **Orientation:** the frame is rotated so Gate A's opening is horizontal (presentation only). North and real
  scale remain **unverified**.
- **Missing art:** diagonal/vertical fence art. Gate B has art since 2026-11-10, but only in `main.tscn`: `CampusPixelArt.tscn` still shows the Phase 02 marker there.
- **No ground data outside the campus fence**, so the street side is empty in `CampusPixelArt.tscn`. `main.tscn` covers
  it with the display-only `gate_street.tscn`, and replaces the fence rows with `World/GateFrontage` (see `ARCHITECTURE.md`).
- **Old features not ported:** the old scene's location anchors (`blockout_*`) and the old directory text are not
  part of this scene. The new M map draws the new layout.
