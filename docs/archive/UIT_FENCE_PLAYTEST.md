# UIT modular fence integration

> **Archived (repository cleanup, 2026-11-05).** Historical record kept for provenance. Paths, scenes, tests and results it describes may no longer exist: the legacy schematic campus (`main_legacy.tscn`, `CampusWorld`, `uit_entrance.tscn`, `ModularFence`) was removed and is recoverable from commit `7087b09`. Current docs: [docs/README.md](../README.md).

User-approved yellow pillar and white fence sprites are reused. No images were
generated. `tools/prepare_uit_fence.py` validates source RGBA/binary alpha and
exports half-resolution nearest-sampled copies: pillar 16x40, fence 96x32.
Approved originals in `assets/campus/fence/` are unchanged. This makes the
visible pillar 38px tall alongside the existing 24px player. Runtime sprites
use unit scale, integer offsets, lossless import and no mipmaps.

The half-size fence's final column copies its first column (five sampled pixels
changed) to preserve the source's repeat boundary. QA records 0 partial-alpha
pixels and 0 mismatched boundary pixels for source and runtime fence. This is a
boundary check; human review of picket rhythm and masonry remains necessary.
See `game/art_source/uit_fence_review_v1/integration_qa.json` for source hashes.

## Scene and placement

`game/scenes/world/entrance/modular_fence.tscn` is a reusable StaticBody2D with
one segment and two pillars. Its origin is bottom-center at the ground edge;
art is painted above the origin. A separate 116x6 rectangle at (0,-3) provides
continuous world-solid collision on layer 2/mask 0, including pillar joins.
The whole section sorts as one object against Player through the existing
Main/CampusWorld/UITEntrance Y-sort hierarchy. Nearest filtering is inherited
from the module. Keep z_index 0 and unit scale on instances.

Repeat module centers every 104px at equal Y. Shared end pillars coincide
exactly (same texture, orientation and pixel offsets); do not mirror instances.
The duplicate coincident pillars render identical pixels and their ground
colliders overlap. For bare fence art, the repeat width is 96px.

One `TestFence` instance at entrance-local (-248,0) sits to the left of LeftGate,
with no existing solid overlap. This is a reversible visual test placement,
not a verified real-campus fence location. No terrain cells, canonical layout
data, existing prop transforms, player settings or map content were replaced.

## Manual review

1. Launch the project with F6 on Main or F5. From spawn walk left past LeftGate.
2. Check the yellow pillars, white rails and clean stone base beside the player.
3. Push north/south into the fence: only the shallow ground base blocks motion.
4. Walk around each end. The narrow right corridor is between the pillar and
   existing gate; the central entrance passage remains open.
5. Walk behind the fence: its art hides the player's lower body. Walk in front:
   the player draws over it. Confirm no dark fringe or blurred/fractional pixels.
6. Instance a second module 104px to the right in an empty test area and inspect
   the shared pillar join; do not extend it into existing entrance content.

Approval captures from the actual Godot Compatibility renderer, at 640x360:
`game/art_source/uit_fence_review_v1/integration_preview/uit_fence_front.png`
and `uit_fence_behind.png`. These show the existing campus, not a composite.

## Validation

Godot 4.7.2 Standard, NVIDIA OpenGL Compatibility renderer:

- Headless editor import/parse and 60-frame main smoke: exit 0.
- Fence configuration/physics: 50 checks; rendered run adds 2 capture checks.
- Existing entrance: 35 checks, 0 failures.
- Existing player: 78 checks passed.
- Campus routes: 349 checks passed; Phase 01: 45 checks, 0 failures.
- Repository/assets validator: passed.
- Python suite: 20 passed, 1 failed in
  `test_deliverables_match_canonical_data`: the existing
  `game/data/world/uit_campus_layout.tres` differs from generated canonical
  output. This failure was also present in the preceding art task. Neither
  that resource nor its generator/canonical map was changed here.

Commands from repository root (use the installed Godot executable if not on PATH):

```powershell
python tools/prepare_uit_fence.py
python tools/validate_repo.py
python -m unittest discover -s tests -v
godot --headless --path game --editor --quit
godot --headless --path game --quit-after 60
godot --headless --path game --fixed-fps 60 --script res://tests/uit_fence_test.gd
godot --path game --fixed-fps 60 --script res://tests/uit_fence_test.gd -- --preview
```

Browser export, macOS and human keyboard review remain untested. Sprite approval
was supplied by the user; scale and placement await approval of this integration.
Reference licensing and exact campus dimensions remain unverified. Next task:
approve this short section before planning any broader boundary placement.
