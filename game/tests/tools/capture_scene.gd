extends SceneTree
## Renders any scene to one PNG at zoom 1 (needs a real renderer, not --headless):
##   godot --path game --script res://tests/tools/capture_scene.gd -- --scene res://scenes/tests/scale_prototype.tscn --size 640x616 --out ../docs/campus/ground_v02/scale_prototype_1x.png
## The top-left corner of the image is the scene origin (or --origin X,Y).


func _initialize() -> void:
	call_deferred(&"_run")


func _arg(name: String, fallback: String) -> String:
	var args := OS.get_cmdline_user_args()
	var k := args.find(name)
	return args[k + 1] if k >= 0 and k + 1 < args.size() else fallback


func _run() -> void:
	var size := _arg("--size", "640x360").split("x")
	var origin := _arg("--origin", "0,0").split(",")
	var out := ProjectSettings.globalize_path("res://" + _arg("--out", "../capture.png")).simplify_path()
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.size = Vector2i(int(size[0]), int(size[1]))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.snap_2d_transforms_to_pixel = true
	root.add_child(vp)
	vp.add_child((load(_arg("--scene", "")) as PackedScene).instantiate())
	var cam := Camera2D.new()
	cam.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	cam.position = Vector2(float(origin[0]), float(origin[1]))
	vp.add_child(cam)
	cam.make_current()
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	print("%s %s" % [out, error_string(vp.get_texture().get_image().save_png(out))])
	quit(0)
