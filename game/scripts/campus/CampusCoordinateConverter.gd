class_name CampusCoordinateConverter
extends RefCounted
## Deterministic world (Three.js, +Y up, ground X/Z) ↔ Godot 2D conversion.
##   godot = R(rotation) · ((x − origin_x, z − origin_z) × pixels_per_unit)
##   world = R(−rotation) · godot / pixels_per_unit + origin
## World X maps to Godot +x and world Z to Godot +y (screen down), exactly like the exported
## image (top = −Z). The mapping is a similarity transform: no mirroring, no shear, no tile snapping.
## Godot Vector2 is 32-bit; positions within a few thousand pixels keep ~1e-3 px precision.

var pixels_per_unit: float = 256.0
var rotation: float = 0.0
## World X/Z of the 2D origin.
var origin_x: float = 0.0
var origin_z: float = 0.0
## Image frame from campus_metadata.json → worldToImage.
var image_min_x: float = 0.0
var image_min_z: float = 0.0
var image_units_per_pixel: float = 1.0
var image_size: Vector2i = Vector2i.ZERO
var config_signature: String = ""
var errors: PackedStringArray = []


## Builds a converter from parsed metadata. Check `errors` before use.
static func from_metadata(metadata: Dictionary, config: CampusConversionConfig) -> CampusCoordinateConverter:
	var c := CampusCoordinateConverter.new()
	var axes: Dictionary = metadata.get("axes", {})
	var up: Array = axes.get("worldUp", [])
	var plane: Array = axes.get("groundPlane", [])
	if up.size() != 3 or float(up[0]) != 0.0 or float(up[1]) != 1.0 or float(up[2]) != 0.0:
		c.errors.append("metadata.axes.worldUp must be [0, 1, 0]; got %s" % [up])
	if plane != ["X", "Z"]:
		c.errors.append("metadata.axes.groundPlane must be [\"X\", \"Z\"]; got %s" % [plane])
	var mapping: Dictionary = metadata.get("worldToImage", {})
	var image: Dictionary = metadata.get("image", {})
	for key in ["minX", "minZ", "unitsPerPixel"]:
		if typeof(mapping.get(key)) != TYPE_FLOAT and typeof(mapping.get(key)) != TYPE_INT:
			c.errors.append("metadata.worldToImage.%s missing" % key)
	if not c.errors.is_empty():
		return c
	c.image_min_x = float(mapping.minX)
	c.image_min_z = float(mapping.minZ)
	c.image_units_per_pixel = float(mapping.unitsPerPixel)
	c.image_size = Vector2i(int(image.get("width", 0)), int(image.get("height", 0)))
	c.pixels_per_unit = config.pixels_per_unit
	c.rotation = deg_to_rad(config.rotation_degrees)
	if config.origin_mode == CampusConversionConfig.OriginMode.IMAGE_FRAME:
		c.origin_x = c.image_min_x
		c.origin_z = c.image_min_z
	else:
		c.origin_x = config.custom_origin_xz.x
		c.origin_z = config.custom_origin_xz.y
	if c.pixels_per_unit <= 0.0:
		c.errors.append("pixels_per_unit must be > 0")
	c.config_signature = config.signature()
	return c


func xz_to_2d(x: float, z: float) -> Vector2:
	return Vector2((x - origin_x) * pixels_per_unit, (z - origin_z) * pixels_per_unit).rotated(rotation)


func to_2d(world: Vector3) -> Vector2:
	return xz_to_2d(world.x, world.z)


## Converts a JSON [x, y, z] position array.
func position_to_2d(p: Array) -> Vector2:
	return xz_to_2d(float(p[0]), float(p[2]))


## Converts a JSON ring of [x, z] pairs.
func ring_to_2d(ring: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(ring.size())
	for i in ring.size():
		out[i] = xz_to_2d(float(ring[i][0]), float(ring[i][1]))
	return out


## Inverse: Godot 2D → world (x, z).
func to_world_xz(p: Vector2) -> Vector2:
	var q := p.rotated(-rotation) / pixels_per_unit
	return Vector2(q.x + origin_x, q.y + origin_z)


## Three.js yaw about +Y (maps local +X to (cos θ, −sin θ) in X/Z) → Godot Node2D.rotation.
func rotation_to_2d(rotation_y: float) -> float:
	return -rotation_y + rotation


func rotation_to_world(rotation_2d: float) -> float:
	return -(rotation_2d - rotation)


func image_px_to_2d(px: Vector2) -> Vector2:
	return xz_to_2d(image_min_x + px.x * image_units_per_pixel, image_min_z + px.y * image_units_per_pixel)


func to_image_px(p: Vector2) -> Vector2:
	var w := to_world_xz(p)
	return Vector2((w.x - image_min_x) / image_units_per_pixel, (w.y - image_min_z) / image_units_per_pixel)


## Transform placing the reference image (pixel space) into Godot 2D.
func image_transform() -> Transform2D:
	var s := image_units_per_pixel * pixels_per_unit
	return Transform2D(rotation, Vector2(s, s), 0.0, image_px_to_2d(Vector2.ZERO))


## 2×2 linear part determinant; > 0 means orientation (no mirroring) is preserved.
func determinant() -> float:
	var a := xz_to_2d(origin_x + 1.0, origin_z) - xz_to_2d(origin_x, origin_z)
	var b := xz_to_2d(origin_x, origin_z + 1.0) - xz_to_2d(origin_x, origin_z)
	return a.x * b.y - a.y * b.x


func describe() -> String:
	return "pixels_per_unit=%s origin=(%s, %s) rotation_deg=%s image_frame=(%s, %s) image_upp=%s" % [
		pixels_per_unit, origin_x, origin_z, rad_to_deg(rotation), image_min_x, image_min_z, image_units_per_pixel]
