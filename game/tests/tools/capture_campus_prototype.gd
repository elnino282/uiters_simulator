extends SceneTree
## Renders Campus2DPrototype to PNGs for the Phase 02 comparison (needs a real renderer, not --headless):
##   godot --path game --script res://tests/tools/capture_campus_prototype.gd -- --out ../docs/campus/phase02
## Writes prototype_full.png (overlay hidden), prototype_overlay.png (overlay 50%) and gate crops.

const SCENE: PackedScene = preload("res://scenes/campus/Campus2DPrototype.tscn")
const FULL_WIDTH := 2048


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := "res://../docs/campus/phase02"
	var k := args.find("--out")
	if k >= 0 and k + 1 < args.size():
		out_dir = args[k + 1]
	out_dir = ProjectSettings.globalize_path(out_dir if out_dir.begins_with("res://") else "res://" + out_dir).simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var campus = SCENE.instantiate()
	var frame: Rect2 = campus.get_meta(&"campus_frame_rect")
	var inputs := CampusReimport.load_inputs()
	var conv := inputs.converter
	var shots := [
		{"file": "prototype_full.png", "rect": frame, "width": FULL_WIDTH, "overlay": false, "opacity": 0.0, "geometry": 1.0},
		{"file": "prototype_overlay.png", "rect": frame, "width": FULL_WIDTH, "overlay": true, "opacity": 1.0, "geometry": 0.45},
	]
	for gate in inputs.result.records_in(["gate"]):
		var c := conv.position_to_2d(gate.transform.position)
		var half := 1.4 * conv.pixels_per_unit
		shots.append({"file": "prototype_%s.png" % gate.id, "rect": Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0), "width": 900, "overlay": true, "opacity": 1.0, "geometry": 0.45})
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	root.add_child(vp)
	vp.add_child(campus)
	var cam := Camera2D.new()
	vp.add_child(cam)
	var player := campus.get_node("Player") as Node2D
	player.process_mode = Node.PROCESS_MODE_DISABLED
	await process_frame
	(campus.get_node("Camera2D") as Camera2D).enabled = false
	cam.make_current()
	var overlay = campus.get_node("ReferenceOverlay")
	for shot in shots:
		var rect: Rect2 = shot.rect
		var w: int = shot.width
		var h := int(round(w * rect.size.y / rect.size.x))
		vp.size = Vector2i(w, h)
		cam.zoom = Vector2.ONE * (w / rect.size.x)
		cam.global_position = rect.get_center()
		overlay.overlay_visible = shot.overlay
		overlay.opacity = shot.opacity
		campus.geometry_opacity = shot.geometry
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		var path: String = out_dir.path_join(shot.file)
		print("%s → %s (%dx%d) err=%s" % [shot.file, path, img.get_width(), img.get_height(), error_string(img.save_png(path))])
	quit(0)
