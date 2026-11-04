class_name GateDemoBuilder
extends RefCounted
## Builds the generated parts of GatePixelArtDemo.tscn (Phase 03 vertical slice around gate A).
## Generated (rewritten on every build, deterministic):
##   Phase02/*           Phase 02 placeholders for records in the demo area (CampusSceneBuilder, record filter)
##   Ground              TileMapLayer painted from the converted road / pavement / lawn polygons
##   World/FenceRows     FenceRow instances on fence runs within ±10° of horizontal
##   World/DataProps     props placed on data positions (street lamps)
##   DemoOverlay/*       "fence art missing" lines, debug labels
##   DemoBounds, SpawnPoint, ReferenceOverlay transform
## Never rewritten: World/GateAArtSet and its children (hand-editable; positioned only when first created),
## the Player, the camera, and any node without meta campus_generated / demo_generated.

const SCENE_PATH := "res://scenes/campus/GatePixelArtDemo.tscn"
const CONFIG_PATH := "res://data/campus_3d/gate_demo_conversion.tres"
const PROTOTYPE_PATH := "res://scenes/campus/Campus2DPrototype.tscn"
const TILESET: TileSet = preload("res://assets/tiles/uit_campus_tileset_v01.tres")
const FENCE_ROW_SCENE: PackedScene = preload("res://scenes/world/entrance/fence_row.tscn")
const LAMP_SCENE: PackedScene = preload("res://scenes/campus/gate_demo/props/uit_street_lamp.tscn")
const ART_SET_SCENE: PackedScene = preload("res://scenes/campus/gate_demo/GateAArtSet.tscn")
const GATE_ID := "gate_a"
## Demo area: a square of 2·HALF px around the gate anchor (gate anchor = origin of the demo frame).
const HALF := 512
const CELL := 16
const FENCE_SPACING := 104
const FENCE_MAX_ANGLE_DEG := 10.0
## Maximum distance between a stepped FenceRow chunk and the data fence line.
const FENCE_MAX_DEVIATION_PX := 12.0
const SPAWN_OFFSET := Vector2(0, -120)
const ASPHALT := 0
const PAVEMENT := 1
const GRASS := 2

var result: CampusLayoutImporter.Result
var conv: CampusCoordinateConverter
var area := Rect2(-HALF, -HALF, 2 * HALF, 2 * HALF)


func _init(import_result: CampusLayoutImporter.Result, config: CampusConversionConfig) -> void:
	result = import_result
	conv = CampusCoordinateConverter.from_metadata(result.metadata, config)


# ------------------------------------------------------------------ area filter

func _converted_points(rec: Dictionary) -> PackedVector2Array:
	var pts := PackedVector2Array([conv.position_to_2d(rec.transform.position)])
	for poly in rec.footprint.polygons:
		pts.append_array(conv.ring_to_2d(poly.outer))
	for line in rec.get("extras", {}).get("polylines", []):
		pts.append_array(conv.ring_to_2d(line))
	return pts


## True when the record has geometry in the demo area (or a polygon that covers the area).
func in_area(rec: Dictionary) -> bool:
	var grown := area.grow(64)
	for p in _converted_points(rec):
		if grown.has_point(p):
			return true
	for poly in rec.footprint.polygons:
		var ring := conv.ring_to_2d(poly.outer)
		for corner in [area.position, area.end, Vector2(area.position.x, area.end.y), Vector2(area.end.x, area.position.y)]:
			if Geometry2D.is_point_in_polygon(corner, ring):
				return true
	return false


# ------------------------------------------------------------------ opening

## Centre and endpoints of the gate opening: the two fence endpoints nearest the gate, on opposite sides of it.
func opening() -> Dictionary:
	var gate: Dictionary = result.by_id[GATE_ID]
	var g := conv.position_to_2d(gate.transform.position)
	var ends: Array = []
	for rec in result.records_in(["fence"]):
		for line in rec.extras.get("polylines", []):
			for p in [line[0], line[-1]]:
				var q := conv.ring_to_2d([p])[0]
				ends.append({"p": q, "d": q.distance_to(g), "id": rec.id})
	ends.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.d < b.d if a.d != b.d else String(a.id) < String(b.id))
	var a: Vector2 = ends[0].p
	var b := Vector2.INF
	for e in ends:
		if (e.p - g).dot(a - g) < 0.0:
			b = e.p
			break
	var left := a if a.x < b.x else b
	var right := b if a.x < b.x else a
	return {"gate": g, "left": left, "right": right, "centre": (left + right) * 0.5, "width": left.distance_to(right), "angle_deg": rad_to_deg((right - left).angle())}


