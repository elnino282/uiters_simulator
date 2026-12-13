class_name VirtualStick
extends Control
## Multi-touch virtual thumbstick (PD-068) feeding `move_left`, `move_right`, `move_up`, `move_down`.
## Tracks its own finger index (`InputEventScreenTouch`/`Drag`) and also accepts mouse drag for PC testing.

const INK := Color("222034")
const WOOD := Color("674c3b")
const FACE := Color("dfbf8a")
const PRESSED := Color("e5ac69")
const DEADZONE := 0.18

@export var radius: float = 34.0
@export var knob_radius: float = 14.0
@export var base_texture: Texture2D
@export var knob_texture: Texture2D

var _finger: int = -1
var _vector: Vector2 = Vector2.ZERO
var _held := {&"move_left": 0.0, &"move_right": 0.0, &"move_up": 0.0, &"move_down": 0.0}


func _ready() -> void:
	custom_minimum_size = Vector2(radius * 2.0 + 8.0, radius * 2.0 + 8.0)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		release_all()
	elif what == NOTIFICATION_EXIT_TREE:
		release_all()


func release_all() -> void:
	_finger = -1
	_vector = Vector2.ZERO
	for action: StringName in _held:
		if _held[action] > 0.0:
			_held[action] = 0.0
			TouchInput.set_action(action, false)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _finger == -1 and _contains_global(touch.position):
			_finger = touch.index
			_update_from_global(touch.position)
			get_viewport().set_input_as_handled()
		elif not touch.pressed and touch.index == _finger:
			release_all()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _finger:
			_update_from_global(drag.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and _finger == -1 and _contains_global(mb.position):
				_finger = -2
				_update_from_global(mb.position)
				get_viewport().set_input_as_handled()
			elif not mb.pressed and _finger == -2:
				release_all()
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _finger == -2:
		_update_from_global((event as InputEventMouseMotion).position)
		get_viewport().set_input_as_handled()


func _contains_global(pos: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(get_global_transform_with_canvas().affine_inverse() * pos)


func _update_from_global(pos: Vector2) -> void:
	var local := get_global_transform_with_canvas().affine_inverse() * pos
	var center := size * 0.5
	var offset := local - center
	if offset.length() > radius:
		offset = offset.normalized() * radius
	_vector = offset / radius
	if _vector.length() < DEADZONE:
		_vector = Vector2.ZERO
	_apply_actions()
	queue_redraw()


func _apply_actions() -> void:
	var target := {
		&"move_left": maxf(0.0, -_vector.x),
		&"move_right": maxf(0.0, _vector.x),
		&"move_up": maxf(0.0, -_vector.y),
		&"move_down": maxf(0.0, _vector.y),
	}
	for action: StringName in target:
		var strength: float = target[action]
		var was_held: bool = _held[action] > 0.0
		var is_held: bool = strength > 0.0
		if is_held:
			_held[action] = strength
			TouchInput.set_action(action, true, strength)
		elif was_held:
			_held[action] = 0.0
			TouchInput.set_action(action, false)


func _draw() -> void:
	var center := (size * 0.5).round()
	if base_texture != null and knob_texture != null:
		draw_texture_rect(base_texture, Rect2(Vector2.ZERO, size), false)
		var knob_size := knob_texture.get_size()
		var knob_pos := (center + _vector * (radius - knob_size.x * 0.5) - knob_size * 0.5).round()
		draw_texture(knob_texture, knob_pos)
		return
	draw_circle(center, radius + 1.0, INK)
	draw_circle(center, radius, WOOD)
	draw_circle(center, radius - 3.0, Color(FACE.r, FACE.g, FACE.b, 0.72))
	var knob_pos := (center + _vector * (radius - knob_radius * 0.5)).round()
	draw_circle(knob_pos, knob_radius + 1.0, INK)
	draw_circle(knob_pos, knob_radius, PRESSED if _finger != -1 else FACE)

