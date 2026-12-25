extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/pool_touch_test.gd
## Touch on the pool match screen (PD-102, PD-068): no key plays (only the two touch turns are actions, with no key);
## the controls page for a mouse names no key; the controls page for a
## touch screen; the touch buttons show only in touch mode, are big enough and cover nothing; a finger aims, moves
## the cue ball and pulls the power bar; a second finger does not take a held control; a touch the system cancels
## (and the browser's touchcancel) plays no shot; the two turn buttons; nothing stays held after a pause; the safe
## area; and the mouse screen when touch is off.

const MATCH_SCENE := "res://scenes/minigames/pool/pool_match.tscn"
const HOW_TO_SCENE := "res://scenes/minigames/pool/pool_how_to.tscn"
const TOUCH_HUD_SCENE := "res://scenes/minigames/pool/pool_touch_hud.tscn"
const TEST_SETTINGS := "user://test_pool_touch_settings.cfg"
const ACTIONS: Array[StringName] = [&"pl_nudge_left", &"pl_nudge_right"]
const MIN_TOUCH := 44.0

var screen: PoolScreen


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	TouchSettings.reset_session_touch()
	_test_input_map()
	await _test_how_to()
	await _test_layout()
	await _test_fingers()
	await _test_cancelled_touch()
	await _test_turn_buttons_and_pause()
	await _test_safe_area()
	TouchSettings.reset_session_touch()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	check(true, "Ran to the end")


func _window(point: Vector2) -> Vector2:
	return root.get_final_transform() * point


