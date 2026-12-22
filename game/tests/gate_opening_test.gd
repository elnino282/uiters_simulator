extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/gate_opening_test.gd
## PX-44: the first pass through gate A in the shell. The guard's dialogue ends, the leaves slide aside over 0.8 s, the
## camera glides to Sân cờ on whole pixels under the school's name, the music comes in with the name, and the camera
## returns; the player stands still meanwhile, the quest step counts and its card and the map notice show after. A key,
## a click or a tap skips it from 0.3 s on and does nothing else. Later passes and an account whose progress was loaded
## have only the quick barrier. Giảm chuyển động keeps the camera still. A lost connection and a level change in the
## middle give the controls and the camera back.

const TEST_SETTINGS := "user://test_gate_opening_settings.cfg"
const SCHOOL := "Trường Đại học Công nghệ Thông tin"
const VIEW := Vector2(640, 360)

var game: GameShell
var gameplay: GameplayRoot
var opening: GateOpening
var campus: LevelFacade
var barrier: GateBarrier
var camera: PrototypeCamera


func run_tests() -> void:
	await _open_game()
	_test_flag_yard()
	await _test_first_pass()
	await _test_later_pass()
	var progress := gameplay.state.to_progress_json()
	await _open_game()
	await _test_loaded_progress(progress)
	await _open_game()
	await _test_skip_by_key()
	await _open_game()
	await _test_skip_by_click()
	await _open_game()
	await _test_skip_by_tap()
	await _open_game(true)
	await _test_reduced_motion()
	await _open_game()
	await _test_lost_connection()
	await _open_game()
	await _test_level_change()
	check(true, "Ran to the end")
	await _close_game()


