class_name OutlineLabel
extends Control
## Text with a 1 px ink outline for labels drawn straight over the court and its trees (G6): the bitmap Uiters Pixel
## font has no outline, so the text is drawn four times offset in ink and once in its colour. The font comes from the
## theme type `font_type` (MinigameHudLabel 16, MinigameHudBig 32, MinigamePopup...). Whole pixels only.

const INK := Color("222034")
const OUTLINE: Array[Vector2] = [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]

@export var text: String = "":
	set(value):
		text = value
		update_minimum_size()
		queue_redraw()
@export var font_type: StringName = &"MinigameHudLabel":
	set(value):
		font_type = value
		update_minimum_size()
		queue_redraw()
@export var colour := Color("eee5cf"):
	set(value):
		colour = value
		queue_redraw()
@export var centred: bool = false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _get_minimum_size() -> Vector2:
	var font := get_theme_font(&"font", font_type)
	var font_size := get_theme_font_size(&"font_size", font_type)
	return (font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size) + Vector2(2, 2)).ceil()


func _draw() -> void:
	var font := get_theme_font(&"font", font_type)
	var font_size := get_theme_font_size(&"font_size", font_type)
	var x := 1.0
	if centred:
		x = roundf((size.x - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) / 2.0)
	draw_outlined(self, font, Vector2(x, 1.0 + font.get_ascent(font_size)), text, font_size, colour)


## Draws `text` with its baseline at `base` on `canvas`, outlined in ink.
static func draw_outlined(canvas: CanvasItem, font: Font, base: Vector2, line: String, font_size: int, fill: Color) -> void:
	for offset in OUTLINE:
		canvas.draw_string(font, base + offset, line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)
	canvas.draw_string(font, base, line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, fill)
