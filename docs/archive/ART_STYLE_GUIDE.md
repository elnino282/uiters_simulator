# Art Style Guide — Initial

> **Archived (repository cleanup, 2026-11-05).** Historical record kept for provenance. Paths, scenes, tests and results it describes may no longer exist: the legacy schematic campus (`main_legacy.tscn`, `CampusWorld`, `uit_entrance.tscn`, `ModularFence`) was removed and is recoverable from commit `7087b09`. Current docs: [docs/README.md](../README.md).

Production extension: see [art/STYLE_GUIDE.md](../art/STYLE_GUIDE.md) for the proposed
shared palette and 3/4-view rules, and [art/ASSET_PIPELINE.md](../art/ASSET_PIPELINE.md)
for manifests, provenance and approval. The original placeholder notes below
remain applicable; no existing artwork was recolored or moved.
- Reference canvas 640x360; nearest filtering; tile grid 16x16.
- Favor readable silhouettes and controlled palette; avoid scaling pixel assets with non-integer factors when possible.
- Player target sprite 16x24 or 16x32, finalized after an art test.
- Day 2 player uses an original 16x24 pixel-grid SVG atlas at `game/assets/player/player_placeholder.svg`, created for this repository without third-party assets. It is placeholder art, not the final character style. Atlas rows are down/up/left/right; columns are idle/stride A/passing/stride B. Walking plays columns 1,2,3,2. World geometry remains procedural.
- AI-generated images are concepts, not guaranteed tileable production sprites.
- Keep provenance and licensing notes for all external assets.
