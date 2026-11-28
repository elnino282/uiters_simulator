class_name PlayerSilhouette
extends Node2D
## Subtle rimmed silhouette companion for Paperdoll (PD-073): draws above occluding building uppers and canopy roofs
## (z_index = 50, below OverheadLabels at 100) only while the player is behind a building or under a canopy.
## Zero per-frame cost while hidden; syncs textures and animation frame from the injected Paperdoll while visible.

const SHADER: Shader = preload("res://assets/characters/player_silhouette.gdshader")
const LAYER_NAMES: Array[StringName] = [&"body", &"hair", &"glasses", &"accessory"]
const SPRITE_OFFSET := Paperdoll.CELL_OFFSET

@export var paperdoll: Paperdoll
@export var fade_in_duration: float = 0.16
@export var fade_out_duration: float = 0.20

var _occluded: bool = false
var _strength: float = 0.0
var _material: ShaderMaterial
var _sprites: Dictionary = {}


func _ready() -> void:
	z_index = 50
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"strength", 0.0)
	material = _material
	for layer_name in LAYER_NAMES:
		var sprite := Sprite2D.new()
		sprite.name = String(layer_name).capitalize()
		sprite.centered = false
		sprite.offset = SPRITE_OFFSET
		sprite.hframes = Paperdoll.COLUMNS
		sprite.vframes = Paperdoll.ROWS
		sprite.use_parent_material = true
		add_child(sprite)
		_sprites[layer_name] = sprite
	visible = false
	set_process(false)


func set_occluded(on: bool) -> void:
	if _occluded == on:
		return
	_occluded = on
	if _occluded:
		_sync_layers()
		visible = true
	set_process(true)


func is_occluded() -> bool:
	return _occluded


func strength() -> float:
	return _strength


func _process(delta: float) -> void:
	var target := 1.0 if _occluded else 0.0
	var duration := fade_in_duration if _occluded else fade_out_duration
	var step := delta / maxf(duration, 0.001)
	_strength = move_toward(_strength, target, step)
	var eased := _strength * _strength * (3.0 - 2.0 * _strength)
	_material.set_shader_parameter(&"strength", eased)
	if _strength > 0.001:
		visible = true
		_sync_layers()
	else:
		visible = false
		if not _occluded:
			set_process(false)


func _sync_layers() -> void:
	if paperdoll == null:
		return
	var frame := paperdoll.current_frame()
	for layer_name in LAYER_NAMES:
		var sprite := _sprites[layer_name] as Sprite2D
		var tex := paperdoll.layer_texture(layer_name)
		sprite.texture = tex
		sprite.visible = tex != null
		if tex != null:
			sprite.frame = frame
