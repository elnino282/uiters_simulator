# Phase 01 campus 3D export — provenance

These files are copied unchanged from the Phase 01 extraction. Do not edit them by hand: re-export in the
source repository, copy the new files here, update this table, then run the campus re-import tool
(see `docs/campus/LAYOUT_WORKFLOW.md`).

- Source repository: `ai-website-cloner-template` (UIT 3D campus website), branch
  `claude/uit-campus-3d-layout-extract-45c907`, commit `2d138e2`, folder `references/campus_3d/`
- Exported: `2026-11-04T18:35:54.342Z` (`exportedAt`, identical in all three JSON files)
- Model: `public/sites/uit/Models/NewMap.glb`, sha256 `adf68211b928…` (full value in `campus_metadata.json` → `sourceVersion.model.sha256`)
- Schema: `1.0.0`. Real-world scale and geographic north: **UNVERIFIED** (see metadata)
- Copied into this repository: 2026-11-05

| File | sha256 |
|---|---|
| campus_layout.json | 63db6a2976818641d51f1a3ab4364be3eba3adefaff789a7c714493c496c96d3 |
| campus_metadata.json | 9c4a10d5071dbd8d07261211c2483f7179f747fc194db8749e1d2c8d2d910930 |
| assets_manifest.json | 95391109a16ad8427b80b3f2dc9139c3e960a5186f8dfb28f7e5967964d00dd1 |
| ../../references/campus_3d/campus_topdown.png | 76e1eca26d3a06f1b6118ca7b41724932c3be380252e1f7fcc4378ede4a59667 |
| ../../references/campus_3d/footprint_overlay.png | 892d8ba2cd6a07992e29f0eb6596842c02b96b53757d663e8b88fd4dd2e6fd96 |

`campus_conversion.tres` is not part of the export; it holds this project's conversion parameters.
The reference PNGs live in `game/references/campus_3d/` (`.gdignore`: never imported or exported).
