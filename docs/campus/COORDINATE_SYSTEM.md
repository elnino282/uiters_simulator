# Campus coordinate system (Phase 02)

How the Phase 01 3D campus export (`game/data/campus_3d/`) maps into Godot 2D for
`scenes/campus/Campus2DPrototype.tscn`. Implementation: `game/scripts/campus/CampusCoordinateConverter.gd`.
Parameters: `game/data/campus_3d/campus_conversion.tres` (`CampusConversionConfig`).

## Source space (read from `campus_metadata.json`)

| Item | Value | Status |
|---|---|---|
| World up | `axes.worldUp` = +Y | Verified by Phase 01 (ground normal ≈ (0, 1, 0)) |
| Ground plane | `axes.groundPlane` = X, Z | Verified |
| Units | Three.js scene units | **Real-world scale UNVERIFIED** (estimate 20–30 m/unit) |
| North | — | **UNVERIFIED**; image top is −Z, not north |
| Image frame | `worldToImage.minX/minZ/unitsPerPixel`, 4096×3961 px | Exact (export camera) |

The converter refuses metadata whose up axis or ground plane differ; it never guesses axes.

## Forward and inverse transform

```
godot = R(rotation) · ((x − origin_x) × ppu, (z − origin_z) × ppu)
world = R(−rotation) · godot / ppu + origin              (x, z)
rotation_2d = −rotationY + rotation                      (Three.js yaw → Node2D.rotation)
```

- World **X → Godot +x**, world **Z → Godot +y** (screen down). This is the same orientation as the
  exported image (top = −Z), so the 2D layout and the reference render match without flipping.
- It is a similarity transform: uniform scale, optional rotation, translation. Determinant > 0, so
  nothing is mirrored; relative distances and angles are preserved exactly.
- Three.js yaw θ maps local +X to (cos θ, −sin θ) in X/Z. In Godot, φ maps +X to (cos φ, sin φ),
  so φ = −θ (plus the configured rotation).
- Height (world Y) has no 2D axis. It is kept in the layout data (`worldBounds`, `orientedBounds.yMin/yMax`)
  for later ¾-view sprite offsets and y-sorting.
- Nothing is snapped to tiles. Godot `Vector2` is 32-bit: positions keep about 1e-3 px precision
  across the ~4,500 px campus; the round-trip test allows 1e-4 world units.

## Parameters (`campus_conversion.tres`)

| Property | Default | Meaning |
|---|---|---|
| `pixels_per_unit` | **256** | Godot px per scene unit. Chosen so the first 13×14 px player (now a 24×32 sprite with a 12×8 px foot box) is ≈1.3 m wide *if* a unit is ≈25 m. Not a survey value. |
| `origin_mode` | `IMAGE_FRAME` | 2D origin = top-left of the Phase 01 image frame (`minX`, `minZ`). `CUSTOM` uses `custom_origin_xz`. |
| `custom_origin_xz` | (0, 0) | World (x, z) used as origin in `CUSTOM` mode. |
| `rotation_degrees` | 0 | Extra rotation after scaling. Keep 0 until north is verified. |
| `data_dir` | `res://data/campus_3d` | Folder with the three JSON files. |
| `reference_image_path` | `res://references/campus_3d/campus_topdown.png` | Overlay image (editor/desktop only). |

With the defaults, 1 image pixel = `unitsPerPixel × ppu` = 1.103 Godot px. The campus frame is
4,518 × 4,369 px, which is about 282 × 273 tiles of 16 px.

Changing any parameter moves every generated object consistently. Re-import afterwards. The config
signature is part of every object's source hash, so all objects are regenerated.

## Image ↔ 2D (reference overlay)

```
2d = R(rotation) · ((minX + px·upp − origin_x) × ppu, (minZ + py·upp − origin_z) × ppu)
```

`CampusCoordinateConverter.image_transform()` returns this as a `Transform2D`. The re-import tool writes it
to `ReferenceOverlay.transform`, so the overlay is placed from the documented mapping and never aligned
by eye. `to_image_px()` is the inverse, used for debugging and validation.

## API

| Method | Purpose |
|---|---|
| `from_metadata(metadata, config)` | Build and validate; check `errors` |
| `xz_to_2d(x, z)`, `to_2d(Vector3)`, `position_to_2d([x,y,z])`, `ring_to_2d([[x,z]…])` | World → 2D |
| `to_world_xz(Vector2)` | 2D → world (x, z) |
| `rotation_to_2d(rotY)`, `rotation_to_world(rot2d)` | Yaw conversion |
| `image_px_to_2d(px)`, `to_image_px(p)`, `image_transform()` | Image mapping |
| `determinant()`, `describe()` | Validation and debugging |