# ------------------------------------------------------------------ build

func build(root: Node2D) -> Dictionary:
	var report := {"errors": PackedStringArray(), "fence_rows": [], "missing_fence_segments": 0, "replaced": PackedStringArray()}
	if not conv.errors.is_empty():
		report.errors.append_array(conv.errors)
		return report
	var phase02 := root.get_node("Phase02") as Node2D
	var builder := CampusSceneBuilder.new(result, conv)
	builder.record_filter = in_area
	builder.scene_owner = root
	var p := builder.apply(phase02)
	report["phase02_summary"] = p.get("summary", {})
	report["phase02_records"] = builder.active_records().size()
	if not (p.get("errors", []) as Array).is_empty():
		report.errors.append_array(p.errors)
		return report
	_copy_manual_adjustments(phase02, report)
	for layer_name in ["GroundLayer", "RoadLayer", "PavementLayer"]:
		(phase02.get_node(layer_name) as CanvasItem).visible = false  # replaced by the Ground TileMapLayer
	_paint_ground(root.get_node("Ground") as TileMapLayer, report)
	_fences(root, phase02, report)
	_data_props(root, phase02, report)
	var o := opening()
	report["opening"] = o
	var world := root.get_node("World") as Node2D
	var art := world.get_node_or_null("GateAArtSet") as Node2D
	if art == null:
		art = ART_SET_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node2D
		art.name = "GateAArtSet"
		world.add_child(art)
		art.owner = root
		root.set_editable_instance(art, true)
		art.position = (o.centre as Vector2).round()
		art.set_meta(&"demo_generated_position", art.position)
	report["art_set_offset_from_data"] = art.position - (o.centre as Vector2).round()
	var spawn := _ensure(root, root, "SpawnPoint", Marker2D) as Marker2D
	spawn.position = art.position + SPAWN_OFFSET
	_bounds(root)
	(root.get_node("ReferenceOverlay") as Node2D).transform = conv.image_transform()
	root.set_meta(&"demo_area", area)
	root.set_meta(&"demo_converter", conv.describe())
	root.set_meta(&"demo_opening", {"left": o.left, "right": o.right, "width": o.width, "angle_deg": o.angle_deg})
	return report


func _ensure(root: Node, parent: Node, node_name: String, type: Variant) -> Node:
	var node := parent.get_node_or_null(node_name)
	if node == null:
		node = type.new()
		node.name = node_name
		parent.add_child(node)
		node.owner = root
	node.set_meta(&"demo_generated", true)
	return node


static func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.free()


static func _own(node: Node, owner: Node) -> void:
	node.owner = owner
	if node.scene_file_path != "" and node != owner:
		return
	for child in node.get_children():
		_own(child, owner)


