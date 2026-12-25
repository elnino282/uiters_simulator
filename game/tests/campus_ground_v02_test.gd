extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/campus_ground_v02_test.gd
## Ground v02 (PD-031) on the real main scene: the generated polygon overlay is display only, sits between the v01
## tile ground and the hand-owned overlays, covers every surface record, replaces the Phase 02 placeholder fills
## and is up to date with its inputs.

const MAIN_SCENE := "res://scenes/main/main.tscn"

var main: Node2D
var overlay: Node2D
var result: CampusLayoutImporter.Result
var builder: CampusGroundV02Builder


func run_tests() -> void:
	main = (load(MAIN_SCENE) as PackedScene).instantiate() as Node2D
	root.add_child(main)
	current_scene = main
	await ticks(2)
	var config := load(GateDemoBuilder.CONFIG_PATH) as CampusConversionConfig
	result = CampusLayoutImporter.load_dir(config.data_dir)
	builder = CampusGroundV02Builder.new(result, config)
	overlay = main.get_node_or_null("CampusGroundV02") as Node2D
	check(overlay != null, "The ground v02 overlay is in the main scene")
	if overlay == null:
		return
	_test_display_only()
	_test_runs()
	_test_coverage()
	_test_surfaces()
	_test_phase1a_cleanup()
	_test_northwest_paving()
	_test_avenues()
	await _test_phase2b2_sidewalks()
	_test_fresh()


func _test_display_only() -> void:
	var ground := main.get_node("Ground") as TileMapLayer
	var hand := main.get_node("ToaAForecourtGround") as Node2D
	check(overlay.z_index > ground.z_index and overlay.z_index < hand.z_index,
		"The overlay draws above the v01 tiles and below the hand-owned overlays (%d)" % overlay.z_index)
	check(overlay.find_children("*", "CollisionObject2D", true, false).is_empty(), "The overlay has no collision")
	check(overlay.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "The overlay uses nearest filtering")
	check(ground.tile_set == GateDemoBuilder.TILESET, "The v01 tile ground is still there, unchanged")
	check(not (main.get_node("Phase02/GroundLayer") as CanvasItem).visible, "The Phase 02 placeholder fills are hidden")
	var names := PackedStringArray()
	for layer in overlay.get_children():
		names.append(layer.name)
	check_eq(names, PackedStringArray(CampusGroundV02Builder.LAYERS), "Layers are in draw order")


## Each canvas item of the ground costs a draw call and a cull in every frame outdoors, so consecutive outlines with the
## same surface share one, and none of the 2,150 outlines is lost in it.
func _test_runs() -> void:
	var runs := overlay.find_children("*", "Polygon2D", true, false)
	check(runs.size() < 60, "The ground is a few polygon nodes, not one for each outline (%d)" % runs.size())
	check(overlay.global_transform == Transform2D.IDENTITY, "The overlay stands at the origin, so its pieces are in world coordinates")
	var count := 0
	for layer_name in CampusGroundV02Builder.LAYERS:
		count += _pieces(layer_name).size()
	check(count > 2000, "It draws every outline (%d)" % count)
	check(builder.hidden_pieces.size() > 0, "The surface table names the outlines that are not drawn")
	for path: String in builder.hidden_pieces:
		check(_piece(path.get_slice("/", 0), path.get_slice("/", 1)) == null, "%s is not drawn" % path)


func _pieces(layer_name: String) -> Array[CampusGroundV02Builder.Piece]:
	return CampusGroundV02Builder.pieces(overlay.get_node(layer_name))


func _piece(layer_name: String, piece_name: String) -> CampusGroundV02Builder.Piece:
	for piece in _pieces(layer_name):
		if piece.name == piece_name:
			return piece
	return null


## The records drawn in a layer; with `hidden`, those with a piece the surface table hides too.
func _ids(layer_name: String, hidden: bool = false) -> Dictionary:
	var ids := {}
	for piece in _pieces(layer_name):
		ids[piece.campus_id] = true
	if hidden:
		for path: String in builder.hidden_pieces:
			if path.get_slice("/", 0) == layer_name:
				ids[path.get_slice("/", 1).rsplit("_", true, 1)[0]] = true
	return ids


