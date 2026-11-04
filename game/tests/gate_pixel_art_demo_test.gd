extends SceneTree
## godot --headless --path game --fixed-fps 60 --script res://tests/gate_pixel_art_demo_test.gd
## Phase 03: gate alignment, ground tiles without gaps, pixel-perfect settings, FenceRow without overlaps,
## Y-sort chain, collision independent of art, passable gate, instance isolation, scale report.

const SCENE: PackedScene = preload("res://scenes/campus/GatePixelArtDemo.tscn")
const PLAYER_SIZE := Vector2(13, 14)
## Known, documented exceptions to "scale 1": existing in-review stone sign drawn at 0.5 (256x160 art).
const SCALE_EXCEPTIONS: PackedStringArray = ["StoneSign", "RightGateLeaf"]

var checks: int = 0
var failures: int = 0
var demo: Node2D
var builder: GateDemoBuilder


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var config := load(GateDemoBuilder.CONFIG_PATH) as CampusConversionConfig
	var result := CampusLayoutImporter.load_dir(config.data_dir)
	_check(result.ok, "Phase 01 data validates")
	builder = GateDemoBuilder.new(result, config)
	demo = SCENE.instantiate() as Node2D
	root.add_child(demo)
	for i in 3:
		await physics_frame
	_test_alignment(result)
	_test_ground()
	_test_pixel_settings()
	_test_fences()
	_test_y_sort()
	await _test_collision()
	_test_isolation()
	_test_scale_report()
	_test_rebuild_is_stable(result, config)
	print("GATE PIXEL ART DEMO: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _test_alignment(result: CampusLayoutImporter.Result) -> void:
	var gate := demo.get_node("Phase02/Gate/gate_a") as Node2D
	var anchor := builder.conv.position_to_2d(result.by_id["gate_a"].transform.position)
	_check(anchor.length() < 0.01, "Gate A anchor is the demo origin (%s)" % anchor)
	_check(gate.position.distance_to(anchor) < 0.01, "Gate A placeholder stays on its converted anchor")
	var o := builder.opening()
	_check(absf(o.angle_deg) < 0.5, "Opening is horizontal in the demo frame (%.3f deg)" % o.angle_deg)
	_check(absf(o.width - 184.56) < 0.5, "Opening width preserved from Phase 01 fence ends (%.1f px)" % o.width)
	var art := demo.get_node("World/GateAArtSet") as Node2D
	_check(art.position.distance_to((o.centre as Vector2).round()) < 0.01, "Art set sits on the data opening centre %s" % (o.centre as Vector2).round())
	var stored: Dictionary = demo.get_meta(&"demo_opening")
	_check((stored.left as Vector2).is_equal_approx(o.left) and (stored.right as Vector2).is_equal_approx(o.right), "Saved opening matches the data")
	# Gate leaves leave the opening clear (footprints outside [left, right]).
	for leaf_name in ["LeftGateLeaf", "RightGateLeaf"]:
		var r := _footprint_rect(art.get_node("Gate/" + leaf_name) as CollisionObject2D)
		_check(r.end.x <= o.left.x + 0.5 or r.position.x >= o.right.x - 0.5, "%s footprint %s is outside the opening" % [leaf_name, r])


func _test_ground() -> void:
	var layer := demo.get_node("Ground") as TileMapLayer
	_check(layer.tile_set == GateDemoBuilder.TILESET, "Ground uses the shared TileSet")
	var v := builder.vertex_materials()
	var cols := int(builder.area.size.x / GateDemoBuilder.CELL)
	var rows := int(builder.area.size.y / GateDemoBuilder.CELL)
	var expected := 0
	var gaps := 0
	var wrong := 0
	var bits := [TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER, TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER, TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER, TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER]
	for j in rows:
		for i in cols:
			var c := [v[j][i], v[j][i + 1], v[j + 1][i], v[j + 1][i + 1]]
			var cell := Vector2i(i, j)
			if c.has(-1):
				continue
			expected += 1
			if layer.get_cell_source_id(cell) < 0:
				gaps += 1
				continue
			var data := layer.get_cell_tile_data(cell)
			for k in 4:
				if data.get_terrain_peering_bit(bits[k]) != c[k]:
					wrong += 1
					break
	_check(expected > 2000, "Ground covers the data area (%d cells)" % expected)
	_check(gaps == 0, "No ground gaps where all corners are known (%d gaps)" % gaps)
	_check(wrong == 0, "Every tile's corners match its vertices, so neighbours share corners (%d mismatches)" % wrong)
	_check(layer.get_used_cells().size() == expected, "No tiles outside the data-backed area")
	_check(layer.position == layer.position.round(), "Ground grid aligned to whole pixels")


func _walk(node: Node, out: Array) -> void:
	out.append(node)
	for c in node.get_children():
		_walk(c, out)


func _test_pixel_settings() -> void:
	_check(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter") == 0, "Project default texture filter is Nearest")
	_check(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel") == true, "2D transforms snap to pixels")
	var nodes: Array = []
	_walk(demo.get_node("World"), nodes)
	var linear := PackedStringArray()
	var fractional := PackedStringArray()
	var scaled := PackedStringArray()
	for node in nodes:
		if node is CanvasItem and (node as CanvasItem).texture_filter in [CanvasItem.TEXTURE_FILTER_LINEAR, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, CanvasItem.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC, CanvasItem.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC]:
			linear.append(str(node.get_path()))
		if node is Sprite2D:
			var g := (node as Node2D).global_position
			if g != g.round():
				fractional.append(str(node.get_path()))
			var owner_scale := (node as Node2D).global_scale.abs()
			if owner_scale != Vector2.ONE:
				var named := false
				for e in SCALE_EXCEPTIONS:
					if e in str(node.get_path()):
						named = true
				if not named:
					scaled.append("%s %s" % [node.get_path(), owner_scale])
	_check(linear.is_empty(), "No linear or mipmapped filtering in the demo (%s)" % [linear])
	_check(fractional.is_empty(), "Every sprite sits on a whole pixel (%s)" % [fractional])
	_check(scaled.is_empty(), "Sprites drawn at native scale except documented exceptions (%s)" % [scaled])
	for png in ["res://assets/tiles/uit_ground_wang_v01.png", "res://assets/tiles/uit_concrete_flat_v01.png", "res://assets/campus/gate_demo/uit_tree_round_v01.png", "res://assets/campus/gate_demo/uit_street_lamp_v01.png"]:
		var text := FileAccess.get_file_as_string(png + ".import")
		_check("mipmaps/generate=false" in text and "compress/mode=0" in text, "%s imported lossless without mipmaps" % png)


func _footprint_rect(body: CollisionObject2D) -> Rect2:
	var shape_node := body.get_node_or_null("Footprint") as CollisionShape2D
	if shape_node == null or not (shape_node.shape is RectangleShape2D):
		return Rect2()
	var size := (shape_node.shape as RectangleShape2D).size * shape_node.global_scale.abs()
	return Rect2(shape_node.global_position - size * 0.5, size)


func _test_fences() -> void:
	var rows := demo.get_node("World/FenceRows").get_children()
	_check(rows.size() == 2, "Two FenceRow runs generated (%d)" % rows.size())
	for row in rows:
		var count: int = row.get("segment_count")
		var spacing: int = row.get("spacing")
		_check(row.scale == Vector2.ONE, "%s at native scale" % row.name)
		_check(float(row.get_meta(&"max_deviation_px")) <= 16.0, "%s within 16 px of the data line (%.1f px)" % [row.name, row.get_meta(&"max_deviation_px")])
		_check(row.get_child_count() == 2 * count + 1, "%s has %d segments + %d pillars" % [row.name, count, count + 1])
		var xs := {}
		for i in count + 1:
			var pillar := row.get_node_or_null("Pillar_%03d" % i) as Node2D
			_check(pillar != null and is_equal_approx(pillar.position.x, i * spacing), "%s pillar %d at %d px" % [row.name, i, i * spacing])
			if pillar != null:
				_check(not xs.has(pillar.position.x), "%s has no duplicate pillar at x %d" % [row.name, pillar.position.x])
				xs[pillar.position.x] = true
		for i in count - 1:
			var a := _footprint_rect(row.get_node("Segment_%03d" % i))
			var b := _footprint_rect(row.get_node("Segment_%03d" % (i + 1)))
			_check(not a.grow(-0.01).intersects(b.grow(-0.01)), "%s segments %d and %d do not overlap" % [row.name, i, i + 1])
		# FenceRow's own design: each segment footprint tucks 2 px under the neighbouring pillars so the
		# collision base is continuous (tests/fence_row_test.gd). Allow exactly that joint, nothing more.
		for i in count:
			var seg := _footprint_rect(row.get_node("Segment_%03d" % i))
			for k in [i, i + 1]:
				var pil := _footprint_rect(row.get_node("Pillar_%03d" % k))
				_check(seg.intersection(pil).size.x <= 2.01, "%s segment %d overlaps pillar %d by at most the 2 px joint" % [row.name, i, k])
	# No two solid footprints in the art (fence pieces, gate pieces, props) overlap.
	var bodies: Array = []
	var all: Array = []
	_walk(demo.get_node("World"), all)
	for node in all:
		if node is StaticBody2D and node.get_node_or_null("Footprint") != null:
			bodies.append(node)
	var overlaps := PackedStringArray()
	for i in bodies.size():
		var a := _footprint_rect(bodies[i])
		for j in range(i + 1, bodies.size()):
			if bodies[i].get_parent() == bodies[j].get_parent() and bodies[i].get_parent().has_method(&"_rebuild"):
				continue  # pieces of the same FenceRow: checked above
			var b := _footprint_rect(bodies[j])
			if a.size != Vector2.ZERO and b.size != Vector2.ZERO and a.grow(-0.01).intersects(b.grow(-0.01)):
				overlaps.append("%s × %s" % [bodies[i].name, bodies[j].name])
	_check(overlaps.is_empty(), "No overlapping footprints between separate art objects (%d pieces) (%s)" % [bodies.size(), overlaps])
	var missing := demo.get_node("DemoOverlay/MissingFenceArt").get_child_count()
	_check(missing > 0, "Diagonal fence stretches are marked as missing art (%d)" % missing)


func _test_y_sort() -> void:
	var world := demo.get_node("World") as Node2D
	_check(world.y_sort_enabled, "World is Y-sorted")
	var all: Array = []
	_walk(world, all)
	var broken := PackedStringArray()
	for node in all:
		if node is Sprite2D or node is AnimatedSprite2D:
			var p := (node as Node).get_parent()
			# Every container between World and a sprite's body must be y-sorted so bodies sort together.
			while p != world:
				var body_level := p is CollisionObject2D or p is CharacterBody2D
				if not body_level and p is Node2D and not (p as Node2D).y_sort_enabled and p.get_parent() != null and not (p.get_parent() is CollisionObject2D):
					broken.append(str(p.get_path()))
					break
				p = p.get_parent()
	_check(broken.is_empty(), "Y-sort chain unbroken from World to every sprite (%s)" % [broken])
	_check(demo.get_node("World/Player").get_parent() == world, "Player sorts in the same World as the gate art")
	_check((demo.get_node("Ground") as CanvasItem).z_index < 0, "Ground draws below the Y-sorted world")


func _occupied(at: Vector2, size: Vector2 = PLAYER_SIZE) -> bool:
	var shape := RectangleShape2D.new()
	shape.size = size
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.transform = Transform2D(0, at)
	q.collision_mask = 2
	return not root.get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


func _test_collision() -> void:
	var art := demo.get_node("World/GateAArtSet") as Node2D
	var probes: Array[Vector2] = []
	for x in range(-480, 481, 24):
		for y in range(-480, 481, 24):
			probes.append(Vector2(x, y))
	var before: Array[bool] = []
	for p in probes:
		before.append(_occupied(p, Vector2(4, 4)))
	var all: Array = []
	_walk(demo, all)
	for node in all:
		if node is Sprite2D or node is AnimatedSprite2D or node is TileMapLayer or node is Polygon2D or node is Line2D:
			(node as CanvasItem).visible = false
	await physics_frame
	var same := true
	for i in probes.size():
		same = same and _occupied(probes[i], Vector2(4, 4)) == before[i]
	_check(same, "Collision is identical with every sprite and tile hidden (%d probes)" % probes.size())
	for node in all:
		if node is CanvasItem:
			(node as CanvasItem).visible = true
	(demo.get_node("ReferenceOverlay") as CanvasItem).visible = false
	for y in range(60, -100, -8):
		_check(not _occupied(art.position + Vector2(0, y)), "Gate opening passable at y %+d" % y)
	_check(_occupied(art.to_global((art.get_node("Gate/LeftGateLeaf") as Node2D).position) + Vector2(0, -3), Vector2(2, 2)), "Gate leaf blocks movement")
	_check(_occupied(art.to_global((art.get_node("GuardBooth") as Node2D).position) + Vector2(0, -10), Vector2(2, 2)), "Guard booth blocks movement")
	# Walk in from the street side through the gate with the standard action.
	var player := demo.get_node("World/Player") as CharacterBody2D
	player.global_position = art.position + Vector2(0, 60)
	await physics_frame
	Input.action_press(&"move_up")
	for i in 90:
		await physics_frame
	Input.action_release(&"move_up")
	_check(player.global_position.y < art.position.y - 40, "Player walks through the gate into the campus (y %.0f)" % (player.global_position.y - art.position.y))


func _test_isolation() -> void:
	var a := demo.get_node("World/GateAArtSet/Dressing/TreeA") as StaticBody2D
	var c := demo.get_node("World/GateAArtSet/Dressing/TreeC") as StaticBody2D
	var sa := (a.get_node("Footprint") as CollisionShape2D).shape
	var sc := (c.get_node("Footprint") as CollisionShape2D).shape
	_check(sa != sc, "Two instances of the same tree have separate footprint resources")
	var before := (sc as RectangleShape2D).size
	(sa as RectangleShape2D).size = Vector2(30, 30)
	_check((sc as RectangleShape2D).size == before, "Editing one instance's footprint leaves the other unchanged")
	(sa as RectangleShape2D).size = before
	var rows := demo.get_node("World/FenceRows").get_children()
	var s0 := ((rows[0] as Node).get_node("Segment_000/Footprint") as CollisionShape2D).shape
	var s1 := ((rows[1] as Node).get_node("Segment_000/Footprint") as CollisionShape2D).shape
	_check(s0 != s1, "FenceRow collision resources isolated per row")
	var textures := {}
	for scene_file in DirAccess.get_files_at("res://scenes/campus/gate_demo/props"):
		if not scene_file.ends_with(".tscn"):
			continue
		var inst := (load("res://scenes/campus/gate_demo/props/" + scene_file) as PackedScene).instantiate()
		var tex := (inst.get_node("Sprite2D") as Sprite2D).texture.resource_path
		_check(not textures.has(tex), "%s uses its own texture %s" % [scene_file, tex.get_file()])
		textures[tex] = true
		inst.free()


func _test_scale_report() -> void:
	var player_frames := (demo.get_node("World/Player/AnimatedSprite2D") as AnimatedSprite2D).sprite_frames
	var frame := player_frames.get_frame_texture(&"idle_down", 0)
	var rows := [
		["player frame", frame.get_size()],
		["scale test 16x24", (load("res://assets/campus/gate_demo/uit_scale_test_16x24.png") as Texture2D).get_size()],
		["scale test 16x32", (load("res://assets/campus/gate_demo/uit_scale_test_16x32.png") as Texture2D).get_size()],
		["retractable gate leaf", (load("res://assets/campus/uit_gate/uit_gate_retractable_gate.png") as Texture2D).get_size()],
		["guard booth", (load("res://assets/campus/uit_gate/uit_gate_guard_booth.png") as Texture2D).get_size()],
		["stone sign (drawn at 0.5)", (load("res://assets/campus/uit_gate/uit_gate_stone_sign_v02.png") as Texture2D).get_size() * 0.5],
		["tree", (load("res://assets/campus/gate_demo/uit_tree_round_v01.png") as Texture2D).get_size()],
		["street lamp", (load("res://assets/campus/gate_demo/uit_street_lamp_v01.png") as Texture2D).get_size()],
		["fence segment + pillar", Vector2(96, 40)],
	]
	for r in rows:
		print("SCALE %-28s %s px" % [r[0], r[1]])
	_check(frame.get_size() == Vector2(16, 24), "Player frames are 16x24 (style guide default)")


func _test_rebuild_is_stable(result: CampusLayoutImporter.Result, config: CampusConversionConfig) -> void:
	var a := SCENE.instantiate(PackedScene.GEN_EDIT_STATE_MAIN) as Node2D
	var report := GateDemoBuilder.new(result, config).build(a)
	_check((report.errors as PackedStringArray).is_empty(), "Rebuilding the saved demo succeeds")
	var phase02_changes: Dictionary = report.get("phase02_summary", {})
	_check(phase02_changes.is_empty(), "Saved demo is up to date with the data (Phase 02 changes: %s)" % [phase02_changes])
	_check((a.get_node("Ground") as TileMapLayer).tile_map_data == (demo.get_node("Ground") as TileMapLayer).tile_map_data, "Rebuilt ground tiles are byte-identical")
	_check(report.art_set_offset_from_data == Vector2.ZERO, "Hand-editable art set left where it is")
	a.free()
