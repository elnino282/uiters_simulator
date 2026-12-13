# Testing and validation strategy

Status: **accepted; layers 1–6 and 8–11 in use.** Layer 7 (local save/load) was dropped with the single-player game;
account data is tested on the server side. The latest baseline is in [PROJECT_STATUS.md](PROJECT_STATUS.md); results of
each run go in the PR. Never report a check as passing unless it was run.

## Existing infrastructure

| Layer | What exists | Where | In CI |
|---|---|---|---|
| Repository/asset validation | Schema, manifests, paths, PNG rules | `tools/validate_repo.py`, `tests/test_validate_repo.py` | CircleCI `assets` |
| Generated data freshness | Canonical layout and asset index `--check` | `tools/build_uit_campus.py`, `tools/art/build_asset_index.py` | CircleCI `assets` |
| Python unit tests | Layout, 3D data, phase 03 art | `tests/*.py` (`unittest`) | CircleCI `assets` |
| Discord tools | `setup.mjs` and `patch_note.mjs` against an in-memory server (`node:test`, no npm package) | `tools/discord/test/*.test.mjs` | CircleCI `assets` |
| Headless import/parse | `--editor --quit` | AGENTS.md command | CircleCI `headless` |
| Headless smoke | `--quit-after 60` on `run/main_scene` (the boot splash `scenes/boot/splash.tscn`; `scene_load_test` loads `main.tscn`) | AGENTS.md command | CircleCI `headless` |
| GDScript regression | Custom `extends SceneTree` scripts. New suites extend `SceneTreeTest` (`game/tests/support/scene_tree_test.gd`). | `game/tests/*.gd`, listed in `game/tests/suites.txt` (`run_godot_suites.py --list` counts them) | All, through `tools/run_godot_suites.py`, plus the builder freshness checks |
| Generated scene freshness | Builders `--check` / `--dry-run` | `scripts/campus/*_cli.gd` | CircleCI `headless` |
| Visual capture | Screenshot tools (need a window). `capture_ui_gallery.gd` renders the UI gallery (below). | `game/tests/tools/capture_*.gd` | No |
| Web export | `game/export_presets.cfg` (`Web`, `Web Hosted` and `Linux Server` presets). Templates are installed on the dev machine. `deploy/deploy.sh` exports both hosted builds and its health check covers page, `VERSION` and the `/ws` upgrade ([DEPLOYMENT.md](DEPLOYMENT.md)). CI exports the "Web Hosted" and "Linux Server" packs (no templates needed) and `export_overrides_check.gd` compares every scene instanced from each pack, and every data resource (`res://data/**/*.tres`), with the source: a property the export drops or changes fails the step. Known harmless differences are listed in its `ACCEPTED`. | `game/tests/export_overrides_check.gd` | CircleCI `headless` (pack only) |

**Strengths:** deterministic, dependency-free, pinned Godot download in CI,
real physics walk tests, idempotent builder checks.

**Gaps:**
- Some suites (`player_day2`, `fence_row`, `campus_2d_prototype`, `gate_pixel_art_demo`, `campus_pixel_art`,
  `football_ai`, `football_balance`) still `extends SceneTree` with their own check boilerplate instead of
  `SceneTreeTest` (PD-005: migrate when touched).
- The Web build itself (boot, browser, input, touch) is verified by hand only; CI only checks that the exported pack
  keeps every scene's properties. Real-phone checks are listed in [PLAYTEST.md](PLAYTEST.md).
- Visual checks are manual only.

**Windows line endings.** With `core.autocrlf=true`, text files check out as CRLF. Two byte-for-byte
Python checks (`build_uit_campus.py --check` and `test_campus_layout`) then fail locally on
`docs/campus/UIT_LANDMARKS.json`, although the committed (LF) file is current; CI on Linux is
unaffected. Headless import also rewrites `*.import` files with LF, which shows as line-ending-only
churn in `git status`; do not commit it. To reproduce CI locally, export the index with LF endings
(`git -c core.autocrlf=false -c core.eol=lf checkout-index -a -f --prefix=<dir>/`) and run the Python
checks there.

## CI pipeline

- **Required checks** (ruleset `protect-main`): `ci/circleci: assets` (the Python checks) and `ci/circleci: headless` (the
  Godot checks), from `.circleci/config.yml`. A branch older than that file gets no checks until `main` is merged into it.
