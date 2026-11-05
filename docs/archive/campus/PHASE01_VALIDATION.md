# Phase 01 validation and changed files

> **Archived (repository cleanup, 2026-11-05).** Historical record kept for provenance. Paths, scenes, tests and results it describes may no longer exist: the legacy schematic campus (`main_legacy.tscn`, `CampusWorld`, `uit_entrance.tscn`, `ModularFence`) was removed and is recoverable from commit `7087b09`. Current docs: [docs/README.md](../../README.md).

Executed on Windows, 2026-11-04, installed Godot
`4.7.2.stable.official.ed1daf0bf`, Compatibility renderer. The baseline is in
[CURRENT_MAP_AUDIT.md](CURRENT_MAP_AUDIT.md). Tests below are executed results,
not predictions about CI, Web or macOS.

| Check | Result |
| --- | --- |
| Godot editor import / parse | Exit 0, no ERROR/SCRIPT ERROR/WARNING diagnostics |
| Headless 60-frame main-scene smoke | Exit 0, no diagnostics |
| Existing player regression | 78 checks passed |
| Existing entrance regression | 35 checks, zero failures; actual passage both directions |
| Expanded campus regression | 349 checks passed; full-body paved routes, original destinations, wall/perimeter/camera, relative order, independent instances and position/footprint edits |
| New Phase 01 facility regression | 45 checks, zero failures; actual controller reaches service, both parking areas, both sports areas and rear-gate approach |
| Real Compatibility rendering | 49 checks, zero failures; same facilities/UI checks plus four captures; OpenGL 3.3 on NVIDIA RTX 3060 |
| Canonical layout / generated-output check | 36 landmark records, five generated outputs current |
| Repository and asset validator | Passed |
| Python tests | 21 passed (16 existing, 5 campus data/output checks) |
| `git diff --check` | Exit 0; Git emitted existing checkout LF/CRLF conversion notices |

Godot runs were checked for diagnostics as well as process status, since Godot
may exit 0 after script errors. An early intermediate build had invalid resource
comment syntax and a wrong texture-draw argument order; both were corrected
before these clean final checks. Final logs are local ignored artifacts under
`game/.godot/phase01_final_*.log`. No successful test result is inferred from a
failed intermediate import.

The new physics test queries the actual player's 13×14 shape against layer 2,
builds a collision/paving grid from real TileMapLayers, then drives the existing
controller along routes. It also probes service/tree/parking solids, rear-gate
side versus center, all atlas cell IDs, building front-edge rendering anchors,
and M/Escape through real input dispatch. Existing regressions still verify
camera limits and passage through the retained main entrance.

Native viewport captures were visually inspected:

- [Full campus](UIT_CAMPUS_PREVIEW.png): named A–E, sports, gate proxies, tree
  clusters, covered-parking proxies and continuous terrain.
- [Arrival](UIT_SPAWN_PREVIEW.png): visible player, clear gate aperture and HUD.
- Local `game/.godot/day3_plaza.png` and `phase01_directory.png`: courtyard view
  and readable directory/player dot.
- [Blueprint](../../campus/UIT_BLUEPRINT.png): labels, source/scale caveat and provisional
  geometry legend. This diagram is generated from layout data, not copied imagery.

## Scope of changes

The worktree already contained substantial uncommitted work. This phase changed
or added the following; the full Git status also includes earlier work.

| Files | Purpose |
| --- | --- |
| `data/campus/uit_layout.json` | Canonical editable geography, sources and confidence |
| `tools/build_uit_campus.py`, `tests/test_campus_layout.py` | Offline compiler, blueprint and data/output validation |
| `game/data/campus/uit_layout.json`, `game/data/world/campus_terrain.tres`, `uit_campus_layout.tres` | Generated runtime data and existing resource integration |
| `game/scripts/data/campus_building_placement.gd` | Editable footprint override alongside existing position/scene data |
| `game/scripts/world/campus_world.gd`, `campus_terrain.gd`, `campus_building.gd`, `building_visual.gd` | Apply footprint overrides, split layers, retain composition and correct presentation sort origin |
| `game/scripts/world/campus_props.gd`, `campus_prop.gd`, `campus_prop_visual.gd` | Modular prop composition, independent solids and temporary presentation |
| `game/scenes/world/props/*.tscn` | Reusable base and seven prop/facility scenes |
| `game/scenes/world/campus_world.tscn`, `campus_terrain.tscn`, `buildings/campus_building.tscn` | Props container, six terrain layers and nested Y sorting |
| `game/scripts/ui/campus_map_overlay.gd`, `game/scenes/ui/campus_blockout_hud.tscn`, `game/scripts/world/main.gd` | M-key directory, player dot, updated HUD and composition hook |
| `game/tests/campus_day3_test.gd`, `campus_phase01_test.gd` | Retained regression coverage plus new terrain, resizing, facility and UI checks |
| `.github/workflows/assets.yml`, `validate.yml` | Add output freshness and Godot regression commands; remote CI not run |
| `docs/campus/*` Phase 01 files, generated inventory/blueprint/previews | Audit, research, editing, evidence and validation deliverables |
| `docs/art/CAMPUS_PHASE01_PROVENANCE.md` | Existing texture/native placeholder provenance and remaining art review |
| `README.md`, `docs/GDD.md`, `ARCHITECTURE.md`, `CAMPUS_REFERENCE.md`, `campus/UIT_LAYOUT.md` | Current behavior and assumptions; older records retained |

Godot created `.uid` sidecars for new scripts. Existing Player/animation/camera
scripts, project settings, input actions, texture pixels and entrance scenes were
not edited by this phase. No asset deletion, commit, push or deployment occurred.
Branch: `feat/uit-campus-layout-v1`.

## Unverified and risks

- No human keyboard playthrough, macOS run, Web export or desktop-browser test.
  No matching export-template directory was found in the checked local Godot
  user paths, and no export preset/template was installed. Include runtime JSON
  through the Web preset's non-resource filter when creating the browser build.
- No georeferenced plan or legally usable scaled satellite measurement was
  obtained. Exact dimensions, boundaries, entrances and geographic transform
  remain UNKNOWN; north rotation is ESTIMATED. The map is schematic.
- Service/canteen identity correspondence, E parking extent, current gate
  permissions and changes since March 2026 need a campus reviewer. Proxy roof
  shapes, sports lines, shelters and tree positions are temporary presentation.
- Visual inspection and sort-anchor tests do not replace a human occlusion pass
  around every wall/prop or testing on the target browsers.
- Forge doctor has a PATH warning and missing optional media tools; no art route
  was used. Exact warning and report path are in the audit/provenance documents.

Next improvement: review this blueprint with current campus evidence, replace
uncertain footprints/access points, then commission reviewed building art and
perform the Web export/manual playtest in [the guide](PHASE01_RUN_AND_EDIT.md).
