class_name UiMenuButton
extends Button
## Menu button with what the theme's StyleBoxFlat states cannot give (UI_STYLE §7): the inner wood border,
## the ▸ cursor, and a focused locked button that keeps its locked colours. Hovering moves focus, so mouse
## and keyboard share one state. A locked button is a disabled one: it takes focus but never presses.

const INNER_BORDER := Color("674c3b")
const CURSOR_GAP := 4.0

## Shown by the screen while this button is locked and focused.
@export var lock_reason: String = ""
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


## Top-left of the ▸ cursor: left of the centred label, one pixel lower while held like the label itself.
func cursor_origin() -> Vector2:
	var font_size := get_theme_font_size(&"font_size")
	var text_width := get_theme_font(&"font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := floorf((size.x - text_width) / 2.0) - CURSOR_GAP - UiMarks.CURSOR_SIZE.x
	var y := floorf((size.y - UiMarks.CURSOR_SIZE.y) / 2.0)
	var mode := get_draw_mode()
	if mode == DRAW_PRESSED or mode == DRAW_HOVER_PRESSED:
		y += 1.0
	return Vector2(x, y)


func _draw() -> void:
	if not disabled:
		UiMarks.draw_frame(self, Rect2(Vector2.ONE, size - Vector2(2, 2)), INNER_BORDER)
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