func _open_game(reduced: bool = false) -> void:
	if game != null:
		await _close_game()
	LocalSettings.new(TEST_SETTINGS).set_value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, reduced)
	game = (load("res://scenes/main/game.tscn") as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	current_scene = game
	await ticks(3)
	gameplay = game.gameplay
	opening = game.gate_opening
	campus = game.level_host.facade()
	barrier = campus.gate.barrier
	camera = campus.camera as PrototypeCamera


func _close_game() -> void:
	game.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _name_shows() -> bool:
	return (opening.get_node("%NamePlate") as Control).is_visible_in_tree()


func _music_held() -> bool:
	return game.campus_audio._music_held


## Shows the papers with E, and reads what the guard says to its end.
func _pass_gate() -> void:
	campus.player.global_position = campus.gate.global_position + Vector2(0, 14)
	await ticks(6)
	await create_timer(GameplayRoot.REOPEN_DELAY).timeout
	await tap_action(&"interact")
	for i in 40:
		if not gameplay.dialogue_box.visible:
			return
		while gameplay.dialogue_box.is_input_locked():
			await ticks(1)
		var press := InputEventAction.new()
		press.action = &"interact"
		press.pressed = true
		Input.parse_input_event(press)
		await ticks(1)
		press = press.duplicate() as InputEventAction
		press.pressed = false
		Input.parse_input_event(press)


## The scene is over and everything it took is back.
func _check_given_back(what: String) -> void:
	check(not opening.is_playing() and not opening.visible and not _name_shows(), "%s: the scene is over" % what)
	check(camera.target == campus.player, "%s: the camera follows the player again" % what)
	check(not _music_held(), "%s: the music may play" % what)


func _check_exploring(what: String) -> void:
	check(gameplay.modes.is_exploring() and gameplay.player.controls_enabled and gameplay.detector.enabled,
			"%s: the player has the controls" % what)
	check_eq(camera.global_position, campus.player.global_position.round(), "%s: the camera is on the player" % what)
	check_eq(gameplay.state.step_of(&"quest_orientation_day"), 1, "%s: the quest is at the card step" % what)
	check(gameplay.quest_hud.visible and gameplay.quest_hud.view == QuestHud.View.CARD
			and gameplay.quest_hud.text.contains("Vào tòa A nhận thẻ sinh viên"), "%s: its card shows" % what)
	check_eq(gameplay.toast.current(), Toast.MAP_UNLOCKED, "%s: the map notice shows" % what)


func _test_flag_yard() -> void:
	var yard := game.level_host.current.get_node("World/Landscape/SanCo")
	var seen := Rect2(opening.flag_yard - VIEW / 2.0, VIEW)
	var plate_top := opening.flag_yard.y - VIEW.y / 2.0 + VIEW.y - 95.0
	for path: String in ["Flagpole0", "Flagpole2", "Flagpole4", "UITSculpture", "WelcomeSign"]:
		var at := (yard.get_node(path) as Node2D).global_position
		check(seen.grow(-60).has_point(at) and at.y < plate_top, "The camera ends with %s in view, above the name" % path)
	check_eq((opening.get_node("NamePlate/Name") as Label).text, SCHOOL, "The name is the school's")


func _test_first_pass() -> void:
	check(not opening.is_playing(), "Nothing plays before the gate")
	await _pass_gate()
	check(opening.is_playing() and barrier.is_open(), "The guard lets the new student in: the scene starts with the gate")
	check(gameplay.modes.current() == ModeController.Mode.MENU and not campus.player.controls_enabled, "It holds the controls")
	check(not gameplay.quest_hud.visible and not game.key_hints.visible and not game.clock_panel.visible and not gameplay.toast.visible,
			"The HUD makes room")
	var stood := campus.player.global_position
	var leaf := barrier.get_node("ClosedArt/LeafRight") as Sprite2D
	var gate_ticks := 0
	var name_ticks := 0
	var total := 0
	var whole := true
	var moved_before_name := false
	var held_with_name := false
	var highest := INF
	var last_y := camera.global_position.y
	var jump := 0.0
	var leaf_whole := true
	Input.action_press(&"move_up")
	while opening.is_playing() and total < 600:
		total += 1
		if not (barrier.get_node("OpenArt") as Node2D).visible:
			gate_ticks += 1
			leaf_whole = leaf_whole and leaf.position == leaf.position.round() and leaf.region_rect.size == leaf.region_rect.size.round()
			moved_before_name = moved_before_name or (not _name_shows() and camera.global_position.y != stood.round().y)
		if _name_shows():
			name_ticks += 1
			held_with_name = held_with_name or _music_held()
		elif name_ticks == 0:
			held_with_name = held_with_name or not _music_held()
		whole = whole and camera.global_position == camera.global_position.round()
		highest = minf(highest, camera.global_position.y)
		jump = maxf(jump, absf(camera.global_position.y - last_y))
		last_y = camera.global_position.y
		await ticks(1)
	Input.action_release(&"move_up")
	check(absf(gate_ticks / 60.0 - GateOpening.GATE_SECONDS) < 0.1, "The leaves take 0.8 s (%.2f)" % (gate_ticks / 60.0))
	check(leaf_whole, "on whole pixels")
	check(not moved_before_name, "The camera waits for the gate")
	check(absf(name_ticks / 60.0 - GateOpening.GLIDE_SECONDS - GateOpening.STAY_SECONDS) < 0.1, "The name shows while the camera goes up and stays (%.2f s)" % (name_ticks / 60.0))
	check(not held_with_name, "The music is out until the name shows, and in with it")
	check(whole, "The camera keeps whole pixels")
	check_eq(highest, opening.flag_yard.y, "It reaches Sân cờ")
	check(jump < 20.0, "and never jumps (%.0f px a tick at most)" % jump)
	var length := GateOpening.GATE_SECONDS + GateOpening.GLIDE_SECONDS + GateOpening.STAY_SECONDS + GateOpening.BACK_SECONDS
	check(absf(total / 60.0 - length) < 0.15, "The scene lasts %.1f s (%.2f)" % [length, total / 60.0])
	check_eq(campus.player.global_position, stood, "The player stood still with a move key held")
	_check_given_back("Watched")
	_check_exploring("Watched")
	check(gameplay.state.has_flag(&"map_unlocked") and not campus.campus_map.locked, "The step unlocked the map")


func _test_later_pass() -> void:
	barrier.close()
	await ticks(2)
	check((barrier.get_node("ClosedArt/LeafLeft") as Sprite2D).region_rect == Rect2(0, 0, 96, 21), "Closed again: whole leaves")
	await _pass_gate()
	check(barrier.is_open() and not opening.is_playing() and gameplay.modes.is_exploring(), "The letter again: the gate opens, nothing plays")
	await ticks(ceili(GateBarrier.QUICK_SECONDS * 60.0) + 2)
	check((barrier.get_node("OpenArt") as Node2D).visible, "The leaves fold quickly")
	barrier.close()
	await ticks(2)
	gameplay.state.has_student_card = true
	await _pass_gate()
	check(barrier.is_open() and not opening.is_playing() and gameplay.player.controls_enabled, "The student card: the same")


## Logging in again: the server's progress has the gate step, so the gate only opens.
func _test_loaded_progress(progress: String) -> void:
	gameplay.load_progress(progress)
	check(gameplay.state.has_flag(&"map_unlocked"), "The loaded progress has the map")
	await ticks(3)
	check(not opening.is_playing(), "Loading it plays nothing")
	await _pass_gate()
	await ticks(3)
	check(barrier.is_open() and not opening.is_playing() and gameplay.modes.is_exploring(), "Nor does the gate after it")


func _press_key(keycode: Key, pressed: bool = true) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	Input.parse_input_event(event)
	await ticks(1)


func _wait_until_skippable() -> void:
	await ticks(ceili(GateOpening.SKIP_AFTER * 60.0))


func _test_skip_by_key() -> void:
	await _pass_gate()
	await _press_key(KEY_ESCAPE)
	await _press_key(KEY_ESCAPE, false)
	check(opening.is_playing() and not game.game_menu.visible, "A key in the first 0.3 s does nothing")
	await _wait_until_skippable()
	await _press_key(KEY_ESCAPE)
	await _press_key(KEY_ESCAPE, false)
	_check_given_back("Key")
	_check_exploring("Key")
	check(not game.game_menu.visible, "Key: Esc only skipped, no menu opened")


func _test_skip_by_click() -> void:
	await ticks(2)
	var menu_button := game.key_hints.get_global_rect()
	await _pass_gate()
	await ticks(150)
	check(camera.global_position.y < campus.player.global_position.y - 200.0, "Click: the camera is far up the road")
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = Vector2(menu_button.end.x - 12.0, menu_button.get_center().y)
		click.global_position = click.position
		Input.parse_input_event(click)
		await ticks(2)
	_check_given_back("Click")
	_check_exploring("Click")
	check(not game.game_menu.visible, "Click: the button under it was not pressed")


## A tap comes with the click the engine makes of it: neither reaches the quest card under the finger.
func _test_skip_by_tap() -> void:
	await _pass_gate()
	await _wait_until_skippable()
	var emulate_mouse := Input.emulate_mouse_from_touch
	Input.emulate_mouse_from_touch = true
	for pressed: bool in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.pressed = pressed
		tap.position = Vector2(60, 24)
		Input.parse_input_event(tap)
		await ticks(2)
	Input.emulate_mouse_from_touch = emulate_mouse
	TouchSettings.reset_session_touch()
	_check_given_back("Tap")
	_check_exploring("Tap")


func _test_reduced_motion() -> void:
	await _pass_gate()
	check(opening.is_playing(), "Less motion: the scene plays")
	var still := true
	var solid := true
	var name_ticks := 0
	var total := 0
	while opening.is_playing() and total < 600:
		total += 1
		still = still and camera.global_position == campus.player.global_position.round() and camera.target == campus.player
		if _name_shows():
			name_ticks += 1
			solid = solid and opening.modulate.a == 1.0 and (opening.get_node("%NamePlate") as Control).modulate.a == 1.0
		await ticks(1)
	check(still, "Less motion: the camera does not move")
	check(solid and absf(name_ticks / 60.0 - GateOpening.GLIDE_SECONDS) < 0.1, "Less motion: the name appears and goes, without fading (%.2f s)" % (name_ticks / 60.0))
	_check_given_back("Less motion")
	_check_exploring("Less motion")


func _test_lost_connection() -> void:
	await _pass_gate()
	await ticks(150)
	check(opening.is_playing() and camera.target != campus.player, "Lost: the camera is away")
	game.net.disconnected.emit()
	game.net.connection_lost.emit()
	await ticks(1)
	_check_given_back("Lost")
	check(game.connection_screen.visible and gameplay.modes.current() == ModeController.Mode.MENU, "Lost: the connection screen holds the controls")
	game.connection_screen.offline_requested.emit()
	await ticks(2)
	check(gameplay.modes.is_exploring() and gameplay.player.controls_enabled, "Lost: Xem thử trường gives them to the player")
	check_eq(camera.global_position, campus.player.global_position.round(), "Lost: with the camera on the player")


func _test_level_change() -> void:
	await _pass_gate()
	await ticks(150)
	check(opening.is_playing(), "Door: the scene plays")
	game.level_host.enter(&"level_toa_a", &"entrance")
	await ticks(2)
	_check_given_back("Door")
	check(gameplay.modes.is_exploring() and gameplay.player.controls_enabled and gameplay.player != campus.player, "Door: the player inside has the controls")
	check(game.level_host.facade().camera.is_current(), "Door: with the level's own camera")
	game.level_host.enter(&"level_campus", &"toa_a_door")
	await ticks(2)
	check(not opening.is_playing() and gameplay.player.controls_enabled, "Door: back on the campus nothing plays")
	check_eq(camera.global_position, campus.player.global_position.round(), "Door: and the camera follows the player")
