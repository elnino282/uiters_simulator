extends SceneTree
## Renders scenes/tests/ui_gallery.tscn (needs a real renderer, not --headless):
##   godot --path game --script res://tests/tools/capture_ui_gallery.gd -- --out ../docs/art/ui_font_test
## Writes ui_gallery_1x.png (the 1280x720 page, four 640x360 screens) and ui_gallery_2x.png (nearest-neighbor).

const GALLERY: PackedScene = preload("res://scenes/tests/ui_gallery.tscn")
const PAGE_SIZE := Vector2i(1280, 720)


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var k := args.find("--out")
	var out_dir := args[k + 1] if k >= 0 and k + 1 < args.size() else "../docs/art/ui_font_test"
	out_dir = ProjectSettings.globalize_path("res://" + out_dir).simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var viewport := SubViewport.new()
	viewport.size = PAGE_SIZE
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(viewport)
	viewport.add_child(GALLERY.instantiate())

	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := viewport.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out_dir.path_join("ui_gallery_1x.png"))
	img.resize(PAGE_SIZE.x * 2, PAGE_SIZE.y * 2, Image.INTERPOLATE_NEAREST)
	img.save_png(out_dir.path_join("ui_gallery_2x.png"))
	quit(0)
