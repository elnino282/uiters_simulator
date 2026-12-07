extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/versus_touch_test.gd
## PD-068 Pha 2: VersusTouchHud on VersusScreen (visibility by TouchSettings, paused, spectator, tutorial DEMO/PLAY),
## driving LocalInput Intents (move, down, jump, throw, steal, dash, super), super highlight, pause button,
## and VersusTutorial SkipDemo button.

const VERSUS_SCENE := "res://scenes/minigames/basketball/versus.tscn"
const TUTORIAL_SCENE := "res://scenes/minigames/basketball/versus_tutorial.tscn"
const TEST_SETTINGS := "user://test_versus_touch_settings.cfg"


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	TouchSettings.reset_session_touch()
	await _test_versus_touch_hud()
	await _test_tutorial_touch()
	await _test_interrupted()
	await _test_taps_in_slow_motion()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _test_versus_touch_hud() -> void:
	var local := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(local, TouchSettings.Mode.OFF)
	var screen := (load(VERSUS_SCENE) as PackedScene).instantiate() as VersusScreen
	screen.settings = local
	root.add_child(screen)
	screen.start(&"npc_1v1", &"normal", 1)
	await ticks(2)
	var touch_hud := screen.get_node("%TouchHud") as VersusTouchHud
	check(not touch_hud.visible, "VersusTouchHud stays hidden when touch mode is OFF")
	check((screen.get_node("%Hints") as Control).visible, "PC hints stay visible when touch mode is OFF")

	TouchSettings.set_mode(local, TouchSettings.Mode.ON)
	screen._refresh_touch_hud()
	await ticks(1)
	check(touch_hud.visible, "VersusTouchHud shows when touch mode is ON")
	check(not (screen.get_node("%Hints") as Control).visible, "PC hints hide when touch mode is ON")
	check(not (screen.hud.get_node("PauseHint") as Control).visible, "PC pause hint hides when touch mode is ON")

	# Touching ThrowBtn drives bb_throw into LocalInput.
	var throw_btn := touch_hud.get_node("%ThrowBtn") as TouchActionButton
	var center := throw_btn.get_global_rect().get_center()
	var touch_down := InputEventScreenTouch.new()
	touch_down.index = 0
	touch_down.pressed = true
	touch_down.position = center
	Input.parse_input_event(touch_down)
	await ticks(1)
	check(throw_btn.is_pressed(), "ThrowBtn presses on touch")
	check(screen.player_input().intent(screen.sim).has(Intent.THROW), "ThrowBtn produces Intent.THROW")
	var touch_up := InputEventScreenTouch.new()
	touch_up.index = 0
	touch_up.pressed = false
	touch_up.position = center
	Input.parse_input_event(touch_up)
	await ticks(1)
	check(not throw_btn.is_pressed(), "ThrowBtn releases on touch up")

	# Super button highlights when energy is full.
	var super_btn := touch_hud.get_node("%SuperBtn") as TouchActionButton
	check(not super_btn.accent, "SuperBtn starts unlit")
	screen.sim.athletes[0].energy = screen.sim.params.energy_max
	screen._refresh_touch_hud()
	check(super_btn.accent, "SuperBtn highlights when super energy is full")

	# Cách chơi from the pause shows the touch controls too (it showed the keys, 2026-12-02).
	screen._open_how_to()
	await ticks(1)
	check((screen._how_to.get_node("%AndroidColumns") as Control).visible and not (screen._how_to.get_node("Panel/Rows/Columns") as Control).visible, "Basketball Cách chơi from the pause shows the touch controls")
	screen._close_how_to()
	await ticks(1)
	# Pause hides TouchHud and releases inputs; spectator (my_seat = -1) hides TouchHud.
	screen.pause()
	await ticks(1)
	check(not touch_hud.visible, "VersusTouchHud hides when match is paused")
	screen.resume()
	await ticks(1)
	check(touch_hud.visible, "VersusTouchHud returns on resume")
	screen.my_seat = -1
	screen._refresh_touch_hud()
	check(not touch_hud.visible, "VersusTouchHud hides for spectators")

	screen.queue_free()
	await ticks(1)


