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
	# One 12-point walkway sliver does not triangulate; nothing else may be left out.
	check(paving_missing.size() <= 1, "Every paving record is drawn (%s)" % [paving_missing])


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
	for poly in _pieces("Pavement"):
		if poly.campus_id != "walkway_773fd6da":
			continue
		for pt in streak_points:
			if Geometry2D.is_point_in_polygon(pt, poly.polygon):
				stray_hits += 1
	check(stray_hits == 0, "No Tòa B east walkway diagonal streaks remain across lawn_73ef113a (%d hits)" % stray_hits)


func _test_fresh() -> void:
	check(builder.errors.is_empty(), "The builder reads its inputs (%s)" % [builder.errors])
	var fresh := builder.build()
	var saved := (load(CampusGroundV02Builder.SCENE_PATH) as PackedScene).instantiate()
	check(CampusGroundV02Builder.snapshot(fresh) == CampusGroundV02Builder.snapshot(saved),
		"CampusGroundV02.tscn is up to date (rebuild changes nothing)")
	fresh.free()
	saved.free()
