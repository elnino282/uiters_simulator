extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/versus_touch_test.gd
## PD-068 Pha 2: VersusTouchHud on VersusScreen (visibility by TouchSettings, paused, spectator, tutorial DEMO with Pause alone / PLAY),
## driving LocalInput Intents (move, down, jump, throw, steal, dash, super), super highlight, pause button,
## and VersusTutorial SkipDemo button.

const VERSUS_SCENE := "res://scenes/minigames/basketball/versus.tscn"
const TUTORIAL_SCENE := "res://scenes/minigames/basketball/versus_tutorial.tscn"
const MODE_MENU_SCENE := "res://scenes/minigames/basketball/versus_mode_menu.tscn"
const COURT_MENU_SCENE := "res://scenes/minigames/basketball/court_menu.tscn"
const DIFFICULTY_SCENE := "res://scenes/minigames/basketball/versus_difficulty.tscn"
const LOBBY_SCENE := "res://scenes/minigames/basketball/versus_lobby.tscn"
const RESULT_SCENE := "res://scenes/minigames/basketball/versus_result.tscn"
const TEST_SETTINGS := "user://test_versus_touch_settings.cfg"


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	TouchSettings.reset_session_touch()
	await _test_versus_touch_hud()
	await _test_tutorial_touch()
	await _test_quick_and_menus_touch()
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
	await _test_button_layout(touch_hud)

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

	var stance := touch_hud.get_node("%DownBtn") as TouchActionButton
	var original_holder := screen.sim.holder
	var stance_rect := stance.get_global_rect()
	screen.sim.holder = screen.my_seat
	screen._refresh_touch_hud()
	check(stance.skin_texture == touch_hud.fake_texture and stance.label_text == "Giả ném", "Thủ shows the Giả ném art and caption while holding the ball")
	var shot_rect := throw_btn.get_global_rect()
	check(throw_btn.label_text == "Ném" and throw_btn.skin_texture != touch_hud.steal_texture, "The primary button shows Ném in possession")
	screen.sim.holder = -1
	screen._refresh_touch_hud()
	check(stance.label_text == "Thủ" and stance.get_global_rect() == stance_rect and stance.action == &"move_down",
			"Thủ returns in the same touch target with the same action when possession ends")
	check(throw_btn.label_text == "Cướp" and throw_btn.skin_texture == touch_hud.steal_texture and throw_btn.get_global_rect() == shot_rect
			and throw_btn.action == &"bb_throw", "The same primary button becomes Cướp and keeps the hold/release input")
	screen.sim.holder = original_holder

	# Super button highlights when energy is full.
	var super_btn := touch_hud.get_node("%SuperBtn") as TouchActionButton
	check(not super_btn.accent and super_btn.skin_texture == touch_hud.super_unready_texture, "SuperBtn starts grey")
	screen.sim.athletes[0].energy = screen.sim.params.energy_max
	screen._refresh_touch_hud()
	check(super_btn.accent and super_btn.skin_texture != touch_hud.super_unready_texture, "SuperBtn shows its color when energy is full")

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
	var pause_menu := screen._pause as VersusPause
	for path: String in ["%Resume", "%HowTo", "%Settings", "%Leave"]:
		var btn := pause_menu.get_node(path) as Button
		check(btn.size.y >= 44.0 and pause_menu.get_global_rect().encloses(btn.get_global_rect()),
				"Basketball pause %s is at least 44 px tall and on screen" % path)
	screen.resume()
	await ticks(1)
	check(touch_hud.visible, "VersusTouchHud returns on resume")
	screen.my_seat = -1
	screen._refresh_touch_hud()
	check(not touch_hud.visible, "VersusTouchHud hides for spectators")

	screen.queue_free()
	await ticks(1)


