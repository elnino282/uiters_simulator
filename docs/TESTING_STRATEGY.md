# Testing and validation strategy

Status: **accepted; layers 1–6 and 8–9 implemented** (2026-11-05). Layer 7 (save/load) waits for
Sprint 02. For layer 10 (Web), the preset exists but no browser run has been done yet. Measured results for the
current suites are recorded in [PROJECT_STATUS.md](PROJECT_STATUS.md). Never
report a check as passing unless it was run.

## Existing infrastructure

| Layer | What exists | Where | In CI |
|---|---|---|---|
| Repository/asset validation | Schema, manifests, paths, PNG rules | `tools/validate_repo.py`, `tests/test_validate_repo.py` | `assets.yml` |
| Generated data freshness | Canonical layout and asset index `--check` | `tools/build_uit_campus.py`, `tools/art/build_asset_index.py` | `assets.yml` |
| Python unit tests | Layout, 3D data, phase 03 art | `tests/*.py` (`unittest`) | `assets.yml` |
| Headless import/parse | `--editor --quit` | AGENTS.md command | `validate.yml` |
| Headless smoke | `--quit-after 60` on the main scene | AGENTS.md command | `validate.yml` |
| GDScript regression | Custom `extends SceneTree` scripts. New suites extend `SceneTreeTest` (`game/tests/support/scene_tree_test.gd`). | `game/tests/*.gd` (14 suites) | All 14 in `validate.yml` |
| Generated scene freshness | Builders `--check` / `--dry-run` | `scripts/campus/*_cli.gd` | `validate.yml` |
| Visual capture | Screenshot tools (need a window) | `game/tests/tools/capture_*.gd` | No |
| Web export | `game/export_presets.cfg` (`Web` preset). Export templates are not installed on the dev machine, and there is no CI job yet. | — | No |

**Strengths:** deterministic, dependency-free, pinned Godot download in CI,
real physics walk tests, idempotent builder checks.

**Gaps:**
- No shared test base. The boilerplate is duplicated in 8 suites.
- No test loads every scene.
- No Web export verification.
- `uit_fence_test.gd` is not in CI.
- Visual checks are manual only.

## Framework evaluation: GUT vs. GdUnit4

| Criterion | GUT | GdUnit4 | In-repo harness |
|---|---|---|---|
| Godot 4.7.2 support | **Unverified.** Public listings show 9.6.x requiring Godot 4.6, a later 9.7.x and a `godot_4_7` branch. No release confirmed for 4.7.2. | **Unverified.** The README compatibility table found tops out at Godot 4.5. | Works on 4.7.2 today (CI). |
| Install footprint | `addons/gut` plugin | `addons/gdUnit4` plugin | None |
| Approval needed | Yes (`AGENTS.md` rule 6, plugins) | Yes | No |
| Mocks/doubles, parametrized tests | Yes | Yes | No (fakes by hand) |
| Headless CI | Yes (CLI runner) | Yes (CLI runner) | Yes (already wired) |

Sources checked on 2026-11-05: the [GdUnit4 repository](https://github.com/MikeSchulze/gdUnit4),
the [GUT store page](https://store.godotengine.org/asset/bitwes/gut/), the
[GUT asset-library edit](https://godotengine.org/asset-library/asset/edit/18531)
and the [Godot 4.7.2 release](https://godotengine.org/article/maintenance-release-godot-4-7-2/).

**Recommendation (PD-016):** do not install a framework now. Add one small
`SceneTreeTest` base (Template Method, `DESIGN_PATTERNS.md` §22). Re-evaluate in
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
| 9 | Regression | All existing suites stay green, and generated scenes stay fresh | Existing CI. Add `uit_fence_test.gd` to CI after confirming it passes there. | Every change |
| 10 | **Web export** | The build exports and boots in a desktop browser. JSON data loads. No console errors. Vietnamese glyphs render. | Add `export_presets.cfg` (Web, Compatibility, include filter `*.json` for `data/campus_3d/` and `data/campus/`). Install the 4.7.2 templates. Run `--export-release "Web"`, serve over HTTP and run a manual smoke test. Optional CI job later. | Phase B (preset), ROADMAP Day 6 |
| 11 | Manual playtest | Feel, readability, input | `docs/*_PLAYTEST.md` checklist per feature | Each feature |

## Conventions for new GDScript tests

- File: `game/tests/<feature>_test.gd`, `extends SceneTreeTest`, header comment
  with the exact run command.
- Run: `godot --headless --path game --fixed-fps 60 --script res://tests/<feature>_test.gd`.
- Output: one summary line, `<suite>: N checks, M failures`. The exit code is
  non-zero on failure.
- Tests build their own fixtures (as `player_day2_test.gd` does) unless they
  test the real main scene on purpose.
- Every new suite is added to `.github/workflows/validate.yml` in the same PR.
- Report the exact command and its summary line in the PR. Name every suite
  that was not run.
