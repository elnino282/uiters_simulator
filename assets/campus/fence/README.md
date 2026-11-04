# UIT fence review candidates

> **Status update (2026-11-05 cleanup):** these originals were later approved and integrated. Their
> half-resolution runtime copies are `game/assets/campus/fence/uit_fence_{fence,pillar}_v01.png`
> (made by `tools/prepare_uit_fence.py`, manifests `uit_fence_*_review_v1`, status `integrated`) and
> are drawn by `FenceRow`. The note below is the original review record.

Awaiting user approval. These files are outside the Godot project; no scene,
resource, import setting or collision shape was changed.

- `uit_fence_pillar_v01.png`: RGBA, 32x80, bottom anchor (16,80).
- `uit_fence_fence_v01.png`: RGBA, 192x64, bottom anchor (96,64).
- Fence repeats every 192 pixels. Align sprite canvas bottoms. The pillar cap
  overhang may overlap the adjoining fence; preview uses 8 pixels of overlap.
- `review_preview.png`: nearest-neighbor enlargement; bottom row shows two bare
  fence spans joined with no pillar hiding the seam.

Generated with Codex built-in image_gen, then Forge palette processing. No paid
external image API was called. Model identifier and price were not returned.
20-color shared candidate palette, binary alpha, no dithering. Pastel yellow and
clean white are proposed palette additions awaiting visual review.

Prompts, original generated sources, finish scripts, palette and QA are in
`game/art_source/uit_fence_review_v1/`. Reference photo is in
`game/references/uit_fence_review_v1/`. Rights and campus identity/measurements
are not independently verified. Freshly renovated condition is an artistic
request, not evidence of current campus condition.

Measured QA: pillar uses 5 colors; fence uses 15. Both have 0 partial-alpha
pixels. Fence boundary mismatch is 0 pixels. Matching boundary columns do not
certify the rhythm or masonry across the join; inspect the repeated preview.
Palette apply reports pass, with max_delta_e gate skipped (no threshold set).
The capability diagnostic warns `python.path`: another python.exe on PATH is
the WindowsApps launcher. Missing video/SVG tools are unused by this workflow.

Before integration: approve appearance, palette, proportions, scale and joins.
Then export approved assets under game/assets/ and separately verify Godot
filtering, collision and occlusion. No engine integration or gameplay was tested.

Validation: `python tools/validate_repo.py` passed. Unit tests: 20 passed,
1 failed (`test_deliverables_match_canonical_data`) because the existing
`game/data/world/uit_campus_layout.tres` differs from its generator output.
Neither that resource nor its generator was changed in this art task.
