# University Pixel Life: Agent Instructions

## Project context
An online, browser-first, top-down pixel-art university-life game inspired by the UIT campus: players sign in
with a UIT Google account, meet in rooms, chat and play minigames. Current state, roadmap, test baseline and open
items: `docs/PROJECT_STATUS.md`. Index of all docs: `docs/README.md`.

## Fixed stack
- Godot 4.7.2 Standard; GDScript; Compatibility renderer. Do not upgrade Godot without approval.
- Windows and macOS development; Web export (desktop and mobile browsers) and a Linux dedicated server.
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
  without an accepted decision (PD-018 replaced the autoload plan of PD-009).
- Data-driven content as typed `Resource`s with stable IDs (`npc_*`, `quest_*`, `loc_*`).
  Definitions are read-only at runtime.
- Gameplay code never addresses builder-generated node paths. Use the world facade.
- Prefer small PRs; document changed assumptions.

## Pattern selection rules
Apply a GoF pattern only when all of these hold: there is a concrete problem in this repo,
it improves maintainability or extensibility, it is simpler than the alternatives over the
project lifetime, Godot does not already provide it, its behaviour can be verified, and
existing code and assets stay safe. No empty interfaces, speculative frameworks or unused
abstractions. Implement only decisions marked `Accepted` in `docs/PATTERN_DECISIONS.md`; propose new ones as
`Proposed` entries instead of implementing them. Rationale: `docs/DESIGN_RATIONALE.md`.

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
  unrelated files or delete user assets. Commit or push only when asked. Never push to `main` (open a PR); do not
  deploy without approval (`deploy/deploy.sh` updates the public site).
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
Run from the repository root. If `godot` is not on PATH, ask for or locate the Godot 4.7.2 editor binary (on Windows
the `_console.exe` variant, so headless output is captured); never download another version.
- Python (CI `assets.yml`): `python tools/validate_repo.py`, `python tools/build_uit_campus.py --check`,
  `python tools/art/build_asset_index.py --check`, `python -m unittest discover -s tests -v`
- Godot (CI `validate.yml`): `python tools/run_godot_suites.py --godot <Godot 4.7.2>` runs every check of
  `game/tests/suites.txt` in order: the import (`--editor --quit`), the smoke run (`--quit-after 60`), the Web export
  check, every suite with its flags and the builder freshness checks. It fails a check on a non-zero exit, a
  `SCRIPT ERROR` or a suite without its summary line. `--only <name>` runs a few; `--list` shows them.
New logic needs a GDScript test (see `docs/TESTING_STRATEGY.md`), added to `game/tests/suites.txt` in the same PR.
Never claim a test passed unless you ran it. Name the checks you did not run.

## Definition of Done
- Acceptance criteria are met, and existing behaviour is preserved.
- The import/parse command exits successfully. The relevant suites were run and their results reported accurately.
- A person can follow the manual playtest instructions.
- Docs are updated when public behaviour, architecture or a pattern decision changes.
- Report: summary, files changed, tests performed, untested items, risks, next task.

## Documentation rules
- One fact lives in one place. `docs/README.md` lists every doc and what it is for.
- `docs/PROJECT_STATUS.md` holds the current state only: one short paragraph per area, the roadmap (the only one in
  the repo), the latest test baseline, known issues, risks and open items. No dated entries, no branch names.
- `docs/ARCHITECTURE.md` describes the running system by area and is edited in place when the code changes.
- Feature docs (`BASKETBALL.md`, `CLASSROOM.md`, …) hold the current spec. When a design changes, edit it in place;
  do not stack "round N" or rework sections. Code cites some section numbers (`CLASSROOM.md` §2, `PROGRESSION.md` §2.x
  and others): keep those numbers stable or update the comments in the same PR.
- Changelogs and test-run results go in the PR description and the git log, not in docs. History is not kept in the
  tree; cite an old document with a GitHub permalink to a commit.
- Language follows the reader: owner-facing docs (`GDD.md`, `PROJECT_STATUS.md`, feature specs, `PLAYTEST.md`,
  `art/UI_STYLE.md`) are in Vietnamese; engineering docs for agents (this file, `ARCHITECTURE.md`, `PATTERN_DECISIONS.md`, `DESIGN_RATIONALE.md`,
  `TESTING_STRATEGY.md`, `NETWORK_DEV.md`, `DEPLOYMENT.md`, art and campus docs) are in English. Do not mix within a file.

## Agent skills
Project skills live in `.claude/skills/<name>/SKILL.md`: `godot-architecture`,
`gameplay-feature`, `npc-development`, `pixel-art-integration`, `godot-testing`.
Other agents (for example Codex) should read the matching `SKILL.md` as a checklist.
