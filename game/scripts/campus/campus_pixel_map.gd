class_name CampusPixelMap
extends Control
## Campus map overlay for CampusPixelArt (M toggles, Esc closes). Drawn from the Phase 01 layout data in the same
## frame as the world (gate_demo_conversion.tres), so it matches the pixel-art campus. UI only: no physics.
## Frame, title and legend follow docs/art/UI_STYLE.md; the "you are here" pin and the objective marker are drawn
## last so nothing covers them (2026-11-11 feedback). Orientation and scale are unverified: see CAMPUS_REFERENCE.md.
## Names (UX audit 2026-12-02): each building's name sits on a paper tag with an ink border, each gate's short name on
## a dark tag with a pin-coloured border; tags stay inside the frame, step aside from one another and from the "Bạn"
## tag. Hovering (or touching) a play spot names it; set_highlighted_label() rings one building's tag (the menu's
## place list). The close hint hides in a narrow frame (the menu has its own Esc Đóng).

const PANEL := Rect2(16, 16, 608, 328)
## Where the map's frame is drawn; the shell's menu moves it under its tab bar (G10, set_panel).
var panel := PANEL
const TITLE := "Bản đồ khuôn viên UIT"
const CLOSE_HINT := "M / Esc: đóng"
const PLAY_SPOT_LEGEND := "Điểm chơi"
## Below this frame width (the Esc menu's Bản đồ tab) the close hint is left out.
const CLOSE_HINT_MIN_WIDTH := 460.0
## Inner padding of a name tag, and how near (screen pixels) the pointer must be to a play spot to name it.
const TAG_PAD := Vector2(4, 1)
const SPOT_HOVER_RADIUS := 7.0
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
var touch_enabled: bool = false
## Display names that differ from the Phase 01 export (which is byte-pinned and never edited). Keyed by record id.
const LABEL_OVERRIDES := {"building_03": "Canteen"}
const COLORS := {
	"lawn": Color("527a49"), "road": Color("3f3f55"), "pavement": Color("c7c7b3"), "walkway": Color("9b9c91"),
	"court_or_plaza": Color("558999"), "building": Color("c49a6c"),
}

var player: Node2D
var area := Rect2()
## Every lawn, road, pavement and building of the layout as one mesh of coloured triangles in world space: one draw
## call, built once (audit Sprint 2; 1,413 polygons drawn one by one every frame cost 24 ms a frame).
var _mesh: ArrayMesh = null
var _labels: Array = []      # [text, world position]
var _gates: Array = []       # [name, world position]
var _scale := 1.0
var _origin := Vector2.ZERO
## How many times the layout data was read: once, however often the frame moves (tests).
var layout_loads: int = 0
## Quest targets in world space: one for most steps, several while any of a few landmarks will do.
var _objectives := PackedVector2Array()
## Where there is something to play, in world space (LevelFacade.play_spots), and what each one is called.
var _play_spots := PackedVector2Array()
var _play_spot_names := PackedStringArray()
## The play spot under the pointer (-1: none), and the place that is ringed ("": none).
var _hover_spot: int = -1
var _highlighted: String = ""
## Places of the menu's list that have no tag on the map (a court, the bike shed): name → world position (set_places).
var _places: Dictionary[String, Vector2] = {}
## What the last draw showed of the moving parts, so the map redraws only when one of them changes.
var _drawn_pin := Vector2.INF
var _drawn_blink: bool = false


func configure(world_area: Rect2, actor: Node2D) -> void:
	player = actor
	area = world_area
	if _mesh == null:
		_load_layout()
	_fit()
	queue_redraw()


## Reads the Phase 01 layout (a 4.7 MB JSON) and builds the mesh and the names, all in world space.
func _load_layout() -> void:
	layout_loads += 1
	var config := load(GateDemoBuilder.CONFIG_PATH) as CampusConversionConfig
	var result := CampusLayoutImporter.load_dir(config.data_dir)
	var conv := CampusCoordinateConverter.from_metadata(result.metadata, config)
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	_labels.clear()
	_gates.clear()
	for category in ["lawn", "pavement", "walkway", "court_or_plaza", "road", "building"]:
		var color: Color = COLORS.get(category, Color.WHITE)
		for rec in result.records_in([category]):
			for poly in rec.footprint.polygons:
				var holes: Array[PackedVector2Array] = []
				for h in poly.holes:
					holes.append(conv.ring_to_2d(h))
				var ring := CampusSceneBuilder.bridge_holes(conv.ring_to_2d(poly.outer), holes)
				for index in Geometry2D.triangulate_polygon(ring):
					vertices.append(ring[index])
					colors.append(color)
			if category == "building":
				_labels.append([label_for(String(rec.id), String(rec.name)), conv.position_to_2d(rec.transform.position)])
	for g in result.records_in(["gate"]):
		_gates.append([String(g.name), conv.position_to_2d(g.transform.position)])
	_mesh = ArrayMesh.new()
	if not vertices.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_COLOR] = colors
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


