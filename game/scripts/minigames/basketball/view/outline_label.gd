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


## Pixel-font text at a whole-number `scale` with a solid ink outline one font pixel thick on all eight sides (so
## `scale` screen pixels) and a 1 px ink drop shadow: the big arcade words of the versus match (G8R, Figma 16 v2).
## `top_left` is the corner of chunky_size(); draw the font at its native size so the pixels stay square.
static func draw_chunky(canvas: CanvasItem, font: Font, top_left: Vector2, line: String, font_size: int, scale: int,
		fill: Color) -> void:
	var origin := top_left.round() + Vector2(scale, scale)
	var base := Vector2(0.0, font.get_ascent(font_size))
	for pass_offset: Vector2 in [Vector2(0, 1), Vector2.ZERO]:
		canvas.draw_set_transform(origin + pass_offset, 0.0, Vector2(scale, scale))
		for x in [-1, 0, 1]:
			for y in [-1, 0, 1]:
				if x != 0 or y != 0:
					canvas.draw_string(font, base + Vector2(x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)
	canvas.draw_set_transform(origin, 0.0, Vector2(scale, scale))
	canvas.draw_string(font, base, line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, fill)
	canvas.draw_set_transform(Vector2.ZERO)


## The box draw_chunky() fills: the text at `scale` plus its outline and shadow.
static func chunky_size(font: Font, line: String, font_size: int, scale: int) -> Vector2:
	var text := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	return Vector2(text.x * scale + scale * 2, text.y * scale + scale * 2 + 1)
