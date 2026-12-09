extends SceneTree
## Phase 2 map audit: deterministic coverage of the real main scene (needs a real renderer, not --headless):
##   godot --path game --script res://tests/tools/capture_campus_audit.gd -- --out ../docs/campus/audit/captures
##   godot --path game --script res://tests/tools/capture_campus_audit.gd -- --out ../docs/campus/audit/captures --collisions
## Writes game-resolution (640x360, zoom 1) tiles on a fixed grid over the campus area, one frame per point of
## interest (every campus location, both gates, the spawn) and capture.json with the world rectangle of each image.
## With --collisions the same grid is rendered with collision shapes visible, into tiles_collision/.
## tools/audit/stitch_captures.py builds the overview and the 4x nearest-neighbour copies from these files.
## The player and the HUD are hidden and gameplay is paused, so two runs of one commit give identical pixels.

const SCENE_PATH := "res://scenes/main/main.tscn"
const FRAME := Vector2i(640, 360)


func _initialize() -> void:
	var collisions := OS.get_cmdline_user_args().has("--collisions")
	debug_collisions_hint = collisions
	call_deferred(&"_run", collisions)


func _run(collisions: bool) -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := "../docs/campus/audit/captures"
	var k := args.find("--out")
	if k >= 0 and k + 1 < args.size():
		out_dir = args[k + 1]
	out_dir = ProjectSettings.globalize_path("res://" + out_dir).simplify_path()
	var tile_dir := out_dir.path_join("tiles_collision" if collisions else "tiles")
	DirAccess.make_dir_recursive_absolute(tile_dir)
	DirAccess.make_dir_recursive_absolute(out_dir.path_join("poi"))

	var campus := (load(SCENE_PATH) as PackedScene).instantiate() as Node2D
	var area: Rect2 = campus.get_meta(&"demo_area")
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.size = FRAME
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.snap_2d_transforms_to_pixel = true
	root.add_child(vp)
	vp.add_child(campus)
	var cam := Camera2D.new()
	vp.add_child(cam)
	for i in 3:
		await process_frame
	(campus.get_node("Camera2D") as Camera2D).enabled = false
	(campus.get_node("HUD") as CanvasLayer).visible = false
	var player := campus.get_node("World/Player") as Node2D
	var spawn := (campus.get_node("SpawnPoint") as Node2D).global_position
	player.visible = false
	campus.process_mode = Node.PROCESS_MODE_DISABLED
	cam.make_current()
	if collisions:
		# The generated footprints sit below the art (z -20, -15); lift them so their debug shapes are visible.
		for layer in ["Phase02/Buildings", "Phase02/Gate", "Phase02/Fences"]:
			(campus.get_node(layer) as CanvasItem).z_index = 100

	var meta := {
		"scene": SCENE_PATH, "frame_px": [FRAME.x, FRAME.y], "zoom": 1.0, "collisions": collisions,
		"area": [area.position.x, area.position.y, area.size.x, area.size.y],
		"godot": Engine.get_version_info().string, "tiles": [], "poi": [],
	}
	var cols := int(ceil(area.size.x / FRAME.x))
	var rows := int(ceil(area.size.y / FRAME.y))
	for j in rows:
		for i in cols:
			var origin := area.position + Vector2(i * FRAME.x, j * FRAME.y)
			var file := "r%02d_c%02d.png" % [j, i]
			await _shoot(vp, cam, origin + Vector2(FRAME) * 0.5, tile_dir.path_join(file))
			(meta.tiles as Array).append({"file": file, "row": j, "col": i, "world_rect": [origin.x, origin.y, FRAME.x, FRAME.y]})
	print("%d tiles (%d x %d) in %s" % [cols * rows, cols, rows, tile_dir])

	if not collisions:
		var points := {"spawn": spawn, "gate_a": Vector2.ZERO, "gate_b": (campus.get_node("Phase02/Gate/gate_b") as Node2D).global_position}
		for trigger in campus.get_node("World/Locations").get_children():
			points[String(trigger.name).to_snake_case()] = (trigger as Node2D).global_position
		for id in points:
			var centre := ((points[id] as Vector2) + Vector2(0, -60)).round()
			var file := "%s_1x.png" % id
			await _shoot(vp, cam, centre, out_dir.path_join("poi").path_join(file))
			var corner := centre - Vector2(FRAME) * 0.5
			(meta.poi as Array).append({"id": id, "file": file, "anchor": [points[id].x, points[id].y], "world_rect": [corner.x, corner.y, FRAME.x, FRAME.y]})
		print("%d points of interest" % points.size())

	var f := FileAccess.open(out_dir.path_join("capture_collision.json" if collisions else "capture.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(meta, "  ") + "\n")
	f.close()
	quit(0)


func _shoot(vp: SubViewport, cam: Camera2D, centre: Vector2, path: String) -> void:
	cam.global_position = centre
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	var err := vp.get_texture().get_image().save_png(path)
	if err != OK:
		push_error("%s: %s" % [path, error_string(err)])
