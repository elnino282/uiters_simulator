class_name InteractionPrompt
extends Control
## Floats the [E] (or custom key) badge and action label above the focused Interactable and follows the camera; for someone
## to talk to it stands under the feet of both characters instead, so it covers neither face (PX-08).
## Shows only what show_target() is told (InteractionDetector focus); null hides it. Clicks/taps emit prompt_clicked.

signal prompt_clicked

const DEFAULT_KEY := "E"
const KEY_PREFIX := "[E] "
## Screen safe margin (UI_STYLE §4).
const SAFE_MARGIN := 8.0
const GAP_ABOVE_TARGET := 4.0
## Shows rise and hides sink by whole pixels: alpha is reserved for the pause overlay (UI_STYLE §1).
const SLIDE_PIXELS := 4.0
const SLIDE_SECONDS := 0.08
const BOB_SECONDS := 0.5
## Clear space between the prompt and a panel it avoids.
const AVOID_GAP := 4.0
## Minimum touch hit target on mobile while keeping the visible bar 19 px tall (UI_STYLE §4).
const TOUCH_HIT_MIN := Vector2(44.0, 44.0)

## Height of the target's sprite top above its origin: 16 px for the 16x24 character sprite. A taller target (a
## 16x32 paperdoll student, G4) raises it through its marker height (the marker floats 4 px above the head).
@export var target_height: float = 16.0
## HUD panels the prompt must not sit on (the room, the quest card, the clock, the chat). Wired in the scene.
@export var avoid: Array[Control] = []
const MARKER_GAP := 4.0
## A character's feet below its origin (the paperdoll's cell and the 16x24 sprite both end there).
const FEET := 8.0
## "[<key>] <action>"; the prefix is optional when writing. Lets previews show a sample without a target.
@export var text: String:
	get:
		return "[%s] %s" % [_key_glyph, _action]
	set(value):
		var prefix := "[%s] " % _key_glyph
		if value.begins_with(prefix):
			_action = value.trim_prefix(prefix)
		else:
			_action = value.trim_prefix(KEY_PREFIX)
		_refresh_label()

var touch_enabled: bool = false
## The player's own name tag and title (GameplayRoot): the prompt stands above them, never on them (UI-08).
var own_labels: OverheadLabels
## The player (GameplayRoot), for the prompt under the feet; unset, only the target counts.
var player: Node2D
var _key_glyph: String = DEFAULT_KEY
var _action: String = ""
var _target: Interactable = null
var _leaving: bool = false
## Whole pixels added to y by the slide and bob.
var _lift: int = 0
var _tween: Tween = null

@onready var _key: Control = %Key
@onready var _glyph: Label = %Glyph
@onready var _tag: Label = %Tag


func _ready() -> void:
	hide()
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_refresh_label()


func _gui_input(event: InputEvent) -> void:
	# A tap arrives as a touch and again as an emulated mouse click: take the touch only, once per tap.
	if not visible or _leaving or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var click := event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	var touch := event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed
	if click or touch:
		accept_event()
		prompt_clicked.emit()


## Expands hit testing on touch screens to at least 44x44 px centered on the 19 px visual bar.
func touch_hit_rect() -> Rect2:
	var visual := Rect2(Vector2.ZERO, size)
	if not touch_enabled:
		return visual
	var hit_size := Vector2(maxf(size.x, TOUCH_HIT_MIN.x), maxf(size.y, TOUCH_HIT_MIN.y))
	var pad := (hit_size - size) * 0.5
	return Rect2(-pad, hit_size)


func _has_point(point: Vector2) -> bool:
	return touch_hit_rect().has_point(point)


func _process(_delta: float) -> void:
	_place()


## Pass animate = false for a static result on the same frame (previews).
func show_target(target: Interactable, animate: bool = true) -> void:
	if target == null:
		_leave(animate)
		return
	var entering := not visible or _leaving
	_target = target
	_leaving = false
	_key_glyph = target.display_key()
	text = target.prompt
	if entering:
		_enter(animate)
	_update_clickable(true)
	_place()


func _enter(animate: bool) -> void:
	_stop_tween()
	show()
	_lift = 0
	if not animate:
		return
	_set_lift(SLIDE_PIXELS)
	_tween = create_tween()
	_tween.tween_method(_set_lift, SLIDE_PIXELS, 0.0, SLIDE_SECONDS)
	_tween.tween_callback(_start_bob)


func _start_bob() -> void:
	_tween = create_tween().set_loops()
	_tween.tween_callback(_set_lift.bind(-1.0)).set_delay(BOB_SECONDS)
	_tween.tween_callback(_set_lift.bind(0.0)).set_delay(BOB_SECONDS)


