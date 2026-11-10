# Campus map audit — Phase 2 report

Date 2026-11-10. Branch `audit/campus-phase2` (main at `9afcf24`, with the Canteen rename and the Phase 1
docs). Scene audited: `game/scenes/main/main.tscn`. **No scene, sprite, tileset or gameplay file was
changed.** This report proposes fixes; none is implemented. Phase 3 needs approval per PR.

Inputs: [LAYOUT_REVIEW](../docs/campus/LAYOUT_REVIEW.md), [CONFLICTS](../docs/campus/CONFLICTS.md),
[APPEARANCE_EVIDENCE](../docs/campus/APPEARANCE_EVIDENCE.md), owner decisions of 2026-11-10 (campus as of
August 2026; keep 11 px/m; per-building, evidence-gated moves; Tòa E stays; B/E size not for the slice).

## 1. How the evidence was produced (reproducible)

| Step | Command (repo root; Godot 4.7.2 console binary, **with a window**, not `--headless`) | Output |
|---|---|---|
| Capture | `godot --path game --script res://tests/tools/capture_campus_audit.gd -- --out ../audit/captures` | 50 tiles of 640×360 at zoom 1 (5 × 10 grid from the area origin), 12 point-of-interest frames, `capture.json` |
| Collision pass | same with `--collisions` | 50 tiles with collision shapes drawn and the generated footprints lifted above the art |
| Stitch | `python tools/audit/stitch_captures.py` | `overview_1x.png` (3152×3376, 1 px = 1 world px, origin (−2304, −2976)), `overview_collision_1x.png`, half-size preview, 4× nearest copies of every point of interest, commit and hashes in `capture.json` |
| Asset checks | `python tools/audit/check_assets.py --json audit/data/asset_checks.json` | palette, alpha, size, import flags for 67 runtime images |

The player and HUD are hidden and the scene is paused, so two runs of one commit give identical pixels.
Per-tile PNGs are Git-ignored (reproducible); overviews, points of interest and metadata are kept.
`game_tree_dirty: true` in `capture.json` only reflects the new, uncommitted capture script.

Files: [overview_half.png](captures/overview_half.png) · [overview_1x.png](captures/overview_1x.png) ·
[overview_collision_half.png](captures/overview_collision_half.png) · `captures/poi/*_1x.png`, `*_4x.png` ·
[capture.json](captures/capture.json) · [asset_checks.json](data/asset_checks.json).

## 2. Technical checks

| Check | Result | Evidence |
|---|---|---|
| Palette on runtime images | 61 of 67 on `upl_core_v1`. **6 off-palette**: `fence/uit_fence_fence_v01.png` and `fence/uit_fence_pillar_v01.png` (used only by the hidden, disabled `World/FenceRows`), and four legacy `uit_gate/*` images that no scene references | `asset_checks.json` |
| Palette in the rendered frame | **13.2 % of overview pixels are off-palette**: 10.0 % clear colour `#4c4c4c` (void beyond the map), 3.0 % `#72a8d8` and 0.2 % `#cce5ff` (Phase 02 court and plaza placeholder fills), traces of yellow and red marker lines | colour census of `overview_1x.png` |
| Alpha | binary on all 67 images | `asset_checks.json` |
| Import | lossless, no mipmaps on all 67 | `asset_checks.json` |
| Filtering and pixel snap | nearest default filter, `snap_2d_transforms_to_pixel`; every hand-owned block sets `texture_filter = 1` | PREFLIGHT §1; the "whole-pixel sprites" check of `campus_pixel_art_test` passes |
| Sprite sizes | all v02 atlases are region-mapped; no scaled building sprites. `fence_row.tscn` uses scale 0.6 (hidden) | scene sweep |
| Ground footprints vs art | every generated footprint lies under the lower part of its v02 art; no art block lacks a footprint; the C–E link has its own `WallEdge` | `overview_collision_half.png` |
| Rendering order | base layers z −1/−2, aprons −2/−3, terrace −4, walk-under roofs z 1; all per-building Y-sort suites pass | 33 of 33 CI steps, run for PR 31 on 2026-11-10 |
| Gameplay regression | none expected (nothing changed); last full run 33 of 33 steps exit 0 | same run |

## 3. Geometry against calibrated references

From Phase 1 (two fits, 24.1 and 25.3 m per model unit; the model is not uniformly scaled):

| Feature | Residual vs OSM / Google (m) | In px at 11 px/m | Owner decision |
|---|---|---|---|
| Tòa A, Tòa C, Tòa D | about 6 each | ≈ 65 | none needed |
| Gate A | 8–13 | ≈ 90–140 | origin accepted |
| Tòa B | 9–15; footprint about 20 % small | ≈ 100–165 | not for the slice |
| Nhà phục vụ sinh viên | 19 | ≈ 210 | — |
| Tòa E | 25–40; about 12 m short | ≈ 275–440 | **keep for now** |
| Gate B | 13–30 | ≈ 145–330 | no art yet |

