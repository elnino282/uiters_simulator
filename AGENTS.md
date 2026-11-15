# University Pixel Life: Agent Instructions

## Project context
A browser-first, top-down pixel-art university-life simulation inspired by the
UIT campus. Prioritize a playable vertical slice over breadth. Current state,
test baseline and next tasks: `docs/PROJECT_STATUS.md`.

## Fixed stack
- Godot 4.7.2 Standard; GDScript; Compatibility renderer. Do not upgrade Godot without approval.
- Windows and macOS development; desktop Web export target.
- 640x360 base viewport, 16x16 tile grid, nearest-neighbor texture filtering.
- Repo root contains `game/project.godot`. Use placeholder art until licensed art is ready.

## Mandatory workflow (every substantial task)
READ → ANALYZE → PLAN → IMPLEMENT → VERIFY → REVIEW → DOCUMENT.
1. **Read before editing:** this file, `docs/PROJECT_STATUS.md`, `docs/GDD.md`,
   `docs/ARCHITECTURE.md`, the relevant proposal/decision
   (`docs/DESIGN_RATIONALE.md`, `docs/PATTERN_DECISIONS.md`), the issue, and
   every file you will change.
2. Identify affected files, acceptance criteria and regression risks before coding.
   State a plan for architectural changes. Work on one small, verifiable feature at a time.
3. After implementing: run the relevant checks, review `git diff`, verify the
   acceptance criteria, report the actual results, and update the docs.

## Architectural principles
- Keep rendering, simulation, data and UI separate. Simulation state never lives only in visual nodes.
- Composition over inheritance: small reusable scenes and component nodes; single responsibility.
- Communicate through typed signals. Wire systems in the scene file or the composition root,
  never via `get_node("/root/...")` or group lookups.
- Inject dependencies (`@export` references, `configure()`/`bind()`). No new autoload
  without an accepted decision (currently deferred: PD-009).
- Data-driven content as typed `Resource`s with stable IDs (`npc_*`, `quest_*`, `loc_*`).
  Definitions are read-only at runtime.
- Gameplay code never addresses builder-generated node paths. Use the world facade.
- Prefer small PRs; document changed assumptions.

## Pattern selection rules
Apply a GoF pattern only when all of these hold: there is a concrete problem in this repo,
it improves maintainability or extensibility, it is simpler than the alternatives over the
project lifetime, Godot does not already provide it, its behaviour can be verified, and
existing code and assets stay safe. No empty interfaces, speculative frameworks or unused
abstractions. Implement only decisions marked `Accepted` in `docs/PATTERN_DECISIONS.md`.
Rationale: `docs/DESIGN_RATIONALE.md`.

## Coding conventions
- Typed GDScript (`var x: T`, typed signals and returns). `class_name` for reusable types.
- Tabs for indentation in new files (Godot default). Do not reformat existing files unasked.
- Files and IDs in `snake_case`. Paths follow `game/{scenes,scripts,data}/<domain>/`.
- New gameplay/UI keys are `InputMap` actions, not `physical_keycode` literals. Campus inspection
  debug keys go through `CampusDebugKeys` (`scripts/campus/campus_debug_keys.gd`).
- No paid APIs, secrets, network dependencies or plugins without permission. Never put
  model API keys in client code, the HTML5 export or version control.

## Protection of existing work
- Preserve existing working scenes, scripts, assets and uncommitted work. Do not overwrite
  unrelated files or delete user assets. Never push to `main` (open a PR); do not deploy without approval.
- Do not hand-edit generated files; rebuild them with their tool and do not save generated scenes
  from the editor:
  - `game/scenes/campus/{CampusPixelArt,GatePixelArtDemo,Campus2DPrototype}.tscn` (their `scripts/campus/*_cli.gd`);
  - `game/scenes/campus/CampusGroundV02.tscn` (`scripts/campus/campus_ground_v02_cli.gd`, PD-031);
  - `docs/campus/UIT_LANDMARKS.json`, `docs/campus/UIT_BLUEPRINT.png` (`python tools/build_uit_campus.py`);
  - `docs/art/ASSET_MANIFEST.json` (`python tools/art/build_asset_index.py`);
  - `game/assets/tiles/uit_campus_tileset_v01.tres`, `game/data/campus_3d/building_sprites.json` and the
    Phase 03 PNGs in `game/assets/{tiles,campus/gate_demo,campus/buildings}` (`python tools/art/render_phase03_art.py`).
- Never add gameplay nodes to the generated campus scene. Gameplay systems and the gameplay HUD go in
  the persistent shell `scenes/main/game.tscn`; level-specific nodes (locations, NPCs, doors) go in
  hand-owned level scenes (campus: the inherited `scenes/main/main.tscn`) (PD-018). A level exposes what the shell
  needs through its `LevelFacade` child; the shell binds to it when `LevelHost` loads the level.
- Do not change the campus layout, extend the 3D-to-2D conversion, import external
  campus maps, or replace approved pixel art. No Three.js or React Three Fiber.
- Headless import can rewrite `*.import` files. Do not commit that churn unless intended.
- No unverified campus claims or invented building data. Flag unknowns in
  `docs/CAMPUS_REFERENCE.md`. Do not add real-campus labels before verification.

## Art and Agent Sprite Forge
- Read `docs/art/STYLE_GUIDE.md` and `docs/art/ASSET_PIPELINE.md` before art work.
- Do not generate new placeholder art unless the user explicitly requests it. Repository
  setup alone never authorizes generation. Use the installed Agent Sprite Forge skills
  (`generate2dsprite`, `generate2dmap`, `video2dsprite`, routed via `generate2dmedia`) after
  reading their `SKILL.md`. Use `codeart2d` only when code-drawn art is requested. If a skill is
  unavailable, report it. Never install tools silently or substitute a paid image API.
- References and production sources only in `game/references/` and `game/art_source/`
  (`.gdignore`). Runtime exports go in `game/assets/`. Register images in
  `docs/art/manifests/` before integration. Record provenance, rights and review.
  A concept is not an approved sprite.

## Testing requirements
Run from the repository root (use the full Godot path if `godot` is not on PATH):
- Python (CI `assets.yml`): `python tools/validate_repo.py`, `python tools/build_uit_campus.py --check`,
  `python tools/art/build_asset_index.py --check`, `python -m unittest discover -s tests -v`
- `godot --headless --path game --editor --quit` (import and parse; always)
- `godot --headless --path game --quit-after 60` (smoke)
- Every suite listed in `.github/workflows/validate.yml`, with the exact flags used there
  (`godot --headless --path game [--fixed-fps 60] --script res://tests/<suite>.gd`)
- Builder freshness: `res://scripts/campus/campus_reimport_cli.gd -- --dry-run` and
  `res://scripts/campus/{gate_demo_cli,campus_pixel_cli}.gd -- --check`
New logic needs a GDScript test (see `docs/TESTING_STRATEGY.md`), added to CI in the same PR.
Never claim a test passed unless you ran it. Name the checks you did not run.

## Definition of Done
- Acceptance criteria are met, and existing behaviour is preserved.
- The import/parse command exits successfully. The relevant suites were run and their results reported accurately.
- A person can follow the manual playtest instructions.
- Docs are updated when public behaviour, architecture or a pattern decision changes.
- Report: summary, files changed, tests performed, untested items, risks, next task.

## Agent skills
Project skills live in `.claude/skills/<name>/SKILL.md`: `godot-architecture`,
`gameplay-feature`, `npc-development`, `pixel-art-integration`, `godot-testing`.
Other agents (for example Codex) should read the matching `SKILL.md` as a checklist.