## Fits the campus area into the frame: the scale and origin every world point is drawn with.
func _fit() -> void:
	var inner := panel.grow(-12)
	inner.position.y += HEADER_HEIGHT - 12.0
	inner.size.y -= HEADER_HEIGHT + FOOTER_HEIGHT - 24.0
	_scale = minf(inner.size.x / area.size.x, inner.size.y / area.size.y)
	_origin = inner.position + (inner.size - area.size * _scale) * 0.5


## Map label of a building record: the owner's display name if there is one, else the export name without its suffix.
static func label_for(id: String, export_name: String) -> String:
	return LABEL_OVERRIDES.get(id, export_name.get_slice(" (", 0))


## Shows the current quest target (world position) on the map, or hides the marker.
## Moves the map's frame to `rect` (screen pixels) and fits the campus into it again.
func set_panel(rect: Rect2) -> void:
	panel = rect
	if player != null:
		_fit()
	queue_redraw()


func set_objective(world_position: Vector2, shown: bool) -> void:
	set_objectives(PackedVector2Array([world_position]) if shown else PackedVector2Array())


## Marks every given quest target (world positions); an empty list hides the markers.
func set_objectives(world_positions: PackedVector2Array) -> void:
	_objectives = world_positions
	queue_redraw()


## The shapes of the layout are one mesh surface, so one draw call (tests).
func shape_surface_count() -> int:
	return _mesh.get_surface_count() if _mesh != null else 0


func shape_triangle_count() -> int:
	return _mesh.surface_get_array_len(0) / 3 if shape_surface_count() > 0 else 0


## How many names the map draws: one per building and one per gate.
func label_count() -> int:
	return _labels.size() + _gates.size()


## Marks every given play spot (world positions) with a small square; an empty list hides them. `names` (one per
## spot) are shown when the pointer is over a spot.
func set_play_spots(world_positions: PackedVector2Array, names: PackedStringArray = PackedStringArray()) -> void:
	_play_spots = world_positions
	_play_spot_names = names
	_hover_spot = -1
	queue_redraw()


## Where the places of the menu's list are, by name (world positions): one that is no building and no gate is marked
## there when it is highlighted.
func set_places(places: Dictionary[String, Vector2]) -> void:
	_places = places
	queue_redraw()


## Rings the place called `label` (a name from the menu's place list): a building's or a gate's tag, else the place's
## own spot (set_places); "" or an unknown name rings none.
func set_highlighted_label(label: String) -> void:
	_highlighted = label
	queue_redraw()


## The place that is ringed now, or "" when the map has nothing of that name.
func highlighted_label() -> String:
	if _labels.any(func(l: Array) -> bool: return l[0] == _highlighted) or _has_gate(_highlighted) \
			or _places.has(_highlighted):
		return _highlighted
	return ""


## Where the ring of a highlighted place without a tag is drawn (this control's space), or Vector2.INF.
func place_marker_position() -> Vector2:
	if _highlighted.is_empty() or not _places.has(_highlighted) or _has_gate(_highlighted) \
			or _labels.any(func(l: Array) -> bool: return l[0] == _highlighted):
		return Vector2.INF
	return _to_map(_places[_highlighted]).round()


func _has_gate(label: String) -> bool:
	return _gates.any(func(g: Array) -> bool: return gate_label(g[0]) == label)


## Names the play spot near `local` (this control's space), if any; returns its index or -1.
func hover_at(local: Vector2) -> int:
	var found := -1
	for i in _play_spots.size():
		if play_spot_marker_position(i).distance_to(local) <= SPOT_HOVER_RADIUS:
			found = i
			break
	if found != _hover_spot:
		_hover_spot = found
		queue_redraw()
	return found


## The name shown for the hovered play spot ("" when none is hovered or it has no name).
func hovered_spot_name() -> String:
	return _play_spot_names[_hover_spot] if _hover_spot >= 0 and _hover_spot < _play_spot_names.size() else ""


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


## Where each name tag is drawn: the buildings' then the gates', in this control's space (tests).
func label_rects() -> Array[Rect2]:
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	var out: Array[Rect2] = []
	for placed: Array in _placed_tags(font, font_size):
		out.append(placed[1])
	return out


## The frame's inside, where tags must stay: below the title, above the legend.
func tag_area() -> Rect2:
	var inner := panel.grow(-6)
	inner.position.y += HEADER_HEIGHT - 6.0
	inner.size.y -= HEADER_HEIGHT + FOOTER_HEIGHT - 12.0
	return inner