func _leave(animate: bool) -> void:
	if not visible or _leaving:
		return
	_stop_tween()
	_update_clickable(false)
	if not animate:
		_on_left()
		return
	_leaving = true
	_tween = create_tween()
	_tween.tween_method(_set_lift, float(_lift), SLIDE_PIXELS, SLIDE_SECONDS)
	_tween.tween_callback(_on_left)


func _on_left() -> void:
	hide()
	_leaving = false
	_target = null
	_update_clickable(false)
	_lift = 0


func _stop_tween() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null


func _set_lift(pixels: float) -> void:
	_lift = roundi(pixels)


## Centers the prompt over the target's top, on whole pixels, inside the safe margin of the parent area.
func _place() -> void:
	if not is_instance_valid(_target) or not _target.is_inside_tree():
		return
	if _target.hint == Interactable.Hint.TALK:
		_place_under_feet()
		return
	var height := maxf(target_height, _target.marker_height - MARKER_GAP)
	var top_on_canvas: Vector2 = _target.get_global_transform_with_canvas() * (_target.prompt_offset + Vector2(0, -height))
	var top: Vector2 = get_transform() * get_global_transform_with_canvas().affine_inverse() * top_on_canvas
	var area := get_parent_area_size()
	var place := Vector2(
		clampf(top.x - size.x / 2.0, SAFE_MARGIN, area.x - SAFE_MARGIN - size.x),
		clampf(top.y - GAP_ABOVE_TARGET - size.y + _lift, SAFE_MARGIN, area.y - SAFE_MARGIN - size.y)
	).round()
	position = _clear_of_panels(_clear_of_own_tag(place), area)


## Centers the prompt under the lower of the two characters' feet, on whole pixels, inside the safe margin.
func _place_under_feet() -> void:
	var to_parent := get_transform() * get_global_transform_with_canvas().affine_inverse()
	var feet: Vector2 = to_parent * (_target.get_global_transform_with_canvas() * Vector2(0, FEET))
	if is_instance_valid(player) and player.is_inside_tree():
		feet.y = maxf(feet.y, (to_parent * (player.get_global_transform_with_canvas() * Vector2(0, FEET))).y)
	var area := get_parent_area_size()
	position = _clear_of_panels(Vector2(
		clampf(feet.x - size.x / 2.0, SAFE_MARGIN, area.x - SAFE_MARGIN - size.x),
		clampf(feet.y + GAP_ABOVE_TARGET - _lift, SAFE_MARGIN, area.y - SAFE_MARGIN - size.y)
	).round(), area)


## Moves `place` up above the player's own name tag when it would cover it (the bob only lifts it further).
func _clear_of_own_tag(place: Vector2) -> Vector2:
	if not is_instance_valid(own_labels) or not own_labels.is_visible_in_tree():
		return place
	var tag := own_labels.tag_rect()
	if not tag.has_area():
		return place
	var on_canvas := own_labels.get_global_transform_with_canvas() * tag
	var rect: Rect2 = get_transform() * get_global_transform_with_canvas().affine_inverse() * on_canvas
	if Rect2(place, size).intersects(rect):
		place.y = floorf(rect.position.y) - GAP_ABOVE_TARGET - size.y + mini(_lift, 0)
	return place


## Moves `place` just past a visible panel it would cover: down from a panel in the top half, up from one below.
func _clear_of_panels(place: Vector2, area: Vector2) -> Vector2:
	for panel in avoid:
		if not is_instance_valid(panel) or not panel.is_visible_in_tree():
			continue
		var rect := panel.get_global_rect()
		if not Rect2(place, size).intersects(rect):
			continue
		if rect.get_center().y < area.y / 2.0:
			place.y = rect.end.y + AVOID_GAP
		else:
			place.y = rect.position.y - AVOID_GAP - size.y
	return place.round()


## Hides the [E] keycap badge on touch devices (Figma A09/A39) while keeping desktop layout exact.
func set_touch_enabled(on: bool) -> void:
	touch_enabled = on
	_refresh_label()


func _update_clickable(active: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if active else Control.MOUSE_FILTER_IGNORE


func _refresh_label() -> void:
	if not is_node_ready():
		return
	if _glyph != null:
		_glyph.text = _key_glyph
	_key.visible = not touch_enabled
	_tag.position.x = 0.0 if touch_enabled else 16.0
	_tag.text = _action
	_tag.visible = not _action.is_empty()
	_tag.reset_size()
	var right_edge: Control = _tag if _tag.visible else _key
	# An even width keeps the centred prompt on whole pixels (the proportional font gives odd widths).
	size = Vector2(ceilf(right_edge.get_rect().end.x / 2.0) * 2.0, _tag.size.y)
