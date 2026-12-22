extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/pixel_scale_test.gd
## PD-069: the 640x360 game fills its window at the largest scale that fits, whole or not. A window close to 16:9 is
## covered edge to edge by a slight stretch (WindowFit); one further off keeps the picture's proportions.

const BASE := Vector2i(640, 360)


func run_tests() -> void:
	_test_settings()
	_test_rule()
	await _test_scenes()


func _test_settings() -> void:
	check_eq(Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width")), int(ProjectSettings.get_setting("display/window/size/viewport_height"))), BASE, "The base is 640x360")
	check_eq(str(ProjectSettings.get_setting("display/window/stretch/mode")), "canvas_items", "The canvas is drawn at the window's own resolution (PD-072)")
	check_eq(str(ProjectSettings.get_setting("display/window/stretch/scale_mode")), "fractional", "The game fills the window by any scale, not whole numbers only")
	check_eq(str(ProjectSettings.get_setting("display/window/stretch/aspect", "keep")), "keep", "The picture starts at 16:9; WindowFit decides from the window")


func _test_rule() -> void:
	var cover := Window.CONTENT_SCALE_ASPECT_IGNORE
	var keep := Window.CONTENT_SCALE_ASPECT_KEEP
	check_eq(WindowFit.aspect_for(Vector2i(1280, 720), BASE), cover, "A 16:9 window is covered")
	check_eq(WindowFit.aspect_for(Vector2i(3024, 1724), BASE), cover, "A browser window a little taller than 16:9 is covered")
	check_eq(WindowFit.aspect_for(Vector2i(1366, 768), BASE), cover, "A 1366x768 window is covered")
	check_eq(WindowFit.aspect_for(Vector2i(1340, 720), BASE), cover, "Nearly 5 % wider is still covered")
	check_eq(WindowFit.aspect_for(Vector2i(1360, 720), BASE), keep, "More than 5 % wider keeps the proportions")
	check_eq(WindowFit.aspect_for(Vector2i(1440, 900), BASE), keep, "A 16:10 window keeps the proportions")
	check_eq(WindowFit.aspect_for(Vector2i(1366, 650), BASE), keep, "A wide, short window keeps the proportions")
	check_eq(WindowFit.aspect_for(Vector2i(2400, 1080), BASE), keep, "A 20:9 phone keeps the proportions")
	check_eq(WindowFit.aspect_for(Vector2i(0, 0), BASE), keep, "A window with no size is left alone")
	# The shell on a phone or a tablet (PD-069, 2026-12-22): a wider or taller view instead of bars.
	var expand := Window.CONTENT_SCALE_ASPECT_EXPAND
	check_eq(WindowFit.aspect_for(Vector2i(2400, 1080), BASE, true), expand, "A 20:9 phone's shell gets a wider view")
	check_eq(WindowFit.aspect_for(Vector2i(2532, 1170), BASE, true), expand, "A 19.5:9 phone's shell gets a wider view")
	check_eq(WindowFit.aspect_for(Vector2i(1024, 768), BASE, true), expand, "A 4:3 tablet's shell gets a taller view")
	check_eq(WindowFit.aspect_for(Vector2i(2640, 1080), BASE, true), expand, "22:9 is the widest view")
	check_eq(WindowFit.aspect_for(Vector2i(1280, 720), BASE, true), cover, "A 16:9 window is covered as before")
	check_eq(WindowFit.aspect_for(Vector2i(1340, 720), BASE, true), cover, "and so is one within 5 % of it")
	check_eq(WindowFit.aspect_for(Vector2i(3000, 1080), BASE, true), keep, "A window wider than 22:9 keeps the proportions")
	check_eq(WindowFit.aspect_for(Vector2i(1080, 2400), BASE, true), keep, "A phone held upright keeps the proportions")
	check_eq(WindowFit.aspect_for(Vector2i(1000, 1000), BASE, true), keep, "A square window keeps the proportions")
	var wide := Window.new()
	wide.content_scale_size = BASE
	wide.size = Vector2i(780, 360)
	WindowFit.apply(wide)
	check_eq(wide.content_scale_aspect, keep, "apply() without expand keeps a wide window's proportions")
	WindowFit.apply(wide, true)
	check_eq(wide.content_scale_aspect, expand, "apply() with expand gives it the wider view")
	wide.free()
	var page := FileAccess.get_file_as_string("res://web/shell.html")
	check(page.contains("const STRETCH_TOLERANCE = %s;" % str(WindowFit.STRETCH_TOLERANCE)), "The page uses the same tolerance (window.uitersFit)")


func _test_scenes() -> void:
	var size := root.size
	var stretch := root.content_scale_stretch
	var aspect := root.content_scale_aspect
	root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	for scene: String in ["res://scenes/boot/splash.tscn", "res://scenes/ui/title_screen.tscn", "res://scenes/main/game.tscn"]:
		var node := (load(scene) as PackedScene).instantiate()
		if node is TitleScreen:
			(node as TitleScreen).handle_navigation = false
		root.add_child(node)
		for window_size: Vector2i in [Vector2i(1366, 650), Vector2i(1366, 768), Vector2i(3024, 1724)]:
			root.size = window_size
			await ticks(2)
			check_eq(root.content_scale_stretch, Window.CONTENT_SCALE_STRETCH_FRACTIONAL,
					"%s: a %dx%d window is filled by a fraction" % [scene.get_file(), window_size.x, window_size.y])
			check_eq(root.content_scale_aspect, WindowFit.aspect_for(window_size, BASE),
					"%s: a %dx%d window has WindowFit's aspect" % [scene.get_file(), window_size.x, window_size.y])
			var covered := root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_IGNORE
			check_eq(root.get_final_transform().origin == Vector2.ZERO, covered,
					"%s: a %dx%d window has bars only when it keeps the proportions" % [scene.get_file(), window_size.x, window_size.y])
		node.queue_free()
		await ticks(2)
	root.size = size
	root.content_scale_stretch = stretch
	root.content_scale_aspect = aspect
