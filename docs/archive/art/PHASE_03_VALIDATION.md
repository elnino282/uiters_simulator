# Phase 03 validation: pixel-art style and the Gate A vertical slice

> **Archived (repository cleanup, 2026-11-05).** Historical record kept for provenance. Paths, scenes, tests and results it describes may no longer exist: the legacy schematic campus (`main_legacy.tscn`, `CampusWorld`, `uit_entrance.tscn`, `ModularFence`) was removed and is recoverable from commit `7087b09`. Current docs: [docs/README.md](../../README.md).

Date: 2026-11-05 · Godot 4.7.2 (Windows, Compatibility) · branch `feat/campus-pixel-art-phase03`

**Disclosure:** all new tiles and sprites in this phase are **code-drawn with Agent Sprite Forge codeart2d (no
image model)**. They are `draft` placeholders, not production art. Gate, booth, sign and fence art are the
existing Phase 01 assets, reused unchanged.

## Results

| Check | Result |
|---|---|
| `tests/gate_pixel_art_demo_test.gd` | **97 checks, 0 failures** |
| `tests/test_phase03_art.py` (6 tests) | pass: palette, binary alpha, seam proof, builds current, index honest, TileSet |
| `tools/art/render_phase03_art.py --check` | 0 published files changed on re-render (deterministic) |
| `gate_demo_cli.gd`, run twice | "no changes; scene file left untouched" (identical content, file hash unchanged) |
| `tools/validate_repo.py` | pass (all new PNGs registered, snake_case, exact size, binary alpha) |
| `tools/art/build_asset_index.py --check` | up to date |
| Phase 02 test / re-import dry run | 741 checks, 0 failures / "no changes" |
| Headless import, smoke test, player_day2, uit_entrance, fence_row | pass (78 / 37 / 840 checks) |
| campus_day3 (3/349), campus_phase01 (1/45), `build_uit_campus.py --check`, `test_campus_layout` | **fail, pre-existing**: identical on `4281c51`, see Phase 02 report |
| Protected files | `git diff feat/campus-2d-prototype` shows no change under production scenes, existing gate/fence/player/world assets, canonical data or the Phase 02 config |

### Codeart QA (published envelopes)

- **Tileset `uit_ground_wang_v01`:** status `pass`. Exhaustive seam proof: every 2×2 block of all 19,683 corner
  configurations × 4 variants plus a random 30×20 map — **80,775,168 pixels compared, 0 mismatches**. Repetition
  index 0.2758 (limit 0.35).
- **Tileset `uit_concrete_flat_v01`:** status `pass`. 415,744 pixels compared, 0 mismatches, repetition 0.2775.
  Check `uit_concrete_flat_v01/nonperiodic_control` is **skipped** (flat fill without noise, as the tool documents).
- **Sprites** (`uit_tree_round_v01`, `uit_tree_tall_v01`, `uit_bollard_v01`, `uit_planter_v01`, `uit_bin_v01`,
  `uit_street_lamp_v01`, `uit_scale_test_16x24`, `uit_scale_test_16x32`): status `pass` with no warnings.
  The checks are partial alpha 0, off-palette 0, outline gaps 0 and L-corners ≤ 10.
- **Palette:** every opaque pixel of every new production PNG is one of the 24 `upl_core_v1` colours.

### What the demo test verifies

- **Gate alignment:**
  - Gate A's anchor is the demo origin, and the Phase 02 gate placeholder sits on it.
  - The opening between the Phase 01 fence ends is horizontal (|angle| < 0.5°) and 184.6 px wide.
  - The art set sits exactly on the data opening centre, and both gate leaves stay outside the opening.
- **Ground:**
  - 2,555 cells cover every cell whose four corners have data, with 0 gaps.
  - Every tile's four corner terrains match the sampled vertex materials, so neighbouring tiles always share
    corners. No tiles lie outside the data-backed area.
- **Pixel-perfect:**
  - Project filter Nearest and pixel snap are on; no node overrides with linear or mipmapped filtering.
  - Every sprite sits on a whole pixel. Scale is 1 everywhere except the documented exceptions: the existing stone
    sign at 0.5, and the mirrored right gate leaf at scale (−1, 1).
  - The new PNGs import lossless without mipmaps.
- **FenceRow:**
  - 2 rows at native scale; pillar count and positions correct; no duplicate pillars; no overlapping segments.
  - Inside a row, a segment overlaps each pillar by exactly the 2 px FenceRow joint (by design, for a continuous
    collision base).
  - No footprints overlap between separate objects (23 pieces).
  - Rows deviate at most 16 px from the data line: measured 11.4 px and 10.1 px.
- **Y-sort:** World, art set, gate group and dressing form an unbroken Y-sort chain, and the player is in the same
  World. Ground draws below it.
  - Screenshots: `demo_ysort_player_north.png` shows the player behind the gate leaf;
    `demo_ysort_player_south.png` shows the player in front.
- **Collision is independent of art:** 1,681 probe points give identical collision with every sprite, tile, polygon
  and line hidden.
  - The opening is passable from y +60 to −100; the gate leaf and booth block.
  - Pressing `move_up` walks the player from the street side through the gate into the campus.
- **Isolation:**
  - Two instances of the same tree have separate footprint resources, and editing one leaves the other unchanged.
  - FenceRow collision resources are separate per row; each prop scene uses only its own texture.
- **Rebuild:** rebuilding the saved demo reports no Phase 02 changes, gives byte-identical ground tile data, and
  leaves the art set where it is.

