extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/pixel_scale_test.gd
## Audit Sprint 2: PixelScale. The game scales by whole numbers whenever the window holds twice the 640x360 base, and
## by a fraction below that, so a browser on a 768p laptop does not show it at 1x in a quarter of the page. On a phone or
## tablet (RESP-01) a whole number is used only when it keeps PixelScale.TOUCH_MIN_INTEGER_FILL of the fit.

const BASE := Vector2i(640, 360)


func run_tests() -> void:
	_test_rule()
	await _test_window()


func _test_rule() -> void:
	check_eq(Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width")), int(ProjectSettings.get_setting("display/window/size/viewport_height"))), BASE, "The base is 640x360")
	var integer := Window.CONTENT_SCALE_STRETCH_INTEGER
	var fractional := Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	var cases := {
		Vector2i(1280, 720): integer, Vector2i(1366, 768): integer, Vector2i(1440, 900): integer,
		Vector2i(1920, 1080): integer, Vector2i(2732, 1300): integer,
		Vector2i(1366, 650): fractional, Vector2i(1279, 720): fractional, Vector2i(1280, 719): fractional,
		Vector2i(1000, 700): fractional, Vector2i(640, 360): fractional,
	}
	for size: Vector2i in cases:
		check_eq(PixelScale.stretch_for(size, BASE), cases[size], "Stretch for a %dx%d window" % [size.x, size.y])
	# RESP-01: on a phone or tablet a whole number must keep 85 % of the fit; the desktop rule does not change.
	check_eq(PixelScale.stretch_for(Vector2i(2436, 990), BASE, true), fractional, "A DPR 3 phone with its address bar (fit 2.75) fills the screen by a fraction")
	check_eq(PixelScale.stretch_for(Vector2i(2436, 1125), BASE, true), integer, "The same phone fullscreen (fit 3.125) keeps 3x")
	check_eq(PixelScale.stretch_for(Vector2i(1280, 720), BASE, false), integer, "A 2x desktop window keeps whole numbers")
	check_eq(PixelScale.stretch_for(Vector2i(2560, 1300), BASE, false), integer, "A desktop window at fit 3.61 keeps whole numbers")
	check_eq(PixelScale.stretch_for(Vector2i(2560, 1300), BASE, true), fractional, "On a touch device fit 3.61 goes fractional")
	check_eq(PixelScale.stretch_for(Vector2i(1366, 650), BASE, true), fractional, "On a touch device under 2x stays fractional")
	check_eq(PixelScale.stretch_for(Vector2i(1280, 720), BASE, true), integer, "On a touch device exactly 2x stays 2x")
	check_eq(PixelScale.stretch_for(Vector2i(1280, 720), BASE), integer, "Called without is_touch it is the desktop rule")


func _test_window() -> void:
	var window := Window.new()
	window.content_scale_size = BASE
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.size = Vector2i(1280, 720)
	root.add_child(window)
	await ticks(1)
	PixelScale.apply(window)
	check_eq(window.content_scale_stretch, Window.CONTENT_SCALE_STRETCH_INTEGER, "A 2x window scales by whole numbers")
	window.size = Vector2i(1366, 650)
	PixelScale.apply(window)
	check_eq(window.content_scale_stretch, Window.CONTENT_SCALE_STRETCH_FRACTIONAL, "Shrunk under 2x it fills the window by a fraction")
	window.size = Vector2i(1920, 1080)
	PixelScale.apply(window)
	check_eq(window.content_scale_stretch, Window.CONTENT_SCALE_STRETCH_INTEGER, "Grown again it is back to whole numbers")
	window.free()
	# The title screen and the shell apply the rule every frame: a resized window sends no signal in viewport mode.
	var size := root.size
	var stretch := root.content_scale_stretch
	for scene: String in ["res://scenes/boot/splash.tscn", "res://scenes/ui/title_screen.tscn", "res://scenes/main/game.tscn"]:
		var node := (load(scene) as PackedScene).instantiate()
		if node is TitleScreen:
			(node as TitleScreen).handle_navigation = false
		root.add_child(node)
		root.size = Vector2i(1366, 650)
		await ticks(2)
		check_eq(root.content_scale_stretch, Window.CONTENT_SCALE_STRETCH_FRACTIONAL, "%s: a window under 2x goes fractional" % scene.get_file())
		root.size = Vector2i(1366, 768)
		await ticks(2)
		check_eq(root.content_scale_stretch, Window.CONTENT_SCALE_STRETCH_INTEGER, "%s: fullscreen on that laptop is 2x again" % scene.get_file())
		node.queue_free()
		await ticks(2)
	root.size = size
	root.content_scale_stretch = stretch
