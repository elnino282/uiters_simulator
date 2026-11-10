# Documentation index

Start with [PROJECT_STATUS.md](PROJECT_STATUS.md) (current state, test results, next steps) and the
repository rules in [AGENTS.md](../AGENTS.md).

## Current

| Doc | Contents |
|---|---|
| [PROJECT_STATUS.md](PROJECT_STATUS.md) | Where the project stands, test baseline, sprint plan, phased roadmap, open owner items |
| [GDD.md](GDD.md) | Game design: vision, scope, current playable behavior |
| [MVP_CAMPUS_TOUR.md](MVP_CAMPUS_TOUR.md) | MVP game design (Vietnamese): campus tour, "Tuần đầu tân sinh viên" quest, journal, gate, save; build order in §10 |
| [UX_AUDIT.md](UX_AUDIT.md) | UX audit of the HUD, overlays and menus (2026-11-11): principles, findings, what was fixed |
| [CHAPTER_1.md](CHAPTER_1.md) | Chapter 1 design (Vietnamese, approved 2026-11-11): quest flow, card desk, album landmarks, items, keys, slices, asset track; replaces the MVP quest |
| [ARCHITECTURE.md](ARCHITECTURE.md) | What exists: gameplay layer, campus scene tree and build pipeline, FenceRow guide, player |
| [DESIGN_RATIONALE.md](DESIGN_RATIONALE.md) | Why: goals, dependency rules, patterns in use, deferred patterns and triggers |
| [PATTERN_DECISIONS.md](PATTERN_DECISIONS.md) | Decision log (PD-001…036); only `Accepted` rows may be implemented |
| [TESTING_STRATEGY.md](TESTING_STRATEGY.md) | Test layers, CI suites, Windows line-ending notes |
| [GAMEPLAY_LOOP_PLAYTEST.md](GAMEPLAY_LOOP_PLAYTEST.md) | Manual playtest of NPCs, dialogue and the first quest |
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

## History

Old playtests, audits, validation reports, prompts, `ROADMAP.md`, `ARCHITECTURE_PROPOSAL.md`,
`DESIGN_PATTERNS.md`, `FENCE_ROW.md` and `campus/UIT_RESEARCH.md` were removed or merged in the docs
consolidation. Recover any of them from Git history, e.g. `git log --diff-filter=D -- docs/`.
The legacy schematic campus is recoverable from commit `7087b09`.
