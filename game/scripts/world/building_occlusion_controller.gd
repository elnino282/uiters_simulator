class_name BuildingOcclusionController
extends Node
## Y-sort-aware pixel window controller for campus buildings (PD-073): a small window with a dithered rim opens in
## the wall around the player by growing; nothing is blurred or half transparent (owner, 2026-11-28).
## Assigns one shared ShaderMaterial per building to its Upper*/Porch sprites at runtime without modifying generated
## CampusPixelArt.tscn or breaking PD-024..030 and PD-118 Y-sorting.
## A building fades only when an opaque pixel of a sprite with pivot_y > player_feet_y actually covers the player's
## 16x32 body, preventing false positives in front of buildings or inside concave courtyards (Tòa A, Tòa B, Tòa C).

signal occluded_changed(occluded: bool)

const SHADER: Shader = preload("res://assets/campus/building_occlusion.gdshader")
const UPPER_PREFIXES: PackedStringArray = ["Upper", "Porch"]
## Sample points relative to the player's ground pivot (feet at (0, 0), head top at -24).
const BODY_SAMPLES: Array[Vector2] = [
	Vector2(0.0, -2.0),
	Vector2(-5.0, -10.0),
	Vector2(5.0, -10.0),
	Vector2(0.0, -16.0),
	Vector2(0.0, -22.0),
]
const BODY_RECT_OFFSET := Vector2(-8.0, -24.0)
const BODY_RECT_SIZE := Vector2(16.0, 26.0)
## A move longer than this in one frame is an arrival (a door, Đi nhanh), not a walk: the window is there at once.
const ARRIVAL_DISTANCE := 64.0

@export var player: Node2D
@export var building_roots: Array[NodePath] = []
@export var canopies: Array[CanopyFade] = []
@export var silhouette: PlayerSilhouette
@export var fade_in_duration: float = 0.16
@export var fade_out_duration: float = 0.22
@export var body_center_offset: Vector2 = Vector2(0.0, -14.0)
@export var outer_radii: Vector2 = Vector2(30.0, 38.0)
@export_range(0.1, 0.9) var inner_ratio: float = 0.6

var _buildings: Array[Dictionary] = []
var _image_cache: Dictionary = {}
var _active_canopies: int = 0
var _occluded: bool = false
var _last_feet: Vector2 = Vector2.ZERO


func _ready() -> void:
	_setup_buildings()
	_setup_canopies()
	if player != null:
		refresh_now()


func is_occluded() -> bool:
	return _occluded


func building_count() -> int:
	return _buildings.size()


func building_name(index: int) -> String:
	return str(_buildings[index].get("name", "")) if index >= 0 and index < _buildings.size() else ""


func building_fade(index: int) -> float:
	return float(_buildings[index].get("eased", 0.0)) if index >= 0 and index < _buildings.size() else 0.0


func building_occluded(index: int) -> bool:
	return bool(_buildings[index].get("occluded", false)) if index >= 0 and index < _buildings.size() else false


## How many sprite pictures have been read back so far (one per texture, the first time the player's body meets it).
func read_image_count() -> int:
	return _image_cache.size()


## Immediately evaluates occlusion at the player's current position (useful on spawn or in deterministic tests).
func refresh_now() -> void:
	_step(0.0, true)


func _process(delta: float) -> void:
	_step(delta, player != null and player.global_position.distance_to(_last_feet) > ARRIVAL_DISTANCE)


func _step(delta: float, snap: bool) -> void:
	if player == null:
		return
	var feet := player.global_position
	_last_feet = feet
	var center := feet + body_center_offset
	var body_rect := Rect2(feet + BODY_RECT_OFFSET, BODY_RECT_SIZE)
	var any_building := false
	for entry in _buildings:
		var covered := _is_building_covering(entry, feet, body_rect)
		entry["occluded"] = covered
		if covered:
			any_building = true
		var target := 1.0 if covered else 0.0
		var linear: float = entry["linear"]
		if snap:
			linear = target
		else:
			var duration := fade_in_duration if covered else fade_out_duration
			linear = move_toward(linear, target, delta / maxf(duration, 0.001))
		entry["linear"] = linear
		var eased := linear * linear * (3.0 - 2.0 * linear)
		var prev_eased: float = entry["eased"]
		entry["eased"] = eased
		if eased > 0.001 or prev_eased > 0.001:
			var mat := entry["material"] as ShaderMaterial
			mat.set_shader_parameter(&"player_center_world", center)
			mat.set_shader_parameter(&"player_feet_y", feet.y)
			mat.set_shader_parameter(&"fade_strength", eased)
	var now_occluded := any_building or _active_canopies > 0
	if now_occluded != _occluded:
		_occluded = now_occluded
		if silhouette != null:
			silhouette.set_occluded(_occluded)
		occluded_changed.emit(_occluded)


