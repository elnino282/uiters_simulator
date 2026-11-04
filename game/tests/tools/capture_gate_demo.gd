extends SceneTree
## Renders GatePixelArtDemo to PNGs (needs a real renderer, not --headless):
##   godot --path game --script res://tests/tools/capture_gate_demo.gd -- --out ../docs/campus/phase03
## Shots: whole demo area at 1x, gate close-up at 2x and 4x, overlay comparison, scale test at 4x,
## and the player standing north/south of the gate leaf (Y-sort check).

const SCENE: PackedScene = preload("res://scenes/campus/GatePixelArtDemo.tscn")


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := "res://../docs/campus/phase03"
	var k := args.find("--out")
	if k >= 0 and k + 1 < args.size():
		out_dir = args[k + 1]
	out_dir = ProjectSettings.globalize_path(out_dir if out_dir.begins_with("res://") else "res://" + out_dir).simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var demo = SCENE.instantiate()
	var area: Rect2 = demo.get_meta(&"demo_area")
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.snap_2d_transforms_to_pixel = true
	root.add_child(vp)
	vp.add_child(demo)
	var cam := Camera2D.new()
	vp.add_child(cam)
	var player := demo.get_node("World/Player") as CharacterBody2D
	player.process_mode = Node.PROCESS_MODE_DISABLED
	await process_frame
	(demo.get_node("Camera2D") as Camera2D).enabled = false
	cam.make_current()
	var art := demo.get_node("World/GateAArtSet") as Node2D
	var gate := art.position
	var leaf := art.get_node("Gate/LeftGateLeaf") as Node2D
	var shots := [
		{"file": "demo_overview_1x.png", "centre": area.get_center(), "size": Vector2i(1024, 1024), "zoom": 1, "player": gate + Vector2(0, -120)},
		{"file": "demo_gate_2x.png", "centre": gate + Vector2(0, -20), "size": Vector2i(1280, 720), "zoom": 2, "player": gate + Vector2(0, -60)},
		{"file": "demo_gate_4x.png", "centre": gate + Vector2(120, -10), "size": Vector2i(1280, 720), "zoom": 4, "player": gate + Vector2(40, -40)},
		{"file": "demo_overlay_compare.png", "centre": area.get_center(), "size": Vector2i(1024, 1024), "zoom": 1, "player": gate + Vector2(0, -120), "overlay": true},
		{"file": "demo_scale_test_4x.png", "centre": gate + Vector2(-60, -80), "size": Vector2i(640, 360), "zoom": 4, "player": gate + Vector2(-100, -70)},
		{"file": "demo_ysort_player_north.png", "centre": art.to_global(leaf.position) + Vector2(0, -20), "size": Vector2i(640, 360), "zoom": 4, "player": art.to_global(leaf.position) + Vector2(0, -6)},
		{"file": "demo_ysort_player_south.png", "centre": art.to_global(leaf.position) + Vector2(0, -20), "size": Vector2i(640, 360), "zoom": 4, "player": art.to_global(leaf.position) + Vector2(0, 14)},
	]
	var overlay = demo.get_node("ReferenceOverlay")
	var ground := demo.get_node("Ground") as CanvasItem
	var world := demo.get_node("World") as CanvasItem
	for shot in shots:
		var compare: bool = shot.get("overlay", false)
		overlay.overlay_visible = compare
		overlay.opacity = 1.0
		ground.modulate.a = 0.45 if compare else 1.0
		world.modulate.a = 0.6 if compare else 1.0
		vp.size = shot.size
		cam.zoom = Vector2.ONE * float(shot.zoom)
		cam.global_position = (shot.centre as Vector2).round()
		player.global_position = (shot.player as Vector2).round()
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		var path: String = out_dir.path_join(shot.file)
		print("%s (%dx%d) %s" % [shot.file, img.get_width(), img.get_height(), error_string(img.save_png(path))])
	quit(0)