func _test_button_layout(hud: VersusTouchHud) -> void:
	var untouched := hud.get_global_rect()
	hud.apply_safe_area({"left": 24.0, "top": 7.0, "right": 32.0, "bottom": 10.0})
	await ticks(2)
	var safe := Rect2(untouched.position + Vector2(24, 7), untouched.size - Vector2(56, 17))
	var regions: Array[Rect2] = []
	for path: String in ["%LeftBtn", "%RightBtn", "%JumpBtn", "%DownBtn", "%ThrowBtn", "%DashBtn", "%SuperBtn"]:
		var button := hud.get_node(path) as TouchActionButton
		var rect := button.get_global_rect()
		check(button.skin_texture != null and rect.size == button.skin_texture.get_size(), "%s uses its skin at native size" % path)
		check(rect.size.x >= 44 and rect.size.y >= 44 and safe.encloses(rect), "%s stays touch-sized inside the safe area" % path)
		check(not regions.any(func(other: Rect2) -> bool: return rect.intersects(other)), "%s has a separate touch target" % path)
		regions.append(rect)
	var jump := hud.get_node("%JumpBtn") as TouchActionButton
	var stance := hud.get_node("%DownBtn") as TouchActionButton
	var move := hud.get_node("%LeftBtn") as TouchActionButton
	var shoot := hud.get_node("%ThrowBtn") as TouchActionButton
	check(jump.position.y < move.position.y and jump.get_parent() == move.get_parent(), "Nhảy sits above the movement buttons")
	check(jump.skin_caption_size == 0 and jump.get_child_count() == 0, "Nhảy shows only its arrow")
	check(hud.get_node_or_null("%StealBtn") == null, "The main button replaces the separate Cướp button")
	check(stance.position.y < shoot.position.y and stance.get_parent() == shoot.get_parent(), "Thủ sits above Ném on the right")
	check(shoot.size.x > stance.size.x and shoot.size.y > stance.size.y, "Ném has the largest touch target")
	for pressed: bool in [true, false]:
		for finger: int in 2:
			var touch := InputEventScreenTouch.new()
			touch.index = finger
			touch.pressed = pressed
			var button := move if finger == 0 else stance
			touch.position = button.get_global_rect().get_center()
			Input.parse_input_event(touch)
		await ticks(1)
		check(move.is_pressed() == pressed and stance.is_pressed() == pressed, "The two clusters accept separate fingers")
	hud.apply_safe_area({})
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
	var pause_btn := touch_hud.get_node("%PauseBtn") as TouchActionButton
	var throw_btn := touch_hud.get_node("%ThrowBtn") as TouchActionButton
	check(pause_btn.is_visible_in_tree() and not throw_btn.is_visible_in_tree()
			and not (touch_hud.get_node("%LeftBtn") as Control).is_visible_in_tree(),
			"During DEMO only the Pause button of VersusTouchHud shows")
	for down: bool in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.pressed = down
		tap.position = root.get_final_transform() * pause_btn.get_global_rect().get_center()
		Input.parse_input_event(tap)
		await ticks(2)
	check(tut.is_paused() and tut.phase == VersusTutorial.Phase.DEMO, "Tapping Pause during DEMO opens the lesson's pause")
	tut.resume()
	await ticks(2)
	check(pause_btn.is_visible_in_tree() and not throw_btn.is_visible_in_tree(), "and resuming the demo shows Pause alone again")
	skip_btn.pressed.emit()
	await ticks(2)
	check(tut.phase == VersusTutorial.Phase.PLAY, "SkipDemo moves tutorial to PLAY")
	check(not skip_btn.visible, "SkipDemo hides during PLAY")
	check(touch_hud.visible and throw_btn.is_visible_in_tree(), "VersusTouchHud shows its playing buttons during PLAY")
	tut.queue_free()
	await ticks(1)