func _touch(point: Vector2, pressed: bool, index: int = 0, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.canceled = canceled
	event.position = _window(point)
	Input.parse_input_event(event)
	await ticks(1)


func _drag(point: Vector2, index: int = 0) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = _window(point)
	Input.parse_input_event(event)
	await ticks(1)


func _on_screen(table_point: Vector2) -> Vector2:
	return screen.table_view.get_global_transform() * table_point


func _cue() -> Vector2:
	return screen.game.sim.pos[PoolSim.CUE]


func _test_input_map() -> void:
	var found: Array[String] = []
	for action in InputMap.get_actions():
		if String(action).begins_with("pl_"):
			found.append(String(action))
	found.sort()
	check_eq(found, ["pl_nudge_left", "pl_nudge_right"], "The only pool actions are the two touch turns: no key plays")
	check(InputMap.action_get_events(&"pl_nudge_left").is_empty() and InputMap.action_get_events(&"pl_nudge_right").is_empty(),
			"The two turn buttons have no key")


func _test_how_to() -> void:
	var page := (load(HOW_TO_SCENE) as PackedScene).instantiate() as VersusHowTo
	root.add_child(page)
	page.set_touch_enabled(true)
	await ticks(2)
	check(page.android_enabled, "The pool controls page has touch controls")
	check_eq(page.layout_kind, VersusHowTo.LayoutKind.POOL, "It draws the pool layout")
	check((page.get_node("%AndroidColumns") as Control).visible and not (page.get_node("Panel/Rows/Columns") as Control).visible,
			"A touch screen sees the touch rows, not the keys")
	check(page.get_node("%AndroidColumns").get_node_or_null("DiagramWrap/MiniLayout") != null, "The small diagram is there")
	for row: String in ["Left/Move", "Left/Down", "Left/Pause", "Right/ThrowJump", "Right/StealDash", "Right/Super"]:
		var label := page.get_node("%AndroidColumns").get_node(row) as Label
		check(label.visible and not label.text.contains("←") and not label.text.contains("→"),
				"Touch row %s is written without glyphs the font lacks" % row)
	check((page.get_node("%AndroidColumns/Right/ThrowJump") as Label).text.contains("Thanh lực"), "The power bar is explained")
	page.set_touch_enabled(false)
	await ticks(1)
	check((page.get_node("Panel/Rows/Columns") as Control).visible and not (page.get_node("%AndroidColumns") as Control).visible,
			"With touch off the mouse rows show")
	var words := ""
	for row: String in ["Left/Run", "Left/Jump", "Left/Shoot", "Right/Steal", "Right/Dash", "Right/Super"]:
		check(not (page.get_node("Panel/Rows/Columns/%s/Row/Keys" % row) as Control).visible, "Mouse row %s shows no keycap" % row)
		words += (page.get_node("Panel/Rows/Columns/%s/Row/Name" % row) as Label).text + "\n"
	check(words.contains("Lăn chuột") and words.contains("Thanh lực") and words.contains("chấm đỏ") and words.contains("bi trắng"),
			"The mouse rows explain the wheel, the power bar, the spin and the cue ball in hand")
	check(not words.contains("W A S D") and not words.contains("Space") and not words.contains("Shift"), "and name no playing key")
	page.queue_free()
	await ticks(1)


func _test_layout() -> void:
	var local := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(local, TouchSettings.Mode.OFF)
	screen = (load(MATCH_SCENE) as PackedScene).instantiate() as PoolScreen
	screen.settings = local
	screen.settings_path = TEST_SETTINGS
	root.add_child(screen)
	screen.begin(&"easy", 5)
	await ticks(2)
	var hud := screen.get_node("%TouchHud") as PoolTouchHud
	var pause := screen.get_node("%Pause") as Control
	check(pause.position.x > 560 and pause.position.y < 40, "Desktop pause follows the top strip")
	check(not hud.visible and pause.visible, "With touch off: no touch buttons, the Dừng button shows")
	check(screen.hud.status().contains("kéo bi trắng") and not screen.hud.status().contains("W A S D"), "The hint names no key")
	TouchSettings.set_mode(local, TouchSettings.Mode.ON)
	screen.set_touch_enabled(true)
	await ticks(2)
	check(hud.visible and not pause.visible, "With touch on: the touch buttons show, the Dừng button hides")
	check(not screen.hud.status().contains("W A S D"), "The hints name no key")
	var frame := screen.table_view.frame_rect()
	var view := Rect2(Vector2.ZERO, Vector2(640.0, 360.0))
	var controls: Array[Control] = [hud.get_node("%TurnLeftBtn"), hud.get_node("%TurnRightBtn"), hud.get_node("%PauseBtn"),
			screen.power_bar, screen.spin_picker]
	for control in controls:
		var rect := control.get_global_rect()
		check(rect.size.x >= MIN_TOUCH and rect.size.y >= MIN_TOUCH, "%s is at least 44 px each way" % control.name)
		check(view.encloses(rect), "%s is on the screen" % control.name)
		check(not rect.intersects(frame), "%s covers nothing of the table" % control.name)
	for one in controls.size():
		for other in range(one + 1, controls.size()):
			check(not controls[one].get_global_rect().intersects(controls[other].get_global_rect()),
					"%s and %s do not overlap" % [controls[one].name, controls[other].name])
	check(not (hud.get_node("%PauseBtn") as Control).get_global_rect().intersects((screen.get_node("%Status") as Control).get_global_rect()),
			"The pause button is clear of the status line")


func _test_fingers() -> void:
	var table := screen.game.table
	# The cue ball in hand: a finger near it picks it up, from farther than a mouse would.
	var cue := _cue()
	await _touch(_on_screen(cue + Vector2(16.0, 0.0)), true)
	await _drag(_on_screen(Vector2(70.0, 80.0)))
	check(_cue().distance_to(Vector2(70.0, 80.0)) < 1.0, "A finger beside the cue ball picks it up and moves it")
	await _touch(_on_screen(Vector2(70.0, 80.0)), false)
	cue = _cue()
	# A tap aims, a drag turns the cue.
	var target := cue + Vector2(150.0, 0.0)
	await _touch(_on_screen(target), true)
	await _touch(_on_screen(target), false)
	check(absf(angle_difference(screen.aim, 0.0)) < 0.01, "A tap points the cue")
	await _touch(_on_screen(target), true)
	await _drag(_on_screen(cue + Vector2(150.0, 0.0).rotated(0.06)))
	await _drag(_on_screen(cue + Vector2(150.0, 0.0).rotated(0.12)))
	check(absf(angle_difference(screen.aim, 0.12)) < 0.03, "A drag turns it")
	# While that finger holds the table, a second one pulls the power bar.
	var bar := screen.power_bar.get_global_rect()
	var top := Vector2(bar.get_center().x, bar.position.y + 20.0)
	await _touch(top, true, 1)
	await _drag(top + Vector2(0.0, 100.0), 1)
	check(screen.power_bar.is_held() and screen.power_bar.shown > 0.3, "A second finger pulls the bar while the first aims")
	var aim := screen.aim
	await _drag(_on_screen(cue + Vector2(150.0, 0.0).rotated(0.2)), 0)
	check(screen.aim > aim, "and the first still turns the cue")
	# A third finger on the bar changes nothing of the pull.
	var shown := screen.power_bar.shown
	await _touch(top, true, 2)
	await _drag(top + Vector2(0.0, 10.0), 2)
	check_eq(screen.power_bar.shown, shown, "Another finger on a held bar does not take it")
	await _touch(top + Vector2(0.0, 10.0), false, 2)
	check_eq(screen.game.shot_no, 0, "and its release plays no shot")
	screen.aim = (table.foot_spot() - _cue()).angle()
	await _touch(top + Vector2(0.0, 100.0), false, 1)
	await ticks(PoolScreen.STROKE_TICKS + 1)
	check_eq(screen.game.shot_no, 1, "Letting the bar go plays the shot")
	await _touch(_on_screen(cue + Vector2(150.0, 0.0)), false, 0)
	check(TouchSettings.is_enabled(LocalSettings.new("user://no_such_pool_settings.cfg")), "A touch on the screen turns touch mode on (Auto)")
	for i in 2400:
		if screen.game.phase != PoolMatch.Phase.MOVING and screen.game.phase != PoolMatch.Phase.SETTLE:
			break
		await ticks(1)


## Gives the player a plain turn at the head of the table, whatever the break left.
func _stage_turn() -> void:
	var game := screen.game
	game.turn = 0
	game.phase = PoolMatch.Phase.AIM
	game.in_hand = false
	game.breaking = false
	game.sim.halt()
	game.sim.potted[PoolSim.CUE] = 0
	game.sim.place(PoolSim.CUE, game.sim.free_spot(PoolSim.CUE, Vector2(60.0, 116.0)))
	screen.set(&"_pending", null)
	await ticks(2)


func _test_cancelled_touch() -> void:
	await _stage_turn()
	check(screen.my_turn(), "The player has a turn")
	var shots := screen.game.shot_no
	var bar := screen.power_bar.get_global_rect()
	var top := Vector2(bar.get_center().x, bar.position.y + 20.0)
	await _touch(top, true)
	await _drag(top + Vector2(0.0, 120.0))
	check(screen.power_bar.shown > 0.4, "The bar is pulled")
	await _touch(top + Vector2(0.0, 120.0), false, 0, true)
	await ticks(PoolScreen.STROKE_TICKS + 1)
	check_eq(screen.game.shot_no, shots, "A touch the system cancels plays no shot")
	check(not screen.power_bar.is_held() and screen.power_bar.shown == 0.0, "and the bar is let go")
	# The Web build hears the browser's touchcancel before Godot reports a plain release.
	await _touch(top, true, 3)
	await _drag(top + Vector2(0.0, 120.0), 3)
	TouchInput.cancel_touch(9)
	await ticks(1)
	check(screen.power_bar.is_held(), "The browser cancelling another finger keeps the bar held")
	TouchInput.cancel_touch(3)
	await ticks(1)
	check(not screen.power_bar.is_held(), "The browser cancelling the holding finger lets the bar go")
	await _touch(top + Vector2(0.0, 120.0), false, 3)
	await ticks(PoolScreen.STROKE_TICKS + 1)
	check_eq(screen.game.shot_no, shots, "A touch the browser took away plays no shot either")
	# The aim: a cancelled finger leaves the cue where it was and frees the table for the next one.
	var cue := _cue()
	var aim := screen.aim
	await _touch(_on_screen(cue + Vector2(0.0, 100.0)), true)
	await _touch(_on_screen(cue + Vector2(0.0, 100.0)), false, 0, true)
	check_eq(screen.aim, aim, "A cancelled tap does not point the cue")
	await _touch(_on_screen(cue + Vector2(0.0, 100.0)), true)
	await _touch(_on_screen(cue + Vector2(0.0, 100.0)), false)
	check(absf(angle_difference(screen.aim, PI * 0.5)) < 0.01, "The next tap does")


func _press(button: TouchActionButton, pressed: bool, index: int = 5) -> void:
	await _touch(button.get_global_rect().get_center(), pressed, index)


func _test_turn_buttons_and_pause() -> void:
	var hud := screen.get_node("%TouchHud") as PoolTouchHud
	var right := hud.get_node("%TurnRightBtn") as TouchActionButton
	var left := hud.get_node("%TurnLeftBtn") as TouchActionButton
	var aim := screen.aim
	await _press(right, true)
	check(Input.is_action_pressed(&"pl_nudge_right"), "The right turn button holds its action")
	await ticks(20)
	var turned := angle_difference(aim, screen.aim)
	check(turned > 0.0 and turned < 0.08, "It turns the cue a little (%.3f rad in 20 ticks)" % turned)
	await _press(right, false)
	aim = screen.aim
	await _press(left, true)
	await ticks(10)
	check(angle_difference(aim, screen.aim) < 0.0, "The left one turns it the other way")
	# The pause lets go of what is held.
	await _press(hud.get_node("%PauseBtn") as TouchActionButton, true, 6)
	await ticks(2)
	check_eq(screen.page, PoolScreen.Page.PAUSED, "The II button pauses")
	check(not hud.visible, "The touch buttons hide under the pause")
	check(not Input.is_action_pressed(&"pl_nudge_left") and not Input.is_action_pressed(&"pause"), "Nothing stays held")
	var pause_menu := screen.get("_pause_menu") as VersusPause
	for path: String in ["%Resume", "%HowTo", "%Leave"]:
		var button := pause_menu.get_node(path) as Button
		check(button.size.y >= 44.0 and pause_menu.get_global_rect().encloses(button.get_global_rect()),
				"Pool pause %s is at least 44 px tall and on screen" % path)
	await _touch(left.get_global_rect().get_center(), false, 5)
	await _touch((hud.get_node("%PauseBtn") as Control).get_global_rect().get_center(), false, 6)
	(screen.get("_pause_menu") as Control).emit_signal(&"resume_requested")
	await ticks(2)
	check(hud.visible and screen.page == PoolScreen.Page.LIVE, "They come back with the match")
	aim = screen.aim
	await ticks(10)
	check_eq(screen.aim, aim, "The cue does not go on turning")
	# A pull in progress is dropped by the pause.
	var bar := screen.power_bar.get_global_rect()
	var top := Vector2(bar.get_center().x, bar.position.y + 20.0)
	var shots := screen.game.shot_no
	await _touch(top, true, 7)
	await _drag(top + Vector2(0.0, 120.0), 7)
	screen.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not screen.power_bar.is_held(), "Leaving the app drops a pull in progress")
	await _touch(top + Vector2(0.0, 120.0), false, 7)
	(screen.get("_pause_menu") as Control).emit_signal(&"resume_requested")
	await ticks(PoolScreen.STROKE_TICKS + 2)
	check_eq(screen.game.shot_no, shots, "and plays no shot")
	screen.queue_free()
	await ticks(2)
	check(not Input.is_action_pressed(&"pl_nudge_left") and not Input.is_action_pressed(&"pl_nudge_right"), "Leaving the screen holds nothing")