### Scale measurements (`SCALE` lines printed by the test)

| Item | Canvas (px) |
|---|---|
| Player frame / 16×24 mannequin | 16×24 |
| 16×32 mannequin | 16×32 |
| Retractable gate leaf (existing) | 128×48 |
| Guard booth (existing) | 64×80 |
| Stone sign (existing, drawn at 0.5) | 128×80 on screen |
| Tree drafts | 32×48 |
| Street lamp draft | 16×64 |
| Fence segment + pillar (existing) | 96×32 + 16×40 |

**Recommendation** (STYLE_GUIDE): keep 16×24 characters, with 16×32 only as a later NPC test. Facades are
proposed at 32 px per storey. The existing gate leaf (48 px) reads about twice the player's height, so it is
oversized against a ~1.5 m real gate; review this with the gate repaint.

## Screenshots (`docs/campus/phase03/`)

`demo_overview_1x.png`, `demo_gate_2x.png`, `demo_gate_4x.png`, `demo_overlay_compare.png` (rotated Phase 01 render
under the tiles: road and lawn edges coincide within one tile), `demo_scale_test_4x.png`,
`demo_ysort_player_north.png`, `demo_ysort_player_south.png`, `tileset_uit_ground_wang_v01_review.png`,
`tileset_sample_map_x2.png`, `sprites_preview_x4.png`.

## Assets: created vs missing

| Asset | State |
|---|---|
| Ground Wang tileset (asphalt / pavement / grass, 81×4) + flat concrete (4) | **draft**, code-drawn, seam-proven, in the shared TileSet |
| Shared TileSet `uit_campus_tileset_v01.tres` (Match Corners terrains, custom data, no collision) | created |
| Trees (2), bollard, planter, bin, street lamp | **draft**, code-drawn, each with its own scene |
| Scale-test mannequins 16×24 / 16×32 | **draft**, test only |
| Retractable gate, guard booth, stone sign | **review** (existing, unchanged, rights unknown) |
| Fence pillar / segment + FenceRow | **approved** (existing, unchanged) |
| Left / right gate posts (`uit_gate_post_left/right`) | **reference_ready**, spec only: no evidence of post or pier detail; nothing invented |
| Diagonal fence pieces (`uit_fence_diagonal_v01`) | **missing**: the 45° runs near the gate are drawn as red lines; their data collision is kept |
| Gate assembly as a whole (`uit_gate`) | **missing** (unchanged planned manifest) |
| Grass↔concrete and concrete↔asphalt transitions | **missing**: concrete has no transitions yet |

## Issues found

1. **Tile quantisation.** Terrain boundaries follow a 16 px vertex grid, so 45° road and lawn edges become 16 px
   stair-steps (visible left of the gate). Fix with diagonal transition tiles or a finer art pass.
2. **Fence slope.** The long fence runs are at ±6° in the demo frame. FenceRow is horizontal only, so rows sit at
   the run's mean height, up to 11.4 px off the data line. Their collision replaces the data collision for those
   stretches. Sloped or diagonal fence art is missing.
3. **Street side has no ground data.** Phase 01 has no surfaces outside the campus fence, so the street and the
   sign's surroundings are empty (dark) in the demo.
4. **Unverified placements.**
   - Gate leaf parking positions, sign position, trees and small props are illustrative (`campus_verified=false`).
   - The guard booth sits on the flat blue structure `court_or_plaza_7e32a67b`; this identification is an
     inference.
5. **Existing gate art.**
   - The stone sign is drawn at 0.5 scale with baked text, against the style guide; it remains under review.
   - The gate leaf is tall relative to the player.
   - Neither uses `upl_core_v1` (learned 32-colour palette).
6. **Debug labels.** The Phase 02 gate label overlaps the opening at 2×; press L to hide it.
7. **Not tested:** interactive keyboard play in a window (movement is tested headlessly), editing in LibreSprite
   (not installed), Web export.

## Suggested next steps (Phase 04)

1. Verify real gate references: post/pier detail, gate leaf height and parking, sign position, booth.
   Then draw `uit_gate_post_left/right` and repaint the sign at native 128×80 with reviewed lettering.
2. Draw the diagonal or sloped fence pieces and a corner pillar, or extend FenceRow with a supported "stepped"
   mode, so the gate fences match the data without deviation.
3. Replace the code-drawn drafts with hand-made LibreSprite art (versioned `_v02`), review them, and set `approved`.
4. Add concrete transitions and diagonal terrain edges; decide on street-side ground for the gate approach.
5. Draw the first building facade (e.g. Tòa D near gate B) to settle the storey height and the roof/facade rules
   on real art.
6. Then extend the slice outward from the gate using the same TileSet and builder.

## Addendum — full campus as the main scene (2026-11-05)

- `scenes/campus/CampusPixelArt.tscn` now shows the whole campus in this style and is the project main scene (F5).
  See `docs/campus/FULL_CAMPUS_PIXEL.md`.
- **New code-drawn drafts:** 7 building sprites from real footprints (`tools/art/render_building_drafts.py`).
- **Fences:** sloped fence runs are drawn as stepped FenceRow chunks within 12 px of the data line; the data
  collision is kept under them.
- **`tests/campus_pixel_art_test.gd`: 139 checks, 0 failures.** It covers:
  - main-scene setting and ground coverage with no gaps;
  - building pivots on their footprints;
  - data-placed trees and lamps;
  - reachability of all buildings and both gates;
  - pixel settings and idempotent rebuild.
- **The gate demo is unchanged** (`--check` reports no changes).

