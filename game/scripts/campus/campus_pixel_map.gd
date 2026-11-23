class_name CampusPixelMap
extends Control
## Campus map overlay for CampusPixelArt (M toggles, Esc closes). Drawn from the Phase 01 layout data in the same
## frame as the world (gate_demo_conversion.tres), so it matches the pixel-art campus. UI only: no physics.
## Frame, title and legend follow docs/art/UI_STYLE.md; the "you are here" pin and the objective marker are drawn
## last so nothing covers them (2026-11-11 feedback). Orientation and scale are unverified: see CAMPUS_REFERENCE.md.

const PANEL := Rect2(16, 16, 608, 328)
## Where the map's frame is drawn; the shell's menu moves it under its tab bar (G10, set_panel).
var panel := PANEL
const TITLE := "Bản đồ khuôn viên UIT"
const CLOSE_HINT := "M / Esc: đóng"
const PLAY_SPOT_LEGEND := "Điểm chơi"
const HEADER_HEIGHT := 30.0
const FOOTER_HEIGHT := 24.0
## Uiters Pixel, the project font, at its 16 px cell (G2f): title, legend, place names and the pin tag.
const UI_FONT_SIZE := 16
const INK := Color("222034")
const WOOD := Color("674c3b")
const PAPER := Color("eee5cf")
const MAP_GROUND := Color("172b32")
const PIN := Color("e5ac69")
const OBJECTIVE := Color("c46c56")
## Play spots (courts, pitch, the doors to the piano and the classroom): the progress green of UI_STYLE §2.
const PLAY_SPOT := Color("a4bb72")
const BLINK_SECONDS := 0.5

## Pressed `toggle_map` while the map is locked (Chapter 1: before the student card).
signal open_refused

## A locked map does not open; GameplayRoot locks it until the map_unlocked flag (unlocked by default, so the
## review scenes are unchanged).
var locked: bool = false
## Display names that differ from the Phase 01 export (which is byte-pinned and never edited). Keyed by record id.
const LABEL_OVERRIDES := {"building_03": "Canteen"}
const COLORS := {
	"lawn": Color("527a49"), "road": Color("3f3f55"), "pavement": Color("c7c7b3"), "walkway": Color("9b9c91"),
	"court_or_plaza": Color("558999"), "building": Color("c49a6c"),
}

var player: Node2D
var area := Rect2()
var _shapes: Array = []      # [category, PackedVector2Array in map space]
var _labels: Array = []      # [text, map position]
var _gates: Array = []
var _scale := 1.0
var _origin := Vector2.ZERO
## Quest targets in world space: one for most steps, several while any of a few landmarks will do.
var _objectives := PackedVector2Array()
## Where there is something to play, in world space (LevelFacade.play_spots).
var _play_spots := PackedVector2Array()


func configure(world_area: Rect2, actor: Node2D) -> void:
	player = actor
	area = world_area
	var config := load(GateDemoBuilder.CONFIG_PATH) as CampusConversionConfig
	var result := CampusLayoutImporter.load_dir(config.data_dir)
	var conv := CampusCoordinateConverter.from_metadata(result.metadata, config)
	var inner := panel.grow(-12)
	inner.position.y += HEADER_HEIGHT - 12.0
	inner.size.y -= HEADER_HEIGHT + FOOTER_HEIGHT - 24.0
	_scale = minf(inner.size.x / area.size.x, inner.size.y / area.size.y)
	_origin = inner.position + (inner.size - area.size * _scale) * 0.5
	_shapes.clear()
	_labels.clear()
	_gates.clear()
	for category in ["lawn", "pavement", "walkway", "court_or_plaza", "road", "building"]:
		for rec in result.records_in([category]):
			for poly in rec.footprint.polygons:
				var holes: Array[PackedVector2Array] = []
				for h in poly.holes:
					holes.append(_to_map_ring(conv.ring_to_2d(h)))
				var ring := CampusSceneBuilder.bridge_holes(_to_map_ring(conv.ring_to_2d(poly.outer)), holes)
				if not Geometry2D.triangulate_polygon(ring).is_empty():
					_shapes.append([category, ring])
			if category == "building":
				_labels.append([label_for(String(rec.id), String(rec.name)), _to_map(conv.position_to_2d(rec.transform.position))])
	for g in result.records_in(["gate"]):
		_gates.append([String(g.name), _to_map(conv.position_to_2d(g.transform.position))])
	queue_redraw()


## Map label of a building record: the owner's display name if there is one, else the export name without its suffix.
static func label_for(id: String, export_name: String) -> String:
	return LABEL_OVERRIDES.get(id, export_name.get_slice(" (", 0))


## Shows the current quest target (world position) on the map, or hides the marker.
## Moves the map's frame to `rect` (screen pixels) and fits the campus into it again.
func set_panel(rect: Rect2) -> void:
	panel = rect
	if player != null:
		configure(area, player)
	queue_redraw()


func set_objective(world_position: Vector2, shown: bool) -> void:
	set_objectives(PackedVector2Array([world_position]) if shown else PackedVector2Array())


## Marks every given quest target (world positions); an empty list hides the markers.
func set_objectives(world_positions: PackedVector2Array) -> void:
	_objectives = world_positions
	queue_redraw()


## How many names the map draws: one per building and one per gate.
func label_count() -> int:
	return _labels.size() + _gates.size()


## Marks every given play spot (world positions) with a small square; an empty list hides them.
func set_play_spots(world_positions: PackedVector2Array) -> void:
	_play_spots = world_positions
	queue_redraw()


func play_spot_count() -> int:
	return _play_spots.size()


## Where a play spot's square is drawn (whole pixels).
func play_spot_marker_position(index: int) -> Vector2:
	return _to_map(_play_spots[index]).round()