## Manual placeholder edits made in Campus2DPrototype.tscn are carried over (read-only).
func _copy_manual_adjustments(phase02: Node, report: Dictionary) -> void:
	if not ResourceLoader.exists(PROTOTYPE_PATH):
		return
	var proto := (load(PROTOTYPE_PATH) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	var copied := PackedStringArray()
	for layer_name in ["Buildings", "Gate", "Fences"]:
		for node in phase02.get_node(layer_name).get_children():
			var src := proto.get_node_or_null(NodePath("%s/%s" % [layer_name, node.name])) as CampusPlaceholder
			if src == null or not (node is CampusPlaceholder):
				continue
			var dst := node as CampusPlaceholder
			if src.manual_offset != dst.manual_offset or src.manual_rotation_degrees != dst.manual_rotation_degrees or src.lock_import != dst.lock_import:
				copied.append(String(node.name))
			dst.manual_offset = src.manual_offset
			dst.manual_rotation_degrees = src.manual_rotation_degrees
			dst.lock_import = src.lock_import
			dst.use_custom_collision = src.use_custom_collision
	proto.free()
	report["manual_adjustments_copied"] = copied


# ------------------------------------------------------------------ ground tiles

func _surface_rings(categories: Array) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for rec in result.records_in(categories):
		if not in_area(rec):
			continue
		for poly in rec.footprint.polygons:
			var holes: Array[PackedVector2Array] = []
			for h in poly.holes:
				holes.append(conv.ring_to_2d(h))
			out.append(CampusSceneBuilder.bridge_holes(conv.ring_to_2d(poly.outer), holes))
	return out


## Even-odd scanline fill of one ring onto the vertex grid (vertices at area.position + (i, j) * CELL).
func _fill_ring(grid: Array, ring: PackedVector2Array, value: int, cols: int, rows: int) -> void:
	var y_min := INF
	var y_max := -INF
	for p in ring:
		y_min = minf(y_min, p.y)
		y_max = maxf(y_max, p.y)
	var j0 := maxi(0, int(ceil((y_min - area.position.y) / CELL)))
	var j1 := mini(rows - 1, int(floor((y_max - area.position.y) / CELL)))
	var xs: Array[float] = []
	for j in range(j0, j1 + 1):
		var y := area.position.y + j * CELL
		xs.clear()
		for k in ring.size():
			var a := ring[k]
			var b := ring[(k + 1) % ring.size()]
			if (a.y <= y and b.y > y) or (b.y <= y and a.y > y):
				xs.append(a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		var row: PackedInt32Array = grid[j]
		for k in range(0, xs.size() - 1, 2):
			var i0 := maxi(0, int(ceil((xs[k] - area.position.x) / CELL)))
			var i1 := mini(cols - 1, int(floor((xs[k + 1] - area.position.x) / CELL)))
			for i in range(i0, i1 + 1):
				row[i] = value
		grid[j] = row


## Corner key "tl,tr,bl,br" -> atlas coords of every variant, read from the shared TileSet itself.
static func corner_lookup(tile_set: TileSet) -> Dictionary:
	var source := tile_set.get_source(0) as TileSetAtlasSource
	var lookup := {}
	for i in source.get_tiles_count():
		var coords := source.get_tile_id(i)
		var data := source.get_tile_data(coords, 0)
		var key := "%d,%d,%d,%d" % [
			data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER),
			data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER),
			data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER),
			data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER),
		]
		if not lookup.has(key):
			lookup[key] = []
		lookup[key].append(coords)
	for key in lookup:
		(lookup[key] as Array).sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return lookup


## Vertex grid of materials over `area` (cell corners), filled by scanline: lawn, then paving, then roads.
## Unknown vertices next to known ones take the majority of their known neighbours (one pass), so ground extends
## half a tile beyond the data, never more.
func vertex_materials() -> Array:
	var cols := int(area.size.x / CELL) + 1
	var rows := int(area.size.y / CELL) + 1
	var grid: Array = []
	for j in rows:
		var row := PackedInt32Array()
		row.resize(cols)
		row.fill(-1)
		grid.append(row)
	# Lowest precedence first: lawn, then paved surfaces, then roads on top.
	for pass_def in [[GRASS, ["lawn"]], [PAVEMENT, ["pavement", "walkway", "court_or_plaza", "ground_surface_unidentified"]], [ASPHALT, ["road"]]]:
		for ring in _surface_rings(pass_def[1]):
			_fill_ring(grid, ring, pass_def[0], cols, rows)
	var filled: Array = []
	for j in rows:
		filled.append((grid[j] as PackedInt32Array).duplicate())
	for j in rows:
		for i in cols:
			if grid[j][i] >= 0:
				continue
			var votes := {}
			for dj in [-1, 0, 1]:
				for di in [-1, 0, 1]:
					var jj: int = j + dj
					var ii: int = i + di
					if jj >= 0 and ii >= 0 and jj < rows and ii < cols and grid[jj][ii] >= 0:
						votes[grid[jj][ii]] = int(votes.get(grid[jj][ii], 0)) + 1
			var best := -1
			for m in [ASPHALT, PAVEMENT, GRASS]:
				if votes.has(m) and (best < 0 or votes[m] > votes[best]):
					best = m
			filled[j][i] = best
	return filled


