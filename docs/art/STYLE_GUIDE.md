# Pixel-art style guide

Status: production baseline. It does not retroactively require repainting existing art.

## View and scale

- Top-down 3/4 view: show roofs/top surfaces and a short front facade; parallel
  verticals, no perspective convergence, no isometric diamond grid.
- 16×16 game-pixel base tiles. Large props span whole tiles; record their canvas,
  frame size, ground anchor and footprint in their manifest before production.
- Reference viewport: 640×360. Work at native resolution; preview at integer zoom.
- Characters: NPC art defaults to 16×24 frames, roughly 8px head and 16px body/legs,
  with the feet anchored at bottom center. **Players and campus role NPCs use the 24×32
  semi-chibi paperdoll** (`char_paperdoll_v04`, PD-078; how it is drawn: [Paperdoll](#paperdoll-char_paperdoll_v04)):
  layered sheets of 12 × 4 frames (`idle0`, `idle1`, `blink`, `walk0..5`, `sit`, `raise_hand`, `item_overhead` × `down`, `left`, `right`, `up`, `288×128 px`),
  feet at bottom centre (`offset = Vector2(-12, -24)`). Keep the same anchor and canvas across all layers and directions.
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

The common palette for new art and all UI colours (sRGB hex); alpha is separate. Existing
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
| UIT brand (approved 2026-11-11) | `#0f2c96`, `#0954d3`, `#7fa0e6` |

Reuse ramps across assets. Propose palette additions with a comparison against
the player and terrain at 1× before approval; never silently recolor user art.

## Avatar palette extension: upl_avatar_v1

The palette file `game/art_source/palettes/upl_avatar_v1.*` (G4) holds the paperdoll's 4-step,
hue-shifted ramps. Skin bases are the Figma 56:85 swatches `#f6cfa6`, `#e3a77d`, `#b9775a`; hair bases
`#2b1d2a`, `#6e432b`, `#9b6440`, `#c99a5b`, `#8a8f99`, `#b5524a`; clothing ramps for the tee, shirt, hoodie,
UIT polo (UIT brand blues), jeans, kaki and shoes. Outline `#222034`. The sheets are drawn with the
`skin_light` and `hair_brown` ramps as keys; the game swaps them per player (`paperdoll_swap.gdshader`).
Look: Asian students, black hair first.

**UIT brand ramp** (owner approved 2026-11-11): the three blues of the owner's UIT polo sample
(`shirt_polo_uit_v01`). Use them only for UIT-branded items: the polo's collar and cuffs, the UIT mark, the card-desk
cloth and banner. Buildings and other blue things keep the cool ramp.
Exception (owner approved 2026-11-23): the CLC classroom furniture in Tòa C (C1) uses the UIT blues, because its navy
chairs and blue desks match them; first used by `prop_class_chair_{back,front}_v01`.

## Paperdoll: char_paperdoll_v04

The owner chose this direction from three samples and approved the full set on 2026-12-22.
`python game/art_source/char_paperdoll_v04/make_paperdoll_v04.py` draws the sheets, the hair icons and the avatar
catalog. It first checks every combination of layers in all 48 cells and writes nothing when one fails; `--check` only
compares.

- **Figure:** about 2.5 heads tall. The face is 10 px wide, the soles stand on row 30, hair and hats reach row 1; their
  outlines take rows 31 and 0.
- **Face:** eyes 1×2 px, cheeks and mouth on one row. No hair, hat, frame or raised arm covers the eyes or the mouth.
- **Side view:** the face ends in one straight line from the brow to the mouth and the chin goes in; no nose sticks out.
  The body stands under the middle of the head and is slimmer than from the front: a 7 px chest and a 6 px waist against
  8 px plus the arms. The near arm is 3 px wide and lies inside the torso when it hangs.
- **Light:** from the upper left in all four directions. The tones follow the form (the head is a ball, the torso and the
  limbs are cylinders) and folds are placed by hand; no diagonal bands. The left row is the right row's shape lit again,
  never a mirrored picture.
- **Outline:** 1 px `#222034` around the figure. Where a layer lies on another one (a fringe on the face, a hand on the
  trousers, headphones on the hair) its own dark tone makes the edge.
- **Silhouettes:** every hair style and every kind of top has its own outline, so it can be told at 1×.
- **Walk:** contact, weight (the body sinks 1 px) and passing, then the same on the other leg. The planted foot goes back
  3 px a frame on one ground row, and no frame repeats another one.
- **Hats:** a hat that covers the hair (cap, helmet, santa hat, graduation cap, guard cap) is worn over the hair style's
  `_capped` sheet: nothing shows above or through it (the bun hides under it); a ponytail and long hair still hang below
  and behind it. Headbands and headphones sit on the whole hair. The freshman cap is UIT blue with a white logo dot.

## Flag palette extension: upl_flag_v1

Owner approved 2026-11-27 (Sân cờ flagpole rework). `game/art_source/palettes/upl_flag_v1.*` adds the colours a flag
cloth needs and `upl_core_v1` lacks: the national flag's red `#da251d` with a fold shade `#a51c17` and a crest light
`#ef4a36`, the star yellow `#ffdd00`, and a flag white `#f7f7f2` with its fold shade `#d4d6dc`. Use them only for flag
cloth (`uit_flag_*_v02`); poles, finials and emblems stay in `upl_core_v1` (emblems in the UIT brand ramp).
Thin poles (`uit_flagpole_v02`, 2 px shaft) get a selective outline: the dark edge on the shaded right side and around
the finial and foot only, so the pole stays slender.

## Glass palette extension: upl_glass_v1

Owner approved 2026-11-27 (Sân cờ UIT letters). `game/art_source/palettes/upl_glass_v1.*` holds the teal-green glass
of the UIT letter sculpture, which the cool ramp cannot match: `#0e3b3c`, `#17605d`, `#25857b` and a glint `#6cc4b4`.
Use it only for that glass (`uit_sanco_letters_v02`); the steel frame stays in the `upl_core_v1` neutrals.

## Gold palette extension: upl_gold_v1

Added 2026-11-28 with the Sân cờ welcome sign rework (owner asked for a nicer sign). `game/art_source/palettes/upl_gold_v1.*`
holds the sign's gold lettering: `#a8742c`, `#e5ac47`, `#f7d44c` and a glint `#fff1a6`. The two middle golds are the
ones PR 99's polygon sign already used. Use it only for that lettering (`uit_sanco_welcome_sign_v02`); posts and plinth
stay in the `upl_core_v1` neutrals.

## Paint palette extension: upl_paint_v1

Added 2026-12-05 with the motorbike parking (the owner approved a paint-yellow ramp). `game/art_source/palettes/upl_paint_v1.*`
holds the safety and road paint yellow seen in the owner's parking video: `#8f7424` (worn or shaded paint), `#d4ae2a`
(paint) and `#efd34f` (paint in sun). Use it only for the parking art (`uit_parking_*`): painted bay lines and arrows,
the yellow trusses of the lane sheds and the yellow-black speed bumps. Red-white barriers use `upl_core_v1` warm reds.
The ground image of the Tòa B floor G car park (`toa_b_g_ground_v02`, owner 2026-12-09) uses the same three yellows for
its epoxy walkway and bay lines; its props stay in `upl_core_v1`.

## Godot integration

Keep the render settings listed under "Pixel-perfect render settings" below and the existing pixel camera behavior.
Keep collision and ground footprint in scene/data resources, separate from painted pixels. Test Y sorting/occlusion
around large props.

## Phase 03 production rules

Status: **provisional**. These rules were exercised in `scenes/campus/GatePixelArtDemo.tscn` with the first
code-drawn draft kit. Values marked *measured* come from that demo; everything else needs confirmation with
hand-made art before approval. Evidence: `docs/campus/phase03/` (the Phase 03 validation report is in Git history).

### 3/4 top-down projection

- **Ground plane:** a true plan view at the layout scale (Phase 02: 256 px per 3D unit). Footprints, roads and
  tiles keep their plan shapes and positions; nothing on the ground is foreshortened or skewed.
- **Verticals:** walls, posts, trunks, gate leaves, people. Drawn straight up the screen at 1:1 pixel scale from
  their ground line; no convergence, no isometric angles.
- **Roofs and top faces:** the footprint outline translated straight up by the facade height. The front facade
  fills the band between the footprint's front (lower) edge and the shifted roof edge. Side facades are not shown,
  except a 1–2 px edge on corners.
- **No rotated sprites.** Pixel art is drawn front-facing. Diagonal layouts are handled by rotating the *view*
  (as GatePixelArtDemo does, `gate_demo_conversion.tres`) or by drawing dedicated diagonal pieces. Rotating a
  sprite node breaks the pixel grid.

### Pixel density and scale

- 1 texel = 1 game pixel. Sprites render at scale 1. The stone sign exception ended with `uit_gate_stone_sign_v04` (77×37).
- 16×16 terrain tiles (measured: the Wang ground set tiles seamlessly at 16 px).
- **Characters, measured scale test:**
  - Player and 16×24 mannequin: 24 px tall.
  - Existing gate leaf: 48 px. Guard booth: 80 px. Tree drafts: 48 px. Street lamp draft: 64 px.
  - 16×24 stays readable next to all of them and matches the existing player atlas.
  - 16×32 reads as clearly taller but would require redrawing every player frame.
  - Recommendation then: keep **16×24**. **Superseded for characters:** players and the drawn NPCs use the 24×32
    paperdoll `char_paperdoll_v04` (PD-078…080).
- **Building ↔ character ratio:**
  - The layout scale is about 8.5–12.8 px per metre horizontally (unverified 20–30 m per unit), so a 24 px
    character is ≈ 2–2.8 m. Characters are ~1.5× larger than the ground plan, intentionally, for readability.
  - Proposed facade height: **32 px per storey** (ground floor 40 px), so a storey is ~1.3–1.7 characters tall.
    Tall buildings such as Tòa E (12 floors) will need a reduced facade (stacked repeating floors, capped by
    camera framing).
  - To be decided with the first building sprite.
- **Vehicles and walk-under structures use character scale**, not the plan scale: the 24×32 paperdoll body is
  29 px ≈ 1.7 m, so about 17 px/m. A parked motorbike (1.9 m) is 32 px long beside the player, and any eave the player
  walks under is at least 1.5× the player's height (the parking roofs: eave 48 px, the shade net 60 px), with posts as
  tall as the eave they carry. Props the player stands next to (desks, fans, umbrellas, cabins, signs, barriers,
  machines) and walls beside them are drawn at their real height on the same scale. Their footprints still sit on the
  plan; `parking_area_test` checks the ratios (owner, 2026-12-05 and 2026-12-06).

### Outline, light and shadow

- **Light** comes from the upper-left; the drafts use the light vector (−0.62, −0.78).
  - Top/left faces use the lightest ramp entries; bottom/right use the darkest.
- **Props and characters:** a 1 px outline in `#222034` around the silhouette (solid; selective outlines are
  allowed on large art).
- **Ground tiles:** no outline. Material borders are drawn as bands inside the tile:
  - a curb as `#eee5cf` over a `#9b9c91` band where pavement meets asphalt;
  - a gutter as a `#222034` line on the asphalt side;
  - a dark grass fringe `#365b3d` where grass meets paving.
- **Shadows** are not baked onto the ground under movable or separate objects. A short contact shadow is allowed
  inside a sprite's own canvas (e.g. a trunk base). A large fixed roof may carry its cast shade as a separate dithered
  sprite inside its own prop scene, drawn under everything that stands below it (the parking roofs); the ground
  textures stay unshaded.

### Texture detail limits

- At most 4 ramp colours per material inside a 16 px tile.
- Marks are 1–3 px clusters, with 2–6 marks per tile. No noise patterns repeated every tile; tileset repetition
  index ≤ 0.35 (measured 0.276 for `uit_ground_wang_v01`).
- No photographic texture, no gradients, no anti-aliasing, and no text smaller than 5 px. The existing sign's baked
  lettering is grandfathered and still open for review.

### Pivot, ground anchor, collision

- **Scene root origin = ground pivot:** the bottom-centre point where the object meets the ground. Y-sort uses it.
- **Sprite2D:** `centered = false`, `offset = -pivot`. Pivots are listed per asset in `docs/art/ASSET_MANIFEST.json`.
- **Collision** is a separate `Footprint` CollisionShape2D (thin rectangle at the ground line, layer 2 / mask 0),
  never derived from pixels. Ground tiles carry no collision.
- Footprint shapes in reusable prop scenes are `resource_local_to_scene`, so editing one instance never changes
  another.

### Pixel-perfect render settings (verified by `tests/gate_pixel_art_demo_test.gd`)

- Compatibility renderer, 640×360 base viewport, stretch mode `canvas_items` with `integer` scaling only and a larger logical viewport during outdoor exploration (`game/project.godot`, PD-069).
- `default_texture_filter = Nearest` and `snap_2d_transforms_to_pixel = true`.
- PNG import: lossless (`compress/mode=0`), no mipmaps.
- Whole-pixel node positions; no linear or mipmapped filter overrides on any node.

### Naming and files

- **IDs and file names:** snake_case, `<domain>_<thing>[_<variant>]_v<NN>` (e.g. `uit_tree_round_v01`,
  `uit_ground_wang_v01`). A changed design gets a new `_vNN`; never overwrite an approved export.
- **Editable sources** go in `game/art_source/<asset_id>/` or `game/art_source/codeart/<asset_id>/` (PixelSpec or
  material JSON, `.ase`, layered PNG). These folders are not imported.
- **Exports** go in `game/assets/<domain>/<asset_id>.png`: RGBA, binary alpha, exact target size.
- **Registration:** each export is registered in `docs/art/manifests/<asset_id>.json`. `docs/art/ASSET_MANIFEST.json`
  is a generated index (`tools/art/build_asset_index.py`).
- **Palette files** for editors: `game/art_source/palettes/upl_core_v1.{gpl,hex,json}`.
- Workflow details: `docs/art/PIXEL_ART_WORKFLOW.md`.