func _test_tutorial_touch() -> void:
	var local := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(local, TouchSettings.Mode.ON)
	var tut := (load(TUTORIAL_SCENE) as PackedScene).instantiate() as VersusTutorial
	root.add_child(tut)
	tut.screen.settings = local
	tut.start(0, 1)
	await ticks(2)
	var touch_hud := tut.screen.get_node("%TouchHud") as VersusTouchHud
	var skip_btn := tut.get_node("%SkipDemo") as Button
	check(tut.phase == VersusTutorial.Phase.DEMO, "Tutorial starts in DEMO")
	check(skip_btn.visible, "SkipDemo button is visible during DEMO")
	check(not touch_hud.visible, "VersusTouchHud stays hidden during DEMO")
	skip_btn.pressed.emit()
	await ticks(2)
	check(tut.phase == VersusTutorial.Phase.PLAY, "SkipDemo moves tutorial to PLAY")
	check(not skip_btn.visible, "SkipDemo hides during PLAY")
	check(touch_hud.visible, "VersusTouchHud shows during PLAY")
	tut.queue_free()
	await ticks(1)


## A match with the player's athlete (seat 0) holding the ball, J held for `ticks_held`.
func _shooting(local: LocalSettings, ticks_held: int) -> VersusScreen:
	var screen := (load(VERSUS_SCENE) as PackedScene).instantiate() as VersusScreen
	screen.settings = local
	root.add_child(screen)
	screen.start(&"npc_1v1", &"easy", 1)
	screen.inputs = [screen.player_input()]
	screen.sim.stage_drill(PackedFloat32Array([400.0, 60.0]), 0, PackedFloat32Array([0.0, 0.0]))
	await ticks(1)
	Input.action_press(&"bb_throw")
	await ticks(ticks_held)
	return screen


## The keys are taken away in the middle of a shot (13): nothing is let go, and only a new press shoots.
func _test_interrupted() -> void:
	var local := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(local, TouchSettings.Mode.OFF)
	for how: StringName in [&"focus", &"pause", &"touch"]:
		var screen := await _shooting(local, 8)
		var shots := record(screen.sim.event)
		check_eq(screen.sim.athletes[0].action, AthleteState.Action.JUMP_SHOT, "%s: (the shot is on its way up)" % how)
		match how:
			&"focus":
				screen.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
				Input.action_release(&"bb_throw")  # what the engine does when the window loses the focus
				check(screen.paused, "Leaving the window pauses a match against the computer")
				await ticks(3)
				screen.resume()
			&"pause":
				screen.pause()
				await ticks(3)
				Input.action_release(&"bb_throw")
				await ticks(2)
				screen.resume()
			&"touch":
				(screen.get_node("%TouchHud") as VersusTouchHud).interrupted.emit()
				Input.action_release(&"bb_throw")
		await ticks(60)
		check(screen.sim.holder == 0 and not shots.any(func(row: Array) -> bool: return row[1] == &"shot"), "%s: no shot goes off, the ball stays in the hands" % how)
		Input.action_press(&"bb_throw")
		await ticks(12)
		Input.action_release(&"bb_throw")
		await ticks(30)
		check_eq(shots.filter(func(row: Array) -> bool: return row[1] == &"shot").size(), 1, "%s: a new press shoots once" % how)
		screen.queue_free()
		await ticks(2)
	# A key held all the way through must be pressed again.
	var kept := await _shooting(local, 8)
	var seen := record(kept.sim.event)
	kept.pause()
	await ticks(3)
	kept.resume()
	await ticks(60)
	check(kept.sim.holder == 0 and seen.filter(func(row: Array) -> bool: return row[1] == &"shot").is_empty(), "J held through the pause shoots nothing by itself")
	Input.action_release(&"bb_throw")
	await ticks(60)
	check(seen.filter(func(row: Array) -> bool: return row[1] == &"shot").is_empty(), "nor when it is let go")
	kept.queue_free()
	await ticks(2)


## A key tapped between two steps of the slow motion still counts (20).
func _test_taps_in_slow_motion() -> void:
	var keys := LocalInput.new()
	keys.intent(null)
	Input.action_press(&"bb_jump")
	keys.latch()
	Input.action_release(&"bb_jump")
	keys.latch()
	check(keys.intent(null).has(Intent.JUMP), "A tap between two steps is not lost")
	check(not keys.intent(null).has(Intent.JUMP), "and counts once")
	await ticks(1)