**Conclusion for P3a:** no building relocation is justified today. The three well-fitting buildings need
none; the two poorly fitting ones (E, B) are deferred by the owner; Nhà phục vụ sinh viên and Gate B lack an
independent footprint source. P3a therefore shrinks to boundary and placeholder corrections, not moves.

## 4. Findings

Severity S1 (breaks the picture for every player) to S4 (cosmetic). Visibility is how likely a player sees
it on the campus tour. Confidence is how sure the evidence is. Effort S, M or L.

| ID | Finding | Evidence | Sev | Vis | Conf | Effort | Depends on |
|---|---|---|---|---|---|---|---|
| F-01 | **The map ends in a grey void.** 10 % of the area is clear colour: the jagged north edge behind Tòa D and Gate B, the east edge, the south-west corner. Nothing hides it; `DemoBounds` stops the player only at the rectangle | overview; `poi/gate_b_1x.png` | S1 | high near Gate B, Tòa D, Nhà ăn | high | M | boundary treatment or ground v02 |
| F-02 | **Flat blue placeholder polygons** (Phase 02 `court_or_plaza` fills, off-palette `#72a8d8`): a long strip and a square beside the entrance road (the model's parking shed), a triangle on the west side, eight court rectangles, small plaza patches | overview; 19 `court_or_plaza` and 18 `court_marking` records | S1 | high (first road after the gate) | high | M–L | court and parking surfaces (P3b) or props (P3c) |
| F-03 | **Stair-stepped diagonals**: roads and pavements run at about 45° to the 16 px grid, so every edge is a 16 px staircase with a one-tile pavement fringe | overview, every diagonal road | S2 | high | high | L | ground tileset v02 with diagonal transitions |
| F-04 | **Large empty lawns**: 41 % of the area is plain grass; the west triangle, the east side and the north have no trees, paths or props. The real campus has dense shade trees, bench rows and hedges | overview vs APPEARANCE_EVIDENCE | S2 | medium | high | L | P3c prop kit |
| F-05 | **Tòa A colours out of date**: cream walls and green roof vs light-blue walls with blue bands in 2026 | C-21, panorama 03 | S2 | high (first building seen) | high for walls, low for roof | M (repaint) | owner authorization: integrated art |
| F-06 | **Tòa B colours out of date**: white vs light blue with a green base | C-22, panoramas 21 and 24 | S2 | high | high | M (repaint) | owner authorization |
| F-07 | **Gate B has no art**: stray model fragments and a marker at the map edge | `poi/gate_b_1x.png`; C-17; panorama 53 gives the look | S2 | medium | high | M | F-01 at that edge; position ±30 m (C-06) |
| F-08 | **Tòa C differences**: centre block one level taller with blue fins and red parapet letters; the game shows 3 storeys and red-orange roofs (roof colour unverified from the ground) | C-23, panorama 40 | S3 | medium | medium | M–L | authorization; roof evidence |
| F-09 | **Tòa D roof and porch** may differ (flat stepped parapet, slab porch); identity of the photographed building unconfirmed | C-24 | S3 | low | low | M | owner confirmation |
| F-10 | **Missing signature furniture**: white lettered bench rows, dolphin bins, Sân cờ with the "UIT" sculpture and welcome letters, flagpoles, court fences, the ATM kiosk at Gate A | APPEARANCE_EVIDENCE | S3 | medium | high | M | P3c kit |
| F-11 | **Paving materials**: granite slab plazas (Sân gạch, A approach, E forecourt), patterned concrete pavers and grass-block slopes are all drawn with one pavement tile | APPEARANCE_EVIDENCE vs overview | S3 | medium | high | M | ground tileset v02 |
| F-12 | **`loc_toa_b_lobby` is hidden behind the building**: the concave side faces away from the camera, so the frame at that point shows only roof | `poi/toa_b_lobby_1x.png` | S3 | medium | high | S | gameplay decision |
| F-13 | Off-palette legacy images still shipped: fence v01 (hidden rows only) and four unused `uit_gate/*` | `asset_checks.json` | S4 | none | high | S | cleanup decision |
| F-14 | Canteen umbrellas and the Tòa E spiral stair are not confirmed by the panoramas | C-25, C-26 | S4 | low | low | — | none proposed |

## 5. Ranking

Ordered by severity × visibility × confidence, discounted by effort and blocked dependencies.

1. **F-02 placeholders** — highest value per effort; plainly unfinished, nothing to verify.
2. **F-01 map edge** — cheap to hide with a boundary band; the full fix comes with ground v02.
3. **F-05 and F-06, repaint of A and B** — the most visible accuracy gap with strong evidence; **blocked on
   owner authorization** because both sprites are integrated art.
4. **F-03 and F-11, ground tileset v02** — largest effort, improves every screen; must be proven in a
   prototype scene first (no `scale_prototype` scene exists yet).
5. **F-04 and F-10, planting and furniture** — after ground v02, so props sit on final surfaces.
6. **F-07 Gate B art**, then F-08, F-12, F-09, F-13.

## 6. Proposed pull requests (each needs its own approval)

**P3a — spatial corrections (small; no building moves)**
- P3a-1 *Map boundary* (F-01): a hand-owned boundary band in `main.tscn` on the north and east edges (tree and
  hedge line or fence run). Collisions stay inside `DemoBounds`. Test: reachability suite plus a check that no
  clear-colour pixel is visible from walkable cells.
- P3a-2 *`loc_toa_b_lobby` visibility* (F-12): decision first — keep, or move the trigger to a visible spot.

**P3b — ground tileset v02 (alongside v01, never replacing it)**
- P3b-1 *Prototype*: `uit_campus_tileset_v02` (grass, asphalt, patterned paver, granite slab, court surface,
  grass-block, diagonal transitions) in a new `scale_prototype` scene; seam and terrain checks; 1× and 4×
  review sheets. No main-scene change.
- P3b-2 *Courts and parking surfaces* (F-02): replace the blue placeholder fills area by area.
- P3b-3 *Adopt v02 per area*: Gate A, then the A forecourt, Sân gạch and the rest; one PR per area.

**P3c — outdoor decoration**
- P3c-1 *Prop kit*: lettered bench row, dolphin bin, hedge, flagpole, court fence, palm, conifer, following
  `_building_kit` conventions and `upl_core_v1`; 1× and 4× review; manifests.
- P3c-2 *Placement by evidence*: Tòa A approach bench rows, Sân cờ, E forecourt, C front yard, then lawns (F-04).
- P3c-3 *Gate B art set* (F-07), after P3a-1.

**Needs separate authorization (integrated art):** repaint of Tòa A and Tòa B (F-05, F-06) as new `_vNN`
exports through the existing codeart scripts; the Tòa C centre block (F-08).

Each PR will state its file boundary, give 1× and 4× before/after frames from the capture tool, run the full
CI list, and stop before commit for approval.

## Status of findings

| ID | Status |
|---|---|
| F-01 | **Fixed in P3a** (2026-11-10): lawn below the ground tiles, edge blocker and tree rows; clear colour no longer visible. See `audit/after/p3a/overview_half.png`. |
| F-02 | **Fixed in P3b** (2026-11-10): courts, parking pads and plazas are textured surfaces from `ground_v02_surfaces.json`; `Phase02/GroundLayer` is hidden. |
| F-03 | **Fixed in P3b**: ground v02 polygon overlay (PD-031) with straight diagonal edges, kerbs and paved verges. See `audit/after/p3b/overview_half.png`. |
| F-11 | **Partly fixed in P3b**: paver, granite slab, court, parking and grass-block textures exist; granite is used on Sân gạch, pavers elsewhere. |
| F-04 | **Addressed in P3c** (2026-11-10): about 100 scattered lawn trees and tree rows along the entrance road; positions are game choices. See `audit/after/p3c/overview_half.png`. |
| F-10 | **Partly addressed in P3c**: lettered benches, dolphin bins, planters, flagpoles, palms, hedges, signs and motorbike sheds exist and are placed. Not drawn: Sân cờ letters and sculpture, court fences, ATM kiosk, stone tables. |
| F-05, F-06 | **Fixed** (2026-11-10, owner authorized): Tòa A is `uit_building_toa_a_v02` and Tòa B is `uit_building_b_v03`, both with the 2026 light-blue walls. See `audit/after/repaint/overview_half.png`. |
| F-07 | **Fixed** (2026-11-10, owner authorized): `World/GateBArtSet` — a closed steel bar gate between two brick piers, a guard booth, the stone sign and small dressing on the `gate_b` anchor, with a `GateBApron` ground scene. See `audit/after/gate-b/poi/gate_b_1x.png`. |
| F-09 | **Fixed** (2026-11-10, owner confirmed the identity): Tòa D is `building_d_v03`, a flat roof behind a stepped parapet, a water tank and a slab porch on round columns. See `audit/after/toa-d-v03/overview_half.png`. |
| F-08 | **Fixed** (2026-11-10, owner authorized): Tòa C is `uit_building_c_v03`, the lobby block one storey taller than the wings. The fins, lattice and red letters are on the back face and are not drawn. See `audit/after/toa-c-v03/overview_half.png`. |
| F-13 | **Fixed for every image a scene uses** (2026-11-10): the four unused `uit_gate/*` runtime images are removed from `game/assets` (their manifests stay as `concept` records pointing at the identical pixels in `game/art_source`, because the v04 manifests depend on them), and `FenceRow` now draws `uit_fence_{fence,pillar}_v02`, the approved v01 design remapped onto `upl_core_v1`. The two v01 fence files are kept on disk as approved, unreferenced exports, so `check_assets.py` still lists them; `tools/prepare_uit_fence.py` still writes those v01 names. |
| F-12 | **Accepted by the owner**: `loc_toa_b_lobby` stays; noted in `docs/CAMPUS_REFERENCE.md`. |

## 7. Not covered

Interiors, HUD, player, NPCs (out of scope). Roof tops of A–D (no evidence). Per-road width checks (no
calibrated road source). Web export. A manual keyboard playtest. The motorbike sheds.
