# Documentation index

Start with [PROJECT_STATUS.md](PROJECT_STATUS.md) (current state, test results, next steps) and the
repository rules in [AGENTS.md](../AGENTS.md).

## Current

| Doc | Contents |
|---|---|
| [PROJECT_STATUS.md](PROJECT_STATUS.md) | Where the project stands, test baseline, phased roadmap, open owner items |
| [GDD.md](GDD.md) | Game design: vision, scope, current playable behavior |
| [ARCHITECTURE.md](ARCHITECTURE.md) | Gameplay layer, campus scene tree and build pipeline, player, FenceRow |
| [ARCHITECTURE_PROPOSAL.md](ARCHITECTURE_PROPOSAL.md) | Accepted design rationale for the gameplay layer |
| [PATTERN_DECISIONS.md](PATTERN_DECISIONS.md) | GoF pattern decision log (PD-001…017) |
| [DESIGN_PATTERNS.md](DESIGN_PATTERNS.md) | Evaluation of all 23 GoF patterns for this repo |
| [TESTING_STRATEGY.md](TESTING_STRATEGY.md) | Test layers, CI suites, Windows line-ending notes |
| [GAMEPLAY_LOOP_PLAYTEST.md](GAMEPLAY_LOOP_PLAYTEST.md) | Manual playtest of NPCs, dialogue and the first quest |
| [FENCE_ROW.md](FENCE_ROW.md) | `FenceRow` component guide |
| [CAMPUS_REFERENCE.md](CAMPUS_REFERENCE.md) | Evidence register: verified details and spatial unknowns |
| [ROADMAP.md](ROADMAP.md) | Sprint plan (status is tracked in PROJECT_STATUS.md) |

### Campus (`campus/`)

| Doc | Contents |
|---|---|
| [FULL_CAMPUS_PIXEL.md](campus/FULL_CAMPUS_PIXEL.md) | The main-scene pixel-art campus: run, rebuild, edit |
| [LAYOUT_WORKFLOW.md](campus/LAYOUT_WORKFLOW.md) | `Campus2DPrototype` re-import workflow |
| [COORDINATE_SYSTEM.md](campus/COORDINATE_SYSTEM.md) | 3D export → 2D conversion reference |
| [UIT_RESEARCH.md](campus/UIT_RESEARCH.md) | Campus evidence and sources |
| `UIT_BLUEPRINT.png`, `UIT_LANDMARKS.json` | Generated from `data/campus/uit_layout.json` by `tools/build_uit_campus.py` |

### Art (`art/`)

| Doc | Contents |
|---|---|
| [STYLE_GUIDE.md](art/STYLE_GUIDE.md) | Pixel-art style rules (provisional) |
| [ASSET_PIPELINE.md](art/ASSET_PIPELINE.md) | Folders, manifests, validation |
| [PIXEL_ART_WORKFLOW.md](art/PIXEL_ART_WORKFLOW.md) | Phase 03 code-drawn art tooling |
| `manifests/`, `ASSET_MANIFEST.json`, `asset_manifest.schema.json` | Art registry and its generated index |

## Archive (`archive/`)

One-off reports, superseded guides and old agent prompts, kept for provenance. Each starts with an
"Archived" note. Many describe the legacy schematic campus that was removed in the 2026-11-05 cleanup
(recoverable from commit `7087b09`).

- Playtests and reports: [DAY2_PLAYTEST](archive/DAY2_PLAYTEST.md), [DAY3_PLAYTEST](archive/DAY3_PLAYTEST.md),
  [UIT_ENTRANCE_PLAYTEST](archive/UIT_ENTRANCE_PLAYTEST.md), [UIT_FENCE_PLAYTEST](archive/UIT_FENCE_PLAYTEST.md),
  [UIT_SIGN_DETAIL](archive/UIT_SIGN_DETAIL.md), [CI_TROUBLESHOOTING](archive/CI_TROUBLESHOOTING.md)
- Audits: [REPOSITORY_AUDIT](archive/REPOSITORY_AUDIT.md) (GoF audit at `887eb24`),
  [REPOSITORY_SETUP](archive/REPOSITORY_SETUP.md)
- Campus: [CURRENT_MAP_AUDIT](archive/campus/CURRENT_MAP_AUDIT.md), [PHASE01_RUN_AND_EDIT](archive/campus/PHASE01_RUN_AND_EDIT.md),
  [PHASE01_VALIDATION](archive/campus/PHASE01_VALIDATION.md), [PHASE_02_VALIDATION](archive/campus/PHASE_02_VALIDATION.md),
  [UIT_LAYOUT](archive/campus/UIT_LAYOUT.md)
- Art: [ART_STYLE_GUIDE](archive/ART_STYLE_GUIDE.md) (initial notes), [CAMPUS_PHASE01_PROVENANCE](archive/art/CAMPUS_PHASE01_PROVENANCE.md),
  [PHASE_03_VALIDATION](archive/art/PHASE_03_VALIDATION.md)
- Prompts: [archive/prompts/](archive/prompts/) (Day 1–3 Codex prompts)
