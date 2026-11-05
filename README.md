<p align="center">
  <img src="./image.png" alt="UIT pixel-art emblem" width="280">
</p>

<h1 align="center">UITers Simulator</h1>

<p align="center">
  A browser-first university-life game inspired by the UIT campus.<br>
  Built with Godot, GDScript, and top-down pixel art.
</p>

<p align="center">
  <a href="#getting-started">Getting started</a> ·
  <a href="#current-features">Features</a> ·
  <a href="#development">Development</a> ·
  <a href="#documentation">Documentation</a>
</p>

## Project status

**First playable loop.** Explore the pixel-art campus, talk to three NPCs with
**E**, and complete a short quest ("Ngày đầu đến trường"). Student schedules,
save/load, and interiors are planned features. See
[Project status](docs/PROJECT_STATUS.md) and the
[gameplay playtest](docs/GAMEPLAY_LOOP_PLAYTEST.md).

Building identities and relative layout draw on documented references. Exact
scale, footprints, entrances, access, and boundary placement remain provisional.
This project should not be used as a campus navigation guide.

## Current features

> **Main scene (F5):** `game/scenes/main/main.tscn` shows the full pixel-art campus (it inherits
> `game/scenes/campus/CampusPixelArt.tscn`, built from the 3D campus layout with code-drawn draft art).
> See [Full pixel-art campus](docs/campus/FULL_CAMPUS_PIXEL.md).

- Eight-direction movement with idle/walk animations.
- Full pixel-art outdoor campus: draft building art, trees, props, Gate A (gate, booth, stone sign)
  and fence rows, with ground-based Y sorting and separate collision.
- Three NPCs, **E** to talk, dialogue, and a first quest with a quest HUD.
- Campus map opened with **M**.
- Reusable `FenceRow` with live editor preview, adjustable count/spacing,
  shared pillars, and independent piece collisions.
- A 640×360 base viewport, nearest-neighbor filtering, and Compatibility rendering.

## Getting started

### Requirements

| Tool | Version / purpose |
| --- | --- |
| Godot Standard | **4.7.2**, using the Compatibility renderer |
| Git | Clone and manage the repository |
| Python | **3.11+**, only for development tooling and repository checks |

No generation service or API key is required to open or play the game.

### Run the game

1. Open **Godot Project Manager → Import** and select `game/project.godot`.
2. Allow the initial asset import to finish.
3. Press **F5** to run the project.

| Input | Action |
| --- | --- |
| WASD / arrow keys | Move |
| E | Talk / interact; advance dialogue (Enter or Space also advance) |
| M | Toggle the campus map |
| Mouse wheel / + / − · F · 1 | Zoom · fit the campus · reset to 1:1 |
| O · [ ] · P · N · L | Dev: reference overlay · its opacity · Phase 02 placeholders · missing-fence lines · gate labels |

To launch from the repository root:

```sh
godot --path game
```

If `godot` is not on PATH, use the full path to your Godot executable.
In PowerShell, prefix a quoted executable path with `&`.

### Try the modular fence

Open `game/scenes/tests/fence_row_demo.tscn` and press **F6** to run the
five-segment example. To build a row in another scene, instance
`game/scenes/world/entrance/fence_row.tscn` and adjust **Segment Count** and
**Spacing** in Inspector. See the [FenceRow guide](docs/FENCE_ROW.md).

## Development

### Repository layout

```text
game/          Godot project, runtime assets, scenes, scripts and engine tests
data/campus/   Researched campus layout data (validated; feeds docs/campus/UIT_BLUEPRINT.png)
docs/          Design, architecture, references and playtest guides
tools/         Offline layout, asset and validation utilities
tests/         Python repository and data checks
assets/        Art review deliverables outside the runtime project
```

### Campus scenes are generated

