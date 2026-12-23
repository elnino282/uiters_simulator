extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/pixel_scale_test.gd
## PD-069: integer scaling, a dynamic campus and a fixed stage everywhere else.

const BASE := Vector2i(640, 360)


func run_tests() -> void:
	_test_settings()
	await _test_scenes()


func _test_settings() -> void:
	check_eq(Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width")), int(ProjectSettings.get_setting("display/window/size/viewport_height"))), BASE, "The base is 640x360")
	check_eq(str(ProjectSettings.get_setting("display/window/stretch/mode")), "canvas_items", "The canvas is drawn at the window's own resolution (PD-072)")
	check_eq(str(ProjectSettings.get_setting("display/window/stretch/scale_mode")), "integer", "Whole pixels at startup")
	check_eq(str(ProjectSettings.get_setting("display/window/stretch/aspect", "keep")), "keep", "Preserve the base aspect")
	check_eq(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter"), 0, "Nearest filtering")
	check(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel"), "Snap 2D transforms to pixels")


func _test_scenes() -> void:
	var size := root.size
	var original_stage := root.content_scale_size
	for scene: String in ["res://scenes/boot/splash.tscn", "res://scenes/ui/title_screen.tscn", "res://scenes/main/game.tscn"]:
		var node := (load(scene) as PackedScene).instantiate()
		if node is TitleScreen:
			(node as TitleScreen).handle_navigation = false
		root.add_child(node)
		var cases := {
			Vector2i(1366, 650): 1.0, Vector2i(1366, 768): 2.0, Vector2i(1367, 769): 2.0,
			Vector2i(3024, 1724): 4.0, Vector2i(2400, 1080): 3.0, Vector2i(2436, 990): 2.0,
			Vector2i(320, 180): 1.0, Vector2i(640, 360): 1.0, Vector2i(1280, 720): 2.0,
		}
		for window_size: Vector2i in cases:
			root.size = window_size
			await ticks(2)
			var scale: float = cases[window_size]
			var label := "%s %s" % [scene.get_file(), window_size]
			check_eq(root.content_scale_stretch, Window.CONTENT_SCALE_STRETCH_INTEGER, label + " never uses fractional scale")
			var transform := root.get_final_transform()
			check_eq(transform.get_scale(), Vector2.ONE * scale, label + " scales both axes equally")
			var expected := Vector2(BASE)
			if node is GameShell and window_size.x >= BASE.x and window_size.y >= BASE.y:
				expected = (Vector2(window_size) / scale / 2.0).floor() * 2.0
			if expected == Vector2(BASE):
				check_eq(root.content_scale_aspect, Window.CONTENT_SCALE_ASPECT_KEEP, label + " preserves the fixed aspect")
			check_eq(root.get_visible_rect().size, expected, label + " shows the expected area")
			if window_size.x >= BASE.x and window_size.y >= BASE.y:
				var margin := (Vector2(window_size) - expected * scale) * 0.5
				check_eq(transform.origin, margin.round(), label + " centres the stage on device pixels")
			if node is GameShell:
				var game := node as GameShell
				var modes := game.gameplay.modes
				check_eq(game.touch_hud.size, expected, label + " anchors touch controls to the viewport")
				check(modes.request(ModeController.Mode.MINIGAME), label + " enters a match")
				check_eq(root.content_scale_aspect, Window.CONTENT_SCALE_ASPECT_KEEP, label + " restores the court aspect")
				check_eq(root.get_visible_rect().size, Vector2(BASE), label + " fixes the court immediately")
				check_eq(root.get_final_transform().get_scale(), Vector2.ONE * scale, label + " preserves square court pixels")
				modes.release(ModeController.Mode.MINIGAME)
				check_eq(root.get_visible_rect().size, expected, label + " returns to the campus")
				check_eq(root.get_final_transform().get_scale(), Vector2.ONE * scale, label + " restores the campus scale")
		node.queue_free()
		await ticks(2)
	root.size = size
	root.content_scale_size = original_stage
