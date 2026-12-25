@tool
class_name KeyCap
extends Control
## A key cap in the [E] prompt's style (UI_STYLE §6): ink outline, #c46c56 face, a 1 px #914b4b shadow and the key's
## name in ink. Wide enough for its text ("T", "M", "Esc"); 19 px tall. Drawn with filled rects on whole pixels.
## Uiters Pixel has no arrow glyphs, so "←" and "→" are drawn as a pixel arrow (G8R, the versus controls page).
## A `quiet` cap (paper tan, wood outline) is a reminder of a key on the HUD and the menu; the accent is for the key
## that acts now (UI_STYLE §2, owner 2026-12-07).
## `compact` caps are 15 px tall for thin strips (the versus match's key strip, G8R).

const HEIGHT := 19.0
## Face padding on each side of the text.
const PADDING := 3.0
const INK := Color("222034")
const FACE := Color("c46c56")
const SHADOW := Color("914b4b")
const QUIET_OUTLINE := Color("674c3b")
const QUIET_FACE := Color("dfbf8a")
const QUIET_SHADOW := Color("987051")
## The arrow keys' pixels ("#"), pointing right; "←" mirrors it.
const ARROW: PackedStringArray = [
	"...#...",
	"...##..",
	"######.",
	"#######",
	"######.",
	"...##..",
	"...#...",
]
const ARROW_TOP := 5.0
## The compact cap: height, face height and arrow top.
const COMPACT_HEIGHT := 15.0
const COMPACT_ARROW_TOP := 3.0

@export var text: String = "E":
	set(value):
		text = value
		update_minimum_size()
		queue_redraw()
@export var compact: bool = false:
	set(value):
		compact = value
		update_minimum_size()
		queue_redraw()

@export var quiet: bool = false:
	set(value):
		quiet = value
		queue_redraw()


## Puts one compact cap per key of `keys` in `row`, in place of what it held.
static func fill(row: HBoxContainer, keys: PackedStringArray) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	for key in keys:
		var cap := KeyCap.new()
		cap.text = key
		cap.compact = true
		cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(cap)


func _get_minimum_size() -> Vector2:
	return Vector2(ceilf((_text_width() + 2.0 * (PADDING + 1.0)) / 2.0) * 2.0, _height())


func _height() -> float:
	return COMPACT_HEIGHT if compact else HEIGHT


func _draw() -> void:
	var width := size.x
	var height := _height()
	draw_rect(Rect2(0, 0, width, height), QUIET_OUTLINE if quiet else INK)
	draw_rect(Rect2(1, 1, width - 2, height - 3), QUIET_FACE if quiet else FACE)
	draw_rect(Rect2(1, height - 2, width - 2, 1), QUIET_SHADOW if quiet else SHADOW)
	var x := floorf((width - _text_width()) / 2.0)
	if _is_arrow():
		var left := text == "←"
		for row in ARROW.size():
			for column in ARROW[row].length():
				if ARROW[row][column] == "#":
					var at := ARROW[row].length() - 1 - column if left else column
					draw_rect(Rect2(x + at, (COMPACT_ARROW_TOP if compact else ARROW_TOP) + row, 1, 1), INK)
		return
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	var face_height := height - 3.0
	var baseline := 1.0 + roundf((face_height + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5)
	draw_string(font, Vector2(x, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)


func _is_arrow() -> bool:
	return text == "←" or text == "→"


func _text_width() -> float:
	if _is_arrow():
		return float(ARROW[0].length())
	return get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_default_font_size()).x
