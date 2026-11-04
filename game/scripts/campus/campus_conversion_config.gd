class_name CampusConversionConfig
extends Resource
## Parameters for converting the Phase 01 3D campus export into Godot 2D coordinates.
## See docs/campus/COORDINATE_SYSTEM.md. Changing any value moves every generated object;
## re-import afterwards with the campus re-import tool.

enum OriginMode {
	## Origin = top-left corner of the exported top-down image frame (worldToImage.minX / minZ).
	IMAGE_FRAME,
	## Origin = custom_origin_xz (world X, world Z).
	CUSTOM,
}

## Godot pixels per Three.js scene unit. Real-world metres per unit are UNVERIFIED.
@export_range(1.0, 4096.0, 0.001, "or_greater") var pixels_per_unit: float = 256.0
@export var origin_mode: OriginMode = OriginMode.IMAGE_FRAME
## World (x, z) used as the 2D origin when origin_mode is CUSTOM.
@export var custom_origin_xz: Vector2 = Vector2.ZERO
## Extra rotation applied after scaling (degrees, clockwise on screen). 0 keeps image top = world −Z. No north claim.
@export_range(-180.0, 180.0, 0.001) var rotation_degrees: float = 0.0
## Folder with campus_layout.json, campus_metadata.json and assets_manifest.json.
@export_dir var data_dir: String = "res://data/campus_3d"
## Top-down reference render (not imported by Godot; loaded from disk in editor/desktop only).
@export_file("*.png") var reference_image_path: String = "res://references/campus_3d/campus_topdown.png"


func signature() -> String:
	return "ppu=%s;origin=%d;custom=%s,%s;rot=%s" % [
		var_to_str(pixels_per_unit), origin_mode,
		var_to_str(custom_origin_xz.x), var_to_str(custom_origin_xz.y), var_to_str(rotation_degrees),
	]
