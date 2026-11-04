@tool
extends Node2D
## Replace this presentation component with licensed art without touching physics.

@export var roof_color: Color = Color("65949a"):
	set(value):
		roof_color = value
		queue_redraw()
var size: Vector2 = Vector2(224, 128)


func _draw() -> void:
	draw_set_transform(Vector2(0, -size.y))
	var wing: float = (size.x - 48.0) / 2.0
	var depth: float = size.y - 32.0
	# Paved entry recess remains visible and walkable up to the closed inner door.
	draw_rect(Rect2(wing, depth, 48, 32), Color("b7b7a3"))
	draw_rect(Rect2(0, 0, size.x, depth), Color("273d48"))
	draw_rect(Rect2(0, depth, wing, 32), Color("273d48"))
	draw_rect(Rect2(size.x - wing, depth, wing, 32), Color("273d48"))
	draw_rect(Rect2(3, 3, size.x - 6, depth - 6), roof_color)
	draw_rect(Rect2(3, depth - 3, wing - 6, 32), roof_color.darkened(0.15))
	draw_rect(Rect2(size.x - wing + 3, depth - 3, wing - 6, 32), roof_color.darkened(0.15))
	draw_rect(Rect2(6, 28, size.x - 12, 2), roof_color.lightened(0.3))
	# Abstract roof seams and vents, not claims about real building architecture.
	for x in range(24, int(size.x) - 20, 32):
		draw_rect(Rect2(x, 36, 2, maxf(depth - 52, 8)), roof_color.darkened(0.12))
	for x in range(16, int(size.x) - 24, 48):
		draw_rect(Rect2(x, depth - 17, 24, 8), Color("426574"))
		draw_rect(Rect2(x + 2, depth - 16, 20, 2), Color("b3d3c9"))
	draw_rect(Rect2(wing + 8, depth - 8, 32, 8), Color("213543"))
	draw_rect(Rect2(wing + 8, depth, 32, 2), Color("e4bf6c"))
	draw_line(Vector2(size.x / 2.0, depth - 8), Vector2(size.x / 2.0, depth), Color("6b9093"), 2)
	draw_rect(Rect2(wing + 4, size.y - 3, 40, 3), Color("e4bf6c"))