func _setup_buildings() -> void:
	_buildings.clear()
	for path in building_roots:
		var root_node := get_node_or_null(path)
		if root_node == null:
			continue
		var sprites: Array[Sprite2D] = []
		for child in root_node.get_children():
			if child is Sprite2D and _is_upper_sprite(String(child.name)):
				sprites.append(child as Sprite2D)
		if not sprites.is_empty():
			_register_building(String(root_node.name), sprites)


func _setup_canopies() -> void:
	_active_canopies = 0
	for canopy in canopies:
		if canopy == null:
			continue
		if canopy.is_faded():
			_active_canopies += 1
		if not canopy.faded_changed.is_connected(_on_canopy_faded_changed):
			canopy.faded_changed.connect(_on_canopy_faded_changed)


func _on_canopy_faded_changed(faded: bool) -> void:
	_active_canopies = maxi(_active_canopies + (1 if faded else -1), 0)
	if player == null:
		var now_occluded := _active_canopies > 0
		if now_occluded != _occluded:
			_occluded = now_occluded
			if silhouette != null:
				silhouette.set_occluded(_occluded)
			occluded_changed.emit(_occluded)


func _register_building(label: String, sprites: Array[Sprite2D]) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"fade_strength", 0.0)
	mat.set_shader_parameter(&"outer_radii", outer_radii)
	mat.set_shader_parameter(&"inner_ratio", inner_ratio)
	var items: Array[Dictionary] = []
	var bounds := Rect2()
	var has_bounds := false
	for sprite in sprites:
		sprite.material = mat
		var rect := _sprite_world_rect(sprite)
		if not has_bounds:
			bounds = rect
			has_bounds = true
		else:
			bounds = bounds.merge(rect)
		items.append({
			"sprite": sprite,
			"rect": rect,
		})
	_buildings.append({
		"name": label,
		"material": mat,
		"bounds": bounds,
		"items": items,
		"linear": 0.0,
		"eased": 0.0,
		"occluded": false,
	})


func _is_building_covering(entry: Dictionary, feet: Vector2, body_rect: Rect2) -> bool:
	var bounds: Rect2 = entry["bounds"]
	if not bounds.intersects(body_rect):
		return false
	var items: Array = entry["items"]
	for item: Dictionary in items:
		var sprite := item["sprite"] as Sprite2D
		if sprite == null or not sprite.is_visible_in_tree():
			continue
		if sprite.global_position.y <= feet.y:
			continue
		var rect: Rect2 = item["rect"]
		if not rect.intersects(body_rect):
			continue
		# Read here, the first time the player's body meets this sprite, not for every building when the level loads:
		# reading a texture back from the GPU is slow (a phone's browser most of all) and the picture stays in memory.
		var image := _cached_image(sprite.texture)
		if image == null:
			return true
		if _sprite_has_opaque_sample(sprite, image, feet):
			return true
	return false


func _sprite_has_opaque_sample(sprite: Sprite2D, image: Image, feet: Vector2) -> bool:
	var region := sprite.region_rect if sprite.region_enabled else Rect2(Vector2.ZERO, Vector2(image.get_size()))
	var origin := sprite.global_position + sprite.offset
	if sprite.centered:
		origin -= region.size * 0.5
	var img_w := image.get_width()
	var img_h := image.get_height()
	for sample_offset in BODY_SAMPLES:
		var local := (feet + sample_offset) - origin
		if local.x < 0.0 or local.y < 0.0 or local.x >= region.size.x or local.y >= region.size.y:
			continue
		var px := int(region.position.x + local.x)
		var py := int(region.position.y + local.y)
		if px >= 0 and py >= 0 and px < img_w and py < img_h:
			if image.get_pixel(px, py).a > 0.5:
				return true
	return false


func _cached_image(texture: Texture2D) -> Image:
	if texture == null:
		return null
	var key := texture.resource_path if not texture.resource_path.is_empty() else str(texture.get_instance_id())
	if _image_cache.has(key):
		return _image_cache[key] as Image
	var img := texture.get_image()
	if img != null and img.is_compressed():
		img.decompress()
	_image_cache[key] = img
	return img


static func _sprite_world_rect(sprite: Sprite2D) -> Rect2:
	var tex_size := sprite.region_rect.size if sprite.region_enabled else (sprite.texture.get_size() if sprite.texture != null else Vector2.ZERO)
	var origin := sprite.global_position + sprite.offset
	if sprite.centered:
		origin -= tex_size * 0.5
	return Rect2(origin, tex_size)


static func _is_upper_sprite(node_name: String) -> bool:
	for prefix in UPPER_PREFIXES:
		if node_name.begins_with(prefix):
			return true
	return false