func _test_coverage() -> void:
	var missing := PackedStringArray()
	var roads := _ids("Roads", true)
	var kerbs := _ids("Kerbs", true)
	var verges := _ids("Verges", true)
	for rec in result.records_in(["road"]):
		var road_entry: Dictionary = builder.road_surfaces.get(rec.id, {})
		if road_entry.get("surface", "road") == "none":
			check(road_entry.has("basis"), "%s has a basis for road exclusion" % rec.id)
			check(not roads.has(rec.id) and not kerbs.has(rec.id) and not verges.has(rec.id),
				"Excluded road %s is absent from Roads, Kerbs and Verges" % rec.id)
			continue
		if not (roads.has(rec.id) and kerbs.has(rec.id) and verges.has(rec.id)):
			missing.append(rec.id)
	check(missing.is_empty(), "Every road record has asphalt, a kerb and a paved verge (%s)" % [missing])
	var lawns := _ids("Lawn", true)
	var lawn_missing := 0
	for rec in result.records_in(["lawn"]):
		lawn_missing += 0 if lawns.has(rec.id) else 1
	check(lawn_missing == 0, "Every lawn record is drawn (%d missing)" % lawn_missing)
	var paving := _ids("Pavement", true)
	var paving_missing := PackedStringArray()
	for rec in result.records_in(["pavement", "walkway", "ground_surface_unidentified"]):
		var paving_entry: Dictionary = builder.paving_surfaces.get(rec.id, {})
		if paving_entry.get("surface", "paver") == "none":
			check(paving_entry.has("basis"), "%s has a basis for paving exclusion" % rec.id)
			check(not paving.has(rec.id), "Excluded paving %s is absent from Pavement" % rec.id)
			continue
		if not paving.has(rec.id):
			paving_missing.append(rec.id)
	check(paving_missing.is_empty(), "Every paving record is drawn (%s)" % [paving_missing])
	var invalid := PackedStringArray()
	for layer in overlay.get_children():
		for piece in _pieces(layer.name):
			if Geometry2D.triangulate_polygon(piece.polygon).is_empty():
				invalid.append("%s/%s" % [layer.name, piece.name])
	check(invalid.is_empty(), "Every saved ground polygon triangulates after rounding (%s)" % [invalid])


func _test_surfaces() -> void:
	var courts := _ids("Courts")
	for rec in result.records_in(["court_or_plaza"]):
		var entry: Dictionary = builder.surfaces.get(rec.id, {})
		check(entry.has("surface") and entry.has("basis"), "%s has a surface and a basis in the table" % rec.id)
		if entry.get("surface", "none") != "none":
			check(courts.has(rec.id), "%s is drawn" % rec.id)
	var off_kit := PackedStringArray()
	for node in overlay.find_children("*", "Polygon2D", true, false):
		var tex := (node as Polygon2D).texture
		if tex != null and not CampusGroundV02Builder.TEXTURES.values().has(tex.resource_path):
			off_kit.append(tex.resource_path)
	check(off_kit.is_empty(), "Only ground v02 textures are used (%s)" % [off_kit])


