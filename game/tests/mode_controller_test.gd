extends SceneTreeTest
## godot --headless --path game --script res://tests/mode_controller_test.gd
## ModeController (PD-033): one mode at a time, entered only from EXPLORE, released only by its owner.


func run_tests() -> void:
	var modes := ModeController.new()
	var changes := record(modes.mode_changed)
	check(modes.is_exploring() and modes.current() == ModeController.Mode.EXPLORE, "Starts exploring")
	check(modes.request(ModeController.Mode.DIALOGUE), "EXPLORE -> DIALOGUE")
	check(modes.request(ModeController.Mode.DIALOGUE), "Asking for the current mode again is fine")
	check_eq(changes, [[ModeController.Mode.DIALOGUE]], "One change for one entry")
	check(not modes.request(ModeController.Mode.MAP), "The map cannot open over a dialogue")
	check(not modes.request(ModeController.Mode.EXPLORE), "EXPLORE is reached by release, not request")
	modes.release(ModeController.Mode.MAP)
	check_eq(modes.current(), ModeController.Mode.DIALOGUE, "A stale release from another overlay is ignored")
	modes.release(ModeController.Mode.DIALOGUE)
	check(modes.is_exploring(), "Releasing the current mode returns to EXPLORE")
	modes.release(ModeController.Mode.DIALOGUE)
	check_eq(changes.size(), 2, "Releasing twice changes nothing")
	check(modes.request(ModeController.Mode.MAP), "EXPLORE -> MAP")
	check(not modes.request(ModeController.Mode.MENU), "No menu over the map")
	modes.release(ModeController.Mode.MAP)
	check(modes.request(ModeController.Mode.MENU) and modes.current() == ModeController.Mode.MENU, "EXPLORE -> MENU")
	check_eq(changes.back(), [ModeController.Mode.MENU], "mode_changed reports the new mode")
	check(not modes.request(ModeController.Mode.MINIGAME), "No minigame over a menu")
	modes.release(ModeController.Mode.MENU)
	check(modes.request(ModeController.Mode.MINIGAME) and not modes.is_exploring(), "EXPLORE -> MINIGAME (PD-044)")
	check(not modes.request(ModeController.Mode.DIALOGUE), "No dialogue over a minigame")
	modes.release(ModeController.Mode.MINIGAME)
	check(modes.is_exploring(), "Leaving the minigame returns to EXPLORE")
