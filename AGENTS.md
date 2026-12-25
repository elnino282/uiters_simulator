# University Pixel Life: Agent Instructions

## Project context
An online, browser-first, top-down pixel-art university-life game inspired by the UIT campus: players sign in
with a Google account, meet in rooms, chat and play minigames. Current state, roadmap, test baseline and open
items: `docs/PROJECT_STATUS.md`. Index of all docs: `docs/README.md`.

## Fixed stack
- Godot 4.7.2 Standard; GDScript; Compatibility renderer. Do not upgrade Godot without approval.
- Windows and macOS development; Web export (desktop and mobile browsers) and a Linux dedicated server.
- 640x360 base viewport, 16x16 tile grid, nearest-neighbor texture filtering.
- Repo root contains `game/project.godot`. Use placeholder art until licensed art is ready.

## How to work
1. **Read what the task needs.** Always: `docs/PROJECT_STATUS.md` and every file you will change. Then, by task:

   | Task | Read |
   |---|---|
   | Gameplay, minigame, progression | The feature spec (`docs/BASKETBALL.md`, `PROGRESSION.md`, `CLASSROOM.md`, …), its `docs/GDD.md` section, its area in `docs/ARCHITECTURE.md` |
   | UI, HUD, screens | `docs/art/UI_STYLE.md`, the UI area of `docs/ARCHITECTURE.md` |
   | Art, campus | `docs/art/STYLE_GUIDE.md`, `docs/art/ASSET_PIPELINE.md`, `docs/CAMPUS_REFERENCE.md`, `docs/campus/` |
   | Multiplayer, server, RPC, database | `docs/NETWORK_DEV.md`, the network area of `docs/ARCHITECTURE.md`, PD-082 (protocol version) |
   | Deploy, VPS | `docs/DEPLOYMENT.md` |
   | New system, autoload, pattern or scene structure | `docs/DESIGN_RATIONALE.md`, `docs/PATTERN_DECISIONS.md` |
   | Documentation only | `docs/README.md` and the documentation rules below |

2. **Keep the change small.** Write the acceptance criteria and how you will verify them before coding. Do the
   smallest change that meets them, one verifiable feature at a time: no speculative features, options or
   abstractions. Touch only what the task needs and match the existing style. Mention unrelated dead code instead of
   deleting it; remove only what your own change left unused.
3. **Decide or ask.** Check the repo before asking. Go ahead on small, reversible assumptions and state them in the
   report. Ask first when a change would alter player-facing behaviour beyond the request, the architecture (a new
   system, autoload or pattern: write a `Proposed` entry in `docs/PATTERN_DECISIONS.md`), persistent data or the
   protocol (database schema, `NetProtocol.VERSION`, saved IDs), or anything in production (deploy, VPS, OAuth).
4. **Finish.** Run the checks for the change's scope (below), review `git diff`, verify the acceptance criteria,
   update the docs and report the actual results.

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
  - `game/data/campus/campus_map_shapes.tres` (`scripts/campus/campus_map_cli.gd`, PERF-06);
  - `docs/campus/UIT_LANDMARKS.json`, `docs/campus/UIT_BLUEPRINT.png` (`python tools/build_uit_campus.py`);
  - `docs/art/ASSET_MANIFEST.json` (`python tools/art/build_asset_index.py`);
  - `game/assets/tiles/uit_campus_tileset_v01.tres`, `game/data/campus_3d/building_sprites.json` and the
    Phase 03 PNGs in `game/assets/{tiles,campus/gate_demo,campus/buildings}` (`python tools/art/render_phase03_art.py`).
  - the Tòa C floor kit `game/assets/interiors/toa_c/{toa_c_*,prop_toa_c_*}_v01.png`
    (`python game/art_source/toa_c_interior_v01/make_toa_c_kit.py`).
  - the Tòa B floor kit `game/assets/interiors/toa_b/{toa_b_*,prop_toa_b_*}_v0*.png`
    (`python game/art_source/toa_b_interior_v01/make_toa_b_kit.py`).
  - the Tòa A floor kit `game/assets/interiors/toa_a/{toa_a_*,prop_toa_a_*}_v01.png`
    (`python game/art_source/toa_a_interior_v01/make_toa_a_kit.py`).
  - the paperdoll sheets, hair icons and avatar catalog: `game/assets/characters/char_paperdoll_v04/`,
    `game/assets/ui/wardrobe/icons_v04/`, `game/data/avatar/avatar_catalog.tres`
    (`python game/art_source/char_paperdoll_v04/make_paperdoll_v04.py`).
  - the brand logo tiles `game/assets/ui/brand/ui_brand_*_v01.png`
    (`python game/art_source/brand_logos_v01/make_brand_tiles.py`).
  - the table-tennis room art `game/assets/minigames/pingpong/pp_*_v01.png`
    (`python game/art_source/pingpong_room_v01/make_pingpong_room.py`).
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
- These rules take priority over the Forge skills' own route order. A configured API key is not permission: ask before
  a call to a paid API. When no permitted route exists, report it instead of switching to `codeart2d`.
