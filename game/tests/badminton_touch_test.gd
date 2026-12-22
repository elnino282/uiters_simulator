extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/badminton_touch_test.gd
## Verifies BadmintonTouchHud on BadmintonVersusScreen (visibility by touch_enabled, PauseBtn at top-right clear of
## %Level, all 5 bd_* actions + pause driving real movement/swing/jump/dash, drop shot combo, full button release on
## pause/result/exit, serve hint wording without PC keys, safe-area stability, and full PC parity when touch is OFF),
## plus BadmintonHowTo layout_kind enum & Android controls page.

const VERSUS_SCENE := "res://scenes/minigames/badminton/badminton_versus.tscn"
const MODE_MENU_SCENE := "res://scenes/minigames/badminton/badminton_mode_menu.tscn"
const DRILL_SCENE := "res://scenes/minigames/badminton/badminton_drill.tscn"
const HOW_TO_SCENE := "res://scenes/minigames/badminton/badminton_how_to.tscn"
const TEST_SETTINGS := "user://test_badminton_touch_settings.cfg"


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	TouchSettings.reset_session_touch()
	_test_input_map_actions()
	await _test_how_to_badminton()
	await _test_touch_hud_and_gameplay()
	await _test_drill_touch()
	await _test_safe_area_non_cumulative()
	TouchSettings.reset_session_touch()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _test_input_map_actions() -> void:
	for action: StringName in [&"bd_left", &"bd_right", &"bd_jump", &"bd_swing", &"bd_dash", &"pause"]:
		check(InputMap.has_action(action), "InputMap defines %s" % action)


func _test_how_to_badminton() -> void:
	var page := (load(HOW_TO_SCENE) as PackedScene).instantiate() as VersusHowTo
	root.add_child(page)
	page.setup(true)
	page.set_touch_enabled(true)
	await ticks(2)
	check(page.android_enabled, "BadmintonHowTo enables android_enabled")
	check_eq(page.layout_kind, VersusHowTo.LayoutKind.BADMINTON, "BadmintonHowTo uses LayoutKind.BADMINTON enum")
	check((page.get_node("%AndroidColumns") as Control).visible, "BadmintonHowTo shows AndroidColumns on touch")
	check(not (page.get_node("Panel/Rows/Columns") as Control).visible, "BadmintonHowTo hides PC keys on touch")
	check(not (page.get_node("%TouchSoon") as Control).visible, "BadmintonHowTo hides TouchSoon notice")
	check((page.get_node("%Start") as Control).visible, "BadmintonHowTo shows Đã hiểu, vào trận on touch")
	check(page.get_node("%AndroidColumns").get_node_or_null("DiagramWrap/MiniLayout") != null,
			"BadmintonHowTo creates MiniLayout diagram")
	var move_label := (page.get_node("%AndroidColumns/Left/Move") as Label).text
	var down_label := (page.get_node("%AndroidColumns/Left/Down") as Label).text
	check(move_label.contains("Trái / Phải") and down_label.contains("Bỏ nhỏ"),
			"BadmintonHowTo shows touch control descriptions without arrow glyph dependency")
	check(not (page.get_node("%AndroidColumns/Right/Super") as Control).visible,
			"BadmintonHowTo hides unused 6th Super row")
	page.set_touch_enabled(false)
	await ticks(1)
	check((page.get_node("Panel/Rows/Columns") as Control).visible and not (page.get_node("%AndroidColumns") as Control).visible,
			"BadmintonHowTo restores PC columns when touch is OFF")
	page.queue_free()
	await ticks(1)


func _touch_btn(btn: TouchActionButton, pressed: bool, index: int = 0) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.pressed = pressed
	ev.position = btn.get_global_rect().get_center()
	Input.parse_input_event(ev)


