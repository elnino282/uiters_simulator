extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/photo_view_test.gd
## PR 1.4: the photo mode view on its own (keys, shutter, result line, flash, layout) and the camera zoom lock.

const SAFE := Rect2(8, 8, 624, 344)

var ui: Control


func run_tests() -> void:
	ui = Control.new()
	ui.size = Vector2(640, 360)
	root.add_child(ui)
	await _test_view()
	await _test_layout()
	_test_zoom_lock()
	ui.free()


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await ticks(1)


func _view() -> PhotoView:
	var view := (load("res://scenes/ui/photo_view.tscn") as PackedScene).instantiate() as PhotoView
	ui.add_child(view)
	return view


func _test_view() -> void:
	var view := _view()
	await ticks(2)
	var shots := record(view.shutter_pressed)
	var result := view.get_node("%Result") as Label
	check(not view.visible, "Starts hidden")
	await _key(KEY_E)
	check(shots.is_empty(), "E does nothing while closed")
	await _key(KEY_C)
	check(view.visible and not result.visible, "C opens it with no result line")
	await _key(KEY_E)
	check_eq(shots.size(), 1, "E presses the shutter")
	view.show_result(PhotoView.NOTHING)
	check(result.visible and result.text == PhotoView.NOTHING, "A failed shot says why")
	check(view.visible, "and the view stays open")
	await _key(KEY_ESCAPE)
	check(not view.visible, "Esc closes it")
	await _key(KEY_C)
	check(not result.visible, "Reopening clears the last result")
	await _key(KEY_C)
	check(not view.visible, "C closes it")
	await _key(KEY_C)
	view.finish_shot()
	check(view.is_flashing() and view.visible, "A valid shot flashes")
	await _key(KEY_E)
	check_eq(shots.size(), 1, "No second shot during the flash")
	await ticks(12)
	check(not view.visible and not view.is_flashing(), "The view closes after the flash")
	check_eq((view.get_node("%Flash") as ColorRect).color.to_html(false), "eee5cf", "The flash is the paper colour")
	check_eq((view.get_node("%Flash") as ColorRect).color.a, 1.0, "No alpha")
	view.free()


func _test_layout() -> void:
	var view := _view()
	await ticks(2)
	view.open()
	view.show_result(PhotoView.TOO_FAR % "Lối vào Tòa E")
	await ticks(2)
	var panel := view.get_node("Panel") as Control
	var rect := panel.get_global_rect()
	check(SAFE.encloses(rect), "The hint panel stays inside the safe margin (%s)" % rect)
	check_eq(rect.position, rect.position.round(), "On whole pixels")
	check_eq(rect.end.y, 352.0, "Pinned to the bottom margin")
	check(SAFE.encloses(PhotoView.FRAME), "The viewfinder stays inside the safe margin")
	check(PhotoView.FRAME.has_point(Vector2(320, 180)), "The viewfinder is round the screen centre (the player)")
	check(PhotoView.FRAME.end.y <= rect.position.y, "The hint panel does not cover the viewfinder")
	for label: Label in [view.get_node("%Result"), view.get_node("%Hint")]:
		var font := label.get_theme_font(&"font")
		var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x
		check(width <= label.size.x, "Text fits: " + label.text)
		for c in label.text:
			check(font.has_char(c.unicode_at(0)), "The font has '%s'" % c)
	view.free()


func _test_zoom_lock() -> void:
	var camera := PrototypeCamera.new()
	ui.add_child(camera)
	camera.set_zoom_level(2.0)
	camera.zoom_locked = true
	check_eq(camera.zoom, Vector2.ONE, "Locking returns the zoom to 1:1")
	var plus := InputEventKey.new()
	plus.physical_keycode = KEY_EQUAL
	plus.pressed = true
	camera._unhandled_input(plus)
	check_eq(camera.zoom, Vector2.ONE, "Zoom keys are ignored while locked")
	camera.zoom_locked = false
	camera._unhandled_input(plus)
	check(camera.zoom.x > 1.0, "Unlocked, the debug zoom works")
	camera.free()
