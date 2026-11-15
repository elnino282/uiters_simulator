@tool
class_name KeyCap
extends Control
## A key cap in the [E] prompt's style (UI_STYLE §6): ink outline, #c46c56 face, a 1 px #914b4b shadow and the key's
## name in ink. Wide enough for its text ("T", "M", "Esc"); 19 px tall. Drawn with filled rects on whole pixels.

const HEIGHT := 19.0
## Face padding on each side of the text.
const PADDING := 3.0
## Baseline of the text: 1 px border plus the font's 12 px ascent.
const BASELINE := 13.0
const INK := Color("222034")
const FACE := Color("c46c56")
const SHADOW := Color("914b4b")

@export var text: String = "E":
	set(value):
		text = value
		update_minimum_size()
		queue_redraw()


func _get_minimum_size() -> Vector2:
	return Vector2(ceilf((_text_width() + 2.0 * (PADDING + 1.0)) / 2.0) * 2.0, HEIGHT)


func _draw() -> void:
	var width := size.x
	draw_rect(Rect2(0, 0, width, HEIGHT), INK)
	draw_rect(Rect2(1, 1, width - 2, 16), FACE)
	draw_rect(Rect2(1, 17, width - 2, 1), SHADOW)
	var x := floorf((width - _text_width()) / 2.0)
	draw_string(get_theme_default_font(), Vector2(x, BASELINE), text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			get_theme_default_font_size(), INK)


func _text_width() -> float:
	return get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_default_font_size()).x
