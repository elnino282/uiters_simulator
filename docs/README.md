# Documentation index

How to contribute is in [CONTRIBUTING.md](../CONTRIBUTING.md). The repository rules are in [AGENTS.md](../AGENTS.md); its
table says which document to read for which task. One fact lives in one place, and documents hold the current state only: history is in git. Language: owner-facing documents are Vietnamese
(VI), engineering documents are English (EN).

## Project

| Doc | Lang | Contents |
|---|---|---|
| [PRODUCT.md](PRODUCT.md) | VI | What the game is, for whom, its principles and what it will not do |
| [PROJECT_STATUS.md](PROJECT_STATUS.md) | VI | State of each area, the roadmap, latest test baseline, known issues, risks, owner items |
| [GDD.md](GDD.md) | VI | Game design: vision, decisions, first quest, avatars, screen flow, technology |
| [PLAYTEST.md](PLAYTEST.md) | VI | Playtest session plan, the two-player demo script, and the real-phone checks still open |
| [LANDSCAPE_PLAYTEST.md](LANDSCAPE_PLAYTEST.md) | EN | Walk-through of the campus lawns, tree rows and motorbike parking |
| [COMMUNITY.md](COMMUNITY.md) | VI | Running the Discord community: what one person keeps up, patch notes, bug and idea forums, moderation, events, the checklist of what is still open on Discord, opening in stages |

## Engineering

| Doc | Lang | Contents |
|---|---|---|
| [SECURITY.md](SECURITY.md) | EN | Reporting, threat model, and the rules for server, data, admin and secrets |
| [LESSONS.md](LESSONS.md) | EN | Mistakes that cost time: cause, rule, evidence and what guards them |
| [AI_WORKFLOW.md](AI_WORKFLOW.md) | EN | Claude Code and Codex setup, several agents at once, reviews, context |
| [ARCHITECTURE.md](ARCHITECTURE.md) | EN | The running system by area: shell and levels, network and server, campus, characters, minigames, UI, CI |
| [PATTERN_DECISIONS.md](PATTERN_DECISIONS.md) | EN | Decision log (PD-001…); only `Accepted` entries may be implemented |
| [DESIGN_RATIONALE.md](DESIGN_RATIONALE.md) | EN | Why the design looks like this: goals, dependency rules, patterns in use and deferred |
| [TESTING_STRATEGY.md](TESTING_STRATEGY.md) | EN | The test command, its layers and reports, `suites.txt` and the runner, known bugs, CI and the nightly run, Windows line-ending notes |
| [TRAILER.md](TRAILER.md) | EN | How the promotional trailer is filmed with the Movie Maker and rendered from `tools/trailer/edl.json` |
| [NETWORK_DEV.md](NETWORK_DEV.md) | EN | Run the game server and several clients locally; reach a local server from a Web build |
| [DEPLOYMENT.md](DEPLOYMENT.md) | EN | The VPS: build, deploy, roll back, back up, the public tunnel |
| [ANALYTICS.md](ANALYTICS.md) | VI | The admin page's numbers: sources, events, data dictionary, formulas, time zone, retention, alerts |
| [../tools/discord/README.md](../tools/discord/README.md) | EN | The Discord community server tool (dry-run, create-only) and Đậu Đậu patch notes |

## Minigames and progression (specs)

| Doc | Lang | Contents |
|---|---|---|
| [BASKETBALL.md](BASKETBALL.md) | VI | Ném bóng and the 1v1 side-view versus, offline and online |
| [HEAD_FOOTBALL.md](HEAD_FOOTBALL.md) | VI | Five-a-side solo, co-op and online 2v2, Head Football 1v1, moves and the A/B/C test scene (PD-066, PD-123) |
| [BADMINTON.md](BADMINTON.md) | VI | UIT Badminton: rules, timing, stamina, computer levels, courts |
| [POOL.md](POOL.md) | VI | UIT 8-Ball Pool: rules, controls, physics, computer levels, online 1v1 with a held seat, what is still open, sources and licences |
| [PINGPONG.md](PINGPONG.md) | VI | Table tennis (3D court, PD-104): controls, rules, physics, computer levels, what is still to measure and to build, sources and licences |
| [PIANO.md](PIANO.md) | VI | Piano: songs, beatmaps, difficulties, calibration, scores |
| [CLASSROOM.md](CLASSROOM.md) | VI | CLC hot seat, 2–4 player quiz, practice, classroom assistance, personal bests and playtesting |
| [PROGRESSION.md](PROGRESSION.md) | VI | G12: ĐRL, school years, student card, wardrobe, seasonal events |