`CampusPixelArt.tscn` (and the review scenes `GatePixelArtDemo.tscn` and `Campus2DPrototype.tscn`) are
generated from `game/data/campus_3d/` by the builder CLIs in `game/scripts/campus/`. Do not hand-edit
or editor-save them; add gameplay nodes to `main.tscn`. See
[Full pixel-art campus](docs/campus/FULL_CAMPUS_PIXEL.md) and the
[layout workflow](docs/campus/LAYOUT_WORKFLOW.md).

`data/campus/uit_layout.json` holds the researched landmark evidence. After editing it, rebuild the
reference outputs (`docs/campus/UIT_LANDMARKS.json`, `UIT_BLUEPRINT.png`):

```sh
python tools/build_uit_campus.py
```

### Validation

Run from the repository root:

```sh
python -m pip install -r tools/requirements-dev.txt
python tools/validate_repo.py
python tools/build_uit_campus.py --check
python tools/art/build_asset_index.py --check
python -m unittest discover -s tests -v

godot --headless --path game --editor --quit
godot --headless --path game --quit-after 60
godot --headless --path game --script res://tests/scene_load_test.gd
godot --headless --path game --fixed-fps 60 --script res://tests/gameplay_loop_test.gd
godot --headless --path game --script res://scripts/campus/campus_pixel_cli.gd -- --check
```

These are the main checks; CI runs every suite listed in `.github/workflows/validate.yml` (see
[Testing strategy](docs/TESTING_STRATEGY.md)). Use `python3` on macOS if needed. On Windows, byte-exact
Python checks can fail on CRLF checkouts; the testing strategy explains how to run them as CI does. Headless checks do not replace keyboard
playtesting or browser export checks. Feature-specific results and known
limitations are recorded in the linked playtest guides.

### Art workflow

Follow the [style guide](docs/art/STYLE_GUIDE.md) and
[asset pipeline](docs/art/ASSET_PIPELINE.md). Keep references and production
sources under `game/references/` and `game/art_source/`; approved runtime exports
belong in `game/assets/`. Register new runtime images in `docs/art/manifests/`
and record provenance, rights, and review status before integration.

## Web export

Install export templates matching **Godot 4.7.2** (Editor → Manage Export
Templates). The `Web` preset in `game/export_presets.cfg` keeps the
Compatibility renderer, disables threads (no COOP/COEP headers needed), includes
the runtime JSON data (`data/campus_3d/*.json`) and excludes `tests/`:

```sh
godot --headless --path game --export-release "Web" ../builds/web/index.html
```

 Serve the exported build over HTTP(S)
and test it in a desktop browser; do not open `index.html` directly from disk.

## Documentation

| Guide | Contents |
| --- | --- |
| [Game design](docs/GDD.md) | Vision, scope and intended gameplay |
| [Architecture](docs/ARCHITECTURE.md) | Scene, data and module contracts |
| [Campus research](docs/campus/UIT_RESEARCH.md) | Evidence and reference sources |
| [Campus reference](docs/CAMPUS_REFERENCE.md) | Verified details and spatial unknowns |
| [Campus blueprint](docs/campus/UIT_BLUEPRINT.png) | Schematic layout overview |
| [Full pixel-art campus](docs/campus/FULL_CAMPUS_PIXEL.md) | Run, rebuild and edit the main campus |
| [Gameplay playtest](docs/GAMEPLAY_LOOP_PLAYTEST.md) | NPCs, dialogue and the first quest |
| [Testing strategy](docs/TESTING_STRATEGY.md) | Test layers, CI suites and local checks |
| [FenceRow](docs/FENCE_ROW.md) | Build and validate modular fence rows |
| [Project status](docs/PROJECT_STATUS.md) | Current state, test results, next steps |
| [Roadmap](docs/ROADMAP.md) | Upcoming work |
| [All docs](docs/README.md) | Index, including archived reports |

## Next milestones

- Browser smoke test of the Web build (needs export templates).
- Save/load and an in-game clock (Sprint 02).
- Review campus geometry and asset rights before broader distribution.

The header artwork is stored in `image.png` at the repository root. Keep that
file in the same commit as this README so the image renders on GitHub. In
VS Code, use **Ctrl+Shift+V** to open the rendered Markdown preview.
