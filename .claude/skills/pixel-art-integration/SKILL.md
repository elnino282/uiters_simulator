---
name: pixel-art-integration
description: Integrate an existing or newly approved pixel-art asset into Godot for University Pixel Life — manifest registration, import settings, scene wiring, anchors, collision separation, Y-sort and validation. Use when wiring sprites, tiles or props into scenes or replacing placeholder visuals. This skill does not generate art; generation needs an explicit user request and the Agent Sprite Forge skills.
---

# Pixel-art integration

## Purpose
Put approved art into the game without breaking the pixel grid, collision, provenance or
the generated campus scenes.

## Trigger conditions
"Use this sprite", "replace the placeholder", "add the tree/lamp/sign art", "wire the tileset",
"the sprite is blurry/offset/sorted wrong".

## Required context
`AGENTS.md` ("Art and Agent Sprite Forge", "Protection of existing work");
`docs/art/STYLE_GUIDE.md`; `docs/art/ASSET_PIPELINE.md`; `docs/art/PIXEL_ART_WORKFLOW.md`; the asset's
manifest in `docs/art/manifests/`; `docs/campus/FULL_CAMPUS_PIXEL.md` (generated-scene rules);
and an existing prop scene as the model (`scenes/campus/gate_demo/props/uit_tree_round.tscn`).

## Inputs
Asset ID, runtime PNG path(s), review status and rights, and the target scene/node.

## Workflow
1. **Gate:** the manifest exists, and its status is `approved`, or `draft` with the user's
   explicit consent for draft use. Rights and provenance are recorded. If not, stop and report.
   Do not generate or replace art on your own initiative.
2. **Files:** the runtime PNG is under `game/assets/<domain>/`. Sources stay in `game/art_source/`,
   references in `game/references/` (`.gdignore`).
3. **Import:** nearest filter, no mipmaps, lossless, native size. Keep the existing
   atlas-slot or resource paths stable. A changed design gets a new `_vNN` file; never overwrite an
   approved export. Point the scene's texture at the new file (`docs/art/STYLE_GUIDE.md`,
   `docs/art/PIXEL_ART_WORKFLOW.md`).
4. **Scene:** the root is a `StaticBody2D`/`Node2D` at the ground anchor. A `Sprite2D` child has an
   integer offset. Collision is a separate `CollisionShape2D` footprint (layer 2 / mask 0) and is
   never derived from the art. The Y-sort origin sits at the ground contact.
5. **Generated campus:** art inside `CampusPixelArt.tscn` changes only through its builder
   (`tools/art/render_phase03_art.py` → `campus_pixel_cli.gd`). Hand-owned sets (for example
   `World/GateAArtSet`) can be edited in place.
6. **Register:** update the manifest's `integration` and files, then run
   `python tools/art/build_asset_index.py`.

## Verification
- `python tools/validate_repo.py` and `python tools/art/build_asset_index.py --check` pass.
- The Godot import and the suites of the affected scenes (for example `gate_pixel_art_demo_test`,
  `campus_pixel_art_test`) pass, and the builder `--check` of each touched generated scene is fresh. Other checks follow
  the scope rules in `AGENTS.md` ("Testing requirements").
- Visual check at 1× beside existing art (a screenshot via `game/tests/tools/capture_*.gd` needs a
  window). Say so if it was not done.

## Deliverables
Wired scene or resource, updated manifest and asset index, validation results, and a
before/after note in the relevant doc.
