class_name SceneTreeTest
extends SceneTree
## Shared base for headless GDScript suites (Template Method, PD-005).
## Subclasses override run_tests() (may await) and optionally suite_name(); everything else is fixed:
##   godot --headless --path game --fixed-fps 60 --script res://tests/<suite>_test.gd
## Prints "<SUITE>: N checks, M failures" and exits non-zero on any failure.

## Every suite saves to this throwaway slot, never the player's real one (SaveService.default_path()).
const TEST_SAVE_PATH := "user://test_save_slot.json"

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	SaveService.test_path_override = TEST_SAVE_PATH
	SaveService.new(TEST_SAVE_PATH).delete()
	call_deferred(&"_main")


func _main() -> void:
	await run_tests()
	SaveService.new(TEST_SAVE_PATH).delete()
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


## Records every emission of `sig` (up to three arguments) as an Array of argument arrays.
func record(sig: Signal) -> Array:
	var calls: Array = []
	sig.connect(func(a: Variant = null, b: Variant = null, c: Variant = null) -> void:
		calls.append([a, b, c].slice(0, _arity(sig))))
	return calls


func _arity(sig: Signal) -> int:
	for info in sig.get_object().get_signal_list():
		if info.name == sig.get_name():
			return (info.args as Array).size()
	return 0


## Waits for whole physics + process frames.
func ticks(count: int = 1) -> void:
	for i in count:
		await physics_frame
		await process_frame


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
