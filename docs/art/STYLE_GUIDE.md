# Pixel-art style guide

Status: proposed production baseline, 2026-11-04. Existing Day 2/3 placeholders
remain unchanged. This extends `docs/ART_STYLE_GUIDE.md`; it does not retroactively
require repainting existing art.

## View and scale

- Top-down 3/4 view: show roofs/top surfaces and a short front facade; parallel
  verticals, no perspective convergence, no isometric diamond grid.
- 16×16 game-pixel base tiles. Large props span whole tiles; record their canvas,
  frame size, ground anchor and footprint in their manifest before production.
- Reference viewport: 640×360. Work at native resolution; preview at integer zoom.
- Characters: default 16×24 frames, roughly 8px head and 16px body/legs, with the
  feet anchored at bottom center. A 16×32 character needs explicit art review.
  Keep the same anchor and canvas across idle/walk directions. Existing player
  atlas remains 64×96, four columns by four rows of 16×24 frames.
- Architecture is gameplay-scaled, not a surveyed model. Do not infer gate
  dimensions, lettering, logos, entrances or building functions from this guide.

## Pixel treatment

Use crisp clusters, readable silhouettes and restrained interior detail. No
anti-aliasing, blur, photographic texture, baked text or fractional pixel edges.
Use a dark colored outline where silhouettes need separation; avoid outlining
every tile seam. Light comes from screen upper-left. Keep shadows short and
consistent; avoid baking shadows across neighboring movable objects.

Export sprites as lossless RGBA PNG with transparent background and clean edges.
Opaque ground tiles may fill the canvas. No matte-color fringe or accidental
semi-transparent edge pixels. Tile edges must join without seams. Sheet gutters,
if needed, require a documented layout rather than undocumented padding.

## Shared palette: upl_core_v1

Proposed common palette for new art (sRGB hex); alpha is separate. Existing
placeholder colors are grandfathered. Palette conformity is a human review
criterion; the validator checks dimensions/transparency, not color aesthetics.

| Role | Colors |
| --- | --- |
| Outline / deep shade | `#222034`, `#3f3f55` |
| Neutral structures | `#696a6a`, `#9b9c91`, `#c7c7b3`, `#eee5cf` |
| Vegetation | `#365b3d`, `#527a49`, `#71936b`, `#a4bb72` |
| Earth / warm surfaces | `#674c3b`, `#987051`, `#c49a6c`, `#dfbf8a` |
| Cool accents / glass | `#35566b`, `#558999`, `#8bbbc1` |
| Warm accents | `#914b4b`, `#c46c56`, `#e5ac69` |
| Skin ramps | `#70483f`, `#ad7560`, `#d7a17d`, `#f1c9a0` |

Reuse ramps across assets. Propose palette additions with a comparison against
the player and terrain at 1× before approval; never silently recolor user art.

## Godot integration

Keep Compatibility rendering, project texture filter Nearest, integer viewport
scaling and existing pixel camera behavior. Import PNGs at native size with
mipmaps disabled and lossless compression; verify node overrides do not enable
linear filtering. Keep collision and ground footprint in scene/data resources,
separate from painted pixels. Test Y sorting/occlusion around large props.
