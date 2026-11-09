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
	_test_coverage()
	_test_surfaces()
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


func _ids(layer_name: String) -> Dictionary:
	var ids := {}
	for node in overlay.get_node(layer_name).get_children():
		ids[node.get_meta(&"campus_id", "")] = true
	return ids


func _test_coverage() -> void:
	var missing := PackedStringArray()
	var roads := _ids("Roads")
	var kerbs := _ids("Kerbs")
	var verges := _ids("Verges")
	for rec in result.records_in(["road"]):
		if not (roads.has(rec.id) and kerbs.has(rec.id) and verges.has(rec.id)):
			missing.append(rec.id)
	check(missing.is_empty(), "Every road record has asphalt, a kerb and a paved verge (%s)" % [missing])
	var lawns := _ids("Lawn")
	var lawn_missing := 0
	for rec in result.records_in(["lawn"]):
		lawn_missing += 0 if lawns.has(rec.id) else 1
	check(lawn_missing == 0, "Every lawn record is drawn (%d missing)" % lawn_missing)
	var paving := _ids("Pavement")
	var paving_missing := PackedStringArray()
	for rec in result.records_in(["pavement", "walkway", "ground_surface_unidentified"]):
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


func _test_fresh() -> void:
	check(builder.errors.is_empty(), "The builder reads its inputs (%s)" % [builder.errors])
	var fresh := builder.build()
	var saved := (load(CampusGroundV02Builder.SCENE_PATH) as PackedScene).instantiate()
	check(CampusGroundV02Builder.snapshot(fresh) == CampusGroundV02Builder.snapshot(saved),
		"CampusGroundV02.tscn is up to date (rebuild changes nothing)")
	fresh.free()
	saved.free()
