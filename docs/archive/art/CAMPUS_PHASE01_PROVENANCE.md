# Phase 01 environment presentation provenance

> **Archived (repository cleanup, 2026-11-05).** Historical record kept for provenance. Paths, scenes, tests and results it describes may no longer exist: the legacy schematic campus (`main_legacy.tscn`, `CampusWorld`, `uit_entrance.tscn`, `ModularFence`) was removed and is recoverable from commit `7087b09`. Current docs: [docs/README.md](../../README.md).

Art source: **existing**. Generation route: **none**. No image model, paid API,
Forge art export, external art download or runtime generation call was used.
Existing textures were reused without modifying their pixels or prior manifests.

| Material | Reuse / review |
| --- | --- |
| `game/assets/world/campus_placeholder.svg` and TileSet | Existing seven atlas slots, reused for terrain and scaled shrub canopies; tree proxy is not a verified campus species |
| Existing entrance PNGs | Existing user-derived gate/booth/sign scenes retained; retractable-gate texture reused for a provisional rear gate |
| Existing A–E shell drawing | Existing colors, seams and recesses retained; rendering anchor moved for nested Y sorting; geometry remains generic |
| New facility scenes | Temporary scene presentation: simple colored surfaces/lines, existing texture reuse, generated Godot labels and separate colliders; no new bitmap asset |
| Blueprint | Authored diagram generated from our layout JSON using Pillow; documentation only, no reference-image texture or satellite tracing |
| Runtime captures | Native Godot Compatibility render; documentation/QA, not approved production sprites |

The new native scene primitives are temporary engineering blockout presentation,
not Forge-generated sprites or an art approval. No raster production export was
created, so no new runtime PNG registration is needed. Existing reference hashes,
rights and owner review notes remain intact. The underlying texture rights are
the existing records, not newly inferred rights. Campus accuracy and visual
approval remain pending even where tests pass.

Capability check: `game/.godot/phase01_doctor.json`, overall WARN, 0 FAIL,
1 WARN, 8 MISSING optional capabilities. Verbatim warning `python.path`:
`other python.exe on PATH: ~/AppData/Local/Microsoft/WindowsApps/python.exe`.
No numeric threshold/file-specific finding was supplied. The alternate PATH
entry was not used. No missing optional media capability was installed.
