# Pixel-art workflow (Phase 03)

This is how environment art moves from source to Godot. The rules are in `STYLE_GUIDE.md` and the stages in
`ASSET_PIPELINE.md` (planned → reference → concept → review → approved → integrated). This file covers the
Phase 03 tooling.

## Overview

```
spec / hand-made source            render or export               register                      use
game/art_source/... ──────────────▶ game/assets/... PNG ─────────▶ docs/art/manifests/<id>.json ─▶ scene / TileSet
                                     (binary alpha, exact size)     docs/art/ASSET_MANIFEST.json   (Nearest, scale 1)
```

| Status in the index | Meaning | Pipeline status |
|---|---|---|
| `missing` | Needed, nothing drawn yet | planned |
| `reference_ready` | Spec and references gathered; art not started | reference |
| `draft` | First art exists (all Phase 03 code-drawn art) | concept |
| `review` | Candidate under human review | review |
| `approved` | Reviewed, rights known, cleared for production | approved / integrated |

## Code-drawn starter art (Phase 03)

Every new Phase 03 tile and sprite is **code-drawn with Agent Sprite Forge codeart2d (no image model)**. The art
is deterministic: the same spec gives the same bytes. Everything is a `draft` placeholder to be replaced by
reviewed hand-made art.

| Source (edit this) | Output |
|---|---|
| `game/art_source/codeart/uit_ground_v01/uit_ground_v01.material.json` | `game/assets/tiles/uit_ground_wang_v01.png`, `uit_concrete_flat_v01.png` (seam-proven) |
| `game/art_source/codeart/<asset_id>/<asset_id>.pixelspec.json` | `game/assets/campus/gate_demo/<asset_id>.png` |
| `tools/art/phase03_specs.py` | Writes the initial PixelSpec JSON. **Re-running it overwrites hand edits to the specs.** |

Commands, run from the repository root (Python 3.11+, Pillow, numpy). `CODEART2D_DIR` is the folder of the codeart2d
skill: the project install is `.claude/skills/codeart2d` (git-ignored). Without the variable the script looks in
`~/.claude/plugins/marketplaces/agent-sprite-forge/skills/codeart2d` and stops if the skill is not there.

```sh
export CODEART2D_DIR=.claude/skills/codeart2d
python tools/art/render_phase03_art.py          # render, strict QA, publish PNGs, manifests, TileSet, index
python tools/art/render_phase03_art.py --check  # the same render, then fail if any published byte changed
python tools/art/build_asset_index.py --check   # fail if docs/art/ASSET_MANIFEST.json is stale
```

**`--check` is not read-only.** It re-renders over the palettes, `build/` folders, published PNGs, manifests, TileSet and
index, and only then compares. Run it on a clean working tree. Even when it passes (`"changed": []`), the QA metadata in
the `build/` folders can differ; restore those files with `git checkout -- <file>` instead of committing them.

The render script:
- runs `autotile_build.py --strict-qc`, an exhaustive seam proof (nothing is published if it fails), and
  `render_pixelspec.py --strict-qc` (palette, binary alpha, outline checks);
- copies the outputs to `game/assets/`;
- creates manifests that are missing; existing ones keep their curated `status` and `reviewer`;
- writes `game/assets/tiles/uit_campus_tileset_v01.tres` via `tools/art/build_campus_tileset.py`;
- regenerates the index.

QA reports live in each `build/` folder (`autotile-qa.json`, `codeart-meta.json`).

## Shared TileSet

`game/assets/tiles/uit_campus_tileset_v01.tres` is generated; do not edit it by hand.

- **Source 0** (`uit_ground_wang_v01`): terrain set 0, **Match Corners**, terrains `asphalt`, `pavement`, `grass`.
  - 81 corner combinations × 4 interior variants.
  - Paint with the Godot terrain brush, or `set_cells_terrain_connect`. Variants with the same corners are picked
    at random.
- **Source 1** (`uit_concrete_flat_v01`): terrain set 1, `concrete`. It has no transitions yet, so paint it only
  in whole areas.
