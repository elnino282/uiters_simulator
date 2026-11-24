extends SceneTree
## godot --headless --path game --fixed-fps 60 --script res://tests/campus_pixel_art_test.gd
## Full pixel-art campus (project main scene): main-scene setting, ground coverage, building drafts aligned with
## their collision footprints, data-placed trees and lamps, gates, reachability, pixel-perfect settings, rebuild.

const SCENE: PackedScene = preload("res://scenes/campus/CampusPixelArt.tscn")
const PLAYER_SIZE := Vector2(13, 14)

var checks: int = 0
var failures: int = 0
var campus: Node2D
var builder: CampusPixelBuilder
var result: CampusLayoutImporter.Result


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var config := load(GateDemoBuilder.CONFIG_PATH) as CampusConversionConfig
	result = CampusLayoutImporter.load_dir(config.data_dir)
	_check(result.ok, "Phase 01 data validates")
	builder = CampusPixelBuilder.new(result, config)
	_check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/boot/splash.tscn", "F5 opens the boot splash, which leads to the title screen")
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	_check(main.get_script() == load("res://scripts/campus/campus_pixel_art.gd") and main.get_node_or_null("World/BuildingArt") != null, "main.tscn is the full pixel-art campus (inherits CampusPixelArt.tscn)")
	main.free()
	campus = SCENE.instantiate() as Node2D
	root.add_child(campus)
	for i in 3:
		await physics_frame
	_test_ground()
	_test_buildings()
	_test_props_and_gates()
	_test_pixel_settings()
	_test_map_labels()
	await _test_reachability()
	_test_rebuild(config)
	print("CAMPUS PIXEL ART: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _test_ground() -> void:
	var layer := campus.get_node("Ground") as TileMapLayer
	var v := builder.vertex_materials()
	var cols := int(builder.area.size.x / GateDemoBuilder.CELL)
	var rows := int(builder.area.size.y / GateDemoBuilder.CELL)
	var bits := [TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER, TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER, TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER, TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER]
	var expected := 0
	var gaps := 0
	var wrong := 0
	for j in rows:
		for i in cols:
			var c := [v[j][i], v[j][i + 1], v[j + 1][i], v[j + 1][i + 1]]
			if c.has(-1):
				continue
			expected += 1
			var cell := Vector2i(i, j)
			if layer.get_cell_source_id(cell) < 0:
				gaps += 1
				continue
			var data := layer.get_cell_tile_data(cell)
			for k in 4:
				if data.get_terrain_peering_bit(bits[k]) != c[k]:
					wrong += 1
					break
	_check(expected > 30000, "Ground covers the whole campus (%d cells)" % expected)
	_check(gaps == 0 and wrong == 0, "No ground gaps (%d) and every tile matches its corners (%d mismatches)" % [gaps, wrong])
	# Every Phase 01 ground surface is covered: sample each lawn/road/pavement record's interior.
	var uncovered := PackedStringArray()
	for rec in result.records_in(["lawn", "road", "pavement", "walkway"]):
		var ring := conv_ring(rec)
		var tris := Geometry2D.triangulate_polygon(ring)
		if tris.is_empty():
			continue
		var p := (ring[tris[0]] + ring[tris[1]] + ring[tris[2]]) / 3.0
		var cell := Vector2i(((p - builder.area.position) / GateDemoBuilder.CELL).floor())
		if layer.get_cell_source_id(cell) < 0 and not _under_building(p):
			uncovered.append(rec.id)
	_check(uncovered.is_empty(), "Every lawn/road/pavement record lies on painted ground or under a building (%s)" % [uncovered])


## Ground under a building footprint is hidden by the building art and blocked by its collision.
func _under_building(p: Vector2) -> bool:
	for b in result.records_in(["building"]):
		for poly in b.footprint.polygons:
			if Geometry2D.is_point_in_polygon(p, builder.conv.ring_to_2d(poly.outer)):
				return true
	return false


func conv_ring(rec: Dictionary) -> PackedVector2Array:
	return builder.conv.ring_to_2d(rec.footprint.polygons[0].outer)


func _test_map_labels() -> void:
	var labels := {}
	for rec in result.records_in(["building"]):
		labels[rec.id] = CampusPixelMap.label_for(String(rec.id), String(rec.name))
	_check(labels["building_03"] == "Canteen", "Map shows building_03 as Canteen (%s)" % labels["building_03"])
	_check(labels["building_05"] == "Nhà ăn" and labels["building_07"] == "Tòa A", "Other map labels come from the export (%s, %s)" % [labels["building_05"], labels["building_07"]])
	# The shell's menu moves the map's frame (set_panel) each time the campus is bound: the names must not pile up.
	var map := campus.get_node("HUD/CampusMap") as CampusPixelMap
	var names := result.records_in(["building"]).size() + result.records_in(["gate"]).size()
	_check(map.label_count() == names, "The map draws each building and gate name once (%d of %d)" % [map.label_count(), names])
	map.set_panel(Rect2(25, 52, 395, 300))
	map.set_panel(CampusPixelMap.PANEL)
	_check(map.label_count() == names, "Moving the map's frame does not repeat the names (%d of %d)" % [map.label_count(), names])
	_check(map.layout_loads == 1, "and does not read the layout data again (%d reads)" % map.layout_loads)
	_check(map.shape_surface_count() == 1 and map.shape_triangle_count() > 1000, "The map's shapes are one mesh: one draw call (%d surfaces, %d triangles)" % [map.shape_surface_count(), map.shape_triangle_count()])


func _test_buildings() -> void:
	var art := campus.get_node("World/BuildingArt")
	_check(art.get_child_count() == 7, "7 building drafts placed (%d)" % art.get_child_count())
	for rec in result.records_in(["building"]):
		var sprite := art.get_node_or_null(String(rec.id)) as Sprite2D
		_check(sprite != null, "%s has a building sprite" % rec.id)
		if sprite == null:
			continue
		# The sprite's ground line (bottom of the footprint) must match the collision footprint.
		var ring := conv_ring(rec)
		var max_y := -INF
		var min_x := INF
		var max_x := -INF
		for p in ring:
			max_y = maxf(max_y, p.y)
			min_x = minf(min_x, p.x)
			max_x = maxf(max_x, p.x)
		_check(absf(sprite.position.y - max_y) <= 2.0 and absf(sprite.position.x - (min_x + max_x) * 0.5) <= 2.0, "%s sprite pivot on its front footprint point (%s vs %s)" % [rec.id, sprite.position, Vector2((min_x + max_x) * 0.5, max_y)])
		# Lowest opaque pixel row (canvas has a 2 px margin; the 1 px outline sits just below the ground line).
		var used := sprite.texture.get_image().get_used_rect()
		var bottom := sprite.position.y + sprite.offset.y + used.end.y
		_check(absf(bottom - max_y) <= 2.0, "%s drawn down to its ground line (%.1f vs %.1f)" % [rec.id, bottom, max_y])
		var placeholder := campus.get_node("Phase02/Buildings/" + rec.id) as CampusPlaceholder
		_check(placeholder.get_node("Adjust/Collision").get_child_count() > 0, "%s keeps its footprint collision" % rec.id)
		_check(not (placeholder.get_node("Adjust/Generated") as CanvasItem).visible, "%s placeholder drawing hidden behind the art" % rec.id)


func _test_props_and_gates() -> void:
	var trees := campus.get_node("World/Trees").get_children()
	_check(trees.size() == result.records_in(["tree"]).size(), "Every tree record has a tree prop (%d)" % trees.size())
	for t in trees:
		var rec: Dictionary = result.by_id[String(t.get_meta(&"source_record"))]
		_check((t as Node2D).position.distance_to(builder.conv.position_to_2d(rec.transform.position)) <= 1.0, "%s at its data position" % t.name)
	var lamps := campus.get_node("World/DataProps").get_children()
	_check(lamps.size() == 16, "16 street lamps placed (%d)" % lamps.size())
	var gate_a := campus.get_node("Phase02/Gate/gate_a") as Node2D
	var gate_b := campus.get_node("Phase02/Gate/gate_b") as Node2D
	_check(gate_a.position.length() < 0.01, "Gate A at the frame origin (its data anchor)")
	_check(gate_b.position.distance_to(builder.conv.position_to_2d(result.by_id["gate_b"].transform.position)) < 0.01, "Gate B at its data anchor")
	_check(campus.get_node_or_null("World/GateAArtSet") != null, "Gate A art set present")
	for row in campus.get_node("World/FenceRows").get_children():
		_check(float(row.get_meta(&"max_deviation_px")) <= GateDemoBuilder.FENCE_MAX_DEVIATION_PX + 0.5, "%s within %d px of its fence line (%.1f)" % [row.name, GateDemoBuilder.FENCE_MAX_DEVIATION_PX, row.get_meta(&"max_deviation_px")])


func _walk(node: Node, out: Array) -> void:
	out.append(node)
	for c in node.get_children():
		_walk(c, out)


func _test_pixel_settings() -> void:
	var nodes: Array = []
	_walk(campus.get_node("World"), nodes)
	var bad := PackedStringArray()
	for node in nodes:
		if node is CanvasItem and (node as CanvasItem).texture_filter not in [CanvasItem.TEXTURE_FILTER_PARENT_NODE, CanvasItem.TEXTURE_FILTER_NEAREST]:
			bad.append(str(node.name))
		if node is Sprite2D and (node as Sprite2D).global_position != (node as Sprite2D).global_position.round():
			bad.append("%s fractional" % node.name)
	_check(bad.is_empty(), "Nearest filtering and whole-pixel sprites everywhere in World (%s)" % [bad])
	for png in DirAccess.get_files_at("res://assets/campus/buildings"):
		if png.ends_with(".png"):
			var text := FileAccess.get_file_as_string("res://assets/campus/buildings/%s.import" % png)
			_check("mipmaps/generate=false" in text and "compress/mode=0" in text, "%s imported lossless without mipmaps" % png)


func _occupied(at: Vector2, size: Vector2 = PLAYER_SIZE) -> bool:
	var shape := RectangleShape2D.new()
	shape.size = size
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.transform = Transform2D(0, at)
	q.collision_mask = 2
	return not root.get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


func _test_reachability() -> void:
	var player := campus.get_node("World/Player") as CharacterBody2D
	var spawn := (campus.get_node("SpawnPoint") as Node2D).global_position
	_check(player.global_position.distance_to(spawn) < 1.0, "Player starts at the spawn point inside Gate A")
	_check(not _occupied(spawn), "Spawn point is free")
	var area := builder.area
	var cell := 16.0
	var cols := int(area.size.x / cell)
	var rows := int(area.size.y / cell)
	var seen := PackedByteArray()
	seen.resize(cols * rows)
	var start := Vector2i(((spawn - area.position) / cell).floor())
	var queue: Array[Vector2i] = [start]
	seen[start.y * cols + start.x] = 1
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= cols or n.y >= rows or seen[n.y * cols + n.x] != 0:
				continue
			seen[n.y * cols + n.x] = 2
			if _occupied(area.position + (Vector2(n) + Vector2(0.5, 0.5)) * cell):
				continue
			seen[n.y * cols + n.x] = 1
			queue.append(n)
	var near := func(p: Vector2) -> bool:
		var c := Vector2i(((p - area.position) / cell).floor())
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var q := c + Vector2i(dx, dy)
				if q.x >= 0 and q.y >= 0 and q.x < cols and q.y < rows and seen[q.y * cols + q.x] == 1:
					return true
		return false
	for rec in result.records_in(["building"]):
		var ok := false
		for v in conv_ring(rec):
			if near.call(v):
				ok = true
				break
		_check(ok, "Player can walk up to %s" % rec.id)
	for g in ["gate_a", "gate_b"]:
		_check(near.call(builder.conv.position_to_2d(result.by_id[g].transform.position)), "Player can reach %s" % g)
	var before := player.global_position
	Input.action_press(&"move_up")
	for i in 60:
		await physics_frame
	Input.action_release(&"move_up")
	_check(player.global_position.distance_to(before) > 60.0, "Player walks with the standard actions (%.0f px)" % player.global_position.distance_to(before))


func _test_rebuild(config: CampusConversionConfig) -> void:
	var a := SCENE.instantiate(PackedScene.GEN_EDIT_STATE_MAIN) as Node2D
	var before := GateDemoBuilder.snapshot(a)
	var report := CampusPixelBuilder.new(result, config).build(a)
	_check((report.errors as PackedStringArray).is_empty(), "Rebuilding the saved campus succeeds")
	_check(GateDemoBuilder.snapshot(a) == before, "Saved campus is up to date (rebuild changes nothing)")
	a.free()
