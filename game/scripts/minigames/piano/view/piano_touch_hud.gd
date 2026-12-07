class_name PianoTouchHud
extends Control
## Multi-touch overlay of PianoScreen (PD-068 Pha 4): the keys PianoLanes draws and the lanes just above them, 4 × 70 px,
## several fingers at once (`event.index`) and the mouse, plus a Pause button in place of PauseHint.

const LANE_WIDTH := PianoLanes.LANE_STEP

## finger_id (-2 for mouse) -> lane index 0..3
var _finger_lanes: Dictionary[int, int] = {}
var _held_counts: Array[int] = [0, 0, 0, 0]
var _pad_visible: bool = true

@onready var _pad: Control = %Pad
@onready var _pause_btn: TouchActionButton = %PauseBtn


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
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


func _release_pad() -> void:
	_finger_lanes.clear()
	for lane in PianoChart.LANES:
		if _held_counts[lane] > 0:
			_held_counts[lane] = 0
			TouchInput.set_action(PianoScreen.ACTIONS[lane], false)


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