- **Custom data** `ground_material` (String) on every tile.
- **Physics layer 0** is declared but ground tiles have no collision. Blocking always comes from scene footprints.

## Editing a sprite by hand in LibreSprite

LibreSprite is free and open source (https://libresprite.github.io). **It is not installed on this machine**;
install it yourself if you want to use it. Aseprite and Pixelorama work the same way.

1. **Open the export.** Open the PNG, e.g. `game/assets/campus/gate_demo/uit_tree_round_v01.png`.
   - Larger edits: start from `game/art_source/codeart/<id>/<id>_preview_x4.png` scaled back down, or redraw.
2. **Load the palette.** Palette ▸ Load `game/art_source/palettes/upl_core_v1.gpl`. Optionally switch to Sprite ▸
   Color Mode ▸ Indexed so only palette colours are used.
3. **Set up the grid.** View ▸ Grid settings 16×16; keep pixel-perfect pencil mode on.
4. **Keep the format.** Keep the canvas size, the transparent background and the ground pivot (bottom centre; see
   `pivot` in `docs/art/ASSET_MANIFEST.json`). Do not use soft brushes or semi-transparent pixels: alpha must be
   0 or 255.
5. **Save the source.** Save as `.ase` in `game/art_source/<asset_id>_v02/<asset_id>_v02.ase`.
6. **Export under a new name.** File ▸ Export as `game/assets/campus/gate_demo/<asset_id>_v02.png`.
   - Never save over a `_v01` file the render script publishes: re-rendering would overwrite your work.
7. **Register.** Copy the manifest to `docs/art/manifests/<asset_id>_v02.json` and update `asset_id`, `files`,
   `target` and `provenance` ("hand-edited in LibreSprite from …"). Then:
   - set `status: review` and `reviewer`;
   - point the scene's `Sprite2D.texture` at the new PNG; keep `offset = -pivot`;
   - run `python tools/validate_repo.py` and `python tools/art/build_asset_index.py`.
8. **Tiles.** Edit a copy of the atlas only for spot fixes, and keep the 16 px cell layout and the 1 px tile
   border. Seams are only proven for generated atlases; check by eye or re-run the seam proof.

Godot re-imports a changed PNG automatically. Every scene that uses that texture updates. Unrelated assets do not,
because each prop scene references only its own texture (checked by the demo test).

## Gate A demo scene

- `scenes/campus/GatePixelArtDemo.tscn` is the Phase 03 vertical slice. It is separate from production scenes.
- **Generated parts** are written by `scripts/campus/gate_demo_builder.gd`:
  - Phase 02 placeholders in the area;
  - the `Ground` TileMapLayer;
  - `World/FenceRows`, `World/DataProps`, `DemoOverlay`, `DemoBounds`, `SpawnPoint`.
- **Hand-made part:** `scenes/campus/gate_demo/GateAArtSet.tscn`. Edit it freely; the builder only positions it the
  first time.

```sh
godot --headless --path game --script res://scripts/campus/gate_demo_cli.gd            # rebuild (backs up first)
godot --headless --path game --script res://scripts/campus/gate_demo_cli.gd -- --check # CI: fail if stale
godot --headless --path game --fixed-fps 60 --script res://tests/gate_pixel_art_demo_test.gd
godot --path game --script res://tests/tools/capture_gate_demo.gd                      # screenshots (needs a window)
```

**Preview:** open `scenes/campus/GatePixelArtDemo.tscn` and press **F6**.

| Key | Action |
|---|---|
| WASD | Walk |
| Wheel / + / − | Zoom |
| F | Fit or 1:1 |
| O | Reference overlay; `[ ]` sets its opacity |
| P | Phase 02 placeholders |
| M | Missing fence art lines |
| L | Gate labels |

## Replacing a draft with production art

1. Draw the asset in LibreSprite, following the sizes and pivots in the index, and register it as `_v02` (or the
   next number) with `status: review`.
2. Switch the prop scene's texture. Adjust `Footprint` only if the ground contact changed.
3. Get the user/art review. Set `status: approved`, `reviewer`, and `rights` (must not be `unknown`).
4. Re-run `tools/art/build_asset_index.py` and the demo test.
