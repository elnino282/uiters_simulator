# FenceRow

Open `game/scenes/tests/fence_row_demo.tscn` in Godot and press F6 to review the
five-segment row with six shared pillars beside the existing player. This is a
standalone test. (The earlier static `ModularFence` module was test-only and was removed in the
2026-11-05 cleanup; `FenceRow` is the fence component used by the campus.) The separate pillar/segment scenes did not exist when requested, so
they were created from the existing runtime textures without changing any PNG.

## Use in the editor

1. Drag `res://scenes/world/entrance/fence_row.tscn` under UITEntrance or another
   Y-sorted Node2D parent in your scene.
2. Select the row in the Scene tree. Set **Segment Count** and **Spacing** in
   Inspector. The `@tool` script previews changes without running the game.
3. Move the row by its root. Ctrl+D duplicates the complete row with independent
   settings; Delete removes the row and every generated collider.
4. Save, reopen, and run: settings reconstruct the same arrangement.

The root is the first pillar's ground anchor; the row extends right. Count N
creates N segments and N+1 pillars, including one pillar when N=0. Count is
limited to 0–128. Spacing is pillar-center distance, 16–512px in 2px steps; odd
values entered by code round to an even value. Default spacing is 104px.
Pillars keep fixed 16x40 canvases with 12x6 ground colliders. There is only one
pillar at each position, with no overlapping pillar footprints at any supported
spacing. Adjacent pieces intentionally overlap at their small connection edges
to avoid visual/collision cracks; pillars themselves never duplicate or overlap.

Segments use a repeating/cropped Sprite2D region of width `spacing - 8`, not a
scaled sprite. This preserves native pixels; custom spacing can cut the picket
pattern at the ends underneath pillars. Inspect nondefault spacing visually.
Each segment has its own matching ground collider. Each pillar and segment is
a separate StaticBody2D on layer 2/mask 0, with nearest filtering and a bottom
ground anchor. The row's nested Y sort includes each piece against the player.

Generated children have no scene owner, so they aren't saved as duplicate nodes.
They are rebuilt after Inspector edits and when instantiated. Don't hand-edit
or delete generated children: the next rebuild restores them. For bespoke
layouts, place `fence_pillar.tscn` and `fence_segment.tscn` individually instead.
This version makes straight horizontal rows; corners, slopes, omitted interior
pillars, and editor transform scaling/rotation are outside its pixel-grid design.

## Files

- `game/scripts/world/fence_row.gd`: coalesced deferred editor/runtime assembly.
- `game/scripts/world/fence_segment.gd`: native-pixel region and local collision.
- `game/scenes/world/entrance/fence_row.tscn`: reusable row root.
- `game/scenes/world/entrance/fence_pillar.tscn`: independent pillar + collision.
- `game/scenes/world/entrance/fence_segment.tscn`: independent span + collision.
- `game/scenes/tests/fence_row_demo.tscn`: five-segment approval scene.
- `game/tests/fence_row_test.gd`: lifecycle, geometry, physics and capture checks.

## Validation and limits

Godot 4.7.2 Compatibility: editor import/parse passed; opening the demo with the
normal editor and `--quit-after 120` was clean. Headless runtime checks: 840
passed. Compatibility render test: 841 passed including capture. The checks cover
count/spacing changes, unique pillar positions, independent colliders, physics
across all joins, movement, duplicate isolation, pack/reinstantiate, deletion,
zero segments and minimum spacing.

The same test under `--editor --script` confirmed `editor_hint=true` and passed
840 checks. That custom editor/SceneTree harness reports shutdown leaks despite
passing: 6 Canvas, 207 CanvasItem, 413 ObjectDB instances, 4 resources still in
use, and RID allocations for 57 bodies, 27 shapes, 6 viewports, 11 textures,
1 scenario, 83 shaped texts and 1 font. The first early-exit attempt also aborted
the filesystem scan; waiting for scan completion removed that warning but not
the shutdown leaks. Normal editor demo validation and runtime tests were clean.
Human Inspector dragging/undo review remains recommended.

Repository validator passed at the time (2026-11-04). Current results for every suite are in
`docs/PROJECT_STATUS.md`. Browser/macOS checks were not run.

Run from repository root, replacing `godot` with the installed executable:

```powershell
godot --headless --path game --editor --quit
godot --headless --path game --script res://tests/fence_row_test.gd
godot --path game --script res://tests/fence_row_test.gd -- --preview
godot --path game res://scenes/tests/fence_row_demo.tscn
```

Actual renderer capture:
`game/art_source/uit_fence_review_v1/integration_preview/fence_row_demo.png`.
Next: approve the row appearance, then place rows in the campus deliberately.
