class_name VirtualStick
extends Control
## Multi-touch virtual thumbstick (PD-068) feeding `move_left`, `move_right`, `move_up`, `move_down`.
## Tracks its own finger index (`InputEventScreenTouch`/`Drag`) and also accepts mouse drag for PC testing.
## Hiding the stick lets the actions go but still follows the finger, which steers again when the stick comes back;
## release_all() forgets it.

const INK := Color("222034")
const WOOD := Color("674c3b")
const FACE := Color("dfbf8a")
const PRESSED := Color("e5ac69")
## 14% of radius (4.76 px at radius=34): filters thumb tremor while staying crisp.
## Outputs a unit direction past the deadzone so Input.get_vector()'s 0.2 deadzone never double-clips.
const FLOATING_DEADZONE := 0.14
const FIXED_DEADZONE := 0.18
const IDLE_ALPHA := 0.58
const ACTIVE_BASE_ALPHA := 0.90

## On the exploration HUD the thumb chooses its own starting point.
@export var floating := false
@export var radius: float = 34.0
@export var knob_radius: float = 14.0
@export var base_texture: Texture2D
@export var knob_texture: Texture2D

var _finger: int = -1
## Where the finger is and the point it steers around, in window pixels: a door can change the view (PD-069) and move
## the stick on the screen while the thumb stays where it is. A window of another size (a phone's address bar, the phone
## turned) moves both, so the point is then taken from the stick again, or for a floating stick from the thumb.
var _finger_at := Vector2.ZERO
var _steer_from := Vector2.ZERO
var _window_size := Vector2i.ZERO
var _vector: Vector2 = Vector2.ZERO
var _visual_vector: Vector2 = Vector2.ZERO
var _held := {&"move_left": 0.0, &"move_right": 0.0, &"move_up": 0.0, &"move_down": 0.0}


func _ready() -> void:
	custom_minimum_size = Vector2(radius * 2.0 + 8.0, radius * 2.0 + 8.0)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if not is_visible_in_tree():
			_let_go()
		elif _finger != -1:
			_steer()
	elif what == NOTIFICATION_EXIT_TREE:
		release_all()


func is_active() -> bool:
	return _finger != -1


func stick_center() -> Vector2:
	if floating and _finger != -1:
		return _to_window().affine_inverse() * _steer_from
	return size * 0.5


func stick_vector() -> Vector2:
	return _vector


func release_all() -> void:
	_finger = -1
	_let_go()


func _let_go() -> void:
	_vector = Vector2.ZERO
	_visual_vector = Vector2.ZERO
	for action: StringName in _held:
		if _held[action] > 0.0:
			_held[action] = 0.0
			TouchInput.set_action(action, false)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if _finger == -1 and not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _finger == -1 and _contains_global(touch.position):
			_take(touch.index, touch.position)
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
				_take(-2, mb.position)
				get_viewport().set_input_as_handled()
			elif not mb.pressed and _finger == -2:
				release_all()
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _finger == -2:
		_update_from_global((event as InputEventMouseMotion).position)
		get_viewport().set_input_as_handled()


## Let buttons and the folded chat handle touches outside the home pad first.
func _unhandled_input(event: InputEvent) -> void:
	if not floating or _finger != -1 or not is_visible_in_tree():
		return
	var pos: Vector2
	var finger: int
	if event is InputEventScreenTouch and event.pressed and not event.canceled:
		pos = event.position
		finger = event.index
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION \
			and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		pos = event.position
		finger = -2
	else:
		return
	var hud := get_parent_control()
	if hud == null:
		return
	var local := hud.get_global_transform_with_canvas().affine_inverse() * pos
	var zone := hud.size * Vector2(0.5, 0.45)
	if Rect2(Vector2(0, hud.size.y - zone.y), zone).has_point(local):
		_take(finger, pos)
		get_viewport().set_input_as_handled()


func _contains_global(pos: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(get_global_transform_with_canvas().affine_inverse() * pos)


func _take(finger: int, pos: Vector2) -> void:
	_finger = finger
	_window_size = get_window().size
	_steer_from = get_viewport().get_final_transform() * pos if floating else _to_window() * (size * 0.5)
	_update_from_global(pos)


func _to_window() -> Transform2D:
	return get_viewport().get_final_transform() * get_global_transform_with_canvas()


func _update_from_global(pos: Vector2) -> void:
	_finger_at = get_viewport().get_final_transform() * pos
	if is_visible_in_tree():
		_steer()


func _steer() -> void:
	var to_win := _to_window()
	if _window_size != get_window().size:
		_window_size = get_window().size
		# A floating stick has no place to go back to under a held thumb: it keeps its direction.
		_steer_from = _finger_at - to_win.basis_xform(_visual_vector * radius) if floating else to_win * (size * 0.5)
	var offset := to_win.affine_inverse().basis_xform(_finger_at - _steer_from)
	var dist := offset.length()
	if dist > radius:
		var dir := offset / dist
		offset = dir * radius
		if floating:
			_steer_from = _finger_at - to_win.basis_xform(offset)
		dist = radius
	var raw := offset / radius
	if floating:
		_vector = offset / dist if dist >= radius * FLOATING_DEADZONE else Vector2.ZERO
		_visual_vector = raw
	else:
		_vector = raw if raw.length() >= FIXED_DEADZONE else Vector2.ZERO
		_visual_vector = _vector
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
	var center := stick_center().round()
	var active := _finger != -1
	var base_col := Color(1.0, 1.0, 1.0, (ACTIVE_BASE_ALPHA if active else IDLE_ALPHA) if floating else 1.0)
	var knob_col := Color(1.0, 1.0, 1.0, IDLE_ALPHA if floating and not active else 1.0)
	if base_texture != null and knob_texture != null:
		draw_texture_rect(base_texture, Rect2((center - size * 0.5).round(), size), false, base_col)
		var knob_size := knob_texture.get_size()
		var knob_pos := (center + _visual_vector * (radius - knob_size.x * 0.5) - knob_size * 0.5).round()
		draw_texture(knob_texture, knob_pos, knob_col)
		return
	draw_circle(center, radius + 1.0, INK)
	draw_circle(center, radius, WOOD)
	draw_circle(center, radius - 3.0, Color(FACE.r, FACE.g, FACE.b, 0.72 if active or not floating else 0.45))
	var knob_pos := (center + _visual_vector * (radius - knob_radius * 0.5)).round()
	draw_circle(knob_pos, knob_radius + 1.0, INK)
	draw_circle(knob_pos, knob_radius, PRESSED if active else FACE)

