class_name CourtFloor
extends Control
## A green outdoor court drawn in code (G6, like the courts behind Tòa C): a plain surface (optional planks for a
## wooden look), and for the court menu (Figma 61:49) the lines of a full court with a hoop at each end. Colours from
## upl_core_v1.

const PLANK_STEP := 12.0

@export var full_court: bool = false
@export var planks: bool = false
@export var floor_color := Color("365b3d")
## The planks' lines, and the key's paint on the full court.
@export var plank_color := Color("527a49")
@export var line_color := Color("eee5cf")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), floor_color)
	var y := PLANK_STEP if planks else size.y
	while y < size.y:
		draw_rect(Rect2(0, y, size.x, 1), plank_color)
		y += PLANK_STEP
	if full_court:
		_draw_full_court()


## Figma 61:49 at half scale: an outline inset 31 px, a centre line and circle, a key and a hoop at each end.
func _draw_full_court() -> void:
	var court := Rect2(31, 51, size.x - 62, size.y - 72)
	draw_rect(court, line_color, false, 2.0)
	draw_line(Vector2(size.x / 2.0, court.position.y), Vector2(size.x / 2.0, court.end.y), line_color, 2.0)
	draw_arc(Vector2(size.x / 2.0, court.get_center().y), 16.0, 0.0, TAU, 32, line_color, 2.0)
	for side in [-1.0, 1.0]:
		var edge: float = court.position.x if side < 0.0 else court.end.x
		var key := Rect2(edge if side < 0.0 else edge - 46.0, court.get_center().y - 43.0, 46.0, 86.0)
		draw_rect(key, plank_color)
		draw_rect(key, line_color, false, 2.0)
		draw_arc(Vector2(edge, court.get_center().y), 130.0, -PI / 2.0 if side < 0.0 else PI / 2.0,
				PI / 2.0 if side < 0.0 else PI * 1.5, 48, line_color, 2.0)
		var board_x: float = edge + 4.0 * side
		draw_rect(Rect2(board_x - 2.0, court.get_center().y - 40.0, 4.0, 80.0), Color("9b9c91"))
		draw_rect(Rect2(board_x - 2.0, court.get_center().y - 40.0, 4.0, 80.0), Color("222034"), false, 1.0)
		draw_arc(Vector2(board_x + 21.0 * side, court.get_center().y), 11.0, 0.0, TAU, 24, Color("914b4b"), 2.0)
