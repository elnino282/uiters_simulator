extends SceneTree
## Renders the online screens preview (room screen + HUD room panels, G2b) to PNGs (needs a real renderer, not
## --headless):
##   godot --path game --script res://tests/tools/capture_online_preview.gd -- --out /absolute/folder
## Writes online_preview_1x.png (1920x360: room screen, HUD, login screen) and online_preview_2x.png, the size of the
## Figma frames.

const PREVIEW: PackedScene = preload("res://scenes/tests/gallery/online_preview.tscn")


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var k := args.find("--out")
	var out_dir := args[k + 1] if k >= 0 and k + 1 < args.size() else ProjectSettings.globalize_path("user://online_preview")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 360)
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.gui_embed_subwindows = true
	root.add_child(viewport)
	var preview := PREVIEW.instantiate() as Control
	preview.theme = load("res://assets/ui/ui_theme.tres")
	viewport.add_child(preview)
	for i in 6:
		await process_frame
	var image := viewport.get_texture().get_image()
	image.save_png(out_dir.path_join("online_preview_1x.png"))
	image.resize(image.get_width() * 2, image.get_height() * 2, Image.INTERPOLATE_NEAREST)
	image.save_png(out_dir.path_join("online_preview_2x.png"))
	print("Saved to ", out_dir)
	quit()