## The tag above the "Bạn" pin and its ring, which name tags keep clear of.
func pin_rect() -> Rect2:
	var p := player_marker_position()
	return Rect2(p + Vector2(-13, -27), Vector2(26, 35)) if p != Vector2.INF else Rect2()


func set_locked(on: bool) -> void:
	locked = on
	if locked:
		hide()


## `toggle_map` (M) opens and closes the map; `pause` (Esc) closes it before the pause menu sees it (PD-014).
func _unhandled_input(event: InputEvent) -> void:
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


## The pointer over a play spot names it. The map ignores the mouse (mouse_filter) so it never takes clicks from the
## menu beside it; it only looks at where the pointer is.
func _input(event: InputEvent) -> void:
	if not visible or _play_spots.is_empty():
		return
	if event is InputEventMouseMotion or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed):
		hover_at(make_input_local(event).get(&"position"))


## The drawing is kept between frames; only the blinking pin and the walking player change it.
func _process(_delta: float) -> void:
	if visible and (_blink_on() != _drawn_blink or player_marker_position() != _drawn_pin):
		queue_redraw()


func _blink_on() -> bool:
	return int(Time.get_ticks_msec() / (BLINK_SECONDS * 1000.0)) % 2 == 0


func _draw() -> void:
	_drawn_blink = _blink_on()
	_drawn_pin = player_marker_position()
	# Frame (UI_STYLE §3): 1 px ink, 3 px wood, then an opaque map ground. No alpha.
	draw_rect(panel, INK)
	draw_rect(panel.grow(-1), WOOD)
	draw_rect(panel.grow(-4), MAP_GROUND)
	var ui_font := get_theme_default_font()
	var ui_size := get_theme_default_font_size()
	draw_string(ui_font, panel.position + Vector2(12, 10 + ui_font.get_ascent(ui_size)), TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, ui_size, PAPER)
	if _mesh != null and _mesh.get_surface_count() > 0:
		draw_set_transform(_origin - area.position * _scale, 0.0, Vector2(_scale, _scale))
		draw_mesh(_mesh, null)
		draw_set_transform(Vector2.ZERO)
	for g in _gates:
		draw_circle(_to_map(g[1]), 3.0, PIN)
	for placed: Array in _placed_tags(ui_font, ui_size):
		_draw_tag(placed, ui_font, ui_size)
	_draw_legend(ui_font, ui_size)
	for i in _play_spots.size():
		_draw_play_spot(play_spot_marker_position(i))
	for i in _objectives.size():
		_draw_objective(objective_marker_position(i))
	if player != null:
		_draw_pin(player_marker_position(), ui_font, ui_size)
	if place_marker_position() != Vector2.INF:
		_draw_place(place_marker_position(), _highlighted, ui_font, ui_size)
	if not hovered_spot_name().is_empty():
		_draw_spot_name(play_spot_marker_position(_hover_spot), hovered_spot_name(), ui_font, ui_size)


## Every name tag, placed: [text, rect, is_gate]. A building's tag is centred on the building, a gate's sits right of
## its dot; each is kept inside tag_area(), and steps aside (down, then up, then left) from the tags placed before it,
## the play-spot squares and the "Bạn" tag.
func _placed_tags(font: Font, font_size: int) -> Array:
	var area_rect := tag_area()
	var taken: Array[Rect2] = []
	var pin := pin_rect()
	if pin.has_area():
		taken.append(pin)
	for i in _play_spots.size():
		taken.append(Rect2(play_spot_marker_position(i) - Vector2(5, 5), Vector2(10, 10)))
	var out: Array = []
	var height := font.get_height(font_size) + TAG_PAD.y * 2.0
	for l in _labels:
		var size := Vector2(font.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + TAG_PAD.x * 2.0, height)
		var rect := Rect2((_to_map(l[1]) - size * 0.5).round(), size)
		rect = _clear_of(_clamped(rect, area_rect), taken, area_rect)
		taken.append(rect)
		out.append([l[0], rect, false])
	for g in _gates:
		var text := gate_label(g[0])
		var size := Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + TAG_PAD.x * 2.0, height)
		var at := _to_map(g[1])
		var rect := Rect2((at + Vector2(6, -size.y * 0.5)).round(), size)
		rect = _clear_of(_clamped(rect, area_rect), taken, area_rect)
		taken.append(rect)
		out.append([text, rect, true])
	return out


## The short name of a gate on the map: "CỔNG A - HÀN THUYÊN" → "Cổng A".
static func gate_label(export_name: String) -> String:
	return export_name.get_slice(" - ", 0).strip_edges().to_lower().capitalize()


func _clamped(rect: Rect2, bounds: Rect2) -> Rect2:
	rect.position.x = clampf(rect.position.x, bounds.position.x, maxf(bounds.position.x, bounds.end.x - rect.size.x))
	rect.position.y = clampf(rect.position.y, bounds.position.y, maxf(bounds.position.y, bounds.end.y - rect.size.y))
	return rect