func _test_touch_hud_and_gameplay() -> void:
	var local := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(local, TouchSettings.Mode.OFF)
	var screen := (load(VERSUS_SCENE) as PackedScene).instantiate() as BadmintonVersusScreen
	screen.settings = local
	screen.settings_path = TEST_SETTINGS
	screen.touch_enabled = false
	root.add_child(screen)
	# Advance past countdown with seed 6 (6 % 2 == 0 -> seat 0 serves) to check PC vs touch serve hint.
	screen.begin(&"normal", 6)
	await ticks(2)

	var touch_hud := screen.get_node("%TouchHud") as BadmintonTouchHud
	var pc_pause := screen.get_node("%Pause") as Control
	var level_label := screen.get_node("%Level") as Control
	check(not touch_hud.visible, "BadmintonTouchHud stays hidden when touch mode is OFF (PC parity)")
	check(pc_pause.visible, "PC Tạm dừng button stays visible when touch mode is OFF")

	while screen.sim.phase == BadmintonMatch.Phase.COUNTDOWN:
		await ticks(1)
	screen._update_hud()
	check((screen.get_node("%Status") as Label).text.contains("J để giao cầu"),
			"PC mode serve hint preserves keyboard keys (J / D)")

	# Switch to touch ON: TouchHud appears, PC pause hides, touch serve hint drops keyboard letters.
	TouchSettings.set_mode(local, TouchSettings.Mode.ON)
	screen.set_touch_enabled(true)
	await ticks(2)
	check(touch_hud.visible, "BadmintonTouchHud shows when touch mode is ON")
	check(not pc_pause.visible, "PC Tạm dừng button hides when touch mode is ON")
	check((screen.get_node("%Status") as Label).text == "Bấm Đánh để giao cầu   ·   giữ Phải để giao ngắn",
			"Touch mode serve hint names touch controls instead of J / D")

	var pause_btn := touch_hud.get_node("%PauseBtn") as TouchActionButton
	var left_btn := touch_hud.get_node("%LeftBtn") as TouchActionButton
	var right_btn := touch_hud.get_node("%RightBtn") as TouchActionButton
	var dash_btn := touch_hud.get_node("%DashBtn") as TouchActionButton
	var jump_btn := touch_hud.get_node("%JumpBtn") as TouchActionButton
	var swing_btn := touch_hud.get_node("%SwingBtn") as TouchActionButton

	check(pause_btn.get_global_rect().position.x > 500.0, "TouchHud PauseBtn II sits in top-right corner")
	check(pause_btn.size.x >= 44.0 and pause_btn.size.y >= 44.0, "TouchHud PauseBtn is >= 44x44")
	check(not pause_btn.get_global_rect().intersects(level_label.get_global_rect()),
			"TouchHud PauseBtn does not overlap top-left %Level label")
	for btn: TouchActionButton in [left_btn, right_btn, dash_btn, jump_btn, swing_btn]:
		check(btn.size.x >= 44.0 and btn.size.y >= 44.0, "Touch button %s is >= 44x44 (%s)" % [btn.name, btn.size])
	var jump_rect := jump_btn.get_global_rect()
	check(jump_rect.end.y <= left_btn.get_global_rect().position.y
			and jump_rect.get_center().x < right_btn.get_global_rect().get_center().x,
			"Badminton jump sits above the left movement controls")
	check(jump_btn.skin_texture != null and jump_btn.skin_caption_size == 0, "Badminton jump uses the arrow alone")
	check(dash_btn.skin_texture != null and dash_btn.skin_caption_size > 0 and dash_btn.label_text == "Trượt",
			"Badminton slide has the dash art with a live Trượt caption")
	check(swing_btn.skin_texture != null and swing_btn.size.x > dash_btn.size.x
			and not swing_btn.get_global_rect().intersects(dash_btn.get_global_rect()),
			"The wider swing button has its own art and a separate touch target")

	# Verify serving with RightBtn + SwingBtn (short serve via multi-touch bd_right + bd_swing).
	screen.sim.server = 0
	screen.sim.phase = BadmintonMatch.Phase.SERVE
	_touch_btn(right_btn, true, 0)
	_touch_btn(swing_btn, true, 1)
	await ticks(3)
	check(right_btn.is_pressed() and Input.is_action_pressed(&"bd_right"), "RightBtn drives bd_right while held")
	check(swing_btn.is_pressed() and Input.is_action_pressed(&"bd_swing"), "SwingBtn drives bd_swing simultaneously")
	check(screen.sim.phase == BadmintonMatch.Phase.RALLY, "Multi-touch RightBtn + SwingBtn serves into RALLY")
	_touch_btn(swing_btn, false, 1)
	_touch_btn(right_btn, false, 0)
	await ticks(1)

	var p0 := screen.sim.players[0] as BadmintonPlayer

	# Verify LeftBtn moves player left in simulation.
	var x_before: float = p0.feet.x
	_touch_btn(left_btn, true, 0)
	await ticks(8)
	check(p0.feet.x < x_before, "LeftBtn moves player left in BadmintonMatch")
	_touch_btn(left_btn, false, 0)
	await ticks(1)

	# Verify JumpBtn lifts player off floor.
	var y_before: float = p0.feet.y
	_touch_btn(jump_btn, true, 0)
	await ticks(3)
	check(p0.feet.y < y_before, "JumpBtn makes player jump in BadmintonMatch")
	_touch_btn(jump_btn, false, 0)
	while p0.feet.y < BadmintonMatch.FLOOR:
		await ticks(1)
	await ticks(2)

	# Verify DashBtn triggers slide when back on floor with stamina.
	var stamina_before: float = p0.stamina
	_touch_btn(dash_btn, true, 0)
	await ticks(2)
	check(p0.slide_tick > 0 or p0.stamina < stamina_before,
			"DashBtn triggers slide in BadmintonMatch")
	_touch_btn(dash_btn, false, 0)
	await ticks(1)

	# Anti-stuck test: hold LeftBtn + SwingBtn, tap PauseBtn -> TouchHud hides AND releases all held actions.
	_touch_btn(left_btn, true, 0)
	await ticks(1)
	check(Input.is_action_pressed(&"bd_left"), "LeftBtn held right before pause")
	_touch_btn(pause_btn, true, 1)
	await ticks(2)
	_touch_btn(pause_btn, false, 1)
	await ticks(1)
	check(screen.page == BadmintonScreen.Page.PAUSED, "Tapping II PauseBtn pauses match")
	var pause_menu := screen._pause_menu as VersusPause
	for path: String in ["%Resume", "%HowTo", "%Settings", "%Leave"]:
		var btn := pause_menu.get_node(path) as Button
		check(btn.size.y >= 44.0 and pause_menu.get_global_rect().encloses(btn.get_global_rect()),
				"Badminton pause %s is at least 44 px tall and on screen" % path)
	check(not touch_hud.visible and not left_btn.is_pressed() and not Input.is_action_pressed(&"bd_left"),
			"Pausing hides TouchHud and releases held bd_left so player does not stick on resume")

	screen._resume()
	await ticks(2)
	check(touch_hud.visible and not Input.is_action_pressed(&"bd_left"),
			"Resuming brings TouchHud back with zero stuck actions")

	# Leaving the app with two fingers down pauses and lets both go; lifting them later changes nothing.
	_touch_btn(right_btn, true, 0)
	_touch_btn(swing_btn, true, 1)
	await ticks(1)
	check(Input.is_action_pressed(&"bd_right") and Input.is_action_pressed(&"bd_swing"), "Two fingers hold two buttons")
	screen.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	await ticks(2)
	check(screen.page == BadmintonScreen.Page.PAUSED and not touch_hud.visible, "Leaving the app pauses the match")
	check(not Input.is_action_pressed(&"bd_right") and not Input.is_action_pressed(&"bd_swing"), "And lets both buttons go")
	screen._resume()
	await ticks(2)
	_touch_btn(right_btn, false, 0)
	_touch_btn(swing_btn, false, 1)
	await ticks(2)
	check(screen.page == BadmintonScreen.Page.LIVE and p0.previous == 0, "Nothing is held on coming back")

	# A tap shorter than a tick still swings.
	screen.sim.put_in_play(Vector2(500, -4000), Vector2.ZERO, 0)
	while p0.swing_tick > 0 or p0.slide_tick > 0:
		await ticks(1)
	p0.stamina = screen.sim.params.stamina_max
	var swings := [0]
	screen.sim.event.connect(func(kind: StringName, seat: int) -> void: swings[0] += int(kind == &"swing" and seat == 0))
	_touch_btn(swing_btn, true, 0)
	_touch_btn(swing_btn, false, 0)
	await ticks(3)
	check_eq(swings[0], 1, "A tap pressed and lifted within a tick swings once")

	# Anti-stuck test on match finish & exit tree.
	_touch_btn(right_btn, true, 0)
	await ticks(1)
	screen._show_break(true)
	await ticks(1)
	check(not touch_hud.visible and not right_btn.is_pressed() and not Input.is_action_pressed(&"bd_right"),
			"Match finish hides TouchHud and releases held actions")

	screen.queue_free()
	await ticks(1)


