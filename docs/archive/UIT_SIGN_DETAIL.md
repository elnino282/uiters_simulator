# Stone sign detail recovery — 2026-11-04

> **Archived (repository cleanup, 2026-11-05).** Historical record kept for provenance. Paths, scenes, tests and results it describes may no longer exist: the legacy schematic campus (`main_legacy.tscn`, `CampusWorld`, `uit_entrance.tscn`, `ModularFence`) was removed and is recoverable from commit `7087b09`. Current docs: [docs/README.md](../README.md).

The requested source already existed: the 256x160 RGBA sprite at
`assets/campus/uit_gate/sprites/uit_gate_stone_sign_v01.png`. Its original
generated source is 1536x1024 under `game/art_source/uit_gate/props_v01/raw/`.
The former Godot texture was a second size reduction to 128x80 with palette
quantization, which discarded fine lettering and edge detail. Git history
contains the original sprite in commit 337bf8a; no newer generation was needed.

The 256x160 sprite is copied byte-for-byte to
`game/assets/campus/uit_gate/uit_gate_stone_sign_v02.png` and registered in its
own manifest. `stone_sign.tscn` now uses it with Sprite2D scale (0.5,0.5) and
offset (-128,-144). Its world canvas remains 128x80 with top-left (-64,-72),
and its ground collider remains 120x10 at (0,-5). Sorting and nearest filtering
remain unchanged. Lossless import, no mipmaps; source and runtime alpha values
are binary 0/255. Old files are retained for rollback.

This improves editor/close-up detail. At native 640x360 the object still occupies
the same world pixels: it cannot show every small letter at normal game zoom.
No new text was invented or corrected. Address/contact lettering is inherited
from the existing generated asset and historical reference, not verified current
campus information. No image generation, paid API or sharpening was used.

Actual Godot Compatibility captures under
`game/art_source/uit_gate/sign_detail_v02/`:

- `comparison.png`: left former 128x80 texture, right recovered 256x160 sprite;
  same world size, both rendered with camera zoom 4.
- `in_game.png`: actual main scene capture with the new sign.

Validation: Godot 4.7.2 import passed; 42 entrance/renderer checks passed,
including unchanged world canvas and ground registration. Repository asset
validator passed. Python tests: 20 passed, 1 failure in
`test_deliverables_match_canonical_data`, caused by the already-modified
`game/data/world/uit_campus_layout.tres` differing from generated output. The
pre-existing layout and entrance scene edits were preserved. Browser and macOS
were not tested. Next: review the recovered sprite in the editor and game.