func has_objective() -> bool:
	return not _objectives.is_empty()


func objective_count() -> int:
	return _objectives.size()


## Where the "you are here" pin is drawn, in this control's space (whole pixels).
func player_marker_position() -> Vector2:
	return _to_map(player.global_position).round() if player != null else Vector2.INF


## Where the first objective marker is drawn (whole pixels).
func objective_marker_position(index: int = 0) -> Vector2:
	return _to_map(_objectives[index]).round()


func _to_map(p: Vector2) -> Vector2:
	return _origin + (p - area.position) * _scale


func _to_map_ring(ring: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(ring.size())
	for i in ring.size():
		out[i] = _to_map(ring[i])
	return out


func set_locked(on: bool) -> void:
	locked = on
	if locked:
		hide()


## `toggle_map` (M) opens and closes the map; `pause` (Esc) closes it before the pause menu sees it (PD-014).
func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(&"toggle_map"):
		get_viewport().set_input_as_handled()
		if visible:
			hide()
		elif locked:
			open_refused.emit()
		else:
			show()
	elif event.is_action_pressed(&"pause") and visible:
		hide()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	# Frame (UI_STYLE §3): 1 px ink, 3 px wood, then an opaque map ground. No alpha.
	draw_rect(panel, INK)
	draw_rect(panel.grow(-1), WOOD)
	draw_rect(panel.grow(-4), MAP_GROUND)
	var ui_font := get_theme_default_font()
	draw_string(ui_font, panel.position + Vector2(12, 22), TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, UI_FONT_SIZE, PAPER)
	for s in _shapes:
		draw_colored_polygon(s[1], COLORS.get(s[0], Color.WHITE))
	for l in _labels:
		draw_string(ui_font, l[1] + Vector2(-40, 4), l[0], HORIZONTAL_ALIGNMENT_CENTER, 80, UI_FONT_SIZE, INK)
	for g in _gates:
		draw_circle(g[1], 3.0, PIN)
		draw_string(ui_font, g[1] + Vector2(5, -4), g[0], HORIZONTAL_ALIGNMENT_LEFT, -1, UI_FONT_SIZE, PIN)
	_draw_legend(ui_font)
	for i in _play_spots.size():
		_draw_play_spot(play_spot_marker_position(i))
	for i in _objectives.size():
		_draw_objective(objective_marker_position(i))
	if player != null:
		_draw_pin(player_marker_position(), ui_font)


func _draw_legend(font: Font) -> void:
	var y := panel.end.y - 8.0
	var x := panel.position.x + 14.0
	_draw_pin_dot(Vector2(x + 4, y - 5))
	draw_string(font, Vector2(x + 14, y), "Bạn", HORIZONTAL_ALIGNMENT_LEFT, -1, UI_FONT_SIZE, PAPER)
	var next := x + 14.0 + font.get_string_size("Bạn", HORIZONTAL_ALIGNMENT_LEFT, -1, UI_FONT_SIZE).x + 16.0
	_draw_objective(Vector2(next, y - 5))
	draw_string(font, Vector2(next + 10, y), "Nhiệm vụ", HORIZONTAL_ALIGNMENT_LEFT, -1, UI_FONT_SIZE, PAPER)
	next += 10.0 + font.get_string_size("Nhiệm vụ", HORIZONTAL_ALIGNMENT_LEFT, -1, UI_FONT_SIZE).x + 16.0
	_draw_play_spot(Vector2(next, y - 5))
	draw_string(font, Vector2(next + 10, y), PLAY_SPOT_LEGEND, HORIZONTAL_ALIGNMENT_LEFT, -1, UI_FONT_SIZE, PAPER)
	var hint_width := font.get_string_size(CLOSE_HINT, HORIZONTAL_ALIGNMENT_LEFT, -1, UI_FONT_SIZE).x
	draw_string(font, Vector2(panel.end.x - 14.0 - hint_width, y), CLOSE_HINT, HORIZONTAL_ALIGNMENT_LEFT, -1, UI_FONT_SIZE, PAPER)


## "You are here": a ring that blinks between two colours (no alpha), a pin with an ink outline and a "Bạn" tag.
func _draw_pin(p: Vector2, font: Font) -> void:
	var blink := int(Time.get_ticks_msec() / (BLINK_SECONDS * 1000.0)) % 2 == 0
	draw_circle(p, 8.0, INK)
	draw_circle(p, 7.0, PIN if blink else PAPER)
	draw_circle(p, 5.0, INK)
	_draw_pin_dot(p)
	var tag := Rect2(p + Vector2(-13, -27), Vector2(26, 17))
	draw_rect(tag, INK)
	draw_rect(tag.grow(-1), PIN)
	draw_string(font, tag.position + Vector2(0, 13), "Bạn", HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, UI_FONT_SIZE, INK)


func _draw_pin_dot(p: Vector2) -> void:
	draw_circle(p, 4.0, INK)
	draw_circle(p, 3.0, PIN)
	draw_rect(Rect2(p - Vector2.ONE, Vector2(2, 2)), PAPER)


func _draw_play_spot(p: Vector2) -> void:
	draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), INK)
	draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), PLAY_SPOT)


func _draw_objective(p: Vector2) -> void:
	var outer := PackedVector2Array([p + Vector2(0, -7), p + Vector2(7, 0), p + Vector2(0, 7), p + Vector2(-7, 0)])
	var inner := PackedVector2Array([p + Vector2(0, -5), p + Vector2(5, 0), p + Vector2(0, 5), p + Vector2(-5, 0)])
	draw_colored_polygon(outer, INK)
	draw_colored_polygon(inner, OBJECTIVE)
