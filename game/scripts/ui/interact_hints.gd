class_name InteractHints
extends Control
## Small icons above the Interactables near the player (owner choice 2026-11-11): a speech bubble for people, an
## eye for things to read or look at. The focused target shows the [E] prompt instead, and the quest target shows
## the guidance "!" instead (ObjectivePointer), so neither gets an icon. Presentation only; GameplayRoot binds it.

## A hint closer than this to the guidance target is the same thing: the "!" already marks it.
const SAME_TARGET_DISTANCE := 12.0
const GAP_ABOVE_TARGET := 2.0

var active: bool = true:
	set(value):
		active = value
		queue_redraw()
## World position of the current guidance target; hints there are left to the "!".
var exclude_point: Vector2 = Vector2.INF
var _sensor: InteractionHintSensor
var _detector: InteractionDetector
## What the last _draw showed (_marks).
var _drawn: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(sensor: InteractionHintSensor, detector: InteractionDetector) -> void:
	_sensor = sensor
	_detector = detector


## The targets that get an icon right now.
func shown_targets() -> Array[Interactable]:
	var result: Array[Interactable] = []
	if not active or _sensor == null:
		return result
	for target in _sensor.nearby():
		if not target.shows_hint() or (_detector != null and target == _detector.focus):
			continue
		if exclude_point != Vector2.INF and target.global_position.distance_to(exclude_point) <= SAME_TARGET_DISTANCE:
			continue
		result.append(target)
	return result


## Compares once every node has processed (a deferred call, as a queued redraw is), so an icon never trails a camera or a
## target that moves later in the frame.
func _process(_delta: float) -> void:
	_redraw_if_changed.call_deferred()


func _redraw_if_changed() -> void:
	if is_inside_tree() and is_visible_in_tree() and _marks() != _drawn:
		queue_redraw()


## Where each icon stands (this control's space, whole pixels) and its hint.
func _marks() -> Array:
	var marks: Array = []
	for target in shown_targets():
		var top := target.get_global_transform_with_canvas() * Vector2(0, -target.marker_height - GAP_ABOVE_TARGET)
		marks.append([(get_global_transform_with_canvas().affine_inverse() * top).round(), target.hint])
	return marks


func _draw() -> void:
	_drawn = _marks()
	for mark: Array in _drawn:
		UiMarks.draw_bitmap(self, mark[0], UiMarks.BUBBLE if mark[1] == Interactable.Hint.TALK else UiMarks.EYE)
