class_name FivesPitch
extends Node2D
## Static pitch markings stay cached when the athletes move.
const ORIGIN := Vector2(44, 58)
const CHALK := Color("eee5cf")
const DARK := Color("365b3d")
const INK := Color("222034")
const CAMPUS := preload("res://assets/minigames/basketball/side_v02/bb_side_v02_bg_campus.png")
const TREES := preload("res://assets/minigames/basketball/side_v02/bb_side_v02_bg_trees.png")


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), DARK)
	draw_texture(CAMPUS, Vector2(0, -86))
	draw_texture(TREES, Vector2(-230, -51))
	draw_rect(Rect2(0, 34, 640, 11), INK)
	draw_rect(Rect2(0, 44, 640, 2), CHALK)
	draw_rect(Rect2(0, 46, 640, 268), DARK)
	draw_rect(Rect2(0, 314, 640, 46), INK)
	draw_rect(Rect2(0, 314, 640, 2), CHALK)
	draw_set_transform(ORIGIN)
	var size := FivesRules.SIZE
	for i in 12:
		var turf := Color("527a49") if i % 2 == 0 else Color("71936b")
		draw_rect(Rect2(i * 46, 0, 46, size.y), turf)
	draw_rect(Rect2(Vector2.ZERO, size), CHALK, false, 2)
	draw_rect(Rect2(275, 0, 2, size.y), CHALK)
	draw_arc(FivesRules.MID, 39, 0, TAU, 80, CHALK, 2)
	draw_circle(FivesRules.MID, 3, CHALK)
	for side in 2:
		draw_set_transform(ORIGIN + Vector2(size.x * side, 0), 0, Vector2(1 - 2 * side, 1))
		_box()


func _box() -> void:
	draw_rect(Rect2(0, 41, 79, 162), CHALK, false, 2)
	draw_rect(Rect2(0, 72, 31, 100), CHALK, false, 2)
	draw_arc(Vector2(61, 122), 36, -PI / 3, PI / 3, 32, CHALK, 2)
	draw_circle(Vector2(61, 122), 2, CHALK)
	draw_arc(Vector2.ZERO, 11, 0, PI / 2, 12, CHALK, 2)
	draw_arc(Vector2(0, 244), 11, -PI / 2, 0, 12, CHALK, 2)
