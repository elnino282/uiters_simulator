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

> **Main scene (F5):** `game/scenes/main/main.tscn` now shows the full pixel-art campus (it inherits
> `game/scenes/campus/CampusPixelArt.tscn`, built from the 3D campus layout with code-drawn draft art).
> See [Full pixel-art campus](docs/campus/FULL_CAMPUS_PIXEL.md). The earlier schematic campus is
> `game/scenes/main/main_legacy.tscn`.

- Eight-direction movement with idle/walk animations and a following pixel camera.
- Outdoor campus with buildings A–E, paths, roads, parking and facility proxies.
- Campus directory opened with **M**.
- Entrance props with collision and ground-based Y sorting.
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
| M | Toggle the campus directory |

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
data/campus/   Canonical schematic campus layout
docs/          Design, architecture, references and playtest guides
tools/         Offline layout, asset and validation utilities
tests/         Python repository and data checks
assets/        Art review deliverables outside the runtime project
```

### Edit the campus

Edit `data/campus/uit_layout.json`, then rebuild generated resources:

```sh
python tools/build_uit_campus.py
```

Generated terrain and placement resources are rebuilt from data; direct edits
can be overwritten. Review the [campus editing guide](docs/campus/PHASE01_RUN_AND_EDIT.md)
before changing the layout. Place reusable scene instances separately when
working on a local visual test.

### Validation

Run from the repository root:

```sh
python -m pip install -r tools/requirements-dev.txt
python tools/validate_repo.py
python -m unittest discover -s tests -v

godot --headless --path game --editor --quit
godot --headless --path game --quit-after 60
godot --headless --path game --script res://tests/player_day2_test.gd
godot --headless --path game --fixed-fps 60 --script res://tests/campus_day3_test.gd
godot --headless --path game --script res://tests/fence_row_test.gd
```

Use `python3` on macOS if needed. Headless checks do not replace keyboard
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
the runtime JSON data and excludes `tests/`:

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
| [Phase 01 editing](docs/campus/PHASE01_RUN_AND_EDIT.md) | Run and edit the current campus |
| [Phase 01 validation](docs/campus/PHASE01_VALIDATION.md) | Recorded checks and limitations |
| [Entrance playtest](docs/UIT_ENTRANCE_PLAYTEST.md) | Entrance behavior and test instructions |
| [FenceRow](docs/FENCE_ROW.md) | Build and validate modular fence rows |
| [Roadmap](docs/ROADMAP.md) | Upcoming work |

## Next milestones

- Browser smoke test of the Web build (needs export templates).
- Save/load and an in-game clock (Sprint 02).
- Review campus geometry and asset rights before broader distribution.

The header artwork is stored in `image.png` at the repository root. Keep that
file in the same commit as this README so the image renders on GitHub. In
VS Code, use **Ctrl+Shift+V** to open the rendered Markdown preview.
