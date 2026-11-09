class_name CampusPixelMap
extends Control
## Campus map overlay for CampusPixelArt (M toggles, Esc closes). Drawn from the Phase 01 layout data in the same
## frame as the world (gate_demo_conversion.tres), so it matches the pixel-art campus. UI only: no physics.

const PANEL := Rect2(16, 16, 608, 328)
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


func configure(world_area: Rect2, actor: Node2D) -> void:
	player = actor
	area = world_area
	var config := load(GateDemoBuilder.CONFIG_PATH) as CampusConversionConfig
	var result := CampusLayoutImporter.load_dir(config.data_dir)
	var conv := CampusCoordinateConverter.from_metadata(result.metadata, config)
	var inner := PANEL.grow(-12)
	inner.position.y += 14
	inner.size.y -= 14
	_scale = minf(inner.size.x / area.size.x, inner.size.y / area.size.y)
	_origin = inner.position + (inner.size - area.size * _scale) * 0.5
	_shapes.clear()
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


func _to_map(p: Vector2) -> Vector2:
	return _origin + (p - area.position) * _scale


func _to_map_ring(ring: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(ring.size())
	for i in ring.size():
		out[i] = _to_map(ring[i])
	return out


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


func _draw() -> void:
	draw_rect(PANEL, Color("172b32ee"))
	draw_rect(PANEL, Color("eee5cf"), false, 1.0)
	var font := ThemeDB.fallback_font
	draw_string(font, PANEL.position + Vector2(10, 18), "UIT — bản đồ khuôn viên (M để đóng) · hướng Bắc chưa xác minh", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("eee5cf"))
	for s in _shapes:
		draw_colored_polygon(s[1], COLORS.get(s[0], Color.WHITE))
	for l in _labels:
		draw_string(font, l[1] + Vector2(-30, 4), l[0], HORIZONTAL_ALIGNMENT_CENTER, 60, 9, Color("222034"))
	for g in _gates:
		draw_circle(g[1], 3.0, Color("e5ac69"))
		draw_string(font, g[1] + Vector2(5, -4), g[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("e5ac69"))
	if player != null:
		var p := _to_map(player.global_position)
		draw_circle(p, 3.5, Color("222034"))
		draw_circle(p, 2.5, Color("f1c9a0"))
