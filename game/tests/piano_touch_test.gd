extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/piano_touch_test.gd
## PD-068 Pha 4: PianoTouchHud on PianoScreen (visibility by TouchSettings/pause/finish), 4-lane multi-touch chord
## presses into PianoScreen/PianoJudge, PauseBtn, and ShootoutHud touch readiness.

const PIANO_SCENE := "res://scenes/minigames/piano/piano_screen.tscn"
const PRACTICE_END_SCENE := "res://scenes/minigames/piano/piano_practice_end.tscn"
const RESULT_SCENE := "res://scenes/minigames/piano/piano_result.tscn"
const DUET_LOBBY_SCENE := "res://scenes/minigames/piano/piano_duet_lobby.tscn"
const MAILBOX_SCENE := "res://scenes/minigames/piano/piano_mailbox.tscn"
const MENU_SCENE := "res://scenes/minigames/piano/piano_menu.tscn"
const JAM_SCENE := "res://scenes/minigames/piano/piano_jam.tscn"
const CAL_SCENE := "res://scenes/minigames/piano/piano_calibration.tscn"
const SHOOTOUT_SCENE := "res://scenes/minigames/basketball/shootout.tscn"
const TEST_SETTINGS := "user://test_piano_touch_settings.cfg"


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	TouchSettings.reset_session_touch()
	await _test_piano_touch()
	await _test_piano_screens_touch()
	await _test_shootout_touch()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _test_piano_touch() -> void:
	var local := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(local, TouchSettings.Mode.OFF)
	var chart := PianoChart.load_song(PianoChart.SONG_IDS[0])
	var screen := (load(PIANO_SCENE) as PackedScene).instantiate() as PianoScreen
	screen.settings = local
	var now_us := [1_000_000]
	screen.now_usec = func() -> int: return now_us[0]
	root.add_child(screen)
	screen.start(PianoRun.full(chart, &"hard"), 0)
	await ticks(1)

	var touch_hud := screen.get_node("%TouchHud") as PianoTouchHud
	check(not touch_hud.visible, "PianoTouchHud stays hidden when touch mode is OFF")
	check((screen.get_node("%PauseHint") as Control).visible, "Piano PauseHint stays visible when OFF")

	TouchSettings.set_mode(local, TouchSettings.Mode.ON)
	screen._refresh_touch_hud()
	await ticks(1)
	check(touch_hud.visible, "PianoTouchHud shows when touch mode is ON")
	check(not (screen.get_node("%PauseHint") as Control).visible, "Piano PauseHint hides when ON")

	var pause_rect := (touch_hud.get_node("%PauseBtn") as Control).get_global_rect()
	check_eq(pause_rect, Rect2(588, 8, 44, 44), "Pause sits in the upper right")
	touch_hud.apply_safe_area({"right": 25, "top": 16})
	pause_rect = (touch_hud.get_node("%PauseBtn") as Control).get_global_rect()
	check(pause_rect.end.y < (screen.get_node("ScorePanel") as Control).position.y, "Score clears pause below the notch")
	touch_hud.apply_safe_area({})

	# Simultaneous multi-touch chord on lanes 0 and 3.
	var pad := touch_hud.get_node("%Pad") as Control
	var rect := pad.get_global_rect()
	for pair: Array in [[0, 0], [1, 3]]:
		var down := InputEventScreenTouch.new()
		down.index = int(pair[0])
		down.pressed = true
		down.position = rect.position + Vector2(int(pair[1]) * PianoLanes.LANE_STEP + 20.0, 40.0)
		Input.parse_input_event(down)
	await ticks(1)
	check(touch_hud.is_lane_held(0) and touch_hud.is_lane_held(3), "PianoTouchHud holds multi-touch chord across lanes 0 and 3")
	check(screen._lanes.held[0] == 1 and screen._lanes.held[3] == 1, "PianoLanes highlights both held lanes")

	# Pause hides TouchHud and releases held lanes.
	screen.pause()
	await ticks(1)
	check(not touch_hud.visible, "PianoTouchHud hides on pause")
	check(not touch_hud.is_lane_held(0) and not touch_hud.is_lane_held(3), "PianoTouchHud releases lanes when paused")
	check(not (screen.get_node("%Pause/Card/Rows/EscRow") as Control).visible, "PianoPause hides EscRow on touch")
	var pause := screen.get_node("%Pause") as PianoPause
	for path: String in ["%Resume", "%Replay", "%Calibrate", "%Leave"]:
		var button := pause.get_node(path) as Button
		check(button.size.y >= 44.0 and pause.get_global_rect().encloses(button.get_global_rect()),
				"Piano pause %s is at least 44 px tall and on screen" % path)
	TouchSettings.set_mode(local, TouchSettings.Mode.OFF)
	screen._refresh_touch_hud()
	check((screen.get_node("%Pause/Card/Rows/EscRow") as Control).visible, "PianoPause restores EscRow on desktop")
	TouchSettings.set_mode(local, TouchSettings.Mode.ON)

	# Nghe mẫu (DEMO): PauseBtn remains available on touch while the 4-key pad stays hidden/inactive.
	var demo_chart := PianoChart.load_song(&"song_ode_to_joy_v2")
	screen.resume()
	screen.start(PianoRun.phrase_of(demo_chart, &"easy", 0, true), 0)
	await ticks(1)
	check(touch_hud.visible and (touch_hud.get_node("%PauseBtn") as Control).visible, "DEMO keeps PauseBtn active on touch")
	check(not pad.visible, "DEMO hides Pad during DEMO")

	# Emulated mouse click on PianoTouchHud must not hold a lane.
	screen.start(PianoRun.full(chart, &"hard"), 0)
	await ticks(1)
	var emu := InputEventMouseButton.new()
	emu.button_index = MOUSE_BUTTON_LEFT
	emu.pressed = true
	emu.device = InputEvent.DEVICE_ID_EMULATION
	emu.position = pad.get_global_rect().get_center()
	Input.parse_input_event(emu)
	await ticks(1)
	check(not touch_hud.is_lane_held(2) and not touch_hud.is_lane_held(3), "PianoTouchHud ignores DEVICE_ID_EMULATION mouse click")
	screen.queue_free()
	await ticks(1)