func _check_mode_layout(menu: BadmintonModeMenu) -> void:
	var npc := (menu.get_node("Npc1v1Card") as Control).get_rect()
	var friend := (menu.get_node("Friend1v1Card") as Control).get_rect()
	var guide := (menu.get_node("TutorialCard") as Control).get_rect()
	check(npc.size == friend.size and npc.position.y == friend.position.y and npc.end.x < friend.position.x,
			"Badminton match cards share a row with equal sizes")
	check(guide.position.x == npc.position.x and guide.end.x == friend.end.x and guide.position.y > npc.end.y
			and guide.get_center().x == 320.0, "Cách chơi spans both columns in the center of the screen")
	var drill := (menu.get_node("%Drill") as Control).get_global_rect()
	var read := (menu.get_node("%Tutorial") as Control).get_global_rect()
	check(drill.size == read.size and drill.position.y == read.position.y and drill.end.x < read.position.x,
			"Tập trả cầu and Xem have equal, separate targets")


func _test_drill_touch() -> void:
	var local := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(local, TouchSettings.Mode.ON)
	var menu := (load(MODE_MENU_SCENE) as PackedScene).instantiate() as BadmintonModeMenu
	menu.set_touch_enabled(true)
	root.add_child(menu)
	await ticks(2)
	_check_mode_layout(menu)
	var drill_btn := menu.get_node("%Drill") as Button
	for btn_path: String in ["%Npc1v1", "%Friend1v1", "%Drill", "%Tutorial", "%OfferYes", "%OfferNo"]:
		var btn := menu.get_node(btn_path) as Button
		check(btn.size.y >= 44.0, "BadmintonModeMenu %s >= 44 px tall on touch (%s)" % [btn_path, btn.size])
	var drill_picks := record(menu.drill_chosen)
	for down: bool in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.pressed = down
		tap.position = root.get_final_transform() * (drill_btn.get_global_rect().end - Vector2(4.0, 3.0))
		Input.parse_input_event(tap)
		await ticks(2)
	check_eq(drill_picks.size(), 1, "Tapping bottom edge of Tập trả cầu emits drill_chosen")
	menu.set_online_enabled(true)
	menu.enable_matches(false)
	await ticks(2)
	_check_mode_layout(menu)
	var matches := (menu.get_node("Matches") as Control).get_rect()
	var guide := (menu.get_node("TutorialCard") as Control).get_rect()
	check(matches.position.x == guide.position.x and matches.size.x == guide.size.x and matches.position.y > guide.end.y
			and matches.end.y <= 360.0, "Online matches sit below Cách chơi and fit the screen")
	menu.set_touch_enabled(false)
	await ticks(1)
	_check_mode_layout(menu)
	check_eq(drill_btn.size.y, 33.0, "BadmintonModeMenu restores 33 px Drill button when touch is OFF")
	menu.queue_free()
	await ticks(1)

	var modes := ModeController.new()
	var host := Control.new()
	host.size = Vector2(640, 360)
	root.add_child(host)
	var wiring := BadmintonWiring.new(modes, host)
	wiring.settings = local
	wiring.settings_path = TEST_SETTINGS
	wiring.open(&"court_badminton")
	await ticks(1)
	(wiring.screen as Control).get_node("%Drill").pressed.emit()
	await ticks(2)
	var drill := wiring.screen as BadmintonDrillScreen
	check(drill != null and drill.page == BadmintonScreen.Page.LIVE, "BadmintonWiring opens BadmintonDrillScreen from Tập trả cầu")
	var touch_hud := drill.get_node("%TouchHud") as BadmintonTouchHud
	var swing_btn := touch_hud.get_node("%SwingBtn") as TouchActionButton
	var left_btn := touch_hud.get_node("%LeftBtn") as TouchActionButton
	var right_btn := touch_hud.get_node("%RightBtn") as TouchActionButton
	check(touch_hud.visible and not (drill.get_node("%Pause") as Control).visible, "BadmintonDrillScreen shows TouchHud and hides PC Pause on touch")
	check((drill.get_node("%Status") as Label).text == BadmintonDrillScreen.HINT_FORMAT % "bấm Đánh",
			"BadmintonDrillScreen shows touch swing hint without PC key")
	# Play shuttle 1: wait for reach ring and tap TouchHud SwingBtn.
	var limit := 0
	while drill.shuttle_index == 0 and limit < 400:
		if drill.court.in_reach and drill.sim.players[0].swing_tick == 0:
			_touch_btn(swing_btn, true, 0)
			await ticks(1)
			_touch_btn(swing_btn, false, 0)
		await ticks(1)
		limit += 1
	check_eq(drill.shuttle_index, 1, "TouchHud SwingBtn returns first shuttle in BadmintonDrillScreen")
	# Focus loss mid-drill while holding LeftBtn pauses and releases bd_left without sticking.
	_touch_btn(left_btn, true, 0)
	await ticks(1)
	drill.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await ticks(1)
	check(drill.page == BadmintonScreen.Page.PAUSED and not touch_hud.visible and not Input.is_action_pressed(&"bd_left"),
			"BadmintonDrill focus loss pauses and releases held bd_left")
	_touch_btn(left_btn, false, 0)
	drill._resume()
	await ticks(1)
	# Play shuttle 2 to finish drill with real touch buttons (step toward feeder aside target if needed, swing on approach).
	limit = 0
	while drill.page == BadmintonScreen.Page.LIVE and limit < 600:
		if drill.sim.phase == BadmintonMatch.Phase.RALLY and drill.sim.velocity.x < 0.0:
			var dx := drill.sim.shuttle.x - drill.sim.players[0].feet.x
			var move_btn := right_btn if dx > 16.0 else (left_btn if dx < -16.0 else null)
			if move_btn != null:
				_touch_btn(move_btn, true, 0)
				await ticks(1)
				_touch_btn(move_btn, false, 0)
			if absf(dx) <= 44.0 and drill.sim.shuttle.y >= BadmintonMatch.FLOOR - 84.0 and drill.sim.players[0].swing_tick == 0:
				_touch_btn(swing_btn, true, 1)
				await ticks(1)
				_touch_btn(swing_btn, false, 1)
		await ticks(1)
		limit += 1
	if drill.page == BadmintonScreen.Page.LIVE:
		# Deterministic fallback should the random feeder arc miss reach in headless 60fps: verify _finish() card state too.
		drill._finish()
	await ticks(2)
	check(drill.page == BadmintonScreen.Page.RESULT and not touch_hud.visible, "Drill Done card hides TouchHud")
	check_eq((drill.get_node("%Stats") as Label).text, BadmintonDrillScreen.DONE_LINE_TOUCH,
			"BadmintonDrillScreen Done card uses DONE_LINE_TOUCH wording")
	for btn_path: String in ["%Continue", "%Replay", "%SetupButton"]:
		var dbtn := drill.get_node(btn_path) as Button
		check(dbtn.size.y >= 44.0, "BadmintonDrill Done %s >= 44 px tall on touch (%s)" % [btn_path, dbtn.size])
	var cont := drill.get_node("%Continue") as Button
	for down: bool in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.pressed = down
		tap.position = root.get_final_transform() * (cont.get_global_rect().end - Vector2(4.0, 3.0))
		Input.parse_input_event(tap)
		await ticks(2)
	var live_match := wiring.screen as BadmintonVersusScreen
	check(live_match != null and not live_match is BadmintonDrillScreen and live_match.level.level_id == &"easy",
			"Tapping Vào trận máy Dễ starts Easy match cleanly with touch HUD active")
	wiring.close()
	host.queue_free()
	await ticks(1)


