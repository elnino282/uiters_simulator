# CI validation fixes — 2026-11-04

> **Archived (repository cleanup, 2026-11-05).** Historical record kept for provenance. Paths, scenes, tests and results it describes may no longer exist: the legacy schematic campus (`main_legacy.tscn`, `CampusWorld`, `uit_entrance.tscn`, `ModularFence`) was removed and is recoverable from commit `7087b09`. Current docs: [docs/README.md](../README.md).

Local reproduction used the same repository checks and Godot 4.7.2 scripts as
GitHub Actions. After GitHub CLI login, remote logs confirmed both failures:
Godot run `41820268900` failed three Building E access checks; asset run
`41820268831` rejected the stale `uit_campus_layout.tres`. Both runs tested
commit `796753c8735d79c2034ecb94c18964011dc06ee7`, before these local fixes.

- `build_uit_campus.py --check` rejected a Godot-resaved layout resource.
  Regenerated only `game/data/world/uit_campus_layout.tres` from canonical data:
  restored the generator header and explicit default anchors, removed editor-
  inserted dependency UID metadata. Building coordinates/footprints are unchanged.
- FenceRow tests assumed the reusable scene's editable defaults were five
  segments at unit scale. The fixture now sets its own count, spacing and scale
  before entering the tree; production defaults remain as authored.
- Entrance `FenceRow2` blocked the paved route and front approach to Building E
  and east parking. Its local Y moved from approximately -1 to 32. No fence
  piece was removed; original X, scale and count are retained.
- The Godot workflow now includes the FenceRow regression, read-only token
  permissions and a ten-minute job timeout. Existing regression gates remain.

Checks: repository validator and generated-data check pass; all 21 Python tests
pass. Godot suites: player 78, entrance 35, campus 349, Phase 01 45 and FenceRow
840 checks pass. Linux download/execution and the hosted Actions run still need
verification after pushing; these results are local Windows validation.

After intentionally editing canonical geography, run
`python tools/build_uit_campus.py` before committing. Avoid saving generated
resources directly in Godot; re-run `--check` if the editor resaves them.