func _test_quick_and_menus_touch() -> void:
	var local := LocalSettings.new(TEST_SETTINGS)
	TouchSettings.set_mode(local, TouchSettings.Mode.ON)

	# VersusModeMenu Quick + OfferQuick >= 44 px & real tap flow.
	var menu := (load(MODE_MENU_SCENE) as PackedScene).instantiate() as VersusModeMenu
	menu.enable_quick()
	menu.set_touch_enabled(true)
	root.add_child(menu)
	await ticks(2)
	for path: String in ["%Npc1v1", "%Friend1v1", "%Tutorial", "%Quick", "%OfferNo", "%OfferYes", "%OfferQuick"]:
		var btn := menu.get_node(path) as Button
		check(btn.size.y >= 44.0, "VersusModeMenu %s >= 44 px tall on touch (%s)" % [path, btn.size])
	var quicks := record(menu.quick_chosen)
	var quick_btn := menu.get_node("%Quick") as Button
	for down: bool in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.pressed = down
		tap.position = root.get_final_transform() * (quick_btn.get_global_rect().end - Vector2(4.0, 3.0))
		Input.parse_input_event(tap)
		await ticks(2)
	check_eq(quicks.size(), 1, "Tapping bottom edge of Thử 30 giây (%Quick) emits quick_chosen")
	menu.show_offer()
	await ticks(1)
	var offer_quick := menu.get_node("%OfferQuick") as Button
	for down: bool in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.pressed = down
		tap.position = root.get_final_transform() * (offer_quick.get_global_rect().end - Vector2(4.0, 3.0))
		Input.parse_input_event(tap)
		await ticks(2)
	check_eq(quicks.size(), 2, "Tapping OfferQuick inside Offer dialog emits quick_chosen")
	menu.set_touch_enabled(false)
	await ticks(1)
	check_eq(quick_btn.size.y, 33.0, "VersusModeMenu restores 33 px Quick button when touch is OFF")
	menu.queue_free()
	await ticks(1)

	# Versus Quick behavioral flow (DEMO_LABEL_TOUCH -> real tap SkipDemo -> PLAY -> Pause >= 44px -> QUICK_DONE -> Đấu ngay).
	var tut := (load(TUTORIAL_SCENE) as PackedScene).instantiate() as VersusTutorial
	root.add_child(tut)
	tut.screen.settings = local
	tut.set_touch_enabled(true)
	tut.start_quick(1)
	await ticks(2)
	var skip_btn := tut.get_node("%SkipDemo") as Button
	check_eq((tut.get_node("%Phase") as Label).text, VersusTutorial.DEMO_LABEL_TOUCH,
			"Versus Quick hides Enter hint in DEMO on touch")
	check_eq((tut.get_node("%Instruction") as Label).text, "Giữ Ném để ném, thả ra khi vạch chạy vào ô xanh",
			"Versus Quick shows touch Ném instruction instead of J key")
	var key_caps := (tut.get_node("%Keys") as HBoxContainer).get_children()
	check_eq(key_caps.size(), 1, "Quick lesson 1 has 1 control cap")
	check_eq((key_caps[0] as KeyCap).text, "Ném", "Quick lesson 1 KeyCap shows Ném instead of J on touch")
	check(skip_btn.size.y >= 44.0, "VersusTutorial SkipDemo >= 44 px tall on touch (%s)" % skip_btn.size)
	for down: bool in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.pressed = down
		tap.position = root.get_final_transform() * (skip_btn.get_global_rect().end - Vector2(4.0, 3.0))
		Input.parse_input_event(tap)
		await ticks(2)
	check(tut.phase == VersusTutorial.Phase.PLAY and (tut.screen.get_node("%TouchHud") as VersusTouchHud).visible,
			"Tapping SkipDemo moves Versus Quick to PLAY and shows TouchHud")
	tut.pause()
	await ticks(1)
	for ppath: String in ["%Resume", "%Replay", "%Skip", "%Chapters", "%Leave"]:
		check((tut.get_node(ppath) as Button).size.y >= 44.0, "VersusTutorial pause %s >= 44 px tall on touch" % ppath)
	tut.resume()
	tut.next_lesson()
	await ticks(1)
	check_eq((tut.get_node("%Instruction") as Label).text, "Giữ Thủ để đứng chắn: đối thủ lướt vào sẽ ngã và mất bóng",
			"Versus Quick lesson 2 shows touch Thủ instruction instead of S key")
	check_eq(((tut.get_node("%Keys") as HBoxContainer).get_child(0) as KeyCap).text, "Thủ",
			"Versus Quick lesson 2 KeyCap shows Thủ instead of S on touch")
	tut.next_lesson()
	await ticks(2)
	check(tut.phase == VersusTutorial.Phase.DONE and (tut.get_node("%DoneTitle") as Label).text == VersusTutorial.QUICK_DONE,
			"Completing 2 Quick lessons shows QUICK_DONE card")
	var play_btn := tut.get_node("%Play") as Button
	check(play_btn.size.y >= 44.0 and (tut.get_node("%DoneChapters") as Button).size.y >= 44.0,
			"VersusTutorial Done buttons >= 44 px tall on touch")
	var matched := record(tut.match_requested)
	for down: bool in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.pressed = down
		tap.position = root.get_final_transform() * (play_btn.get_global_rect().end - Vector2(4.0, 3.0))
		Input.parse_input_event(tap)
		await ticks(2)
	check_eq(matched.size(), 1, "Tapping Đấu ngay on QUICK_DONE card emits match_requested")
	tut.queue_free()
	await ticks(1)

	# CourtMenu, VersusDifficulty, VersusLobby, VersusResult >= 44 px buttons + desktop restore.
	var cmenu := (load(COURT_MENU_SCENE) as PackedScene).instantiate() as CourtMenu
	cmenu.set_touch_enabled(true)
	root.add_child(cmenu)
	await ticks(1)
	for path: String in ["%PlayShootout", "%PlayPractice", "%PlayVersus"]:
		check((cmenu.get_node(path) as Button).size.y >= 44.0, "CourtMenu %s >= 44 px tall on touch" % path)
	cmenu.set_touch_enabled(false)
	await ticks(1)
	check_eq((cmenu.get_node("%PlayShootout") as Button).size.y, 33.0, "CourtMenu restores 33 px height when touch is OFF")
	cmenu.queue_free()
	await ticks(1)

	var diff := (load(DIFFICULTY_SCENE) as PackedScene).instantiate() as VersusDifficulty
	diff.set_touch_enabled(true)
	root.add_child(diff)
	await ticks(1)
	for path: String in ["%Easy", "%Normal", "%Hard", "%Start"]:
		check((diff.get_node(path) as Button).size.y >= 44.0, "VersusDifficulty %s >= 44 px tall on touch" % path)
	diff.queue_free()
	await ticks(1)

	var lobby := (load(LOBBY_SCENE) as PackedScene).instantiate() as VersusLobby
	lobby.my_peer = 1
	lobby.set_touch_enabled(true)
	lobby.show_state({"mode": &"friend_1v1", "host": 1, "can_start": false, "rated": true, "confirm_npc": true,
			"seats": [{"seat": 0, "team": 0, "npc": false, "name": "Lan", "ready": true, "peer_id": 1, "elo": 1000, "look": ""},
			{"seat": 1, "team": 1, "npc": true, "name": "", "ready": false, "peer_id": 0, "elo": 0, "look": ""}],
			"candidates": [{"peer_id": 2, "name": "Huy"}]})
	root.add_child(lobby)
	await ticks(2)
	for path: String in ["%Switch", "%Ready", "%Start", "%ConfirmYes", "%ConfirmNo"]:
		check((lobby.get_node(path) as Button).size.y >= 44.0, "VersusLobby %s >= 44 px tall on touch" % path)
	var invite_btns := lobby.get_node("%People").find_children("*", "Button", true, false)
	check(invite_btns.size() == 1 and (invite_btns[0] as Button).size.y >= 44.0 and (invite_btns[0] as Button).size.x >= 44.0,
			"VersusLobby candidate Mời button >= 44x44 on touch")
	lobby.queue_free()
	await ticks(1)

	var vres := (load(RESULT_SCENE) as PackedScene).instantiate() as VersusResult
	vres.set_touch_enabled(true)
	root.add_child(vres)
	await ticks(1)
	for path: String in ["%Rematch", "%Leave"]:
		check((vres.get_node(path) as Button).size.y >= 44.0, "VersusResult %s >= 44 px tall on touch" % path)
	vres.set_touch_enabled(false)
	await ticks(1)
	check_eq((vres.get_node("%Rematch") as Button).size.y, 33.0, "VersusResult restores 33 px height when touch is OFF")
	vres.queue_free()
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