func _paint_ground(layer: TileMapLayer, report: Dictionary) -> void:
	layer.tile_set = TILESET
	layer.position = area.position
	layer.clear()
	var lookup := corner_lookup(TILESET)
	var v := vertex_materials()
	var cols := int(area.size.x / CELL)
	var rows := int(area.size.y / CELL)
	var painted := 0
	for j in rows:
		for i in cols:
			var c: Array[int] = [v[j][i], v[j][i + 1], v[j + 1][i], v[j + 1][i + 1]]
			if c.has(-1):
				continue
			var options: Array = lookup.get("%d,%d,%d,%d" % c, [])
			if options.is_empty():
				report.errors.append("No tile for corners %s" % [c])
				continue
			var pick: int = absi((i * 73856093) ^ (j * 19349663)) % options.size()
			layer.set_cell(Vector2i(i, j), 0, options[pick])
			painted += 1
	layer.set_meta(&"demo_generated", true)
	report["ground_cells"] = painted


# ------------------------------------------------------------------ fences

func _fences(root: Node2D, phase02: Node2D, report: Dictionary) -> void:
	var rows_parent := _ensure(root, root.get_node("World"), "FenceRows", Node2D) as Node2D
	rows_parent.y_sort_enabled = true
	_clear(rows_parent)
	var overlay := _ensure(root, root.get_node("DemoOverlay"), "MissingFenceArt", Node2D) as Node2D
	_clear(overlay)
	var fences := result.records_in(["fence"])
	for rec in fences:
		var ph := phase02.get_node_or_null("Fences/" + rec.id) as CampusPlaceholder
		if ph == null:
			continue
		for line in ph.get_node("Adjust/Generated").get_children():
			(line as CanvasItem).visible = false   # drawn by FenceRow or by the missing-art overlay below
		var lines: Array = rec.extras.get("polylines", [])
		for li in lines.size():
			var pts := conv.ring_to_2d(lines[li])
			var run: Array = []   # consecutive near-horizontal segment indices
			for si in pts.size() - 1:
				var a := pts[si]
				var b := pts[si + 1]
				var flat := rad_to_deg(atan2(absf(b.y - a.y), absf(b.x - a.x))) <= FENCE_MAX_ANGLE_DEG
				var inside := area.has_point(a) or area.has_point(b)
				if flat and inside:
					run.append(si)
				else:
					_flush_run(root, ph, rec.id, li, pts, run, rows_parent, overlay, report)
					run = []
					if inside:
						_missing(root, overlay, a, b, report)
			_flush_run(root, ph, rec.id, li, pts, run, rows_parent, overlay, report)


func _missing(root: Node2D, overlay: Node2D, a: Vector2, b: Vector2, report: Dictionary) -> void:
	var line := Line2D.new()
	line.name = "Missing%03d" % overlay.get_child_count()
	line.points = PackedVector2Array([a, b])
	line.width = 3.0
	line.default_color = Color(0.95, 0.2, 0.2, 0.85)
	overlay.add_child(line)
	line.owner = root
	report.missing_fence_segments += 1