func _test_phase1a_cleanup() -> void:
	var road_patch := _piece("Roads", "road_cb2cbab6_7")
	var kerb_patch := _piece("Kerbs", "road_cb2cbab6_7")
	var cafe_voi_gap := Vector2(-273.0, -2390.0)
	check(road_patch != null and Geometry2D.is_point_in_polygon(cafe_voi_gap, road_patch.polygon),
		"Café Vối road patch fills the isolated pavement cutout")
	check(kerb_patch != null and Geometry2D.is_point_in_polygon(cafe_voi_gap, kerb_patch.polygon),
		"Café Vối road kerb no longer surrounds a cutout hole")
	check(not _ids("Roads").has("road_1f7baa80"),
		"Misclassified perimeter strip road_1f7baa80 behind Tòa D is omitted")
	check(not _ids("Roads").has("road_31305141"),
		"Misclassified perimeter strip road_31305141 west of Gate B is omitted")
	check(not _ids("Pavement").has("ground_surface_unidentified_4e430567"),
		"Northern fence sliver strip ground_surface_unidentified_4e430567 is omitted")
	var north_spike_points: Array[Vector2] = [
		Vector2(-350.0, -2850.0),
		Vector2(-1500.0, -2888.0),
		Vector2(450.0, -2582.0),
		Vector2(650.0, -2513.0),
	]
	var north_hits := 0
	var toa_d_east_courtyard := false
	for poly in _pieces("Pavement"):
		if poly.campus_id != "pavement_95957e27":
			continue
		if Geometry2D.is_point_in_polygon(Vector2(290.0, -2580.0), poly.polygon):
			toa_d_east_courtyard = true
		for pt in north_spike_points:
			if Geometry2D.is_point_in_polygon(pt, poly.polygon):
				north_hits += 1
	check(toa_d_east_courtyard, "Tòa D east paved courtyard remains intact")
	check(north_hits == 0, "No northern perimeter pavement fence spikes remain (%d hits)" % north_hits)
	var streak_points: Array[Vector2] = [
		Vector2(-460.0, -1910.2),
		Vector2(-460.0, -1903.2),
		Vector2(-395.0, -1848.5),
		Vector2(-395.0, -1841.5),
	]
	var stray_hits := 0
	var paved_beside_b := false
	for poly in _pieces("Pavement"):
		if poly.campus_id != "walkway_773fd6da":
			continue
		if Geometry2D.is_point_in_polygon(Vector2(-540, -1490), poly.polygon):
			paved_beside_b = not Geometry2D.triangulate_polygon(poly.polygon).is_empty()
		for pt in streak_points:
			if Geometry2D.is_point_in_polygon(pt, poly.polygon):
				stray_hits += 1
	check(paved_beside_b, "The final rounded walkway beside Tòa B triangulates and covers the path")
	check(stray_hits == 0, "No Tòa B east walkway diagonal streaks remain across lawn_73ef113a (%d hits)" % stray_hits)
	var excluded_2b1 := {
		&"road_d76f3d96": true, &"road_60e41b9d": true,
		&"road_000342d4": true, &"road_16fdc493": true, &"road_170fb01c": true, &"road_380f0c68": true,
		&"road_3e05104e": true, &"road_649fbd4b": true, &"road_7cba825c": true, &"road_9151621a": true,
		&"road_9e9ef936": true, &"road_a612fdc7": true, &"road_a70cd15c": true, &"road_bbdbf369": true,
		&"road_bfdec858": true, &"road_c477c8d4": true, &"road_d0e0c7c2": true, &"road_e8f8a0d4": true,
		&"road_f826ab5e": true, &"road_fb39a234": true,
	}
	var leaked_2b1 := PackedStringArray()
	for layer_name in ["Roads", "Kerbs", "Verges"]:
		for piece in _pieces(layer_name):
			if excluded_2b1.has(piece.campus_id):
				leaked_2b1.append("%s/%s" % [layer_name, piece.name])
	check(leaked_2b1.is_empty(), "No Phase 2B.1 excluded road fragments remain (%s)" % [leaked_2b1])


func _test_northwest_paving() -> void:
	for edge in [
		["pavement_d535c37d_0", Vector2(-1475.5, -1741), Vector2(-2066, -1671)],
		["pavement_95957e27_0", Vector2(-1266, -1841.5), Vector2(-1692, -1792)],
	]:
		var ring := _piece("Pavement", edge[0]).polygon
		var start := ring.find(edge[1])
		check(start >= 0 and ring[(start + 1) % ring.size()] == edge[2], "Straight Gate 1 verge on %s" % edge[0])
	# Sample the closed verge notches, both links to the upper courts and
	# the two edges of the long basketball court on the final pixel grid.
	var gaps := PackedVector2Array([
		Vector2(-2184, -2098), Vector2(-2096, -2190),
		Vector2(-1890, -2200), Vector2(-1802, -2293),
		Vector2(-1837, -2113), Vector2(-1774, -1984),
	])
	for point in gaps:
		var paved := false
		for poly in _pieces("Pavement"):
			if Geometry2D.is_point_in_polygon(point, poly.polygon):
				paved = poly.surface == "paver"
		check(paved, "Continuous paving at the northwest courts %s" % point)


func _test_avenues() -> void:
	var road := _piece("Roads", "road_cb2cbab6_7").polygon
	for edge in [
		[Vector2(-1886, -137), Vector2(-78, -177.5)],
		[Vector2(-78, -177.5), Vector2(-94.5, -798)],
		[Vector2(-1265.5, -1792), Vector2(-2065.5, -1696.5)],
	]:
		var i := road.find(edge[0])
		check(i >= 0 and road[(i + 1) % road.size()] == edge[1], "Continuous asphalt edge from %s to %s" % edge)
	var rim := overlay.get_node("Edging")
	check(rim.get_child_count() > 0 and rim.get_index() < overlay.get_node("Pavement").get_index(),
		"Lawn edging stays below junctions and painted paving")
	var east := _piece("Pavement", "EastWalkLawn")
	check(Geometry2D.is_point_in_polygon(Vector2(-196, -1294), east.polygon), "The covered walk has a continuous lawn")


