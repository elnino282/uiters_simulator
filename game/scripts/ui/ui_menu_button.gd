class_name UiMenuButton
extends Button
## Menu button with what the theme's StyleBoxFlat states cannot give (UI_STYLE §7): the inner wood border,
## the ▸ cursor, and a focused locked button that keeps its locked colours. Hovering moves focus, so mouse
## and keyboard share one state. A locked button is a disabled one: it takes focus but never presses.

const INNER_BORDER := Color("674c3b")
const CURSOR_GAP := 4.0
const MARK_SIZE := Vector2(16, 16)

## Shown by the screen while this button is locked and focused.
@export var lock_reason: String = ""
## A brand mark drawn left of the centred label (the title's Discord, PD-105); the cursor goes left of it.
@export var mark: Texture2D
## Draws the focused look without taking focus, for static previews.
@export var focus_look: bool = false:
	set(value):
		focus_look = value
		if is_node_ready():
			_refresh_look()


func _ready() -> void:
	# Button paints the "focus" style over every state, which would hide the pressed and locked colours.
	add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	focus_entered.connect(_refresh_look)
	focus_exited.connect(_refresh_look)
	mouse_entered.connect(grab_focus)
	_refresh_look()


func shows_focus() -> bool:
	return focus_look or has_focus()


## Top-left of the ▸ cursor: left of the centred label (and of its mark, if any), one pixel lower while held like the
## label itself.
func cursor_origin() -> Vector2:
	var x := _label_left() - CURSOR_GAP - UiMarks.CURSOR_SIZE.x
	if mark != null:
		x -= MARK_SIZE.x + CURSOR_GAP
	var y := floorf((size.y - UiMarks.CURSOR_SIZE.y) / 2.0) + _held_offset()
	return Vector2(x, y)


## Where the mark is drawn: left of the label, centred on the button's height.
func mark_rect() -> Rect2:
	var at := Vector2(_label_left() - CURSOR_GAP - MARK_SIZE.x, floorf((size.y - MARK_SIZE.y) / 2.0) + _held_offset())
	return Rect2(at, MARK_SIZE)


func _label_left() -> float:
	var font_size := get_theme_font_size(&"font_size")
	var text_width := get_theme_font(&"font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return floorf((size.x - text_width) / 2.0)


func _held_offset() -> float:
	var mode := get_draw_mode()
	return 1.0 if mode == DRAW_PRESSED or mode == DRAW_HOVER_PRESSED else 0.0


func _draw() -> void:
	if not disabled:
		UiMarks.draw_frame(self, Rect2(Vector2.ONE, size - Vector2(2, 2)), INNER_BORDER)
	if mark != null:
		draw_texture_rect(mark, mark_rect(), false)
	if shows_focus():
		UiMarks.draw_cursor(self, cursor_origin())


func _refresh_look() -> void:
	if shows_focus():
		add_theme_stylebox_override(&"normal", get_theme_stylebox(&"hover"))
		add_theme_color_override(&"font_color", get_theme_color(&"font_hover_color"))
	else:
		remove_theme_stylebox_override(&"normal")
		remove_theme_color_override(&"font_color")
	queue_redraw()