## `rect` moved to the first nearby place that overlaps none of `taken` (it stays put when none is free).
func _clear_of(rect: Rect2, taken: Array[Rect2], bounds: Rect2) -> Rect2:
	var step := rect.size.y + 1.0
	for offset: Vector2 in [Vector2.ZERO, Vector2(0, step), Vector2(0, -step), Vector2(0, step * 2.0),
			Vector2(-rect.size.x - 4.0, 0), Vector2(0, -step * 2.0)]:
		var moved := _clamped(Rect2(rect.position + offset, rect.size), bounds)
		if not taken.any(func(other: Rect2) -> bool: return other.intersects(moved)):
			return moved
	return rect


func _draw_tag(placed: Array, font: Font, font_size: int) -> void:
	var rect: Rect2 = placed[1]
	var gate: bool = placed[2]
	var ringed: bool = placed[0] == _highlighted
	if ringed:
		draw_rect(rect.grow(2), INK if gate else PIN)
	# A gate's tag is outlined in the map's ground; ringed, it is filled like a building's.
	var plain := gate and not ringed
	draw_rect(rect, PIN if gate else INK)
	draw_rect(rect.grow(-1), MAP_GROUND if plain else (PIN if gate else PAPER))
	var baseline := rect.position.y + TAG_PAD.y + font.get_ascent(font_size)
	draw_string(font, Vector2(rect.position.x, baseline), placed[0], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size,
			PIN if plain else INK)


## A highlighted place that has no tag: a ring where it is, and its name above, as a building's ringed tag.
func _draw_place(at: Vector2, text: String, font: Font, font_size: int) -> void:
	var ring := Rect2(at - Vector2(7, 7), Vector2(14, 14))
	draw_rect(ring.grow(1), INK, false, 1.0)
	draw_rect(ring, PIN, false, 2.0)
	draw_rect(ring.grow(-2), INK, false, 1.0)
	var size := Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + TAG_PAD.x * 2.0,
			font.get_height(font_size) + TAG_PAD.y * 2.0)
	var rect := _clamped(Rect2((at + Vector2(-size.x * 0.5, -size.y - 12.0)).round(), size), tag_area())
	_draw_tag([text, rect, false], font, font_size)


## The hovered play spot's name: paper text on ink, with the play-spot green border, above the square.
func _draw_spot_name(at: Vector2, text: String, font: Font, font_size: int) -> void:
	var size := Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + TAG_PAD.x * 2.0,
			font.get_height(font_size) + TAG_PAD.y * 2.0)
	var rect := _clamped(Rect2((at + Vector2(-size.x * 0.5, -size.y - 8.0)).round(), size), tag_area())
	draw_rect(rect, PLAY_SPOT)
	draw_rect(rect.grow(-1), INK)
	draw_string(font, Vector2(rect.position.x, rect.position.y + TAG_PAD.y + font.get_ascent(font_size)), text,
			HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, PAPER)


func _draw_legend(font: Font, font_size: int) -> void:
	var y := panel.end.y - 8.0
	var x := panel.position.x + 14.0
	_draw_pin_dot(Vector2(x + 4, y - 5))
	draw_string(font, Vector2(x + 14, y), "Bạn", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PAPER)
	var next := x + 14.0 + font.get_string_size("Bạn", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 16.0
	_draw_objective(Vector2(next, y - 5))
	draw_string(font, Vector2(next + 10, y), "Nhiệm vụ", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PAPER)
	next += 10.0 + font.get_string_size("Nhiệm vụ", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 16.0
	_draw_play_spot(Vector2(next, y - 5))
	draw_string(font, Vector2(next + 10, y), PLAY_SPOT_LEGEND, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PAPER)
	if not touch_enabled and panel.size.x >= CLOSE_HINT_MIN_WIDTH:
		var hint_width := font.get_string_size(CLOSE_HINT, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, Vector2(panel.end.x - 14.0 - hint_width, y), CLOSE_HINT, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PAPER)


## "You are here": a ring that blinks between two colours (no alpha), a pin with an ink outline and a "Bạn" tag.
func _draw_pin(p: Vector2, font: Font, font_size: int) -> void:
	var blink := _drawn_blink
	draw_circle(p, 8.0, INK)
	draw_circle(p, 7.0, PIN if blink else PAPER)
	draw_circle(p, 5.0, INK)
	_draw_pin_dot(p)
	var tag := Rect2(p + Vector2(-13, -27), Vector2(26, 17))
	draw_rect(tag, INK)
	draw_rect(tag.grow(-1), PIN)
	var tag_y := roundf((tag.size.y + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5)
	draw_string(font, tag.position + Vector2(0, tag_y), "Bạn", HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, font_size, INK)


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
