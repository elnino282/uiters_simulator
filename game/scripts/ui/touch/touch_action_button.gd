class_name TouchActionButton
extends Control
## Multi-touch pixel-styled action button (PD-068) following UI_STYLE.md colors.
## Tracks its own finger index (`InputEventScreenTouch`) and also accepts mouse clicks for PC testing.

signal tapped
## The system took the finger away (also the browser's touchcancel, TouchInput.watch_web_cancel): the action is let
## go right after this, and that release is not the player's.
signal touch_cancelled

const INK := Color("222034")
const WOOD := Color("674c3b")
const FACE := Color("dfbf8a")
const PRESSED := Color("c49a6c")
const ACCENT := Color("c46c56")
const ACCENT_SHADOW := Color("914b4b")
const PAPER := Color("eee5cf")
## The count in the corner: up to this number, then "9+".
const BADGE_MAX := 9
const BADGE_HEIGHT := 12.0
const CAPTION_MIN_SIZE := 8
## Space kept on each side of a skin caption: the round icons narrow toward the caption row.
const CAPTION_MARGIN := 6.0
const HOLD_SECONDS := 0.2

@export var action: StringName = &""
## With a second action, only a short release triggers the tap. Holding never sends the tap.
@export var hold_action: StringName = &""
@export var label_text: String = "E":
	set(value):
		label_text = value
		queue_redraw()
@export var accent: bool = false:
	set(value):
		accent = value
		queue_redraw()
## Optional artwork at the button's full size. Text buttons use the shared style below.
@export var skin_texture: Texture2D:
	set(value):
		skin_texture = value
		queue_redraw()
## Font size for a live caption under the icon. Zero leaves the artwork on its own.
@export var skin_caption_size: int = 0
var skin_tint: Color = Color.WHITE:
	set(value):
		skin_tint = value
		queue_redraw()
## A count in the top-right corner (the Chat button's unread messages); 0 shows none.
@export var badge: int = 0:
	set(value):
		badge = maxi(value, 0)
		queue_redraw()
## Buttons under one parent that share a non-empty group hand a held finger over: sliding from this button onto a
## sibling of the group lets this action go and presses that one (the arrows of a minigame pad). Off a button the
## last one stays held.
@export var slide_group: StringName = &""

var _finger: int = -1
var _pressed: bool = false
var _held_seconds := 0.0
var _holding := false
var _pending_tap := false


func _ready() -> void:
	set_physics_process(false)
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(44, 44)
	mouse_filter = Control.MOUSE_FILTER_STOP
	TouchInput.watch_web_cancel()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		release_all()
	elif what == NOTIFICATION_EXIT_TREE:
		release_all()


func is_pressed() -> bool:
	return _pressed


func release_all() -> void:
	_finger = -1
	cancel_tap()
	_set_pressed(false)


## A different target came into reach. Keep tracking the finger for a hold.
func cancel_tap() -> void:
	_pending_tap = false


func _physics_process(delta: float) -> void:
	_held_seconds += delta
	if _held_seconds >= HOLD_SECONDS:
		set_physics_process(false)
		_pending_tap = false
		_holding = true
		TouchInput.set_action(hold_action, true)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _finger == -1 and _contains_global(touch.position):
			_finger = touch.index
			_set_pressed(true)
			get_viewport().set_input_as_handled()
		elif not touch.pressed and touch.index == _finger:
			_finger = -1
			if touch.canceled:
				touch_cancelled.emit()
				cancel_tap()
			_set_pressed(false)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _finger and not _contains_global(drag.position):
			var next := _slide_target(drag.position)
			if next != null:
				_finger = -1
				_set_pressed(false)
				next._finger = drag.index
				next._set_pressed(true)
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and _finger == -1 and _contains_global(mb.position):
				_finger = -2
				_set_pressed(true)
				get_viewport().set_input_as_handled()
			elif not mb.pressed and _finger == -2:
				_finger = -1
				_set_pressed(false)
				get_viewport().set_input_as_handled()


