# Testing and validation strategy

Status: **accepted; layers 1–6 and 8–9 implemented** (2026-11-05). Layer 7 (save/load) waits for
Sprint 02. Layer 10 (Web) was first run in a browser on 2026-11-06, by hand; it has no CI job. Measured results for the
current suites are recorded in [PROJECT_STATUS.md](PROJECT_STATUS.md). Never
report a check as passing unless it was run.

## Existing infrastructure

| Layer | What exists | Where | In CI |
|---|---|---|---|
| Repository/asset validation | Schema, manifests, paths, PNG rules | `tools/validate_repo.py`, `tests/test_validate_repo.py` | `assets.yml` |
| Generated data freshness | Canonical layout and asset index `--check` | `tools/build_uit_campus.py`, `tools/art/build_asset_index.py` | `assets.yml` |
| Python unit tests | Layout, 3D data, phase 03 art | `tests/*.py` (`unittest`) | `assets.yml` |
| Headless import/parse | `--editor --quit` | AGENTS.md command | `validate.yml` |
| Headless smoke | `--quit-after 60` on `run/main_scene` (the title screen; `scene_load_test` loads `main.tscn`) | AGENTS.md command | `validate.yml` |
| GDScript regression | Custom `extends SceneTree` scripts. New suites extend `SceneTreeTest` (`game/tests/support/scene_tree_test.gd`). | `game/tests/*.gd` (72 suites, 2026-11-17; G8R thêm `side_view_test`: chiếu lên màn, tư thế, look, HUD, cảm giác không đổi trận) | All in `validate.yml`, plus four builder freshness checks |
| Generated scene freshness | Builders `--check` / `--dry-run` | `scripts/campus/*_cli.gd` | `validate.yml` |
| Visual capture | Screenshot tools (need a window). `capture_ui_gallery.gd` renders the UI gallery (below). | `game/tests/tools/capture_*.gd` | No |
| Web export | `game/export_presets.cfg` (`Web`, `Web Hosted` and `Linux Server` presets). Templates are installed on the dev machine. `deploy/deploy.sh` exports both hosted builds and its health check covers page, `VERSION` and the `/ws` upgrade ([DEPLOYMENT.md](DEPLOYMENT.md)). CI exports the "Web Hosted" pack (no templates needed) and `export_overrides_check.gd` compares every scene instanced from the pack with the source: a property the export drops or changes fails the step. Known harmless differences are listed in its `ACCEPTED`. | `game/tests/export_overrides_check.gd` | `validate.yml` (pack only) |

**Strengths:** deterministic, dependency-free, pinned Godot download in CI,
real physics walk tests, idempotent builder checks.

**Gaps:**
- Older suites (`player_day2`, `fence_row`, `campus_2d_prototype`, `gate_pixel_art_demo`,
  `campus_pixel_art`) still carry their own check boilerplate instead of `SceneTreeTest` (PD-005:
  migrate when touched).
- The Web build itself (boot, browser, input) is verified by hand only, on one browser and machine (`PROJECT_STATUS.md`,
  "Web build"); CI only checks that the exported pack keeps every scene's properties.
- Visual checks are manual only.

Closed: the shared `SceneTreeTest` base and the scene-load test exist (Phase B). The legacy suites
(`campus_day3`, `campus_phase01`, `uit_entrance`, `uit_fence`) were removed with the code they tested
in the 2026-11-05 cleanup.

**Windows line endings.** With `core.autocrlf=true`, text files check out as CRLF. Two byte-for-byte
Python checks (`build_uit_campus.py --check` and `test_campus_layout`) then fail locally on
`docs/campus/UIT_LANDMARKS.json`, although the committed (LF) file is current; CI on Linux is
unaffected. Headless import also rewrites `*.import` files with LF, which shows as line-ending-only
churn in `git status`; do not commit it. To reproduce CI locally, export the index with LF endings
(`git -c core.autocrlf=false -c core.eol=lf checkout-index -a -f --prefix=<dir>/`) and run the Python
checks there.

## CI pipeline (2026-11-29)

- **Required checks** (ruleset `protect-main`): `assets` (`assets.yml`, the Python checks) and `headless`
  (`validate.yml`). Both workflows run on pull requests and on pushes to `main` only (no second run per push to a PR
  branch); a newer push to a pull request cancels the older run.
- **Godot checks** (`validate.yml`): `tools/run_godot_suites.py` runs `game/tests/suites.txt` in three parallel
  shards (`godot (1/3)` … `(3/3)`), balanced by each check's measured seconds; every shard imports first. Every check
  runs even after one fails, and each failure is an annotation on the pull request. The `headless` job passes when
  all shards pass. A pull request that changes only documentation (`docs/`, `*.md`) skips the shards and `headless`
  still passes (no Godot check reads those files).
- **Release build** (`build.yml`): every push to `main` (or a manual run) builds the release with `deploy/build.sh`
  (the 4.7.2 Web and Linux templates, cached) and keeps it as the artifact `uiters-<version>` for 14 days. It
  deploys nothing ([DEPLOYMENT.md](DEPLOYMENT.md)).
- The Godot editor and the export templates are cached by version (`actions/cache`).

