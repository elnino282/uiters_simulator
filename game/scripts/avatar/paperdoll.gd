class_name Paperdoll
extends Node2D
## A 24x32 padded semi-chibi character drawn from synchronized layers (G4, G12d, PD-078):
## body → bottom → top → lanyard → bag → held → hair → glasses → accessory, with direction-aware sibling ordering
## so backpacks sit cleanly over the back/hair when facing up and right-hand props tuck behind the torso when facing left.
## Sheet layout: 12 columns (idle0, idle1, blink, walk0..5, sit, raise_hand, item_overhead) x 4 rows (down, left, right, up).

const CELL_SIZE := Vector2i(24, 32)
const CELL_OFFSET := Vector2(-12.0, -24.0)
const COLUMNS := 12
const ROWS := 4
const ROW_OF := {&"down": 0, &"left": 1, &"right": 2, &"up": 3}
const FACING_VECTOR := {&"down": Vector2.DOWN, &"left": Vector2.LEFT, &"right": Vector2.RIGHT, &"up": Vector2.UP}
const BLINK_COLUMN := 2
const WALK_COLUMNS := [3, 4, 5, 6, 7, 8]
const SIT_COLUMN := 9
const RAISE_HAND_COLUMN := 10
const ITEM_OVERHEAD_COLUMN := 11
const WALK_FPS := 9.0
## Idle breathing & blink cycle: idle0 holds, idle1 dips gently, blink closes eyes briefly.
const IDLE_SECONDS := [1.2, 0.4]
const BLINK_PERIOD := 3.6
const BLINK_DURATION := 0.14
## Top of the head above the origin (labels and markers sit on it).
const HEAD_TOP := 24.0
const OVERHEAD_ICON_OFFSET := Vector2(0.0, -34.0)

## Local draw order per direction [down, left, right, up]. All these sprites share the character's world depth.
const LAYER_ORDER := {
	&"body":      [0, 0, 0, 0],
	&"bottom":    [1, 1, 1, 1],
	&"top":       [2, 2, 2, 2],
	&"lanyard":   [3, 3, 3, 3],
	&"bag":       [4, 8, 8, 8],
	&"held":      [5, 5, 5, -1],
	&"hair":      [6, 6, 6, 6],
	&"glasses":   [7, 7, 7, 7],
	&"accessory": [9, 9, 9, 9],
}

@export var catalog: AvatarCatalog = preload("res://data/avatar/avatar_catalog.tres")
## The speed (px/s) at which the walk plays at WALK_FPS; slower movement (a half-pushed joystick) steps slower (GF-07).
var full_speed: float = 120.0

var facing: StringName = &"down"
var walking: bool = false
var sitting: bool = false
var raising_hand: bool = false:
	set(value):
		if raising_hand == value:
			return
		raising_hand = value
		_update_frame()
var look: AvatarLook = AvatarLook.new()
var _time: float = 0.0
## Share of WALK_FPS the walk plays at, from the last update_motion: clamped to 0.35..1.0.
var _speed_ratio: float = 1.0
var _celebrate_left: float = 0.0
var _clap_left: float = 0.0
var _overhead_sprite: Sprite2D
var _ordered_row: int = -1
## The sheet frame the layers show now (-1 before the first): _update_frame() sets the layers only when it changes, not
## every frame of a character standing still (PERF-06).
var _shown_frame: int = -1

@onready var _material: ShaderMaterial = (material as ShaderMaterial).duplicate() as ShaderMaterial
@onready var _layers: Dictionary = {
	&"body": $Body, &"bottom": $Bottom, &"top": $Top, &"lanyard": $Lanyard, &"bag": $Bag, &"held": $Held,
	&"hair": $Hair, &"glasses": $Glasses, &"accessory": $Accessory,
}


func _ready() -> void:
	material = _material
	_material.set_shader_parameter(&"skin_from", catalog.skin_key)
	_material.set_shader_parameter(&"hair_from", catalog.hair_key)
	apply(look)


## Shows `new_look` (unknown IDs keep the current layer).
func apply(new_look: AvatarLook) -> void:
	look = new_look.duplicate_look()
	if not is_node_ready():
		return
	_apply_textures()
	var skin := catalog.find(&"skin", look.get_id(&"skin"))
	var hair := catalog.find(&"hair_colour", look.get_id(&"hair_colour"))
	_material.set_shader_parameter(&"skin_to", skin.ramp if skin != null else catalog.skin_key)
	_material.set_shader_parameter(&"hair_to", hair.ramp if hair != null else catalog.hair_key)
	_update_frame()


func update_motion(direction: Vector2, actual_velocity: Vector2) -> void:
	if not direction.is_zero_approx():
		if absf(direction.x) >= absf(direction.y):
			facing = &"left" if direction.x < 0.0 else &"right"
		else:
			facing = &"up" if direction.y < 0.0 else &"down"
	var now_walking := not direction.is_zero_approx() and actual_velocity.length_squared() > 0.01
	_speed_ratio = clampf(actual_velocity.length() / full_speed, 0.35, 1.0) if full_speed > 0.0 else 1.0
	if now_walking and _celebrate_left > 0.0:
		_clear_celebration()
	if now_walking != walking:
		_time = 0.0
	walking = now_walking
	_update_frame()


func set_facing(direction: StringName) -> void:
	if ROW_OF.has(direction):
		facing = direction
		_update_frame()