## Campus

| Doc | Lang | Contents |
|---|---|---|
| [CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md) | EN | Evidence register: game placements, sources, verified details and unknowns |
| [campus/FULL_CAMPUS_PIXEL.md](campus/FULL_CAMPUS_PIXEL.md) | EN | The pixel-art campus scene: run, rebuild, edit |
| [campus/LAYOUT_WORKFLOW.md](campus/LAYOUT_WORKFLOW.md) | EN | `Campus2DPrototype` re-import workflow |
| [campus/COORDINATE_SYSTEM.md](campus/COORDINATE_SYSTEM.md) | EN | 3D export → 2D conversion reference |
| [campus/SOURCES.md](campus/SOURCES.md) | EN | Source register: every campus reference with dates, rights and reliability |
| [campus/CONFLICTS.md](campus/CONFLICTS.md) | EN | Conflict and decision register (evidence / interpretation / decision) |
| [campus/APPEARANCE_EVIDENCE.md](campus/APPEARANCE_EVIDENCE.md) | EN | What the 2026 panoramas show per building and area, next to what the game draws |
| `campus/uit_layout.json` | — | Researched UIT layout (legacy schematic, no runtime use), source of the two generated files below |
| `campus/UIT_BLUEPRINT.png`, `campus/UIT_LANDMARKS.json` | — | Generated from `campus/uit_layout.json` by `tools/build_uit_campus.py` |
| `campus/full_pixel/`, `campus/gate_frontage/` | — | Screenshots of the campus as the game draws it ([campus/FULL_CAMPUS_PIXEL.md](campus/FULL_CAMPUS_PIXEL.md)) |
| [campus/audit/REPORT.md](campus/audit/REPORT.md) | EN | Campus map audit (Phase 2): captures, asset checks and the fixes made after it |

## Art

| Doc | Lang | Contents |
|---|---|---|
| [DESIGN.md](DESIGN.md) | EN | The design in one page: main tokens and rules, and where each source of truth is |
| [art/STYLE_GUIDE.md](art/STYLE_GUIDE.md) | EN | Pixel-art style rules, shared palette, render settings, naming |
| [art/UI_STYLE.md](art/UI_STYLE.md) | VI | UI style "Sổ tay gỗ": palette, panels, type scale, layouts per screen, touch mode, Figma node IDs |
| [art/ASSET_PIPELINE.md](art/ASSET_PIPELINE.md) | EN | Folders, manifests, statuses, validation |
| [art/PIXEL_ART_WORKFLOW.md](art/PIXEL_ART_WORKFLOW.md) | EN | Code-drawn art tooling |
| `art/manifests/`, `art/ASSET_MANIFEST.json`, `art/asset_manifest.schema.json` | — | Art registry and its generated index |
| `art/ui_font_test/`, `art/online_ui/` | — | Screenshots captured from the game: the UI gallery and font tests ([TESTING_STRATEGY.md](TESTING_STRATEGY.md) "UI gallery"), and online play: the HUD at the gate, Tòa A's door, counter, dialogue and card, and three connected players |

## Media

`media/` holds the screenshots shown in the repository README (1280×720, captured from the game).

## History

Superseded documents (the single-player Chapter 1 design, the first online plan and its step prompts, per-step progress
notes, old playtests and audits) are not kept in the tree. Read them at commit
[`50a2307`](https://github.com/elnino282/uiters_simulator/tree/50a2307/docs) or with `git log --diff-filter=D -- docs/`.