func _flush_run(root: Node2D, ph: CampusPlaceholder, rec_id: String, li: int, pts: PackedVector2Array, run: Array, rows_parent: Node2D, overlay: Node2D, report: Dictionary) -> void:
	if run.is_empty():
		return
	var x0 := INF
	var x1 := -INF
	for si in run:
		x0 = minf(x0, minf(pts[si].x, pts[si + 1].x))
		x1 = maxf(x1, maxf(pts[si].x, pts[si + 1].x))
	x0 = maxf(x0, area.position.x)
	x1 = minf(x1, area.end.x)
	var count := int(floor((x1 - x0) / FENCE_SPACING))
	if count < 1:
		for si in run:
			_missing(root, overlay, pts[si], pts[si + 1], report)
		return
	var start_x := roundf(x0 + ((x1 - x0) - count * FENCE_SPACING) * 0.5)
	# FenceRow is horizontal only. Split sloped runs into stepped chunks so each chunk stays within
	# FENCE_MAX_DEVIATION_PX of the data line (a run within ±10° but 2 px off over 2 segments stays one row).
	var slope := absf(_y_at(pts, run, start_x + count * FENCE_SPACING) - _y_at(pts, run, start_x)) / maxf(1.0, count * FENCE_SPACING)
	var per_chunk := count if slope <= 0.0 else clampi(int(floor(2.0 * FENCE_MAX_DEVIATION_PX / (FENCE_SPACING * slope))), 1, count)
	var chunks := int(ceil(float(count) / per_chunk))
	for c in chunks:
		var seg_from := c * per_chunk
		var seg_count := mini(per_chunk, count - seg_from)
		var cx := start_x + seg_from * FENCE_SPACING
		# Mean height of the polyline over the chunk's x range (sampled every 8 px).
		var ys: Array[float] = []
		var x := cx
		while x <= cx + seg_count * FENCE_SPACING:
			ys.append(_y_at(pts, run, x))
			x += 8.0
		var mean := 0.0
		for y in ys:
			mean += y
		mean /= ys.size()
		var deviation := 0.0
		for y in ys:
			deviation = maxf(deviation, absf(y - roundf(mean)))
		var row := FENCE_ROW_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node2D
		row.name = "FenceRow_%s_%d_%d" % [rec_id, li, run[0]] + ("" if chunks == 1 else "_%02d" % c)
		row.position = Vector2(cx, roundf(mean))
		row.scale = Vector2.ONE   # fence_row.tscn ships with scale 0.6; the style guide requires native pixels
		row.set("segment_count", seg_count)
		row.set("spacing", FENCE_SPACING)
		row.set_meta(&"demo_generated", true)
		row.set_meta(&"source_fence", StringName(rec_id))
		row.set_meta(&"max_deviation_px", deviation)
		row.set_meta(&"stepped", chunks > 1)
		rows_parent.add_child(row)
		row.owner = root
		report.fence_rows.append({"name": String(row.name), "position": row.position, "segments": seg_count, "max_deviation_px": snappedf(deviation, 0.1)})
	report.replaced.append("%s line %d segments %s (%d row(s))" % [rec_id, li, run, chunks])
	if chunks > 1:
		return  # stepped rows leave small gaps at the steps: keep the exact data collision as well
	# A single FenceRow now provides this stretch's collision: disable the matching data segments.
	var body := ph.get_node("Adjust/Collision")
	for si in run:
		var shape := body.get_node_or_null("Segment%d_%d" % [li, si]) as CollisionShape2D
		if shape != null:
			shape.disabled = true


func _y_at(pts: PackedVector2Array, run: Array, x: float) -> float:
	for si in run:
		var a := pts[si]
		var b := pts[si + 1]
		if (x >= minf(a.x, b.x) and x <= maxf(a.x, b.x)) and absf(b.x - a.x) > 0.001:
			return lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
	var first := pts[run[0]]
	var last := pts[run[-1] + 1]
	return first.y if absf(x - first.x) < absf(x - last.x) else last.y


# ------------------------------------------------------------------ props, bounds

func _data_props(root: Node2D, phase02: Node2D, report: Dictionary) -> void:
	var parent := _ensure(root, root.get_node("World"), "DataProps", Node2D) as Node2D
	parent.y_sort_enabled = true
	_clear(parent)
	var lamps := PackedStringArray()
	for rec in result.records_in(["street_lamp"]):
		var pos := conv.position_to_2d(rec.transform.position)
		if not area.has_point(pos):
			continue
		var lamp := LAMP_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node2D
		lamp.name = "Lamp_" + rec.id
		lamp.position = pos.round()
		lamp.set_meta(&"source_record", StringName(rec.id))
		parent.add_child(lamp)
		lamp.owner = root
		var placeholder := phase02.get_node_or_null("Details/" + rec.id) as CanvasItem
		if placeholder != null:
			placeholder.visible = false
		lamps.append(rec.id)
	report["lamps"] = lamps


