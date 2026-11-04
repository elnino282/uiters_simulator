# Repository setup audit — 2026-11-04

> **Archived (repository cleanup, 2026-11-05).** Historical record kept for provenance. Paths, scenes, tests and results it describes may no longer exist: the legacy schematic campus (`main_legacy.tscn`, `CampusWorld`, `uit_entrance.tscn`, `ModularFence`) was removed and is recoverable from commit `7087b09`. Current docs: [docs/README.md](../README.md).

## Existing conventions and preservation

The checkout already contains Day 2 player animation and a Day 3 campus blockout,
including uncommitted scenes, scripts, SVG atlases, `.tres` data, tests and docs.
Those changes are prior work, not additions from this setup. No runtime scene,
script, asset, project setting, UID or import sidecar was moved or rewritten.

Existing conventions retained: snake_case paths grouped by domain, typed
GDScript, thin main composition, separate player presentation, world resources
under `game/data`, GDScript regressions under `game/tests`, tracked `.uid` and
`.import` sidecars, ignored `.godot` cache, Compatibility renderer, integer
640×360 viewport, nearest filtering, 16px grid, and Godot 4.7.2 pin.
The existing `.github/workflows/validate.yml` still owns Godot import/smoke.

No relevant issue file was supplied; this setup follows the explicit task.
No game feature, asset generation, new runtime dependency, API, plugin install,
export preset or campus placement is introduced. Python development dependencies
are Pillow and jsonschema. A separate assets workflow avoids changing the
existing Godot workflow. Existing placeholder SVGs are explicitly grandfathered;
new production art uses registered PNG files.

## Final directory tree

Grouped tree; existing per-building, location and UID/import files are collapsed.
Empty Godot editor template directories remain untouched and are omitted here.

```text
uiter_simulator/
├── .github/workflows/
│   ├── validate.yml                 existing Godot checks
│   └── assets.yml                   Python structure/asset checks
├── .gitignore
├── .gitattributes
├── AGENTS.md
├── README.md
├── docs/
│   ├── GDD.md, ARCHITECTURE.md, ROADMAP.md
│   ├── ART_STYLE_GUIDE.md           original notes, links to production guide
│   ├── CAMPUS_REFERENCE.md
│   ├── DAY2_PLAYTEST.md, DAY3_PLAYTEST.md
│   ├── REPOSITORY_SETUP.md
│   └── art/
│       ├── STYLE_GUIDE.md
│       ├── ASSET_PIPELINE.md
│       ├── asset_manifest.schema.json
│       └── manifests/uit_gate.json
├── game/
│   ├── project.godot
│   ├── references/                  non-runtime, authorized references
│   │   ├── .gdignore
│   │   └── README.md
│   ├── art_source/                  non-runtime, concepts/editable masters
│   │   ├── .gdignore
│   │   └── README.md
│   ├── assets/
│   │   ├── player/                  existing SVG and SpriteFrames resource
│   │   └── world/                   existing SVG and TileSet resource
│   ├── data/{locations,world}/
│   ├── scenes/{main,player,ui,world}/
│   ├── scripts/{data,player,world}/
│   └── tests/                       player_day2_test, campus_day3_test
├── prompts/                         existing task prompts
├── scripts/                         existing root directory; no runtime moves
├── tools/
│   ├── .gitkeep                     retained
│   ├── requirements-dev.txt
│   └── validate_repo.py
└── tests/
    └── test_validate_repo.py
```

Add subdirectories when actual content requires them, rather than scaffolding
every future system. Do not store runtime scripts in the existing root `scripts/`.
Do not move UIDs/import sidecars independently of their resources.

## Validation and remaining review

Commands are in `README.md` and `art/ASSET_PIPELINE.md`. Python tests create only
temporary test images, not committed game assets. Schema checks are offline with
local references. The validator enforces exact path case on Windows as well as
case-sensitive filesystems, repository containment, required import-ignore
markers, dependency IDs/cycles, naming, PNG dimensions/alpha, declared frame
grids, file existence and registration of runtime images. It does not parse
every Godot resource link; Godot import and regressions own those checks.

Review limits: SVG transparency requires rendering and is not asserted; palette,
visual quality and licensing are human checks. Godot CI depends on availability
of the already-configured 4.7.2 release download. The asset job does not install
Godot. CI execution itself, macOS behavior and Web export require their respective
environments. The current checkout has no Web export preset. No new approved
gate art exists; its rights and campus geometry remain unknown. Next art task:
collect authorized gate references, review target dimensions/palette, then request
a concept through an available installed workflow.

## Files added or extended by this setup

Added: `.github/workflows/assets.yml`, this audit, `docs/art/STYLE_GUIDE.md`,
`docs/art/ASSET_PIPELINE.md`, `docs/art/asset_manifest.schema.json`,
`docs/art/manifests/uit_gate.json`, `game/references/.gdignore`,
`game/references/README.md`, `game/art_source/.gdignore`,
`game/art_source/README.md`, `tools/requirements-dev.txt`,
`tools/validate_repo.py`, `tests/test_validate_repo.py`.

Extended: `.gitignore`, `AGENTS.md`, `README.md`, `docs/ART_STYLE_GUIDE.md`,
`docs/CAMPUS_REFERENCE.md`. Existing text was retained. Other dirty/untracked
files shown by Git were already present before this task.

## Local verification results

- `python tools/validate_repo.py`: passed.
- `python -m unittest discover -s tests -v`: 16 tests passed, including malformed
  images, missing alpha/files/dependencies, path case/escape, dependency cycles,
  duplicate registration, approval requirements and invalid frame grids.
- Godot 4.7.2 headless editor import: exit 0, clean after redirecting application
  data to the ignored `game/.godot/validation_user` directory. The initial run
  returned 0 but logged sandbox errors accessing the normal Roaming directory.
- Godot headless smoke (`--quit-after 60`): exit 0.
- Day 2 regression: exit 0, 78 checks passed.
- Day 3 regression: exit 1, 171 of 302 checks failed. The current main scene
  places CampusWorld at `(139, -121)` while the test expects an origin-aligned
  world and probes fixed world coordinates. Failures include world bounds,
  perimeter collision, camera and entrance-anchor assertions. This setup did
  not change the scene or test; reconcile their coordinate assumptions in a
  separate gameplay change. Do not treat the current checkout as fully green.
- `git diff --check`: passed (Git reports normal LF/CRLF conversion warnings).

Tests used the installed Python 3.14 and existing Pillow/jsonschema packages;
CI specifies Python 3.11. No network installation was needed locally. The first
Python test run hit sandbox restrictions in the OS temp directory; fixtures now
use automatically cleaned, ignored directories under `tests/` instead.

To reproduce Godot checks in this Windows sandbox, set process-local environment
variables before using the commands in `README.md` (normal environments do not
need this):

```powershell
$env:APPDATA = Join-Path (Get-Location) 'game/.godot/validation_user'
$env:LOCALAPPDATA = $env:APPDATA
New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
```

The local executable was
`C:\Users\Admin\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`.