## The facing as a unit vector (InteractionDetector prefers what the character looks at).
func facing_vector() -> Vector2:
	return FACING_VECTOR[facing]


## Momentarily lifts a newly received key item / outfit icon above the head (Stardew-style celebration; never locks movement).
func celebrate_item(icon: Texture2D, duration: float = 0.9) -> void:
	if icon == null or sitting or walking:
		return
	_celebrate_left = maxf(duration, 0.0)
	if _celebrate_left <= 0.0:
		return
	facing = &"down"
	if _overhead_sprite == null:
		_overhead_sprite = Sprite2D.new()
		_overhead_sprite.name = "OverheadItem"
		_overhead_sprite.use_parent_material = false
		_overhead_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# Above everything in the world, the name tag included (OverheadLabels: z 100, absolute).
		_overhead_sprite.z_as_relative = false
		_overhead_sprite.z_index = 110
		add_child(_overhead_sprite)
	_overhead_sprite.texture = icon
	_overhead_sprite.position = OVERHEAD_ICON_OFFSET
	_overhead_sprite.visible = true
	_update_frame()


## Holds a hand up for `duration` seconds, unless walking or seated: the body of someone who claps (OverheadLabels.clap).
func clap(duration: float) -> void:
	_clap_left = duration
	_update_frame()


func is_celebrating() -> bool:
	return _celebrate_left > 0.0


## The sheet frame shown now (row * COLUMNS + column).
func current_frame() -> int:
	return ROW_OF[facing] * COLUMNS + current_column()


func current_column() -> int:
	if _celebrate_left > 0.0:
		return ITEM_OVERHEAD_COLUMN
	if raising_hand:
		return RAISE_HAND_COLUMN
	if sitting:
		return SIT_COLUMN
	if walking:
		return WALK_COLUMNS[int(_time * WALK_FPS) % WALK_COLUMNS.size()]
	if _clap_left > 0.0:
		return RAISE_HAND_COLUMN
	var blink_phase := fmod(_time, BLINK_PERIOD)
	if blink_phase >= BLINK_PERIOD - BLINK_DURATION:
		return BLINK_COLUMN
	return 1 if fmod(_time, IDLE_SECONDS[0] + IDLE_SECONDS[1]) >= IDLE_SECONDS[0] else 0


## The texture of a layer (null when the layer is hidden).
func layer_texture(layer: StringName) -> Texture2D:
	if not _layers.has(layer):
		return null
	var sprite := _layers[layer] as Sprite2D
	return sprite.texture if sprite.visible else null


func _process(delta: float) -> void:
	_time += (delta * _speed_ratio) if walking else delta
	_clap_left = maxf(_clap_left - delta, 0.0)
	if _celebrate_left > 0.0:
		_celebrate_left = maxf(_celebrate_left - delta, 0.0)
		if _celebrate_left <= 0.0:
			_clear_celebration()
		elif _overhead_sprite != null:
			_overhead_sprite.position = OVERHEAD_ICON_OFFSET + Vector2(0.0, -1.0 if fmod(_time, 0.3) < 0.15 else 0.0)
	_update_frame()


func _clear_celebration() -> void:
	_celebrate_left = 0.0
	if _overhead_sprite != null:
		_overhead_sprite.visible = false


func _apply_textures() -> void:
	if not is_node_ready():
		return
	_set_layer(&"body", catalog.body)
	var top := catalog.find(&"top", look.get_id(&"top"))
	_set_layer(&"bottom", null if top != null and top.full_body else _texture(&"bottom", look.get_id(&"bottom")))
	_set_layer(&"top", top.texture if top != null else null)
	var card := catalog.find(&"card", look.get_id(&"card"))
	_set_layer(&"lanyard", (card.texture if card != null else catalog.lanyard) if look.lanyard else null)
	_set_layer(&"bag", _texture(&"bag", look.get_id(&"bag")))
	_set_layer(&"held", _texture(&"held", look.get_id(&"held")))
	# Under a hat that covers the hair, the hair style's capped sheet (nothing pokes through or above the hat).
	var hat := catalog.find(&"accessory", look.get_id(&"accessory"))
	var hair := catalog.find(&"hair_style", look.get_id(&"hair_style"))
	var hair_sheet := hair.texture if hair != null else null
	if hat != null and hat.covers_hair and hair != null and hair.capped != null:
		hair_sheet = hair.capped
	_set_layer(&"hair", hair_sheet)
	_set_layer(&"glasses", _texture(&"glasses", look.get_id(&"glasses")))
	_set_layer(&"accessory", _texture(&"accessory", look.get_id(&"accessory")))


func _texture(kind: StringName, id: StringName) -> Texture2D:
	var option := catalog.find(kind, id)
	return option.texture if option != null else null


func _set_layer(layer: StringName, texture: Texture2D) -> void:
	var sprite := _layers[layer] as Sprite2D
	sprite.texture = texture
	sprite.visible = texture != null


func _update_frame() -> void:
	if not is_node_ready():
		return
	var row: int = ROW_OF[facing]
	if row != _ordered_row:
		_ordered_row = row
		var layers := _layers.keys()
		layers.sort_custom(func(a: StringName, b: StringName) -> bool: return LAYER_ORDER[a][row] < LAYER_ORDER[b][row])
		for index in layers.size():
			move_child(_layers[layers[index]], index)
	var frame := row * COLUMNS + current_column()
	if frame == _shown_frame:
		return
	_shown_frame = frame
	for sprite: Sprite2D in _layers.values():
		sprite.frame = frame
