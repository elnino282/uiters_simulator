extends SceneTree
## Renders the campus map full screen (M) and inside the Esc menu's Bản đồ tab (needs a real renderer):
##   godot --path game --script res://tests/tools/capture_map_menu.gd -- <out dir>
## Writes map_full.png and map_menu.png at the window's size.

const GAME := "res://scenes/main/game.tscn"


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if not args.is_empty() else "user://captures"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var game := (load(GAME) as PackedScene).instantiate() as GameShell
	game.settings_path = "user://capture_map_settings.cfg"
	root.add_child(game)
	for i in 30:
		await process_frame
	var map: CampusPixelMap = game._facade.campus_map
	map.locked = false
	map.show()
	await _save(out_dir.path_join("map_full.png"))
	map.hide()
	game.menu.open(GameMenu.Tab.MAP)
	await _save(out_dir.path_join("map_menu.png"))
	quit(0)


func _save(path: String) -> void:
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(path)
