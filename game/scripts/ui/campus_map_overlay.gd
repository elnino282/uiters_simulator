extends Control
## Optional schematic navigation overlay. UI stays outside Player/world physics.

var campus: Node2D
var player: Node2D
var data: Dictionary = {}
const MAP_RECT := Rect2(18, 36, 440, 260)


func configure(world: Node2D, actor: Node2D) -> void:
	campus = world
	player = actor
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/campus/uit_layout.json"))
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_M:
			visible = not visible
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_ESCAPE and visible:
			hide()
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _map_point(point: Vector2) -> Vector2:
	return MAP_RECT.position + point / Vector2(data["terrain"]["size_cells"][0] * 16, data["terrain"]["size_cells"][1] * 16) * MAP_RECT.size


func _draw() -> void:
	if data.is_empty():
		return
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(0, 0, 476, 330), Color("172b32"))
	draw_string(font, Vector2(18, 22), "UIT / CAMPUS DIRECTORY", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("eee5cf"))
	draw_rect(MAP_RECT, Color("71936b"))
	for kind: String in ["roads", "paths", "plazas"]:
		for cell_rect: Array in data["terrain"][kind]:
			var point := _map_point(Vector2(cell_rect[0], cell_rect[1]) * 16)
			var end := _map_point(Vector2(cell_rect[0] + cell_rect[2], cell_rect[1] + cell_rect[3]) * 16)
			draw_rect(Rect2(point, end - point), Color("696a6a") if kind == "roads" else Color("c7c7b3"))
	for entry: Dictionary in data["landmarks"]:
		if entry["type"] not in ["building", "gate", "parking", "court", "sports", "service"]:
			continue
		var r: Array = entry["footprint_cells"]
		var point := _map_point(Vector2(r[0], r[1]) * 16)
		var end := _map_point(Vector2(r[0] + r[2], r[1] + r[3]) * 16)
		var color := Color("558999") if entry["type"] == "building" else Color("987051")
		draw_rect(Rect2(point, end - point), color)
		var label: String = entry["blueprint_label"]
		draw_string(font, point + Vector2(2, 11), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("fff6dc"))
	if is_instance_valid(campus) and is_instance_valid(player):
		draw_circle(_map_point(campus.to_local(player.global_position)), 3, Color("ffdb7a"))
	draw_string(font, Vector2(18, 310), "Yellow = you   * placements provisional   N ~ lower-left", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("efbd70"))
	draw_string(font, Vector2(18, 325), "M / ESC close     |     Interiors closed", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("abc3bc"))
