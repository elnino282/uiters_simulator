class_name SceneTreeTest
extends SceneTree
## Shared base for headless GDScript suites (Template Method, PD-005).
## Subclasses override run_tests() (may await) and optionally suite_name(); everything else is fixed:
##   godot --headless --path game --fixed-fps 60 --script res://tests/<suite>_test.gd
## Prints "<SUITE>: N checks, M failures" and exits non-zero on any failure.
## An ERROR or SCRIPT ERROR printed while the suite runs is a failure too: a suite that provokes one on purpose declares it
## with expect_error(), and one that comes only on some runs or machines with allow_error().

## A shorter substring would excuse errors it does not name.
const SHORTEST_DECLARATION := 12

var checks: int = 0
var failures: int = 0
var _error_log := PrintedErrors.new()
## The declared errors: substring → must it come.
var _declared: Dictionary[String, bool] = {}


func _initialize() -> void:
	OS.add_logger(_error_log)
	call_deferred(&"_main")


func _main() -> void:
	# The headless window is 64x64 and the game fills its window at any scale (PD-069), so the suites run in a window
	# of the base size: viewport coordinates are then window coordinates, as pointer events built by the suites assume.
	root.size = Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width")),
			int(ProjectSettings.get_setting("display/window/size/viewport_height")))
	await run_tests()
	OS.remove_logger(_error_log)
	_check_errors()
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


## A bug of the game that is recorded in tests/known_bugs.json and not fixed yet: `ok` is what should hold. While it does
## not, the suite prints "KNOWN BUG <id>: …" (the report lists it) and stays green; once it holds the suite FAILS, so that
## the fix turns this into a check() and takes the entry out of the file.
func known_bug(id: String, ok: bool, message: String) -> void:
	checks += 1
	if ok:
		failures += 1
		push_error("FAIL: %s looks fixed (%s): use check() here and remove it from tests/known_bugs.json" % [id, message])
	else:
		print("KNOWN BUG %s: %s" % [id, message])


## Declares an error that the suite provokes on purpose: `substring` is part of its text. It may come any number of times,
## and the suite fails if it never does. A script error cannot be declared: the code after it did not run.
func expect_error(substring: String) -> void:
	_declared[substring] = true


## Declares an error that comes only on some runs or machines, so that nothing can demand it; `reason` says why it is
## harmless or where it is recorded. Prefer expect_error().
func allow_error(substring: String, reason: String) -> void:
	assert(not reason.is_empty())
	_declared.get_or_add(substring, false)


## One check for each error that must come, and a failure for each error nobody declared. A suite without errors gets no
## check from this, so that one that checks nothing still says 0.
func _check_errors() -> void:
	var came := {}
	for text in _error_log.errors:
		var declared := _declared.keys().filter(func(part: String) -> bool: return text.contains(part))
		for part: String in declared:
			came[part] = true
		if declared.is_empty() or _error_log.errors[text]:
			check(false, "Unexpected error: " + text)
	for part in _declared:
		if part.length() < SHORTEST_DECLARATION:
			check(false, "The declared error \"%s\" is too short to name one" % part)
		if _declared[part]:
			check(came.has(part), "The expected error \"%s\" came" % part)


## For the helpers that wait for a condition: `stack` is their get_stack() from before the first await (later it lost its
## callers). Fails the suite when the statement that waited throws the answer away, as the steps after it would then run on
## something that did not happen; one that reads the answer decides for itself. A wrapper that returns it is passed over.
func wait_timed_out(stack: Array) -> void:
	for i in range(1, stack.size()):
		var line := FileAccess.get_file_as_string(stack[i].source).get_slice("\n", int(stack[i].line) - 1).strip_edges()
		if line.begins_with("return "):
			continue
		if line.begins_with("await "):
			var where := stack.slice(i, i + 2).map(func(frame: Dictionary) -> String: return "%s:%d" % [(frame.source as String).get_file(), frame.line])
			check(false, "Timed out: %s (%s)" % [line, ", from ".join(where)])
		return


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


## Collects the errors printed while it is added: text → is it a script error. The loggers are called from any thread.
class PrintedErrors extends Logger:
	var errors: Dictionary[String, bool] = {}
	var _mutex := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
			error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		# check() has counted its own.
		if error_type == ERROR_TYPE_WARNING or code.begins_with("FAIL: "):
			return
		var where := "%s:%d" % [file.get_file(), line]
		for trace in script_backtraces:
			if trace.get_frame_count() > 0:
				where += ", from %s:%d" % [trace.get_frame_file(0).get_file(), trace.get_frame_line(0)]
		_mutex.lock()
		errors["%s (%s)" % [code if rationale.is_empty() else rationale, where]] = error_type == ERROR_TYPE_SCRIPT
		_mutex.unlock()