- References and production sources only in `game/references/` and `game/art_source/`
  (`.gdignore`). Runtime exports go in `game/assets/`. Register images in
  `docs/art/manifests/` before integration. Record provenance, rights and review.
  A concept is not an approved sprite.

## Testing requirements
Run from the repository root. If `godot` is not on PATH, ask for or locate the Godot 4.7.2 editor binary (on Windows
the `_console.exe` variant, so headless output is captured); never download another version.
- **One command** for all of them: `python tools/test.py` runs what the branch changes, `--list` shows it, `doctor` says what
  the machine lacks; layers by name (`godot`, `net`, `e2e`, …) and the report in `test-results/`: `docs/TESTING_STRATEGY.md`.
- **Python** (CI `python-tests`): `tools/run_python_checks.sh` is the authoritative list: `python tools/validate_repo.py`, the
  generators' `--check` and every `tests/test_*.py`, several at a time.
- **Node** (CI `python-tests`, the Discord tools): `cd tools/discord && npm test`. Without `npm ci` there, the 4 tests of the real
  REST client are skipped; CI installs it.
- **Godot** (CI `godot-tests`): `python tools/run_godot_suites.py --godot <Godot 4.7.2>` runs every check of
  `game/tests/suites.txt` in order: the import (`--editor --quit`), the smoke run, the Web export check, every suite
  and the builder freshness checks. It fails a check on a non-zero exit, a `SCRIPT ERROR`, a suite without its summary
  line or with fewer checks than `game/tests/suite_counts.json`. `--only <text>` keeps the import plus the checks whose label or arguments contain the text; `--list`
  prints the selection without running it.
- **Everything** (only when the user asks): `python tools/test.py all`. `tools/ci_local.sh` runs only the Python and Godot checks of
  CI, on the pushed commit merged with `main`, and posts the results to GitHub; `--no-status` posts nothing.

Run only the checks of what the change adds or alters. CI runs everything on the pull request before it can merge:
- **Markdown only:** check the content against the code, that relative links resolve, and `git diff --check`. CI
  skips the Godot checks for a pull request that changes only `docs/` and `*.md`, but `python-tests` still runs (it
  validates the manifests under `docs/`): run `python tools/validate_repo.py` when `docs/art/` or `docs/campus/` changes.
- **A game change:** the import and the suites of the new or changed functions. Run `--only <text> --list` first and
  confirm it lists the suites you mean (a filter that matches nothing is an error). Add the Python checks of the touched tools or data.
- **A broad change** (the shell, the network protocol, the shared theme, several systems): the same, one `--only` run
  for each area it affects.
- Do not run a check again after it passed unless the code it covers has changed since. Run the full Godot suite or all
  Python checks locally only when the user asks. If CI fails, fix it and run the failing check only.

New logic needs a GDScript test (see `docs/TESTING_STRATEGY.md`), added to `game/tests/suites.txt` in the same PR.
A game bug you do not fix gets a `known_bug()` test and an entry in `tests/known_bugs.json`; never weaken the assertion.
Never claim a test passed unless you ran it. Report exactly which checks ran, with their summary lines, and name the
ones that did not.

## Definition of Done
- Acceptance criteria are met, and existing behaviour is preserved.
- The checks for the change's scope ran and their results are reported accurately.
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
- Pull request titles and descriptions are in English (owner's request). Player-facing Vietnamese text quoted from
  the game stays as it is.

## Agent skills
Project skills live in `.claude/skills/<name>/SKILL.md`: `godot-architecture`,
`gameplay-feature`, `npc-development`, `pixel-art-integration`, `godot-testing`, `verify`.
Other agents (for example Codex) should read the matching `SKILL.md` as a checklist.