func _test_phase2b2_sidewalks() -> void:
	const MOTORBIKE_WIDTH_PX := 14.0
	const MIN_SIDEWALK_PX := 18.0 # ceil(1.25 * 14 px)
	var paver_polys: Array[PackedVector2Array] = []
	var lawn_holes: Array[PackedVector2Array] = []
	var road_polys: Array[PackedVector2Array] = []
	for layer_name in ["Pavement", "Verges"]:
		for p in _pieces(layer_name):
			if p.surface == "grass":
				lawn_holes.append(p.polygon)
			else:
				paver_polys.append(p.polygon)
	for p in _pieces("Roads"):
		road_polys.append(p.polygon)

	# 1. Measure perpendicular paver-only width directly on the final polygons across straight, diagonal & curved segments.
	# Each ray starts inside the road asphalt and marches outward across kerb -> paver -> grass.
	var corridors := [
		["Cổng A north triangle (straight)", Vector2(-150.0, -50.0), Vector2(0.0, -1.0)],
		["Cổng B / Tòa D north (diagonal)",   Vector2(-186.0, -2358.0), Vector2(-0.707, -0.707)],
		["Tòa C east spur (diagonal)",       Vector2(266.0, -2094.0), Vector2(0.707, 0.707)],
		["Central diagonal east (diagonal)", Vector2(-1410.0, -645.0), Vector2(0.707, 0.707)],
		["Tòa B loop east curve (curved)",   Vector2(-938.0, -1138.0), Vector2(0.707, 0.707)],
		["Tòa E east road curve (curved)",   Vector2(664.0, -1400.0), Vector2(0.985, 0.172)],
	]
	for item in corridors:
		var label: String = item[0]
		var origin: Vector2 = item[1]
		var dir: Vector2 = (item[2] as Vector2).normalized()
		var w_px := 0.0
		var started := false
		for step in range(0, 48):
			var pt := origin + dir * float(step)
			var on_road := false
			for rp in road_polys:
				if Geometry2D.is_point_in_polygon(pt, rp):
					on_road = true
					break
			if on_road:
				if started:
					break
				continue
			var on_paver := false
			for pp in paver_polys:
				if Geometry2D.is_point_in_polygon(pt, pp):
					on_paver = true
					break
			if on_paver:
				for lh in lawn_holes:
					if Geometry2D.is_point_in_polygon(pt, lh):
						on_paver = false
						break
			if on_paver:
				started = true
				w_px += 1.0
			elif started:
				break
		check(w_px >= MIN_SIDEWALK_PX,
			"Sidewalk '%s' perpendicular paver width %.1f px >= %.0f px (1.25x %.0f px motorbike)" % [
				label, w_px, MIN_SIDEWALK_PX, MOTORBIKE_WIDTH_PX])

	# 2. Verify smooth curve vertex density on Tòa E east curve and zero sharp spikes (<25 deg) on Verges/road_cb2cbab6_7.
	var main_verge := _piece("Verges", "road_cb2cbab6_7")
	check(main_verge != null, "Verges/road_cb2cbab6_7 exists")
	if main_verge != null:
		var vp := main_verge.polygon
		var east_curve_verts := 0
		var sharp_spikes := 0
		for i in vp.size():
			var p0 := vp[(i - 1 + vp.size()) % vp.size()]
			var p1 := vp[i]
			var p2 := vp[(i + 1) % vp.size()]
			if p1.x > 580.0 and p1.y >= -1480.0 and p1.y <= -1180.0:
				east_curve_verts += 1
			var v1 := (p0 - p1).normalized()
			var v2 := (p2 - p1).normalized()
			if v1.length_squared() > 0.5 and v2.length_squared() > 0.5:
				if rad_to_deg(acos(clampf(v1.dot(v2), -1.0, 1.0))) < 25.0:
					sharp_spikes += 1
		check(east_curve_verts >= 6, "Tòa E east verge curve has smooth arc vertices (%d)" % east_curve_verts)
		check(sharp_spikes == 0, "Verges/road_cb2cbab6_7 has zero sharp <25 deg spikes (%d)" % sharp_spikes)

	# 3. Verify the 4 isolated 6-7 px^2 walkway_b04c6b0e crumbs west of Tòa A are removed.
	var crumb_hits := 0
	for poly in _pieces("Pavement"):
		if poly.campus_id != "walkway_b04c6b0e":
			continue
		for pt in [Vector2(-1075.9, -806.5), Vector2(-1076.6, -842.6), Vector2(-1076.8, -846.3), Vector2(-1076.9, -849.9)]:
			if Geometry2D.is_point_in_polygon(pt, poly.polygon):
				crumb_hits += 1
	check(crumb_hits == 0, "Isolated walkway_b04c6b0e grass crumbs west of Tòa A are removed (%d hits)" % crumb_hits)

	# 4. Physics-edge clearance verification after Phase 2B.2 Final Polish decorative prop repositioning:
	# verify no ghost collisions remain at old blocking positions and >= 18 px clear corridors exist.
	await physics_frame
	var space := main.get_world_2d().direct_space_state
	var old_blocked_spots := [
		["ToaB/TreeTall2 old", Vector2(-1168, -1666)],
		["ToaB/TreeRound1 old", Vector2(-1121, -1582)],
		["ToaB/TreeTall1 old", Vector2(-1056, -1512)],
		["ToaB/StreetLamp0 old", Vector2(-1013, -1496)],
		["ToaB/TreeRound0 old", Vector2(-977, -1457)],
		["Lamp_03 old", Vector2(-827, -1415)],
		["DolphinBinNhaAn old", Vector2(-1150, -2165)],
		["BenchNhaAn1 old", Vector2(-1075, -2240)],
		["BenchB0 old", Vector2(-940, -2312)],
		["BasketballCourts/Sign2 old", Vector2(227, -1990)],
		["Lamp_08 old", Vector2(513, -1681)],
		["Lamp_04 old", Vector2(-1485, -529)],
		["Lamp_05 old", Vector2(-571, -179)],
		["Lamp_16 old", Vector2(-2059, -2153)],
		["Lamp_17 old", Vector2(-126, -2543)],
	]
	for item in old_blocked_spots:
		var lbl: String = item[0]
		var old_pt: Vector2 = item[1]
		var q := PhysicsPointQueryParameters2D.new()
		q.position = old_pt
		q.collision_mask = 2
		q.collide_with_bodies = true
		q.collide_with_areas = false
		check(space.intersect_point(q, 2).is_empty(), "No ghost collision left at %s (%s)" % [lbl, old_pt])
	# Sweep the 18 px clearance envelope along the sidewalk, including the space
	# between measurements. The centres follow the kerb past each moved prop.
	for route in [
		[Vector2(-949, -2301), Vector2(-919, -2311)],
		[Vector2(-881, -2321.25), Vector2(-844, -2323.5)],
		[Vector2(-1170, -1678), Vector2(-1161, -1655)],
		[Vector2(-1125.5, -1594), Vector2(-1109, -1573)],
		[Vector2(-1062.25, -1525), Vector2(-1044.5, -1508)],
		[Vector2(-142, -2519), Vector2(-101, -2562)],
	]:
		var start: Vector2 = route[0]
		var end: Vector2 = route[1]
		var disk := CircleShape2D.new()
		disk.radius = MIN_SIDEWALK_PX / 2.0
		var sweep := PhysicsShapeQueryParameters2D.new()
		sweep.shape = disk
		sweep.collision_mask = 2
		sweep.transform = Transform2D(0, start)
		var clear := space.intersect_shape(sweep, 1).is_empty()
		sweep.motion = end - start
		check(clear and space.cast_motion(sweep)[0] == 1.0, "18 px sidewalk clear from %s to %s" % [start, end])
		var kerb := _piece("Kerbs", "road_cb2cbab6_7").polygon
		var margin := INF
		for i in kerb.size():
			var pair := Geometry2D.get_closest_points_between_segments(start, end, kerb[i - 1], kerb[i])
			margin = minf(margin, pair[0].distance_to(pair[1]))
		check(margin >= disk.radius, "Path from %s to %s stays off kerb (%.2f px)" % [start, end, margin])
	# The diagonal ends in a paved plaza. Check the grass side up to that junction.
	for i in range(46):
		var edge := Vector2(-142, -2519) + Vector2(41, -43).normalized() * i + Vector2(43, 41).normalized() * 9.0
		check(Geometry2D.is_point_in_polygon(edge, main_verge.polygon), "Gate B paving reaches %s" % edge)


func _test_fresh() -> void:
	check(builder.errors.is_empty(), "The builder reads its inputs (%s)" % [builder.errors])
	var fresh := builder.build()
	check(builder.skipped.is_empty(), "No ground fragments skipped (%s)" % [builder.skipped])
	var saved := (load(CampusGroundV02Builder.SCENE_PATH) as PackedScene).instantiate()
	check(CampusGroundV02Builder.snapshot(fresh) == CampusGroundV02Builder.snapshot(saved),
		"CampusGroundV02.tscn is up to date (rebuild changes nothing)")
	fresh.free()
	saved.free()
