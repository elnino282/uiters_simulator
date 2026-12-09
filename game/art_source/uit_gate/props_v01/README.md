# Concept A — first prop batch

The user selected A and authorized continuation on 2026-11-04. Built-in Codex
image_gen generated three separate isolated prop sources; no paid external API
was called. The model name, seed and cost were not exposed.

Delivery PNGs: game/art_source/uit_gate/concept_sprites_v01/. Open
game/art_source/uit_gate/review_props_v01.html to inspect them at 1x, 2x or 4x
against light/dark/grass backdrops. No network or install is needed.

Protected originals, prompts and Forge intermediate/QA files are here under
game/art_source/uit_gate/props_v01/. Each generated image is independent; it
is not a crop of concept A. The photos remain the identity reference.

| Prop | Canvas | Ground anchor | Approximate visible height |
| --- | --- | --- | --- |
| Stone sign | 256x160 | 128,144 | 120px |
| Guard booth | 128x160 | 64,144 | 108px |
| Left gate segment | 256x96 | 128,80 | 40px |

Pipeline: generate2dsprite single-image native-alpha processing (strict QC),
alpha floor 127 to remove generator fringe/glow, Lanczos source fit; box
reduction to planned body heights using scale_frames; palette_tool shared
32-color OKLab palette and binary alpha. This learned palette is a proposal
for the A direction; it is not a claim of upl_core_v1 color conformity. Source
art remains unchanged. Output anchors are for visual placement, not colliders.

All three processor envelopes and scaling runs passed. Quantized PNG checks
report zero output_off_palette_px and zero output_partial_alpha_px. Palette
has 32 colors. Max color-change threshold was not set (skipped); worst
observed max delta E is 0.097824. No uniform source grid was claimed or
detected; pixel candidates were produced by deliberate size reduction and
palette finishing rather than pretending the generated images are native tiles.

Visual review: preserve low broad brown-gold sign, blue-white booth, low white
accordion gates and control housing. Lettering is baked into the source and
candidate: fine lines degrade at game size and are not separately editable.
Main name is readable at enlarged review size. Booth concealed faces are
provisional; no surveyed dimensions or exact current-campus claim is made.
No animation, seamless tileset, collision/navigation, terrain, player-relative
runtime scale validation or browser/Godot integration is included.

Validation: python tools/validate_repo.py passed; python -m unittest discover
-s tests -v passed (16 tests). Godot import and runtime smoke are not run for
this source-only art batch. No game scene or runtime asset was changed.

Next task: compose a separate entrance review area with terrain/trees and the
existing player to settle camera/scale before runtime art integration. These
individual outputs are review candidates; selection of concept A is recorded
separately from approval of each derived sprite.

