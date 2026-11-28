class_name Paperdoll
extends Node2D
## A 16x32 character drawn from layers (G4): body → bottom → top → lanyard (the card, G12d) → bag → held → hair →
## accessory (the Mũ slot, G5b; bag and held G12d), each a Sprite2D
## over the same 7 x 4 sheet layout (columns idle0, idle1, walk0–3, sit; rows down, left, right, up). One ShaderMaterial per
## instance swaps the key skin and hair ramps for the look's colours. Same motion API as PlayerAnimation
## (`update_motion`, `facing`), so the player, remote players and NPCs drive it alike. The origin is the ground
## point between the feet; the sprite spans y -24 to +8 like the old 16x24 placeholder's feet.

const COLUMNS := 7
const ROWS := 4
const ROW_OF := {&"down": 0, &"left": 1, &"right": 2, &"up": 3}
const WALK_COLUMNS := [2, 3, 4, 5]
const SIT_COLUMN := 6
const WALK_FPS := 8.0
## Breathing: idle0 holds, idle1 is a short dip.
const IDLE_SECONDS := [1.2, 0.4]
## Top of the head above the origin (labels and markers sit on it).
const HEAD_TOP := 24.0

@export var catalog: AvatarCatalog = preload("res://data/avatar/avatar_catalog.tres")

var facing: StringName = &"down"
var walking: bool = false
var sitting: bool = false
var look: AvatarLook = AvatarLook.new()
var _time: float = 0.0

@onready var _material: ShaderMaterial = (material as ShaderMaterial).duplicate() as ShaderMaterial
@onready var _layers: Dictionary = {
	&"body": $Body, &"bottom": $Bottom, &"top": $Top, &"lanyard": $Lanyard, &"bag": $Bag, &"held": $Held, &"hair": $Hair,
	&"accessory": $Accessory,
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


func update_motion(direction: Vector2, actual_velocity: Vector2) -> void:
	if not direction.is_zero_approx():
		# Horizontal wins diagonal ties, so held diagonals never flicker.
		if absf(direction.x) >= absf(direction.y):
			facing = &"left" if direction.x < 0.0 else &"right"
		else:
			facing = &"up" if direction.y < 0.0 else &"down"
	var now_walking := not direction.is_zero_approx() and actual_velocity.length_squared() > 0.01
	if now_walking != walking:
		_time = 0.0
	walking = now_walking
	_update_frame()


func set_facing(direction: StringName) -> void:
	if ROW_OF.has(direction):
		facing = direction
		_update_frame()


## The sheet frame shown now (row * COLUMNS + column).
func current_frame() -> int:
	return ROW_OF[facing] * COLUMNS + current_column()


func current_column() -> int:
	if sitting:
		return SIT_COLUMN
	if walking:
		return WALK_COLUMNS[int(_time * WALK_FPS) % WALK_COLUMNS.size()]
	return 1 if fmod(_time, IDLE_SECONDS[0] + IDLE_SECONDS[1]) >= IDLE_SECONDS[0] else 0


## The texture of a layer (null when the layer is hidden).
func layer_texture(layer: StringName) -> Texture2D:
	var sprite := _layers[layer] as Sprite2D
	return sprite.texture if sprite.visible else null


func _process(delta: float) -> void:
	_time += delta
	_update_frame()


func _apply_textures() -> void:
	if not is_node_ready():
		return
	_set_layer(&"body", catalog.body)
	var top := catalog.find(&"top", look.get_id(&"top"))
	# A full-body top (the bachelor's gown, G12d) covers the bottom.
	_set_layer(&"bottom", null if top != null and top.full_body else _texture(&"bottom", look.get_id(&"bottom")))
	_set_layer(&"top", top.texture if top != null else null)
	var card := catalog.find(&"card", look.get_id(&"card"))
	_set_layer(&"lanyard", (card.texture if card != null else catalog.lanyard) if look.lanyard else null)
	_set_layer(&"bag", _texture(&"bag", look.get_id(&"bag")))
	_set_layer(&"held", _texture(&"held", look.get_id(&"held")))
	_set_layer(&"hair", _texture(&"hair_style", look.get_id(&"hair_style")))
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
	var frame := current_frame()
	for sprite: Sprite2D in _layers.values():
		sprite.frame = frame