func _bounds(root: Node2D) -> void:
	var body := _ensure(root, root, "DemoBounds", StaticBody2D) as StaticBody2D
	body.collision_layer = 2
	body.collision_mask = 0
	_clear(body)
	var t := 32.0
	var walls := [
		Rect2(area.position.x - t, area.position.y - t, area.size.x + 2 * t, t),
		Rect2(area.position.x - t, area.end.y, area.size.x + 2 * t, t),
		Rect2(area.position.x - t, area.position.y, t, area.size.y),
		Rect2(area.end.x, area.position.y, t, area.size.y),
	]
	for i in walls.size():
		var rect := RectangleShape2D.new()
		rect.size = walls[i].size
		var col := CollisionShape2D.new()
		col.name = "Wall%d" % i
		col.shape = rect
		col.position = walls[i].get_center()
		body.add_child(col)
		col.owner = root


## Content snapshot of everything the builder writes (ignores Godot's per-save node unique_ids).
## Equal snapshots mean the build changed nothing, so the scene file can stay untouched.
static func snapshot(root: Node) -> String:
	var parts := PackedStringArray()
	var phase02 := root.get_node_or_null("Phase02")
	if phase02 != null:
		parts.append("Phase02 z=%d" % (phase02 as CanvasItem).z_index)
		parts.append_array(CampusSceneBuilder.snapshot(phase02))
		for layer in phase02.get_children():
			parts.append("%s:visible=%s" % [layer.name, (layer as CanvasItem).visible])
			for node in layer.get_children():
				if node is CampusPlaceholder:
					var ph := node as CampusPlaceholder
					parts.append("%s manual=%s,%s lock=%s custom=%s" % [ph.name, ph.manual_offset, ph.manual_rotation_degrees, ph.lock_import, ph.use_custom_collision])
					var body := ph.get_node_or_null("Adjust/Collision")
					if body != null:
						for shape in body.get_children():
							if shape is CollisionShape2D:
								parts.append("%s/%s disabled=%s" % [ph.name, shape.name, (shape as CollisionShape2D).disabled])
				elif node is CanvasItem:
					parts.append("%s visible=%s" % [node.name, (node as CanvasItem).visible])
	var ground := root.get_node_or_null("Ground") as TileMapLayer
	if ground != null:
		var tiles := ground.tile_map_data
		parts.append("ground %s %s" % [ground.position, Marshalls.raw_to_base64(tiles).sha256_text() if not tiles.is_empty() else "empty"])
	for path in ["World/FenceRows", "World/DataProps", "World/BuildingArt", "World/Trees", "DemoOverlay/MissingFenceArt", "DemoBounds"]:
		var parent := root.get_node_or_null(path)
		if parent == null:
			continue
		for node in parent.get_children():
			var line := "%s/%s %s" % [path, node.name, var_to_str((node as Node2D).transform) if node is Node2D else ""]
			if node.get(&"segment_count") != null:
				line += " n=%s s=%s" % [node.get(&"segment_count"), node.get(&"spacing")]
			if node is Line2D:
				line += " " + var_to_str((node as Line2D).points)
			if node is CollisionShape2D:
				line += " " + var_to_str(((node as CollisionShape2D).shape as RectangleShape2D).size)
			if node is Sprite2D:
				line += " %s %s" % [(node as Sprite2D).texture.resource_path if (node as Sprite2D).texture else "", (node as Sprite2D).offset]
			if node.scene_file_path != "":
				line += " " + node.scene_file_path
			parts.append(line)
	for path in ["SpawnPoint", "ReferenceOverlay", "World/GateAArtSet"]:
		var node := root.get_node_or_null(path) as Node2D
		if node != null:
			parts.append("%s %s" % [path, var_to_str(node.transform)])
	for key in [&"demo_area", &"demo_converter", &"demo_opening"]:
		parts.append("%s=%s" % [key, var_to_str(root.get_meta(key)) if root.has_meta(key) else "-"])
	return "
".join(parts)