## The free sibling of the same slide group under `pos`, or null.
func _slide_target(pos: Vector2) -> TouchActionButton:
	if slide_group == &"" or get_parent() == null:
		return null
	for node in get_parent().get_children():
		var other := node as TouchActionButton
		if other != null and other != self and other.slide_group == slide_group and other._finger == -1 \
				and other.is_visible_in_tree() and other._contains_global(pos):
			return other
	return null


func _contains_global(pos: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(get_global_transform_with_canvas().affine_inverse() * pos)


func _set_pressed(down: bool) -> void:
	if _pressed == down:
		return
	_pressed = down
	if hold_action.is_empty():
		TouchInput.set_action(action, down)
		if down:
			tapped.emit()
	elif down:
		_pending_tap = true
		_held_seconds = 0.0
		set_physics_process(true)
	elif _holding:
		_holding = false
		TouchInput.set_action(hold_action, false)
	else:
		set_physics_process(false)
		if _pending_tap:
			_pending_tap = false
			var tap := action
			TouchInput.set_action(tap, true)
			TouchInput.set_action(tap, false)
			tapped.emit()
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if skin_texture != null:
		var tint := skin_tint * Color(0.74, 0.74, 0.74) if _pressed else skin_tint
		draw_texture_rect(skin_texture, Rect2(Vector2.ZERO, size), false, tint)
		if skin_caption_size > 0:
			var caption_font := get_theme_font(&"font", &"UiInkLabel")
			var caption_size := fitted_caption_size(caption_font, label_text, skin_caption_size, w)
			var caption_width := caption_font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size).x
			var caption_position := Vector2(floorf((w - caption_width) * 0.5), floorf(h * 0.83))
			draw_string(caption_font, caption_position, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size, INK)
		_draw_badge(w)
		return
	var bg := ACCENT if accent else (PRESSED if _pressed else FACE)
	var border := ACCENT_SHADOW if accent and _pressed else WOOD
	draw_face(self, Rect2(Vector2.ZERO, size), bg, border)
	_draw_badge(w)
	if label_text == "←" or label_text == "→":
		var left := label_text == "←"
		var aw := KeyCap.ARROW[0].length()
		var ah := KeyCap.ARROW.size()
		var ax := floorf((w - aw) * 0.5)
		var ay := floorf((h - ah) * 0.5)
		for row in ah:
			for col in aw:
				if KeyCap.ARROW[row][col] == "#":
					var px := aw - 1 - col if left else col
					draw_rect(Rect2(ax + px, ay + row, 1, 1), INK)
		return
	draw_caption(self, label_text)


static func draw_face(target: Control, rect: Rect2, bg: Color, border: Color = WOOD) -> void:
	target.draw_rect(rect, INK)
	target.draw_rect(rect.grow(-1), border)
	target.draw_rect(rect.grow(-3), bg)


static func draw_caption(target: Control, caption: String) -> void:
	var font := target.get_theme_default_font()
	var font_size := target.get_theme_default_font_size()
	var text_w := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := floorf((target.size.x - text_w) * 0.5)
	var y := floorf((target.size.y + 10.0) * 0.5)
	target.draw_string(font, Vector2(x, y), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)


## Largest font size, from preferred down to CAPTION_MIN_SIZE, at which text fits inside width minus CAPTION_MARGIN on each side.
static func fitted_caption_size(font: Font, text: String, preferred: int, width: float) -> int:
	var font_size := preferred
	while font_size > CAPTION_MIN_SIZE and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width - CAPTION_MARGIN * 2.0:
		font_size -= 1
	return font_size


func _draw_badge(w: float) -> void:
	if badge <= 0:
		return
	var text := str(badge) if badge <= BADGE_MAX else "%d+" % BADGE_MAX
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	var text_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var bw := maxf(BADGE_HEIGHT, ceilf(text_w) + 4.0)
	var box := Rect2(w - bw, 0, bw, BADGE_HEIGHT)
	draw_rect(box, INK)
	draw_rect(box.grow(-1.0), ACCENT)
	draw_string(font, Vector2(box.position.x + floorf((bw - text_w) * 0.5), BADGE_HEIGHT - 2.0), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PAPER)
