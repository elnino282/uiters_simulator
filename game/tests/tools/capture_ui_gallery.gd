extends SceneTree
## Renders the UI pages (needs a real renderer, not --headless):
##   godot --path game --script res://tests/tools/capture_ui_gallery.gd -- --out ../docs/art/ui_font_test
## Writes ui_gallery_{1x,2x}.png (the 1920x1800 page, a grid of 640x360 screens; the online row since G2b, the
## character creator below it since G4) and title_screen_{1x,2x}.png (one 640x360 screen). The 2x images are
## nearest-neighbor.

const GALLERY: PackedScene = preload("res://scenes/tests/ui_gallery.tscn")
const TITLE: PackedScene = preload("res://scenes/ui/title_screen.tscn")
const PAGE_SIZE := Vector2i(1920, 1800)
const SCREEN_SIZE := Vector2i(640, 360)


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var k := args.find("--out")
	var out_dir := args[k + 1] if k >= 0 and k + 1 < args.size() else "../docs/art/ui_font_test"
	if not out_dir.is_absolute_path():
		out_dir = ProjectSettings.globalize_path("res://" + out_dir).simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	await _capture(GALLERY, PAGE_SIZE, out_dir.path_join("ui_gallery"))
	await _capture(TITLE, SCREEN_SIZE, out_dir.path_join("title_screen"))
	quit(0)


func _capture(scene: PackedScene, page_size: Vector2i, out_path: String) -> void:
	var viewport := SubViewport.new()
	viewport.size = page_size
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(viewport)
	viewport.add_child(scene.instantiate())

	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := viewport.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out_path + "_1x.png")
	img.resize(page_size.x * 2, page_size.y * 2, Image.INTERPOLATE_NEAREST)
	img.save_png(out_path + "_2x.png")
	viewport.free()
