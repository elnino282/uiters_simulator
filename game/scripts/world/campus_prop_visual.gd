@tool
extends Node2D
## Existing atlas/textures and simple facility markings; no third-party map art.

const ATLAS: Texture2D = preload("res://assets/world/campus_placeholder.svg")
const GATE: Texture2D = preload("res://assets/campus/uit_gate/uit_gate_retractable_gate.png")
var style: String = "tree"
var size_px := Vector2(32, 32)


func _draw() -> void:
	var area := Rect2(Vector2(-size_px.x / 2.0, -size_px.y), size_px)
	match style:
		"tree":
			draw_rect(Rect2(-11, -7, 26, 6), Color(0.13, 0.22, 0.18, 0.3))
			draw_rect(Rect2(-3, -16, 6, 16), Color("674c3b"))
			draw_texture_rect_region(ATLAS, Rect2(-16, -40, 32, 32), Rect2(96, 0, 16, 16))
		"parking":
			draw_rect(area, Color("35566b"))
			draw_rect(area.grow(-3), Color("9b9c91"))
			for x in range(int(area.position.x) + 8, int(area.end.x) - 3, 16):
				draw_line(Vector2(x, area.position.y + 3), Vector2(x, -4), Color("696a6a"), 2)
				draw_rect(Rect2(x - 2, -6, 4, 6), Color("674c3b"))
		"sports_lawn", "sports_court":
			draw_rect(area, Color("527a49") if style == "sports_lawn" else Color("987051"))
			draw_rect(area.grow(-8), Color("eee5cf"), false, 2)
			draw_line(Vector2(0, area.position.y + 8), Vector2(0, -8), Color("eee5cf"), 2)
			if style == "sports_lawn":
				draw_arc(area.get_center(), 12, 0, TAU, 24, Color("eee5cf"), 2)
			else:
				draw_line(Vector2(0, area.position.y + 4), Vector2(0, -4), Color("35566b"), 3)
		"service":
			draw_rect(area, Color("273d48"))
			draw_rect(Rect2(area.position + Vector2(3, 3), size_px - Vector2(6, 20)), Color("987051"))
			draw_rect(Rect2(area.position.x + 3, -17, size_px.x - 6, 14), Color("dfbf8a"))
			for x in range(int(area.position.x) + 12, int(area.end.x) - 16, 32):
				draw_rect(Rect2(x, -15, 18, 8), Color("35566b"))
		"rear_gate":
			draw_texture_rect(GATE, Rect2(-size_px.x / 2.0, -32, (size_px.x - 64) / 2.0, 32), false)
			draw_texture_rect(GATE, Rect2(32, -32, (size_px.x - 64) / 2.0, 32), false)
		"sign":
			draw_rect(Rect2(-2, -20, 4, 20), Color("674c3b"))
			draw_rect(Rect2(-16, -28, 32, 18), Color("273d48"))
			draw_rect(Rect2(-13, -25, 26, 12), Color("dfbf8a"))
			draw_line(Vector2(-10, -19), Vector2(10, -19), Color("35566b"), 2)