- **Godot checks**: `tools/run_godot_suites.py --jobs 2` runs `game/tests/suites.txt` in one job. The import, the builder checks and the export run alone; then two
  suites at a time, the longest first, each worker with its own `user://`. A suite must not need the machine to itself.
  Every check runs even after one fails.
- **Skipped repeats** (`tools/ci_scope.py`, decided on merge commits only; any doubt runs the check): `headless` passes
  at once when only documentation (`docs/`, `*.md`) changed, as no Godot check reads those files. Files that
  already passed a check, on `main` or not, are not checked again.
- **`--only` filters by substring** of each check's label and arguments and always keeps the import. A filter that
  matches nothing runs only the import and passes, so check the selection with `--only <text> --list` first.
- **Release build** (`build.yml`): every `v*` tag (or a manual run) builds the release with `deploy/build.sh`
  (the 4.7.2 Web and Linux templates, cached) and keeps it as the artifact `uiters-<version>` for 3 days. It
  deploys nothing ([DEPLOYMENT.md](DEPLOYMENT.md)).
- The Godot editor and the export templates are cached by version (`actions/cache`).
- **CircleCI** (free plan: 30,000 credits a month, about 120 for each full run): `tools/circleci_prepare.sh` tests a pull request merged with `main`, and a cache keyed by the hash of all files skips
  content that already passed. `headless` runs through CircleCI's `testsuite` command (`.circleci/test-suites.yml`), so the
  Tests tab lists every check and "rerun failed tests" runs only those. It holds no
  secrets and deploys nothing.
- **GitHub Actions `ci.yml`** (moving off CircleCI; both run until `ci` is green and required): on every pull request
  and push to `main`, on standard `ubuntu-latest` runners. `lint` runs first (actionlint, with the runner's shellcheck
  on every `run:` script) and stops the run early; it also decides what the change touches. Then `python-tests`
  (CircleCI `assets`) and `godot-tests` in 3 matrix shards (`run_godot_suites.py --shard k/3 --jobs 2`, balanced by the
  seconds of `suites.txt`, which are measured on Actions), then `web-export`: `deploy/build.sh`, kept as the artifact
  `release` for 3 days. On a pull request a change to documentation only (`docs/`, `*.md`; the rule of `tools/ci_scope.py`) skips
  `godot-tests` and `web-export`, and `web-export` runs only when the build can change (`game/`, `deploy/build.sh`,
  `deploy/version_web.sh`, `deploy/remote/`, `ci.yml`, `.github/actions/`); on `main` everything runs. The job `ci` fails
  unless every job passed or was skipped on purpose; it is the check to require. The editor zip and the two release
  templates come from `actions/cache` (`.github/actions/setup-godot`, keyed by the Godot release) and are checked
  against pinned hashes on every run; pip is cached by `setup-python`, keyed by `tools/requirements-dev.txt`. One run
  per branch (a newer push cancels the older). No secrets. Every third-party action is pinned by commit SHA (Dependabot
  moves the pins weekly) and every job has its own minimal `permissions`.
- **GitHub Actions `deploy.yml`**: a green `ci.yml` run on `main` offers its `release` to the `production` environment
  (manual approval) ([DEPLOYMENT.md](DEPLOYMENT.md)).
- **GitHub Actions** (`validate.yml`, `assets.yml`): the same checks, started by hand from the Actions tab only, as a spare.
- **On the owner's Mac** (`tools/ci_local.sh`, by hand): the same checks on a pushed commit merged with `main`, in a
  temporary worktree, reported as the statuses `mac/assets` and `mac/headless`. The Mac can reach production, so it is
  never a CI runner, and the script refuses a branch with commits it cannot tie to the owner unless told `--trust`: a
  commit counts as the owner's when it has the owner's address and is either signed by the owner or was made on this
  machine (a `commit` entry in a local reflog), since an author address alone can be faked. The tested tree's scripts
  run without the SSH agent, GitHub tokens or the `gh` sign-in. It does not see
  faults that only Linux has.

## UI gallery

`game/scenes/tests/ui_gallery.tscn` shows every UI sample at once on a 1920x1440 page of 640x360 screens, because the
real scenes keep their in-game size. It hosts four preview scenes from `scenes/tests/gallery/` plus its own widget
samples:

| Row or part | Content |
|---|---|
| 1 | `screens_preview.tscn`: title screen, pause menu, journal |
| 2 | `dialogue_preview.tscn`: short line, three-line page, stacked marks (played through a real `DialogueRunner`) |
| 3 | `hud_preview.tscn` (quest HUD, prompts, edge clamp), then four button states, an empty panel and a two-entry tab |
| Online | `online_preview.tscn`: room screen, in-room HUD (room panels, chat, emotes, key hints), login, character and wardrobe screens, Ném bóng screens, court menu |

Each preview lists its `samples` and reveals them itself; its glue script is in `tests/support/`. Everything under
`scenes/tests/` and `tests/` is excluded from the Web preset.

- Automated: `scene_load_test.gd` checks the theme, visibility and layout of the samples, and that the section ran to
  the end (see the note on script errors below).
- Open it: `godot --path game res://scenes/tests/ui_gallery.tscn`.
- Capture it: `godot --path game --script res://tests/tools/capture_ui_gallery.gd -- --out ../docs/art/ui_font_test`,
  then compare `ui_gallery_{1x,2x}.png` and `title_screen_{1x,2x}.png` with `docs/art/UI_STYLE.md`. Re-capture after any
  theme or UI scene change.

**Script errors can hide behind a green summary.** A runtime error in an awaited test function ends that coroutine
silently: the suite still prints its summary, `0 failures` and exit 0, with the remaining checks skipped. Compare the
check count with the expected one, grep the log for `SCRIPT ERROR`, and end long awaited sections with a "ran to the
end" check, as `scene_load_test.gd` does.

## Test framework

No GUT or GdUnit4 (PD-016): the in-repo `SceneTreeTest` harness (PD-005) runs on Godot 4.7.2 without a plugin.
Re-evaluate in a spike branch only if hand-written test doubles become painful or a framework release pinned to 4.7.2
runs green in CI.

## Test layers

| # | Layer | Purpose | How | When |
|---|---|---|---|---|
| 1 | Import/parse | All scripts and resources load | Existing command | Every change |
| 2 | **Scene loading** (new) | Every `.tscn` under `scenes/` loads and instantiates without errors. Main-scene inherited paths (`World`, `HUD`) exist. | `tests/scene_load_test.gd` walks `res://scenes` with `DirAccess` | Phase B |
| 3 | GDScript unit tests | Pure logic: `DialogueRunner`, `QuestTracker`, `GameState` | `RefCounted` objects without a tree. Assert return values and state. | With each system |
| 4 | **NPC state transitions** | Allowed transitions only, `state_changed` emitted once per change, no emission on self-transition | Instantiate `npc.tscn` in a bare root and drive it | With NPC |
| 5 | **Signal communication** | Detector focus/request, dialogue line/finished, quest updated/completed | Connect a lambda that appends to an array, then assert order and count | With each system |
| 6 | Integration (gameplay loop) | Walk → focus → E → dialogue → advance → quest progresses → visit → complete | Load `main.tscn`, inject `InputEventAction`, step `physics_frame` (as `player_day2_test.gd` does) | Phase E |
| 7 | ~~Save/load serialization~~ | Dropped: there is no local save. Server data is covered by the account and score suites. | — | — |
| 8 | Data integrity | Unique stable IDs. Every quest target refers to an existing NPC or location. No dangling `.tres` references. | GDScript test over `res://data/{npcs,quests,dialogue}` | With data |
| 9 | Regression | All existing suites stay green, and generated scenes stay fresh | Existing CI. | Every change |
| 10 | **Web export** | The build exports and boots in desktop and mobile browsers. JSON data loads. No console errors. Vietnamese glyphs render. | CI: `export_overrides_check.gd` on the exported pack; `build.yml` builds the Web and server release for `v*` tags. By hand: the deployed site. | Every change (CI), each release (by hand) |
| 11 | Manual playtest | Feel, readability, input | [PLAYTEST.md](PLAYTEST.md) and the playtest section of each feature doc | Each feature |

## Conventions for new GDScript tests

- File: `game/tests/<feature>_test.gd`, `extends SceneTreeTest`, header comment
  with the exact run command.
- Run: `godot --headless --path game --fixed-fps 60 --script res://tests/<feature>_test.gd`.
- Output: one summary line, `<suite>: N checks, M failures`. The exit code is
  non-zero on failure.
- Tests build their own fixtures (as `player_day2_test.gd` does) unless they
  test the real main scene on purpose.
- Every new suite is added to `game/tests/suites.txt` in the same PR (CI runs that list).
- Report the exact command and its summary line in the PR. Name every suite
  that was not run.

<!-- temporary: CI paths filter test, never merged -->
