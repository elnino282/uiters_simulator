class_name BuildingOcclusionController
extends Node
## Fades each campus building or sign as a whole when its foreground art covers the local player (PD-073).
## Detection still follows Y-sort and samples opaque art, so open courtyards and the front of a building stay clear.

signal occluded_changed(occluded: bool)

const UPPER_PREFIXES: PackedStringArray = ["Upper", "Porch"]
const OCCLUDED_ALPHA := 0.28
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

@export var player: Node2D
@export var building_roots: Array[NodePath] = []
@export var single_sprites: Array[NodePath] = []
@export var notice_boards: Array[NodePath] = []
@export var minigame_signs: Array[MinigameSign] = []
@export var canopies: Array[CanopyFade] = []
@export var silhouette: PlayerSilhouette
@export var fade_in_duration: float = 0.16
@export var fade_out_duration: float = 0.22

var _buildings: Array[Dictionary] = []
var _image_cache: Dictionary = {}
var _active_canopies: int = 0
var _occluded: bool = false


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


## Immediately evaluates occlusion at the player's current position (useful on spawn or in deterministic tests).
func refresh_now() -> void:
	_step(0.0, true)


func _process(delta: float) -> void:
	_step(delta, false)


func _step(delta: float, snap: bool) -> void:
	if player == null:
		return
	var feet := player.global_position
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
		if eased != prev_eased:
			for visual: CanvasItem in entry["visuals"]:
				visual.modulate.a = lerpf(1.0, OCCLUDED_ALPHA, eased)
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
		var visuals: Array[CanvasItem] = []
		for child in root_node.get_children():
			if child is Sprite2D and _is_upper_sprite(String(child.name)):
				sprites.append(child as Sprite2D)
				visuals.append(child as Sprite2D)
			elif child is Sprite2D and child.name == &"Base":
				visuals.append(child as Sprite2D)
		if not sprites.is_empty():
			_register_building(String(root_node.name), sprites, visuals, true)
	for path in single_sprites:
		var sprite := get_node_or_null(path) as Sprite2D
		if sprite != null:
			_register_building(String(sprite.name), [sprite], [sprite], true)
	for path in notice_boards:
		var board := get_node_or_null(path) as Sprite2D
		if board != null:
			_register_building(String(board.name), [board], [board])
	for sign in minigame_signs:
		if sign != null and sign.board_sprite != null:
			_register_building(String(sign.name), [sign.board_sprite], [sign])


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


func _register_building(label: String, sprites: Array[Sprite2D], visuals: Array[CanvasItem], building: bool = false) -> void:
	var items: Array[Dictionary] = []
	var bounds := Rect2()
	var has_bounds := false
	for sprite in sprites:
		var rect := _sprite_world_rect(sprite)
		if not has_bounds:
			bounds = rect
			has_bounds = true
		else:
			bounds = bounds.merge(rect)
		items.append({
			"sprite": sprite,
			"rect": rect,
			"image": _cached_image(sprite.texture),
		})
	_buildings.append({
		"name": label,
		"visuals": visuals,
		"building": building,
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
		var image := item["image"] as Image
		# A recessed facade can extend over the player's head even when their
		# feet are still on the pavement in front of it. Boards stand on posts.
		if entry["building"] and not sprite.is_pixel_opaque(sprite.to_local(feet)):
			continue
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
