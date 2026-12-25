# Asset pipeline

## Ownership and directories

Keep existing paths stable. Runtime art belongs in `game/assets/<domain>/`, scenes
in `game/scenes/<domain>/`, behavior in `game/scripts/<domain>/`, simulation data
in `game/data/`, GDScript tests in `game/tests/`, and Python checks in `tests/`.
`game/references/` and `game/art_source/` contain `.gdignore` so Godot does not
import production material. Neither directory is a runtime dependency.

Manifests live at `docs/art/manifests/<asset_id>.json`, with schema
`docs/art/asset_manifest.schema.json`. Paths are case-sensitive repository-relative
POSIX paths, never `res://`, absolute paths or `..`. IDs and filenames use lowercase
snake_case. Runtime image formats for this pipeline are PNG; the two original SVG
atlases are explicitly grandfathered and retain their current resource paths.
New formats require an intentional validator/schema change.

## Reference → concept → review → approved sprite → Godot integration

1. **planned / reference:** Create a manifest with a stable ID, palette and target
   dimensions. Collect authorized references and record provenance and rights.
   No gate artwork or campus identity claim is implied by an empty planned entry.
   Record unknown campus details in `docs/CAMPUS_REFERENCE.md` before drawing.
2. **concept:** Use installed Agent Sprite Forge skills when appropriate, after
   reading their current instructions. For campus concepts also consult the UIT
   pixel asset skill if available. A skill is optional tooling, never approval to
   install plugins, call paid APIs or generate assets without the user's request.
   Keep concepts/editable files under `game/art_source/<asset_id>/`. Record tool,
   prompt/seed or run ID when available and source permissions in provenance.
3. **review:** Review silhouette, scale, palette, transparency, lighting and campus
   evidence at 1× beside existing art. Record reviewer and review notes. AI output
   is a candidate until reviewed; resizing alone does not make production art.
4. **approved:** Export a clean PNG to `game/assets/<domain>/`, add a production
   file record and set reviewer and rights. Every file record declares exact
   image and frame dimensions and whether transparent pixels are required.
   `transparency: false` means fully opaque; true requires an alpha channel with
   at least one transparent pixel. PNG production alpha must be binary (0/255).
5. **integrated:** Import into Godot, preserve existing atlas slots/resource
   references or deliberately migrate them, and check filtering, anchors,
   collision and occlusion. Set `integration` to existing `.tscn`/`.tres` files.
   Run asset validation, import, regressions, manual playtest and browser smoke.

States are a review record, not an automatic state machine. `approved` and
`integrated` require a reviewer, known rights and at least one production file;
`integrated` additionally requires an integration resource. Reference verification
is independent of art approval. Gate appearance and placement remain unverified.

`depends_on` lists other manifest asset IDs, not files. Dependency cycles and
missing IDs fail validation. `files` lists existing local PNG/SVG images only;
keep editable project paths and remote source citations in provenance notes.
Do not list hoped-for exports: planned assets may have an empty `files` array.
All new runtime PNGs must be registered. Existing atlases are checked for their
documented dimensions, but SVG alpha is not evaluated by the raster validator.

## Fonts

The schema registers images only, so a font manifest (for example `ui_font_be_vietnam_pro`) has an empty `files`
array and stays at `review`; `approved` and `integrated` need a production PNG/SVG file record. Record the
font path, SHA-256, version, author, source and licence in `provenance` and `rights`. Keep the licence text
beside the font and add it to the Web preset's `include_filter`, because Godot does not export `.txt` files
by default. `target` holds the font's main pixel size. Registering a font file directly needs a schema
and validator change.

## Local checks (Python 3.11+)

```sh
python -m pip install -r tools/requirements-dev.txt
python tools/validate_repo.py
python -m unittest discover -s tests -v
godot --headless --path game --editor --quit
godot --headless --path game --quit-after 60
godot --headless --path game --fixed-fps 60 --script res://tests/scene_load_test.gd
godot --headless --path game --fixed-fps 60 --script res://tests/campus_pixel_art_test.gd
```

The full list of Godot checks is in `game/tests/suites.txt`, run by `tools/run_godot_suites.py` (see `AGENTS.md`,
"Testing requirements").

`tools/art/render_phase03_art.py` needs `CODEART2D_DIR`, and its `--check` writes files, so run it only on a clean
working tree: see [PIXEL_ART_WORKFLOW.md](PIXEL_ART_WORKFLOW.md), "Code-drawn starter art (Phase 03)".

Use `python3` on macOS if `python` is unavailable. Run from repository root;
the validator also accepts `--root PATH` for a checkout elsewhere. Tools are
offline after development dependencies are installed; nothing is added to the
Godot runtime. CI runs the Python commands and retains the existing Godot job.
Validation failures return a nonzero exit status. Manual visual approval, rights,
campus accuracy and browser behavior cannot be certified by these checks.
