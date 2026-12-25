---
name: pixel-art-integration
description: Put an existing or approved pixel-art image into the Godot game of University Pixel Life (UITers Simulator) - manifest, import settings, scene wiring, anchor, collision, Y-sort - or fix a sprite that is blurry, offset or drawn in the wrong order. Does not generate art; that needs an explicit request and the Sprite Forge skills.
---

# Pixel-art integration

Read: `docs/art/ASSET_PIPELINE.md`, the parts of `docs/art/STYLE_GUIDE.md` you need, and the asset's manifest in
`docs/art/manifests/`. Model scene: `game/scenes/campus/gate_demo/props/uit_tree_round.tscn`.

1. **Who owns the file?** If `tools/generated_files.json` lists it, change the generator, run it and its `--check`; do
   not touch the PNG. `render_phase03_art.py --check` writes files: run it only on a clean tree.
   If a generated campus scene uses the image, rebuild and check that scene too (`docs/campus/FULL_CAMPUS_PIXEL.md`,
   "Rebuild after data or art changes").
2. **Gate:** the manifest's status is `approved` or `integrated`. `concept` or `review` only with the user's explicit
   consent. Rights and provenance are recorded. Otherwise stop and report.
3. **Files:** runtime PNG in `game/assets/<domain>/`, sources in `game/art_source/`, references in `game/references/`. A
   changed design gets a new `_vNN` file; never overwrite an approved export.
4. **Import:** nearest filter, no mipmaps, lossless, native size. Keep existing resource paths.
5. **Scene:** the root (`StaticBody2D` or `Node2D`) sits at the ground contact, which is the Y-sort origin. The
   `Sprite2D` has an integer offset. Collision is its own footprint shape (layer 2, mask 0), never derived from the art.
6. **Register:** the manifest's `files` and `integration`. Set `integrated` only when a reviewer, known rights and a
   production file are recorded. Then `python tools/art/build_asset_index.py`.

Verify: `python tools/validate_repo.py`, `python tools/art/build_asset_index.py --check`, the suites of the touched
scenes. Look at it at 1x beside existing art, and walk around it for the draw order (`game/tests/tools/capture_*.gd` need
a window); say so if you did not.
