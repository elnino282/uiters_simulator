<p align="center">
  <img src="./image.png" alt="UIT pixel-art emblem" width="280">
</p>

<h1 align="center">UITers Simulator</h1>

<p align="center">
  An online university-life game inspired by the UIT campus.<br>
  Godot 4.7.2 · GDScript · top-down pixel art
</p>

## Overview

UIT students sign in with their UIT Google account, meet in rooms on a pixel-art campus built from a 3D layout of
UIT, chat and play minigames together: basketball (shootout and 1v1 versus), head football, badminton, piano and a
classroom quiz. It runs in desktop and mobile browsers (touch controls included) against a Godot dedicated server.

Play it at **<https://uiters.vinci-048.tech>**. Sign-in is limited to the Google OAuth test users for now.

> **Accuracy.** Building names and the relative layout come from documented references. Scale, footprints,
> entrances, access and boundaries are provisional. Do not use the game as a campus navigation guide.

Current state, roadmap and open items: [docs/PROJECT_STATUS.md](docs/PROJECT_STATUS.md) (Vietnamese).

## Run it locally

| Requirement | Purpose |
| --- | --- |
| Godot Standard **4.7.2** (Compatibility renderer) | Run and edit the game, run the server |
| Python **3.11+** | Repository checks and tooling (`pip install -r tools/requirements-dev.txt`) |

Import `game/project.godot` in the Godot Project Manager and press **F5**, or run `godot --path game`. The client
needs a game server: [docs/NETWORK_DEV.md](docs/NETWORK_DEV.md) shows how to start one and several clients on one
machine. Deployment to the VPS: [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md).

## Checks

From the repository root (CI runs the same lists):

```sh
python tools/validate_repo.py
python tools/build_uit_campus.py --check
python tools/art/build_asset_index.py --check
python -m unittest discover -s tests -v
python tools/run_godot_suites.py --godot <path to Godot 4.7.2>
```

`run_godot_suites.py` runs every check in `game/tests/suites.txt`: the import, a smoke run, the Web export check, all
GDScript suites and the builder freshness checks. See [docs/TESTING_STRATEGY.md](docs/TESTING_STRATEGY.md).

## Repository layout

```text
game/          Godot project: scenes, scripts, data, runtime assets, GDScript tests
data/campus/   Researched campus layout data (feeds docs/campus/UIT_BLUEPRINT.png)
deploy/        Build and VPS deployment scripts
docs/          Design, architecture, references and playtest guides (index: docs/README.md)
tools/         Layout, asset, validation and test-runner utilities
tests/         Python repository and data checks
assets/        Art review deliverables outside the runtime project
```

## Contributing

Read [AGENTS.md](AGENTS.md) first: the workflow, architecture rules, protected generated files and the testing
requirements. Art follows [docs/art/STYLE_GUIDE.md](docs/art/STYLE_GUIDE.md) and
[docs/art/ASSET_PIPELINE.md](docs/art/ASSET_PIPELINE.md). Open a pull request; never push to `main`.