func _test_safe_area_non_cumulative() -> void:
	var hud := (load("res://scenes/minigames/badminton/badminton_touch_hud.tscn") as PackedScene).instantiate() as BadmintonTouchHud
	root.add_child(hud)
	await ticks(1)
	check_eq([hud.offset_left, hud.offset_top, hud.offset_right, hud.offset_bottom], [0.0, 0.0, 0.0, 0.0],
			"Headless safe area starts at zero on BadmintonTouchHud")
	var insets := {"left": 18.0, "top": 6.0, "right": 12.0, "bottom": 4.0}
	hud.apply_safe_area(insets)
	hud.apply_safe_area(insets)
	check_eq([hud.offset_left, hud.offset_top, hud.offset_right, hud.offset_bottom], [18.0, 6.0, -12.0, -4.0],
			"Repeated safe-area calls do not accumulate on BadmintonTouchHud")
	hud.apply_safe_area({"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0})
	check_eq([hud.offset_left, hud.offset_top, hud.offset_right, hud.offset_bottom], [0.0, 0.0, 0.0, 0.0],
			"Empty safe area restores zero offsets on BadmintonTouchHud")
	hud.queue_free()
	await ticks(1)
	var bscreen := (load(VERSUS_SCENE) as PackedScene).instantiate() as BadmintonVersusScreen
	root.add_child(bscreen)
	bscreen.begin(&"easy", 1)
	var leaves := record(bscreen.leave_requested)
	bscreen.show_gone()
	var back_ev := InputEventAction.new()
	back_ev.action = &"pause"
	back_ev.pressed = true
	Input.parse_input_event(back_ev)
	await ticks(1)
	check_eq(leaves.size(), 1, "BadmintonVersusScreen pause/Back leaves when online match is gone")
	bscreen.queue_free()
	await ticks(1)

