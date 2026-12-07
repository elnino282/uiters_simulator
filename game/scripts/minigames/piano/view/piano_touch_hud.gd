class_name PianoTouchHud
extends Control
## Multi-touch 7-lane touch overlay for PianoScreen (PD-068 Pha 4).
## Covers the judge-line-to-keys area (7 lanes × 40 px = 280 px) and supports simultaneous chords (`event.index`)
## plus mouse clicks for PC testing, plus a touch Pause button replacing PauseHint. For Giữ nhịp (set_single_lane) the
## whole pad is one large key that presses that lane.

const LANE_WIDTH := PianoLanes.LANE_STEP
const NOTE_HIGHLIGHT := Color("e5ac69")
const KEY_FACE := Color("dfbf8a")
const WOOD := Color("674c3b")
const INK := Color("222034")
const NOTE_NAMES: PackedStringArray = ["Đô", "Rê", "Mi", "Fa", "Sol", "La", "Si"]
const SINGLE_LABEL := "Chạm theo nhịp"

## finger_id (-2 for mouse) -> lane index 0..6
var _finger_lanes: Dictionary[int, int] = {}
var _held_counts: Array[int] = [0, 0, 0, 0, 0, 0, 0]
## The lane the whole pad presses (Giữ nhịp), or -1 for seven keys.
var _single_lane: int = -1
var _pad_visible: bool = true

@onready var _pad: Control = %Pad
@onready var _pause_btn: TouchActionButton = %PauseBtn


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.draw.connect(_draw_pad)
	MobilePlatform.bind_viewport_safe_area(self, _apply_viewport_safe_area)
	_apply_viewport_safe_area()


func apply_safe_area(insets: Dictionary) -> void:
	# Shift only the bottom-left Pause button; %Pad stays aligned under the centered falling note lanes.
	MobilePlatform.apply_anchored_safe_area(_pause_btn, insets, 1, -1)


func _apply_viewport_safe_area() -> void:
	apply_safe_area(MobilePlatform.viewport_safe_insets(self))


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		release_all()
	elif what == NOTIFICATION_EXIT_TREE:
		release_all()


func set_active(active: bool) -> void:
	visible = active
	if not active:
		release_all()


func set_pad_visible(on: bool) -> void:
	_pad_visible = on
	if _pad != null:
		_pad.visible = on
	if not on:
		_release_pad()


func set_single_lane(lane: int) -> void:
	if lane == _single_lane:
		return
	release_all()
	_single_lane = lane
	if _pad != null:
		_pad.queue_redraw()


func _release_pad() -> void:
	var had_any := not _finger_lanes.is_empty()
	_finger_lanes.clear()
	for lane in PianoChart.LANES:
		if _held_counts[lane] > 0:
			_held_counts[lane] = 0
			TouchInput.set_action(PianoScreen.ACTIONS[lane], false)
	if had_any and _pad != null:
		_pad.queue_redraw()


func release_all() -> void:
	_release_pad()
	if _pause_btn != null:
		_pause_btn.release_all()


func is_lane_held(lane: int) -> bool:
	return lane >= 0 and lane < PianoChart.LANES and _held_counts[lane] > 0


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not _pad_visible:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			var lane := _lane_at_global(touch.position)
			if lane >= 0:
				_set_finger(touch.index, lane)
				get_viewport().set_input_as_handled()
		elif _finger_lanes.has(touch.index):
			_set_finger(touch.index, -1)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _finger_lanes.has(drag.index):
			var lane := _lane_at_global(drag.position)
			_set_finger(drag.index, lane)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var lane := _lane_at_global(mb.position)
				if lane >= 0:
					_set_finger(-2, lane)
					get_viewport().set_input_as_handled()
			elif _finger_lanes.has(-2):
				_set_finger(-2, -1)
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _finger_lanes.has(-2) and event.device != InputEvent.DEVICE_ID_EMULATION:
		var lane := _lane_at_global((event as InputEventMouseMotion).position)
		_set_finger(-2, lane)
		get_viewport().set_input_as_handled()


func _lane_at_global(pos: Vector2) -> int:
	var local := _pad.get_global_transform_with_canvas().affine_inverse() * pos
	if not Rect2(Vector2.ZERO, _pad.size).has_point(local):
		return -1
	if _single_lane >= 0:
		return _single_lane
	return clampi(int(local.x / LANE_WIDTH), 0, PianoChart.LANES - 1)


func _set_finger(finger: int, new_lane: int) -> void:
	var old_lane: int = _finger_lanes.get(finger, -1)
	if old_lane == new_lane:
		return
	if old_lane >= 0:
		_held_counts[old_lane] -= 1
		if _held_counts[old_lane] <= 0:
			_held_counts[old_lane] = 0
			TouchInput.set_action(PianoScreen.ACTIONS[old_lane], false)
	if new_lane >= 0:
		_finger_lanes[finger] = new_lane
		_held_counts[new_lane] += 1
		if _held_counts[new_lane] == 1:
			TouchInput.set_action(PianoScreen.ACTIONS[new_lane], true)
	else:
		_finger_lanes.erase(finger)
	_pad.queue_redraw()


func _draw_pad() -> void:
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	var key_h := minf(44.0, _pad.size.y - 2.0)
	var key_y := _pad.size.y - key_h - 1.0
	if _single_lane >= 0:
		var whole := Rect2(1.0, key_y, _pad.size.x - 2.0, key_h)
		_pad.draw_rect(whole, INK)
		_pad.draw_rect(whole.grow(-1.0), WOOD)
		_pad.draw_rect(whole.grow(-3.0), NOTE_HIGHLIGHT if _held_counts[_single_lane] > 0 else KEY_FACE)
		var width := font.get_string_size(SINGLE_LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		_pad.draw_string(font, Vector2(floorf(whole.position.x + (whole.size.x - width) * 0.5), floorf(whole.position.y + (whole.size.y + 10.0) * 0.5)),
				SINGLE_LABEL, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)
		return
	for lane in PianoChart.LANES:
		var x := lane * LANE_WIDTH + 1.0
		var w := LANE_WIDTH - 2.0
		var held := _held_counts[lane] > 0
		var rect := Rect2(x, key_y, w, key_h)
		_pad.draw_rect(rect, INK)
		_pad.draw_rect(rect.grow(-1.0), WOOD)
		_pad.draw_rect(rect.grow(-3.0), NOTE_HIGHLIGHT if held else KEY_FACE)
		var label: String = NOTE_NAMES[lane]
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var tx := floorf(rect.position.x + (rect.size.x - tw) * 0.5)
		var ty := floorf(rect.position.y + (rect.size.y + 10.0) * 0.5)
		_pad.draw_string(font, Vector2(tx, ty), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)

