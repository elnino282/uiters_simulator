# Current map audit — Phase 01 baseline

> **Archived (repository cleanup, 2026-11-05).** Historical record kept for provenance. Paths, scenes, tests and results it describes may no longer exist: the legacy schematic campus (`main_legacy.tscn`, `CampusWorld`, `uit_entrance.tscn`, `ModularFence`) was removed and is recoverable from commit `7087b09`. Current docs: [docs/README.md](../../README.md).

Inspected 2026-11-04 before implementing this phase. The task in chat is the
relevant issue; no separate issue file was supplied.

The checkout was on `feature/player-controller` with substantial uncommitted
work. Modified tracked files included AGENTS, README, GDD, architecture, campus
reference, project settings, Main, Player and controller/composition scripts.
Untracked work included campus resources/scenes/scripts, entrance production
assets, references, manifests, pipeline tools and regression tests. These were
treated as the starting product, not discarded. Created the requested local
branch `feat/uit-campus-layout-v1`; no commit, reset, push or deployment.

## Engine and gameplay

| Item | Observed baseline |
| --- | --- |
| Installed engine | `4.7.2.stable.official.ed1daf0bf` Standard |
| Executable | `C:/Users/Admin/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe` |
| Project / entry | `game/project.godot` / `res://scenes/main/main.tscn` |
| Renderer / viewport | GL Compatibility / 640×360, 1280×720 window override |
| Pixel setup | 16×16 logical tiles, nearest textures, integer viewport stretch, pixel snapping |
| Player | Existing CharacterBody2D, 120px/s, WASD/arrows, normalized diagonal input |
| Collision | Player 13×14 shape, layer 1/mask 2; world solids layer 2/mask 0 |
| Camera | Existing pixel-follow Camera2D under Player, zoom 1, no smoothing; limits from world |
| World | 80×56 cells / 1280×896 pixels; no measured metre scale |
| Main transform | CampusWorld instance translated (155,-158); retained |
| Spawn | Campus-local (648,808), near main gate |

## Reusable map

`campus_world.tscn` already composed a data-driven A–E campus. Its local API
provides world bounds, camera configuration and eight stable location anchors.
`uit_campus_layout.tres` placed A left/E right by arrival, B above A, C above E,
D near the secondary approach. The previous task had already corrected this
relative arrangement against an official March 2026 exam diagram.

Terrain used Ground, Roads and Decorations TileMapLayers with the existing
seven-slot SVG atlas. The resource painter combined roads and pedestrian paving
on Roads. Fence tiles supplied a closed rectangular game boundary. Generic
building scenes had distinct sizes/colors, three wall rectangles, reachable
recessed entries and a separate drawing component. Main entrance scenes already
included working retractable-gate, booth and sign PNGs derived from user photos.

Gaps for this task: no runtime sports/service/parking/rear-gate representations,
no canonical JSON, no labeled blueprint or in-game directory, incomplete nested
building depth sorting, no separate pavement/grass/detail layers. Building
footprints, fence, doors and widths were explicitly provisional already.

## Baseline verification

| Check | Result before changes |
| --- | --- |
| Editor import/parse | Exit 0, no parse/resource errors |
| Headless 60-frame smoke | Exit 0 |
| Campus regression | 337 checks passed |
| Entrance regression | 35 checks, zero failures |
| Player regression | 78 checks passed |
| Repository/asset validator | Passed |
| Python unit tests | 16 passed |

Logs: local `game/.godot/phase01_baseline_import.log`. Process-local APPDATA
and LOCALAPPDATA were redirected to `game/.godot/validation_user` for sandboxed
Godot runs, as established by the existing repository setup instructions.

The installed Forge capability check reported **overall WARN**, zero FAIL,
one WARN and eight MISSING optional capabilities. Verbatim warning:
`python.path`: `other python.exe on PATH: ~/AppData/Local/Microsoft/WindowsApps/python.exe`.
No numerical threshold is supplied. Report: `game/.godot/phase01_doctor.json`.
Validation uses installed Python 3.14.4. No media route was executed, no tool was
installed, and no paid API or runtime network dependency was added.

See [Phase 01 research](../../campus/UIT_RESEARCH.md) and [run/edit guide](PHASE01_RUN_AND_EDIT.md)
for resulting behavior and final validation; this file records the baseline.