func _test_piano_screens_touch() -> void:
	# PianoResult handles Back (&"pause") -> songs_requested.
	var result := (load(RESULT_SCENE) as PackedScene).instantiate() as PianoResult
	root.add_child(result)
	result.show_practise(0)
	result.set_touch_enabled(true)
	await ticks(2)
	for path: String in ["%Replay", "%Practise", "%Songs", "%Leave"]:
		var button := result.get_node(path) as Button
		check(button.size.x >= 44.0 and button.size.y >= 44.0, "Piano result %s has a 44x44 target" % path)
		check(result.get_global_rect().encloses(button.get_global_rect()), "Piano result %s stays on screen" % path)
	result.set_touch_enabled(false)
	await ticks(1)
	var back_songs := record(result.songs_requested)
	await tap_action(&"pause")
	check_eq(back_songs.size(), 1, "PianoResult emits songs_requested on Back/pause")
	result.queue_free()
	await ticks(1)

	# PianoPracticeEnd: finger-height buttons on touch, the card still on screen, desktop sizes back.
	var end := (load(PRACTICE_END_SCENE) as PackedScene).instantiate() as PianoPracticeEnd
	root.add_child(end)
	end.show_result({"kind": PianoRun.Kind.PHRASE, "perfect": 3, "good": 1, "phrase": 0, "total": 5, "accuracy": 0.8})
	await ticks(2)
	var end_buttons: Array[Button] = []
	for path: String in ["%Again", "%Demo", "%Full", "%Songs"]:
		end_buttons.append(end.get_node(path) as Button)
	var end_desktop := end_buttons[0].size.y
	check(end_desktop < 44.0, "Piano practice end keeps compact buttons on desktop (%.0f)" % end_desktop)
	end.set_touch_enabled(true)
	await ticks(2)
	for button in end_buttons:
		check(button.size.x >= 44.0 and button.size.y >= 44.0, "Piano practice end %s has a 44x44 target" % button.name)
		check(end.get_global_rect().encloses(button.get_global_rect()), "Piano practice end %s stays on screen" % button.name)
	check(end.get_global_rect().encloses((end.get_node("Card") as Control).get_global_rect()), "Piano practice end card fits the screen on touch")
	end.set_touch_enabled(false)
	await ticks(2)
	check_eq(end_buttons[0].size.y, end_desktop, "Piano practice end restores the desktop height")
	end.queue_free()
	await ticks(1)

	# The piano flow opens the practice end with the touch state (as it does the result).
	var local := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(local, TouchSettings.Mode.ON)
	var host := Control.new()
	host.size = Vector2(640, 360)
	root.add_child(host)
	var piano := PianoWiring.new(ModeController.new(), host)
	piano.settings = local
	var chart := PianoChart.load_song(PianoChart.SONG_IDS[0])
	var run := PianoRun.phrase_of(chart, &"easy", 0)
	piano._show_practice_end({"kind": PianoRun.Kind.PHRASE, "perfect": 3, "good": 1, "phrase": 0, "total": 5, "accuracy": 0.8}, run)
	await ticks(2)
	var shown := piano.screen as PianoPracticeEnd
	check(shown != null and (shown.get_node("%Again") as Button).size.y >= 44.0, "PianoWiring shows the practice end with touch-height buttons")
	TouchSettings.set_mode(local, TouchSettings.Mode.OFF)
	host.free()
	await ticks(1)

	# PianoDuetLobby switches E key hint cleanly on touch.
	var lobby := (load(DUET_LOBBY_SCENE) as PackedScene).instantiate() as PianoDuetLobby
	root.add_child(lobby)
	lobby.set_touch_enabled(true)
	lobby.show_song("Khát Vọng 20", "Dễ")
	await ticks(1)
	check(not (lobby.get_node("%Status") as Label).text.contains("bấm E"), "PianoDuetLobby omits bấm E on touch")
	lobby.set_touch_enabled(false)
	check((lobby.get_node("%Status") as Label).text.contains("bấm E"), "PianoDuetLobby restores bấm E on desktop")
	lobby.queue_free()
	await ticks(1)

	# PianoMailbox allows touch scrolling (MOUSE_FILTER_PASS), >= 44 px rows, and cancels tap if scrolled.
	var mail := (load(MAILBOX_SCENE) as PackedScene).instantiate() as PianoMailbox
	root.add_child(mail)
	mail.set_touch_enabled(true)
	mail.show_friends([{"id": 7, "name": "Lan"}, {"id": 8, "name": "Minh"}])
	await ticks(1)
	var row0 := mail.get_node("%List").get_child(0) as Button
	check_eq(row0.mouse_filter, Control.MOUSE_FILTER_PASS, "PianoMailbox rows pass events to ScrollContainer")
	check(row0.size.y >= 44.0, "PianoMailbox rows expand to >= 44 px on touch")
	var picked := record(mail.chosen)
	row0.button_down.emit()
	(mail.get_node("Card/Rows/Scroll") as ScrollContainer).scroll_started.emit()
	row0.pressed.emit()
	check(picked.is_empty(), "PianoMailbox cancels row tap when scroll_started runs")
	row0.button_down.emit()
	row0.pressed.emit()
	check_eq(picked, [[7]], "PianoMailbox emits chosen on clean tap after scroll")
	mail.queue_free()
	await ticks(1)

	# PianoCalibration ignores DEVICE_ID_EMULATION click.
	var cal := (load(CAL_SCENE) as PackedScene).instantiate() as PianoCalibration
	root.add_child(cal)
	cal.set_touch_enabled(true)
	cal.open(0)
	await ticks(1)
	var big_key := cal.get_node("%BigKey") as Control
	var emu_cal := InputEventMouseButton.new()
	emu_cal.button_index = MOUSE_BUTTON_LEFT
	emu_cal.pressed = true
	emu_cal.device = InputEvent.DEVICE_ID_EMULATION
	emu_cal.position = big_key.get_global_rect().get_center()
	cal._on_big_key_input(emu_cal)
	check_eq(cal.errors.size(), 0, "PianoCalibration ignores DEVICE_ID_EMULATION tap")
	cal.queue_free()
	await ticks(1)

	# PianoMenu safe-area for %TouchClose + AUTO first-touch switch on PianoMenu & PianoJam.
	TouchSettings.reset_session_touch()
	var auto_settings := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(auto_settings, TouchSettings.Mode.AUTO)
	var menu := (load(MENU_SCENE) as PackedScene).instantiate() as PianoMenu
	menu.settings = auto_settings
	root.add_child(menu)
	menu.setup([PianoChart.load_song(PianoChart.SONG_IDS[0])], false)
	await ticks(1)
	var tclose := menu.get_node("%TouchClose") as Control
	var top_bar := menu.get_node("Top") as Control
	var card := menu.get_node("Card") as Control
	var detail := menu.get_node("Detail") as Control
	var notch := {"left": 12.0, "top": 8.0, "right": 16.0, "bottom": 4.0}
	menu.apply_safe_area(notch)
	menu.apply_safe_area(notch)
	check_eq([top_bar.offset_left, top_bar.offset_top, top_bar.offset_right], [20.0, 10.0, 616.0], "PianoMenu Top bar applies safe-area without accumulating")
	check_eq([card.offset_left, card.offset_top, detail.offset_right, detail.offset_bottom], [20.0, 56.0, 616.0, 348.0], "PianoMenu Card & Detail respect safe-area insets")
	var first_touch := InputEventScreenTouch.new()
	first_touch.index = 0
	first_touch.pressed = true
	first_touch.position = Vector2(10, 10)
	root.push_input(first_touch, true)
	await ticks(1)
	check(tclose.visible, "PianoMenu enables touch UI on first screen touch in AUTO")
	var play := menu.get_node("%Play") as Button
	var duet := menu.get_node("%Duet") as Button
	check_eq(play.size.x, duet.size.x, "Solo and duet share the action row equally")
	(menu.get_node("%Listen") as Button).pressed.emit()
	await ticks(1)
	check((menu.get_node("%Preview") as PianoPreview).is_playing(), "Nghe thử starts PianoPreview")
	menu.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await ticks(1)
	check(not (menu.get_node("%Preview") as PianoPreview).is_playing(), "PianoMenu stops PianoPreview on Android app pause")
	menu.queue_free()
	await ticks(1)

	TouchSettings.reset_session_touch()
	var jam := (load(JAM_SCENE) as PackedScene).instantiate() as PianoJam
	jam.settings = auto_settings
	root.add_child(jam)
	await ticks(1)
	check((jam.get_node("%Hints") as Control).visible, "PianoJam starts with desktop hints in AUTO")
	root.push_input(first_touch, true)
	await ticks(1)
	check(not (jam.get_node("%Hints") as Control).visible, "PianoJam hides desktop hints on first screen touch in AUTO")
	jam.queue_free()
	await ticks(1)


func _test_shootout_touch() -> void:
	var shootout := (load(SHOOTOUT_SCENE) as PackedScene).instantiate() as Control
	root.add_child(shootout)
	await ticks(1)
	var pause_btn := shootout.get_node("Hud/%PauseButton") as Button
	check(pause_btn != null and pause_btn.visible, "ShootoutHud PauseButton is visible and tappable")
	shootout.queue_free()
	await ticks(1)