## UI gallery

`game/scenes/tests/ui_gallery.tscn` shows every UI sample at once on a 1920x1080 page, a 3x3 grid of 640x360 screens,
because the real scenes keep their in-game size. It hosts three preview scenes from `scenes/tests/gallery/` plus its own
widget samples:

| Row | Content |
|---|---|
| 1 | `screens_preview.tscn`: title screen, pause menu, journal |
| 2 | `dialogue_preview.tscn`: short line, three-line page, stacked marks (played through a real `DialogueRunner`) |
| 3 | `hud_preview.tscn` (quest HUD, prompts, edge clamp), then four button states, an empty panel and a two-entry tab |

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

## Framework evaluation: GUT vs. GdUnit4

| Criterion | GUT | GdUnit4 | In-repo harness |
|---|---|---|---|
| Godot 4.7.2 support | **Unverified.** Public listings show 9.6.x requiring Godot 4.6, a later 9.7.x and a `godot_4_7` branch. No release confirmed for 4.7.2. | **Unverified.** The README compatibility table found tops out at Godot 4.5. | Works on 4.7.2 today (CI). |
| Install footprint | `addons/gut` plugin | `addons/gdUnit4` plugin | None |
| Approval needed | Yes (`AGENTS.md`: no plugins without permission) | Yes | No |
| Mocks/doubles, parametrized tests | Yes | Yes | No (fakes by hand) |
| Headless CI | Yes (CLI runner) | Yes (CLI runner) | Yes (already wired) |

Sources checked on 2026-11-05: the [GdUnit4 repository](https://github.com/MikeSchulze/gdUnit4),
the [GUT store page](https://store.godotengine.org/asset/bitwes/gut/), the
[GUT asset-library edit](https://godotengine.org/asset-library/asset/edit/18531)
and the [Godot 4.7.2 release](https://godotengine.org/article/maintenance-release-godot-4-7-2/).

**Recommendation (PD-016):** do not install a framework now. Add one small
`SceneTreeTest` base (Template Method, PD-005). Re-evaluate in
a separate spike branch if one of these happens:
1. there are more than about 20 suites;
2. test doubles become painful to write by hand;
3. a GUT or GdUnit4 release that explicitly supports 4.7.2 is pinned and its CLI
   runs green in CI.

## Proposed test layers

| # | Layer | Purpose | How | When |
|---|---|---|---|---|
| 1 | Import/parse | All scripts and resources load | Existing command | Every change |
| 2 | **Scene loading** (new) | Every `.tscn` under `scenes/` loads and instantiates without errors. Main-scene inherited paths (`World`, `HUD`) exist. | `tests/scene_load_test.gd` walks `res://scenes` with `DirAccess` | Phase B |
| 3 | GDScript unit tests | Pure logic: `DialogueRunner`, `QuestTracker`, `GameState` | `RefCounted` objects without a tree. Assert return values and state. | With each system |
| 4 | **NPC state transitions** | Allowed transitions only, `state_changed` emitted once per change, no emission on self-transition | Instantiate `npc.tscn` in a bare root and drive it | With NPC |
| 5 | **Signal communication** | Detector focus/request, dialogue line/finished, quest updated/completed | Connect a lambda that appends to an array, then assert order and count | With each system |
| 6 | Integration (gameplay loop) | Walk → focus → E → dialogue → advance → quest progresses → visit → complete | Load `main.tscn`, inject `InputEventAction`, step `physics_frame` (as `player_day2_test.gd` does) | Phase E |
| 7 | **Save/load serialization** | `restore(to_snapshot())` round-trips. An older `schema_version` migrates. A corrupt file fails safely. | Pure `GameState`. Write to a temporary `user://` path. | Sprint 02 |
| 8 | Data integrity | Unique stable IDs. Every quest target refers to an existing NPC or location. No dangling `.tres` references. | GDScript test over `res://data/{npcs,quests,dialogue}` | With data |
| 9 | Regression | All existing suites stay green, and generated scenes stay fresh | Existing CI. | Every change |
| 10 | **Web export** | The build exports and boots in a desktop browser. JSON data loads. No console errors. Vietnamese glyphs render. | Add `export_presets.cfg` (Web, Compatibility, include filter `*.json` for `data/campus_3d/`). Install the 4.7.2 templates. Run `--export-release "Web"`, serve over HTTP and run a manual smoke test. Optional CI job later. | Phase B (preset), Sprint 01 |
| 11 | Manual playtest | Feel, readability, input | `docs/*_PLAYTEST.md` checklist per feature | Each feature |

## Conventions for new GDScript tests

- File: `game/tests/<feature>_test.gd`, `extends SceneTreeTest`, header comment
  with the exact run command.
- Run: `godot --headless --path game --fixed-fps 60 --script res://tests/<feature>_test.gd`.
- Output: one summary line, `<suite>: N checks, M failures`. The exit code is
  non-zero on failure.
- Tests build their own fixtures (as `player_day2_test.gd` does) unless they
  test the real main scene on purpose.
- Every new suite is added to `game/tests/suites.txt` in the same PR (CI runs that list in three shards).
- Report the exact command and its summary line in the PR. Name every suite
  that was not run.
