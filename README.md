# UITERS SIMULATOR
![alt text](image.png)

Browser-first, top-down pixel-art exploration and student-life simulation of the UIT campus. **Phase 01 adds an evidence-based schematic campus with A–E, gates, parking, sports and service proxies. Exact footprints, scale and access remain provisional.**

Run `res://scenes/main/main.tscn`; WASD/arrows move and **M** opens the directory.
See the [Phase 01 run/edit guide](docs/campus/PHASE01_RUN_AND_EDIT.md),
[research](docs/campus/UIT_RESEARCH.md), [blueprint](docs/campus/UIT_BLUEPRINT.png)
and [validation](docs/campus/PHASE01_VALIDATION.md). Edit
`data/campus/uit_layout.json`, then run `python tools/build_uit_campus.py`.

## Requirements
- Godot **4.7.2 Standard** (same editor version on Windows and macOS)
- Git; GitHub CLI and Codex CLI optional for running the starter

## Open and play
1. Extract the zip and open `game/project.godot` from the Godot Project Manager.
2. Press **F6** on the main scene or **F5** to play the project.
3. Move with **WASD** or **arrow keys**. Start on the arrival apron below A; follow paths around A to the plaza and other buildings. Recessed entrances are reachable, with interiors closed. Building walls and the perimeter fence block movement, and the camera follows within campus bounds.
4. Edit sources in VS Code; use Godot editor for scene and tilemap editing.

## Shell validation
From repository root (replace `godot` with full binary path if needed):

```sh
godot --headless --path game --editor --quit
godot --headless --path game --quit-after 60
godot --headless --path game --script res://tests/player_day2_test.gd
godot --headless --path game --fixed-fps 60 --script res://tests/campus_day3_test.gd
```

See [Day 3 playtest and validation](docs/DAY3_PLAYTEST.md) for manual exploration checks and preview commands, and [campus reference evidence](docs/CAMPUS_REFERENCE.md) for verified names and spatial assumptions. The [Day 2 regression](docs/DAY2_PLAYTEST.md) still covers movement/animation in an isolated fixture.

## Next tasks
- Day 4: NPC interaction and dialogue.
- Day 5: one quest loop.
- Campus accuracy review: obtain a current labeled plan or field notes before replacing provisional geometry.

See `docs/GDD.md`, `docs/ARCHITECTURE.md`, `docs/ROADMAP.md`, `docs/CAMPUS_REFERENCE.md`, `prompts/`.

## Art production and repository validation

The [style guide](docs/art/STYLE_GUIDE.md) defines the proposed 3/4-view pixel-art
baseline and shared palette. Follow the [asset pipeline](docs/art/ASSET_PIPELINE.md)
from reference through review and integration. Existing scenes and placeholder
atlases retain their paths. The initial [UIT gate manifest](docs/art/manifests/uit_gate.json)
is planned only: no gate art or verified gate geometry is included.

Python 3.11+ is required only for development checks (use `python3` on macOS if needed):

```sh
python -m pip install -r tools/requirements-dev.txt
python tools/validate_repo.py
python -m unittest discover -s tests -v
```

The checks run offline after dependencies are installed. GitHub Actions runs
repository/asset validation alongside the existing Godot import/smoke workflow.
See the [repository audit and directory tree](docs/REPOSITORY_SETUP.md) for folder
ownership, preserved conventions and unresolved review items. Agent Sprite Forge
skills are used when installed and appropriate; no generation service is required
to open, play or validate the game.

## Export
Web export templates must match the installed Godot version. Create a `Web` export preset in the editor after first validation. Use Compatibility renderer and test in a desktop browser served over HTTP(S), not by double-clicking `index.html`.