func _test_safe_area() -> void:
	var hud := (load(TOUCH_HUD_SCENE) as PackedScene).instantiate() as PoolTouchHud
	root.add_child(hud)
	await ticks(1)
	check_eq([hud.offset_left, hud.offset_top, hud.offset_right, hud.offset_bottom], [0.0, 0.0, 0.0, 0.0], "Headless: no safe-area inset")
	var insets := {"left": 18.0, "top": 6.0, "right": 12.0, "bottom": 4.0}
	hud.apply_safe_area(insets)
	hud.apply_safe_area(insets)
	check_eq([hud.offset_left, hud.offset_top, hud.offset_right, hud.offset_bottom], [18.0, 6.0, -12.0, -4.0],
			"Applying the safe area twice does not add it twice")
	hud.apply_safe_area({"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0})
	check_eq([hud.offset_left, hud.offset_top, hud.offset_right, hud.offset_bottom], [0.0, 0.0, 0.0, 0.0], "No inset puts it back")
	hud.queue_free()
	await ticks(1)
	var s := (load(MATCH_SCENE) as PackedScene).instantiate() as PoolScreen
	s.settings_path = TEST_SETTINGS
	root.add_child(s)
	s.begin(&"easy", 5)
	s.set_touch_enabled(true)
	await ticks(2)
	s.apply_safe_area(insets)
	s.apply_safe_area(insets)
	var spin_first := s.spin_picker.position
	s.apply_safe_area(insets)
	check_eq(s.spin_picker.position, spin_first, "PoolScreen safe area does not accumulate on repeated calls")
	var safe_rect := Rect2(18.0, 6.0, 640.0 - 18.0 - 12.0, 360.0 - 6.0 - 4.0)
	for control: Control in [s.power_bar, s.spin_picker, s.hud.get_node("%FaceLeft") as Control,
			s.hud.get_node("%FaceRight") as Control, s.hud.get_node("%Status") as Control,
			s.get_node("%TouchHud").get_node("%TurnLeftBtn") as Control,
			s.get_node("%TouchHud").get_node("%PauseBtn") as Control]:
		check(safe_rect.encloses(control.get_global_rect()),
				"PoolScreen %s stays inside safe-area (%s)" % [control.name, control.get_global_rect()])
	var frame := s.table_view.frame_rect()
	check(safe_rect.encloses(frame) and frame.position.y >= PoolScreen.HUD_STRIP + 6.0, "The table stays under the strip, inside the safe area (%s)" % frame)
	for control: Control in [s.power_bar, s.spin_picker, s.hud.get_node("%Status") as Control]:
		check(not frame.intersects(control.get_global_rect()), "The table stays clear of %s with insets" % control.name)
	s.apply_safe_area({"left": 40.0, "top": 34.0, "right": 40.0, "bottom": 0.0})
	frame = s.table_view.frame_rect()
	check(frame.position.y >= PoolScreen.HUD_STRIP + 34.0 and not frame.intersects(s.power_bar.get_global_rect())
			and not frame.intersects(s.spin_picker.get_global_rect()), "also with the notch of a phone (%s)" % frame)
	check_eq(s.table_view.scale, Vector2.ONE, "A notch never shrinks the table")
	check_eq(s.table_view.position, s.table_view.position.round(), "The table sits on whole pixels")
	check_eq(s.table_view.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "Ball highlights use nearest sampling")
	var column: Array[Control] = [s.get_node("%TouchHud/%PauseBtn"), s.spin_picker, s.power_bar,
			s.get_node("%TouchHud/%TurnLeftBtn"), s.get_node("%TouchHud/%TurnRightBtn")]
	var previous := 34.0
	for button in column:
		var rect := button.get_global_rect()
		check(rect.position.y >= previous and rect.end.y <= 360 and rect.position.x >= frame.end.x and rect.end.x <= 600,
				"%s fits beside the table without overlaps: %s" % [button.name, rect])
		check(rect.size.x >= MIN_TOUCH and rect.size.y >= MIN_TOUCH, "Compact targets remain at least 44 px")
		previous = rect.end.y
	var stands := s.table_view.position
	s.set_physics_process(false)
	s.feel.calm = false
	s.feel.add_trauma(1.0, Vector2.RIGHT)
	var moved := 0.0
	for tick in 90:
		await ticks(1)
		moved = maxf(moved, s.table_view.position.distance_to(stands))
	check(moved > 0.5 and s.table_view.position.is_equal_approx(stands), "A shake (%.1f px) puts it back where it was fitted" % moved)
	s.set_physics_process(true)
	s.apply_safe_area({"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0})
	check_eq(s.power_bar.offset_left, 2.0, "PoolScreen zero safe-area restores PowerBar left offset")
	check(s.table_view.position.is_equal_approx(Vector2(88.0, 58.0)) and s.table_view.scale.is_equal_approx(Vector2.ONE),
			"and the table's place and size")
	await _test_practice_and_mode_menu_touch(safe_rect)
	var leaves := record(s.leave_requested)
	s.show_gone()
	var back_ev := InputEventAction.new()
	back_ev.action = &"pause"
	back_ev.pressed = true
	Input.parse_input_event(back_ev)
	await ticks(1)
	check_eq(leaves.size(), 1, "PoolScreen pause/Back leaves when online match is gone")
	s.queue_free()
	await ticks(1)


func _test_practice_and_mode_menu_touch(safe_rect: Rect2) -> void:
	var menu := (load("res://scenes/minigames/pool/pool_mode_menu.tscn") as PackedScene).instantiate() as PoolModeMenu
	root.add_child(menu)
	menu.set_touch_enabled(true)
	await ticks(1)
	_check_mode_cards(menu)
	var practice_btn := menu.get_node("%Practice") as Control
	check(practice_btn.size.y >= 44.0, "PoolModeMenu Practice button is at least 44 px tall on touch")
	menu.set_online_enabled(true, 1, true)
	await ticks(1)
	_check_mode_cards(menu)
	var matches := (menu.get_node("%Matches") as Control).get_global_rect()
	var here := (menu.get_node("%Friend1v1") as Control).get_global_rect()
	var row := (menu.get_node("Cards/Friend1v1Card") as Control).get_global_rect()
	check(row.encloses(matches) and matches.position.x > here.end.x and matches.position.y == here.position.y
			and matches.size.y >= 44.0, "Online actions fit side by side in the touch row")
	menu.set_touch_enabled(false)
	await ticks(1)
	_check_mode_cards(menu)
	check(practice_btn.size.y < 44.0, "PoolModeMenu Practice button restores compact desktop height")
	menu.queue_free()
	await ticks(1)

	var p := (load(MATCH_SCENE) as PackedScene).instantiate() as PoolScreen
	p.settings_path = TEST_SETTINGS
	root.add_child(p)
	p.begin_practice(0)
	p.set_touch_enabled(true)
	p.apply_safe_area({"left": 18.0, "top": 6.0, "right": 12.0, "bottom": 4.0})
	await ticks(1)
	var rerack := p.get_node("%Rerack") as Control
	check(rerack.visible, "PoolScreen Rerack stays visible in practice mode")
	check(rerack.size.y >= 44.0, "PoolScreen Rerack is at least 44 px tall on touch")
	check(safe_rect.encloses(rerack.get_global_rect()),
			"PoolScreen Rerack stays inside safe-area (%s)" % rerack.get_global_rect())
	check(not rerack.get_global_rect().intersects(p.power_bar.get_global_rect()),
			"PoolScreen Rerack stays clear of PowerBar on touch")
	check(not rerack.get_global_rect().intersects((p.hud.get_node("%Status") as Control).get_global_rect()),
			"PoolScreen Rerack stays clear of Status on touch")
	p.set_touch_enabled(false)
	p.apply_safe_area({"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0})
	await ticks(1)
	check_eq(rerack.size.y, 26.0, "PoolScreen Rerack restores 26 px desktop height")
	check_eq(rerack.offset_top, 330.0, "PoolScreen Rerack restores desktop top offset")
	p.queue_free()
	await ticks(1)


func _check_mode_cards(menu: PoolModeMenu) -> void:
	var npc := (menu.get_node("Cards/Npc1v1Card") as Control).get_global_rect()
	var friend := (menu.get_node("Cards/Friend1v1Card") as Control).get_global_rect()
	var guide := (menu.get_node("Cards/TutorialCard") as Control).get_global_rect()
	check(npc.position.x == friend.position.x and npc.size.x == friend.size.x and npc.end.y < friend.position.y,
			"The computer and online rows align with a gap")
	check(guide.position.x == npc.position.x and guide.size.x == npc.size.x and guide.position.y > friend.end.y
			and guide.get_center().x == 320.0 and guide.end.y <= 360.0, "The practice row is centered below both match rows")
	var practice := (menu.get_node("%Practice") as Control).get_global_rect()
	var read := (menu.get_node("%Tutorial") as Control).get_global_rect()
	check(practice.size == read.size and practice.position.y == read.position.y and practice.end.x < read.position.x,
			"Practice and instructions have equal, separate targets")
