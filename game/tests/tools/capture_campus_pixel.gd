extends SceneTree
## Renders CampusPixelArt (full campus) to PNGs (needs a real renderer, not --headless):
##   godot --path game --script res://tests/tools/capture_campus_pixel.gd -- --out ../docs/campus/full_pixel
## Shots: whole campus (fit), 1x/2x crops at Gate A, Gate B and the central buildings, and the M map.

const SCENE: PackedScene = preload("res://scenes/campus/CampusPixelArt.tscn")


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := "res://../docs/campus/full_pixel"
	var k := args.find("--out")
	if k >= 0 and k + 1 < args.size():
		out_dir = args[k + 1]
	out_dir = ProjectSettings.globalize_path(out_dir if out_dir.begins_with("res://") else "res://" + out_dir).simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var campus = SCENE.instantiate()
	var area: Rect2 = campus.get_meta(&"demo_area")
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.snap_2d_transforms_to_pixel = true
	root.add_child(vp)
	vp.add_child(campus)
	var cam := Camera2D.new()
	vp.add_child(cam)
	var player := campus.get_node("World/Player") as CharacterBody2D
	player.process_mode = Node.PROCESS_MODE_DISABLED
	await process_frame
	(campus.get_node("Camera2D") as Camera2D).enabled = false
	(campus.get_node("HUD") as CanvasLayer).visible = false
	cam.make_current()
	var gate_a := (campus.get_node("World/GateAArtSet") as Node2D).position
	var gate_b := (campus.get_node("Phase02/Gate/gate_b") as Node2D).position
	var b06 := (campus.get_node("World/BuildingArt/building_06") as Node2D).position
	var b02 := (campus.get_node("World/BuildingArt/building_02") as Node2D).position
	var fit_w := 2048
	var fit_h := int(round(fit_w * area.size.y / area.size.x))
	var shots := [
		{"file": "campus_full.png", "centre": area.get_center(), "size": Vector2i(fit_w, fit_h), "zoom": float(fit_w) / area.size.x},
		{"file": "campus_gate_a_1x.png", "centre": gate_a + Vector2(0, -120), "size": Vector2i(1280, 720), "zoom": 1.0},
		{"file": "campus_gate_b_1x.png", "centre": gate_b + Vector2(0, -150), "size": Vector2i(1280, 720), "zoom": 1.0},
		{"file": "campus_centre_1x.png", "centre": (b06 + b02) * 0.5 + Vector2(0, -200), "size": Vector2i(1600, 900), "zoom": 1.0},
		{"file": "campus_building_e_2x.png", "centre": (campus.get_node("World/BuildingArt/building_04") as Node2D).position + Vector2(0, -260), "size": Vector2i(1280, 720), "zoom": 2.0},
	]
	player.global_position = (campus.get_node("SpawnPoint") as Node2D).global_position
	for shot in shots:
		vp.size = shot.size
		cam.zoom = Vector2.ONE * float(shot.zoom)
		cam.global_position = (shot.centre as Vector2).round()
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		print("%s (%dx%d) %s" % [shot.file, img.get_width(), img.get_height(), error_string(img.save_png(out_dir.path_join(shot.file)))])
	# The M map, rendered in its own 640x360 viewport.
	var map_vp := SubViewport.new()
	map_vp.size = Vector2i(640, 360)
	map_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(map_vp)
	var map_script: Script = load("res://scripts/campus/campus_pixel_map.gd")
	var map := Control.new()
	map.set_script(map_script)
	map.size = Vector2(640, 360)
	map_vp.add_child(map)
	map.configure(area, player)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	print("campus_map.png %s" % error_string(map_vp.get_texture().get_image().save_png(out_dir.path_join("campus_map.png"))))
	quit(0)
