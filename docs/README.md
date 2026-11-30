# Documentation index

Start with [PROJECT_STATUS.md](PROJECT_STATUS.md) (current state, test results, next steps) and the
repository rules in [AGENTS.md](../AGENTS.md).

## Current

| Doc | Contents |
|---|---|
| [PROJECT_STATUS.md](PROJECT_STATUS.md) | Where the project stands, current roadmap step, test baseline, known issues, open owner items |
| [ONLINE_PLAN.md](ONLINE_PLAN.md) | Online master plan (Vietnamese, 2026-11-15): decisions, what Chapter 1 code stays, roadmap G0–G11, Figma node IDs, prompts |
| [GDD.md](GDD.md) | Online game design (Vietnamese draft, 2026-11-15): vision, decisions, first quest, piano, avatars, screens, technology |
| [BASKETBALL.md](BASKETBALL.md) | Basketball minigame (Vietnamese, 2026-11-15): Ném bóng and Đối kháng, rules, controls, technical design, Figma 11–19, repo audit |
| [BADMINTON.md](BADMINTON.md) | UIT Badminton (Vietnamese, 2026-11-27): how to run it on the campus and by itself, controls, rules and how they compare with real badminton, shots and timing, stamina, the slide and the counters, numbers, computer levels, measured balance, the draft art, the campus courts and saved rounds, playtest sheet, what is not built |
| [CLASSROOM.md](CLASSROOM.md) | Classroom quiz minigame (Vietnamese draft, 2026-11-22): Kahoot-style class contest in the Tòa C CLC room, 3 rounds, scoring, room layout from the 360 tour, engagement analysis |
| [UX_AUDIT.md](UX_AUDIT.md) | UX audit of the HUD, overlays and menus (2026-11-11): principles, findings, what was fixed |
| [ARCHITECTURE.md](ARCHITECTURE.md) | What exists: gameplay layer, campus scene tree and build pipeline, FenceRow guide, player |
| [DESIGN_RATIONALE.md](DESIGN_RATIONALE.md) | Why: goals, dependency rules, patterns in use, deferred patterns and triggers |
| [PATTERN_DECISIONS.md](PATTERN_DECISIONS.md) | Decision log (PD-001…048); only `Accepted` rows may be implemented |
| [NETWORK_DEV.md](NETWORK_DEV.md) | Run the game server and two clients locally; Web build through a Cloudflare tunnel (G1) |
| [TESTING_STRATEGY.md](TESTING_STRATEGY.md) | Test layers, CI suites, Windows line-ending notes |
| [CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md) | Evidence register: research sources, verified details and spatial unknowns |

### Campus (`campus/`)

| Doc | Contents |
|---|---|
| [FULL_CAMPUS_PIXEL.md](campus/FULL_CAMPUS_PIXEL.md) | The main-scene pixel-art campus: run, rebuild, edit |
| [LAYOUT_WORKFLOW.md](campus/LAYOUT_WORKFLOW.md) | `Campus2DPrototype` re-import workflow |
| [COORDINATE_SYSTEM.md](campus/COORDINATE_SYSTEM.md) | 3D export → 2D conversion reference |
| [PREFLIGHT.md](campus/PREFLIGHT.md) | Phase 0 preflight (2026-11-09): architecture, conventions, inventory, 11 px/m status, dependency risks, stale-doc log |
| [SOURCES.md](campus/SOURCES.md) | Phase 1 source register: every campus reference with dates, rights and reliability |
| [CONFLICTS.md](campus/CONFLICTS.md) | Phase 1 conflict and decision register (evidence / interpretation / proposal / open) |
| [APPEARANCE_EVIDENCE.md](campus/APPEARANCE_EVIDENCE.md) | What the 2026 panoramas show per building, gate and outdoor area, next to what the game draws |
| [LAYOUT_REVIEW.md](campus/LAYOUT_REVIEW.md), `campus_layout.json` | Phase 1 evidence-based layout proposal, scale calibration and approval questions (review only; nothing applied) |
| `UIT_BLUEPRINT.png`, `UIT_LANDMARKS.json` | Generated from `data/campus/uit_layout.json` by `tools/build_uit_campus.py` |

### Art (`art/`)

| Doc | Contents |
|---|---|
| [STYLE_GUIDE.md](art/STYLE_GUIDE.md) | Pixel-art style rules (provisional) |
| [UI_STYLE.md](art/UI_STYLE.md) | UI style (Vietnamese): decision UI-1 "Sổ tay gỗ", UI palette, HUD/dialogue/prompt layout, type scale, button states, contrast |
| [ASSET_PIPELINE.md](art/ASSET_PIPELINE.md) | Folders, manifests, validation |
| [PIXEL_ART_WORKFLOW.md](art/PIXEL_ART_WORKFLOW.md) | Phase 03 code-drawn art tooling |
| `manifests/`, `ASSET_MANIFEST.json`, `asset_manifest.schema.json` | Art registry and its generated index |

## Archive (`archive/`)

Superseded on 2026-11-15 by the online plan. Kept for history; each file starts with a pointer to its replacement.

| Doc | Contents |
|---|---|
| [GDD_OFFLINE.md](archive/GDD_OFFLINE.md) | The single-player GDD (v0.1) |
| [MVP_CAMPUS_TOUR.md](archive/MVP_CAMPUS_TOUR.md) | MVP game design (Vietnamese): campus tour, "Tuần đầu tân sinh viên" quest, journal, gate, save |
| [CHAPTER_1.md](archive/CHAPTER_1.md) | Chapter 1 design (Vietnamese, 2026-11-11): quest flow, card desk, album landmarks, items, keys |
| [GAMEPLAY_LOOP_PLAYTEST.md](archive/GAMEPLAY_LOOP_PLAYTEST.md) | Manual playtest of NPCs, dialogue and the Chapter 1 quest |
| [PROJECT_STATUS_CHAPTER1.md](archive/PROJECT_STATUS_CHAPTER1.md) | Project status up to Chapter 1 VS7: every test run, Web build notes |
| [basketball_v1/](archive/basketball_v1/GODOT_ARCHITECTURE.md) | The PR #55 basketball design (side view): reference analysis, mechanics, parameters, Godot architecture, online design, plan |

## History

Old playtests, audits, validation reports, prompts, `ROADMAP.md`, `ARCHITECTURE_PROPOSAL.md`,
`DESIGN_PATTERNS.md`, `FENCE_ROW.md` and `campus/UIT_RESEARCH.md` were removed or merged in the docs
consolidation. Recover any of them from Git history, e.g. `git log --diff-filter=D -- docs/`.
The legacy schematic campus is recoverable from commit `7087b09`.
