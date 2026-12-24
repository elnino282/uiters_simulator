class_name SceneTreeTest
extends SceneTree
## Shared base for headless GDScript suites (Template Method, PD-005).
## Subclasses override run_tests() (may await) and optionally suite_name(); everything else is fixed:
##   godot --headless --path game --fixed-fps 60 --script res://tests/<suite>_test.gd
## Prints "<SUITE>: N checks, M failures" and exits non-zero on any failure.

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	call_deferred(&"_main")


func _main() -> void:
	# The headless window is 64x64 and the game fills its window at any scale (PD-069), so the suites run in a window
	# of the base size: viewport coordinates are then window coordinates, as pointer events built by the suites assume.
	root.size = Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width")),
			int(ProjectSettings.get_setting("display/window/size/viewport_height")))
	await run_tests()
	print("%s: %d checks, %d failures" % [suite_name(), checks, failures])
	quit(0 if failures == 0 else 1)


## Override: the test body.
func run_tests() -> void:
	pass


## Override for a custom summary label.
func suite_name() -> String:
	return (get_script() as Script).resource_path.get_file().get_basename().to_upper()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	check(actual == expected, "%s (expected %s, got %s)" % [message, expected, actual])


## Records every emission of `sig` (up to four arguments) as an Array of argument arrays.
func record(sig: Signal) -> Array:
	var calls: Array = []
	sig.connect(func(a: Variant = null, b: Variant = null, c: Variant = null, d: Variant = null, e: Variant = null) -> void:
		calls.append([a, b, c, d, e].slice(0, _arity(sig))))
	return calls


func _arity(sig: Signal) -> int:
	for info in sig.get_object().get_signal_list():
		if info.name == sig.get_name():
			return (info.args as Array).size()
	return 0


## Width of `text` in the project theme's font at the body size; `bold` is the button font. Copy limits are
## measured widths, not character counts: Be Vietnam Pro is proportional (PD-072).
func text_width(text: String, bold: bool = false) -> float:
	var theme := ThemeDB.get_project_theme()
	var font := theme.get_font(&"font", &"Button") if bold else theme.default_font
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, theme.default_font_size).x


## Waits for whole physics + process frames.
func ticks(count: int = 1) -> void:
	for i in count:
		await physics_frame
		await process_frame


## Waits until the curtain of a door is open again (PD-091) and the new level ran two frames.
func through_door(transition: SceneTransition) -> void:
	await ticks(1)
	for i in 120:
		if not transition.is_playing():
			break
		await ticks(1)
	await ticks(2)


## Presses and releases an InputMap action through the real input pipeline.
func tap_action(action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	await ticks(1)
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event(release)
	await ticks(1)


## The Control scene at `path` in a 640x360 cell of the window, two frames later.
func mount_control(path: String) -> Control:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var scene := (load(path) as PackedScene).instantiate() as Control
	cell.add_child(scene)
	await ticks(2)
	return scene


## A left click of the mouse at `pos` of the window, press and release.
func tap_gui(pos: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pos
	down.global_position = pos
	root.push_input(down, true)
	await ticks(1)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	up.global_position = pos
	root.push_input(up, true)
	await ticks(1)
