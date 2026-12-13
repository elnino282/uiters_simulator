extends SceneTree
## Bakes data/campus/campus_map_shapes.tres, what the campus map draws (CampusMapShapes, PERF-06).
##   godot --headless --path game --script res://scripts/campus/campus_map_cli.gd            (build / update)
##   godot --headless --path game --script res://scripts/campus/campus_map_cli.gd -- --check (fail if stale)
## Inputs: data/campus_3d (Phase 01 export), gate_demo_conversion.tres, CampusPixelMap's colours and name overrides.
## Unchanged inputs leave the file untouched.


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var config := load(GateDemoBuilder.CONFIG_PATH) as CampusConversionConfig
	var result := CampusLayoutImporter.load_dir(config.data_dir)
	if not result.ok:
		for e in result.errors:
			push_error(e)
		quit(1)
		return
	var fresh := bake(result, config)
	var path := CampusMapShapes.PATH
	print("CampusMapShapes: %d triangles, %d building and %d gate names" % [fresh.vertices.size() / 3,
			fresh.label_texts.size(), fresh.gate_names.size()])
	if ResourceLoader.exists(path):
		var saved := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as CampusMapShapes
		if fresh.same_as(saved):
			print("CampusMapShapes: no changes; file left untouched.")
			quit(0)
			return
	if "--check" in OS.get_cmdline_user_args():
		push_error("CampusMapShapes is stale: run res://scripts/campus/campus_map_cli.gd")
		quit(1)
		return
	var err := ResourceSaver.save(fresh, path)
	print("CampusMapShapes: saved %s" % error_string(err))
	quit(0 if err == OK else 1)


## Bakes the shapes and names of a loaded layout (`result`) in the frame of `config`.
static func bake(result: CampusLayoutImporter.Result, config: CampusConversionConfig) -> CampusMapShapes:
	var shapes := CampusMapShapes.new()
	var conv := CampusCoordinateConverter.from_metadata(result.metadata, config)
	for category in CampusMapShapes.CATEGORIES:
		for rec in result.records_in([category]):
			for poly in rec.footprint.polygons:
				var holes: Array[PackedVector2Array] = []
				for h in poly.holes:
					holes.append(conv.ring_to_2d(h))
				var ring := CampusSceneBuilder.bridge_holes(conv.ring_to_2d(poly.outer), holes)
				for index in Geometry2D.triangulate_polygon(ring):
					shapes.vertices.append(ring[index].round())
			if category == "building":
				shapes.label_texts.append(CampusPixelMap.label_for(String(rec.id), String(rec.name)))
				shapes.label_positions.append(conv.position_to_2d(rec.transform.position))
		shapes.category_ends.append(shapes.vertices.size())
	for g in result.records_in(["gate"]):
		shapes.gate_names.append(String(g.name))
		shapes.gate_positions.append(conv.position_to_2d(g.transform.position))
	return shapes
