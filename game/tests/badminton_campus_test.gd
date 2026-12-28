extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/badminton_campus_test.gd
## PD-074 part b: UIT Badminton on the campus, laid out like the head-football flow. The two court areas the owner
## named have their painted courts and a sign with a MinigameEntry each, at the edge of the area; E there opens Kiểu đấu in the MINIGAME mode (asking once
## whether to try Tập trả cầu: two shuttles to send back, nothing counted, then the Dễ computer). Đấu máy 1v1 → a level → Đã hiểu, vào trận starts a match in which the player's bd_*
## keys drive seat 0. Esc opens the shared pause (Cách chơi goes to the controls and back). The last point shows the
## shared result with both sides' statistics and reports the match; Đấu lại plays again, Rời sân gives the campus
## back. On a touch screen Cách chơi shows the Badminton touch controls and mini layout diagram, and starts the
## match with BadmintonTouchHud. The server's rules for a saved round (BadmintonScoreGame) take only a finished badminton score at a court.

const TEST_SETTINGS := "user://test_badminton_campus_settings.cfg"
const GAME_SCENE := "res://scenes/main/game.tscn"
const Page = BadmintonScreen.Page


## A connection that is always open and only counts what is sent; the test gives the server's answers.
class FakeNet extends NetClient:
	var results_sent: int = 0

	func is_online() -> bool:
		return true

	func open_round(_game: String, _court: StringName, _variant: String = "") -> void:
		pass

	func finish_round(_game: String, _summary: Dictionary) -> void:
		results_sent += 1


var game: GameShell
var gameplay: GameplayRoot
var badminton: BadmintonWiring
var _bot: BadmintonAI
var _reports: Array = []


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	game = (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	current_scene = game
	await ticks(3)
	gameplay = game.gameplay
	badminton = game.minigames.badminton
	badminton.match_finished.connect(func(court: StringName, summary: Dictionary) -> void: _reports.append([court, summary]))
	physics_frame.connect(_drive)
	_test_entries()
	await _test_nameplate_height()
	await _test_keys_idle()
	await _test_drill()
	await _test_drill_keyboard()
	await _test_lesson_two_keyboard()
	await _test_lesson_three_keyboard()
	await _test_flow()
	await _test_match()
	await _test_saving()
	await _test_late_answer()
	await _test_touch()
	physics_frame.disconnect(_drive)
	_test_server_rules()
	await _test_exported_layout()
	check(true, "Ran to the end")
	game.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


## Before each tick of the match: a computer player holds seat 0's buttons, as a person's keys would.
func _drive() -> void:
	var live := badminton.screen as BadmintonVersusScreen
	if _bot != null and live != null and live.page == Page.LIVE and live.sim != null:
		live.pressed_between_ticks = _bot.decide(live.sim)


func _entries() -> Array[MinigameEntry]:
	var found: Array[MinigameEntry] = []
	for entry in game.level_host.facade().minigame_entries:
		if entry.game_id == &"badminton":
			found.append(entry)
	return found


func _press(button: Node) -> void:
	(button as Button).pressed.emit()
	await ticks(2)


## The signs are placed for a nameplate CourtSigns.NAMEPLATE_TOP high: the player's real labels, with the longest
## title and a year badge, reach no higher (owner, 2026-12-02: the name hid the sign's tag at the E point).
func _test_nameplate_height() -> void:
	var labels := gameplay.player.get_node("OverheadLabels") as OverheadLabels
	var before := [labels.display_name(), labels.title(), labels.year()]
	labels.set_display_name("Hồ Ngọc Quỳnh Như")
	labels.set_title("Đạt chuẩn đầu ra ngoại ngữ")  # the longest title (item_title_english)
	labels.set_year(4)
	await ticks(2)
	var top := 0.0
	for part in ["Tag", "Title", "Badge"]:
		var control := labels.get_node(part) as Control
		if control.visible:
			top = minf(top, labels.position.y + control.position.y)
	check(-top <= CourtSigns.NAMEPLATE_TOP, "A nameplate with a title reaches %.0f px up, no higher than the signs allow (%.0f)" % [-top, CourtSigns.NAMEPLATE_TOP])
	labels.set_display_name(before[0])
	labels.set_title(before[1])
	labels.set_year(before[2])


func _test_entries() -> void:
	var entries := _entries()
	check_eq(entries.size(), 2, "Both badminton court areas have an entry")
	var places := load("res://data/minigames/badminton/courts.tres") as CourtAreas
	for i in entries.size():
		var entry := entries[i]
		check(entry.prompt == "Chơi cầu lông" and entry.court_id == StringName("loc_badminton_court_%d" % (i + 1)), "Entry %d is a badminton court" % (i + 1))
		var problem := CourtSigns.problem(entry, "Sân cầu lông")
		check(problem.is_empty(), "Entry %d stands at a Sân cầu lông sign at the edge of the area (%s)" % [i + 1, problem])
		var painted := game.level_host.current.get_node_or_null("BadmintonCourtMarkings%d" % (i + 1)) as Node2D
		check(painted != null and entry.global_position.distance_to(painted.global_position) > 60.0, "Entry %d is not in the middle of the painted courts" % (i + 1))
		check(CourtSigns.all_at_court(entry, places), "The server takes a player anywhere in reach of the sign of court %d as at the court" % (i + 1))
	var painted_courts := game.level_host.current.get_node("BadmintonCourtMarkings1") as Node2D
	check_eq([painted_courts.get_node("Mats").get_child_count(), painted_courts.get_node("Nets").get_child_count()], [1, 4], "One court is painted in each area, with its net and two posts")
	check(game.level_host.facade().play_spots.any(func(spot: Interactable) -> bool: return spot is MinigameEntry and (spot as MinigameEntry).game_id == &"badminton"),
			"A badminton court is one of the campus's play spots")


func _test_keys_idle() -> void:
	await tap_action(&"bd_swing")
	await tap_action(&"bd_dash")
	check(gameplay.modes.is_exploring() and not badminton.is_open(), "The badminton keys do nothing while exploring")


func _open_court(index: int = 0) -> VersusModeMenu:
	gameplay.player.global_position = _entries()[index].global_position + Vector2(0, 12)
	await ticks(6)
	await tap_action(&"interact")
	await ticks(2)
	return badminton.screen as VersusModeMenu


func _open_lesson(lesson_id: int = BadmintonDrillScreen.Lesson.RETURN, court_index: int = 0) -> BadmintonDrillScreen:
	var menu := await _open_court(court_index) as VersusModeMenu
	if menu == null:
		return null
	await _press(menu.get_node("%Drill"))
	var picker := badminton.screen as BadmintonLessonMenu
	if picker == null:
		return null
	await _press(picker.get_node(BadmintonLessonMenu.LESSON_BUTTONS[lesson_id]))
	return badminton.screen as BadmintonDrillScreen


## Tập trả cầu: from its button in Vào trận it opens the 3-lesson picker; in Bài 1, missed shuttles come again, the
## second one lands aside, and after it the card leads on. The server hears of none of it and nothing is kept.
func _test_drill() -> void:
	var menu := await _open_court() as VersusModeMenu
	check(menu != null and (menu.get_node("%Drill") as Button).text == "Tập trả cầu", "Vào trận offers Tập trả cầu")
	if menu == null:
		return
	await _press(menu.get_node("%Drill"))
	var picker := badminton.screen as BadmintonLessonMenu
	check(picker != null, "Tập trả cầu opens the lesson picker")
	if picker == null:
		return
	for idx in 3:
		var btn := picker.get_node(BadmintonLessonMenu.LESSON_BUTTONS[idx]) as Control
		check(Rect2(0, 0, 640, 360).encloses(btn.get_global_rect()), "Lesson %d button fits 640x360" % (idx + 1))
	check((picker.get_node("Cards/Lesson1Card/Row/Text/Title") as Label).text.contains("Di chuyển và trả cầu")
			and (picker.get_node("Cards/Lesson2Card/Row/Text/Title") as Label).text.contains("Bỏ nhỏ và phông cầu")
			and (picker.get_node("Cards/Lesson3Card/Row/Text/Title") as Label).text.contains("Trượt cứu cầu"),
			"Lesson picker lists all three lessons")
	await tap_action(&"pause")
	check(badminton.screen is VersusModeMenu, "Esc on lesson picker goes back to the court menu")
	await _press((badminton.screen as Control).get_node("%Drill"))
	picker = badminton.screen as BadmintonLessonMenu
	await _press(picker.get_node("%Lesson1"))
	var drill := badminton.screen as BadmintonDrillScreen
	check(drill != null and drill.page == Page.LIVE and drill.ai == null and drill.level == null, "It opens the drill, with nobody playing against")
	if drill == null:
		return
	check((drill.get_node("%Status") as Label).text.contains("J") and drill.court.show_reach and drill.shuttle_index == 0, "The first shuttle has a hint and the ring")
	check((drill.get_node("%Score") as Label).text == "Quả 1 / 2" and (drill.get_node("%Level") as Label).text == BadmintonDrillScreen.TITLE, "The strip says Bài 1 and which shuttle it is")
	check(Rect2(0, 0, 640, 360).encloses((drill.get_node("%Status") as Control).get_global_rect()), "The shuttle 1 hint fits the screen")
	# Nobody swings: it comes to the player, falls, and is fed again.
	var first := drill.sim
	var said: Array[String] = []
	drill.court.shouted.connect(func(word: String, _at: Vector2, _colour: Color) -> void: said.append(word))
	var reached := false
	var count := 0
	while drill.sim == first and count < 600:
		await physics_frame
		reached = reached or drill.court.in_reach
		count += 1
	check(reached and first.point_winner == 1 and drill.sim != first and drill.shuttle_index == 0 and drill.page == Page.LIVE, "A shuttle missed is fed again, at once")
	check(said == ["THỬ LẠI NÀO!"], "Nobody scores: it says to try again (%s)" % [said])
	said.clear()
	# Leaving the window and coming back.
	drill.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(drill.page == Page.PAUSED and (drill.get_node("VersusPause") as Control).visible, "Leaving the window pauses it")
	await _press(drill.get_node("VersusPause").get_node("%Resume"))
	# Standing still and swinging once when the ring shows is enough for the first shuttle, quickly or slowly.
	for delay: int in [2, 12, 20]:
		drill.start()
		var model := drill.sim
		var since := -1
		count = 0
		while drill.sim == model and count < 600:
			since = since + 1 if since >= 0 else (0 if drill.court.in_reach else -1)
			drill.pressed_between_ticks = BadmintonPlayer.Action.SWING if since == delay else 0
			await physics_frame
			count += 1
		check(drill.shuttle_index == 1, "One swing %d ticks after the ring sends the first shuttle back" % delay)
	check(said.count("QUA LƯỚI RỒI!") == 3 and not said.has("ĂN ĐIỂM!"), "A return that lands in is called over the net (%s)" % [said])
	drill._update_hud()
	check(not drill.court.show_reach and (drill.get_node("%Status") as Label).text == BadmintonDrillScreen.MOVE_HINT_FORMAT % ["A/D", "bấm J"],
			"The second shuttle hides the yellow ring and shows the short keyboard move hint")
	check((drill.get_node("%Score") as Label).text == "Quả 2 / 2", "The strip advances to Quả 2 / 2")
	# Missing shuttle 2 replays shuttle 2 instead of resetting to shuttle 1.
	var second_model := drill.sim
	count = 0
	while drill.sim == second_model and count < 600:
		await physics_frame
		count += 1
	check(drill.sim != second_model and drill.shuttle_index == 1 and drill.page == Page.LIVE,
			"Missing shuttle 2 replays shuttle 2 without resetting to shuttle 1")
	while drill.sim.phase == BadmintonMatch.Phase.SERVE:
		await physics_frame
	var flight: PackedVector2Array = drill.sim.forecast().points
	var lands := flight[flight.size() - 1].x
	check(absf(lands - drill.sim.players[0].feet.x) > 50.0 and lands > BadmintonMatch.LINE_LEFT and lands < BadmintonMatch.NET_X, "And lands a few steps aside (%.0f)" % lands)
	_bot = BadmintonAI.new(load("res://data/minigames/badminton/ai_hard.tres"), 0, 5)
	count = 0
	while drill.page == Page.LIVE and count < 6000:
		await physics_frame
		count += 1
	_bot = null
	await ticks(1)
	check(drill.page == Page.RESULT and (drill.get_node("%Break") as Control).is_visible_in_tree(), "Sending both back shows the card")
	check((drill.get_node("%Continue") as Button).text == "Vào trận máy Dễ" and (drill.get_node("%Continue") as Button).is_visible_in_tree(), "It leads to a match against the Dễ computer")
	var card := (drill.get_node("Shade/Center/Panel") as Control).get_global_rect()
	check(Rect2(0, 0, 640, 360).encloses(card), "The card fits the screen (%s)" % card)
	var kept := LocalSettings.new(TEST_SETTINGS)
	check(_reports.is_empty() and int(kept.value("badminton", "longest_rally", 0)) == 0 and int(kept.value("badminton", "stars_easy", 0)) == 0,
			"Nothing of the drill is reported or kept")
	await _press(drill.get_node("%Replay"))
	check(drill.page == Page.LIVE and drill.shuttle_index == 0 and not (drill.get_node("%Shade") as Control).visible, "Tập lại starts over")
	drill._finish()
	await tap_action(&"pause")
	check(badminton.screen is BadmintonLessonMenu, "Esc on the card goes back to the lesson picker")
	await _press((badminton.screen as Control).get_node("%Lesson1"))
	drill = badminton.screen as BadmintonDrillScreen
	check(drill != null, "Lesson picker opens Bài 1 again")
	await tap_action(&"pause")
	await _press(drill.get_node("VersusPause").get_node("%Leave"))
	check(badminton.screen is BadmintonLessonMenu, "Leaving mid-drill returns to the lesson picker")
	# Leaving mid-drill from shuttle 2 and re-entering from court 2 restarts at shuttle 1.
	await _press((badminton.screen as Control).get_node("%Lesson1"))
	drill = badminton.screen as BadmintonDrillScreen
	drill.shuttle_index = 1
	drill._set_up()
	await tap_action(&"pause")
	await _press(drill.get_node("VersusPause").get_node("%Leave"))
	badminton.close()
	var menu2 := await _open_court(1) as VersusModeMenu
	check(menu2 != null and (menu2.get_node("%Drill") as Button).text == "Tập trả cầu", "Court 2 also offers Tập trả cầu")
	await _press(menu2.get_node("%Drill"))
	var picker2 := badminton.screen as BadmintonLessonMenu
	check(picker2 != null, "Court 2 opens the 3-lesson picker")
	await _press(picker2.get_node("%Lesson1"))
	drill = badminton.screen as BadmintonDrillScreen
	check(drill != null and drill.shuttle_index == 0 and drill.court.show_reach,
			"Re-entering from court 2 after leaving mid-drill restarts at shuttle 1")
	drill._finish()
	await _press(drill.get_node("%Continue"))
	var live := badminton.screen as BadmintonVersusScreen
	check(live != null and not live is BadmintonDrillScreen and live.level.level_id == &"easy", "Vào trận máy Dễ starts that match")
	await tap_action(&"pause")
	await _press(live.get_node("VersusPause").get_node("%Leave"))
	check(not badminton.is_open() and gameplay.modes.is_exploring(), "And the match leaves as usual")


## Completes both shuttles of Bài 1 using real InputEventKey events (A/D and J via InputMap), without touching
## pressed_between_ticks, _set_up() or _finish().
func _test_drill_keyboard() -> void:
	var held: Dictionary = {}
	var menu := await _open_court() as VersusModeMenu
	check(menu != null and (menu.get_node("%Drill") as Button).text == "Tập trả cầu", "Keyboard drill: court menu offers Tập trả cầu")
	if menu == null:
		return
	await _press(menu.get_node("%Drill"))
	var picker := badminton.screen as BadmintonLessonMenu
	check(picker != null, "Keyboard drill: opens lesson picker")
	if picker == null:
		return
	await _press(picker.get_node("%Lesson1"))
	var drill := badminton.screen as BadmintonDrillScreen
	check(drill != null and drill.page == Page.LIVE and not drill.touch_enabled and drill.shuttle_index == 0
			and (drill.get_node("%Score") as Label).text == "Quả 1 / 2",
			"Keyboard drill: opens PC Bài 1 at Quả 1 / 2")
	if drill == null:
		return
	var bot_was := _bot
	_bot = null
	# Shuttle 1: stand still, wait for the yellow ring, press J and verify HUD advances to Quả 2 / 2.
	var shuttle1_sim := drill.sim
	var start_x := drill.sim.players[0].feet.x
	var count := 0
	while drill.page == Page.LIVE and drill.sim == shuttle1_sim and not drill.court.in_reach and count < 600:
		await physics_frame
		count += 1
	check(drill.court.show_reach and drill.court.in_reach, "Keyboard drill: shuttle 1 shows the yellow ring in reach")
	check(absf(drill.sim.players[0].feet.x - start_x) <= 0.1, "Keyboard drill: player stands still for shuttle 1")
	if drill.court.in_reach:
		_set_key(held, KEY_J, true)
		await physics_frame
		_set_key(held, KEY_J, false)
	count = 0
	while drill.page == Page.LIVE and drill.sim == shuttle1_sim and drill.shuttle_index == 0 and count < 600:
		await physics_frame
		count += 1
	await ticks(2)
	check(drill.page == Page.LIVE and drill.shuttle_index == 1 and not drill.court.show_reach
			and (drill.get_node("%Score") as Label).text == "Quả 2 / 2",
			"Keyboard drill: J returns shuttle 1 and advances HUD to Quả 2 / 2")
	if drill.page == Page.LIVE and drill.shuttle_index == 1:
		# Shuttle 2: wait until the feeder sends it, hold A or D toward the landing spot, then press J in reach.
		var shuttle2_sim := drill.sim
		count = 0
		while drill.page == Page.LIVE and drill.sim == shuttle2_sim and drill.sim.phase == BadmintonMatch.Phase.SERVE and count < 600:
			await physics_frame
			count += 1
		var shuttle2_start_x := drill.sim.players[0].feet.x
		var max_move := 0.0
		var moved_key: Key = KEY_NONE
		var swung := false
		var swing_ticks := 0
		count = 0
		while drill.page == Page.LIVE and drill.sim == shuttle2_sim and count < 600:
			if swing_ticks > 0:
				swing_ticks -= 1
				if swing_ticks == 0:
					_set_key(held, KEY_J, false)
			var flight: Dictionary = drill.sim.forecast()
			var points: PackedVector2Array = flight.points
			var in_hit_window := false
			if not swung and not bool(flight.dead) and drill.sim.last_hitter != 0 and not points.is_empty():
				var lands := points[points.size() - 1].x
				var target_x := clampf(lands - BadmintonDrillScreen.FRONT, BadmintonMatch.LINE_LEFT + 16.0, BadmintonMatch.NET_X - 24.0)
				var dx := target_x - drill.sim.players[0].feet.x
				if dx > 4.0:
					_set_key(held, KEY_A, false)
					_set_key(held, KEY_D, true)
					moved_key = KEY_D
				elif dx < -4.0:
					_set_key(held, KEY_D, false)
					_set_key(held, KEY_A, true)
					moved_key = KEY_A
				else:
					_set_key(held, KEY_A, false)
					_set_key(held, KEY_D, false)
				for i in range(drill.sim.params.windup_ticks, mini(drill.sim.params.windup_ticks + drill.sim.params.active_ticks, points.size())):
					if drill.sim.in_reach(0, points[i]):
						in_hit_window = true
						break
				if in_hit_window:
					_set_key(held, KEY_A, false)
					_set_key(held, KEY_D, false)
					_set_key(held, KEY_J, true)
					swung = true
					swing_ticks = 1
			await physics_frame
			max_move = maxf(max_move, absf(drill.sim.players[0].feet.x - shuttle2_start_x))
			count += 1
		_release_keys(held)
		await ticks(2)
		check(moved_key in [KEY_A, KEY_D] and max_move > 20.0,
				"Keyboard drill: A/D moved player toward shuttle 2 (key %d, %.1f px)" % [moved_key, max_move])
		check(swung, "Keyboard drill: pressed J inside shuttle 2 reach window")
		check(drill.page == Page.RESULT and (drill.get_node("%Break") as Control).is_visible_in_tree()
				and (drill.get_node("%BreakHeading") as Label).text == BadmintonDrillScreen.DONE,
				"Keyboard drill: completing shuttle 2 shows the result card")
	_release_keys(held)
	await ticks(1)
	check(not Input.is_action_pressed(&"bd_left") and not Input.is_action_pressed(&"bd_right")
			and not Input.is_action_pressed(&"bd_swing"),
			"Keyboard drill: releases all A/D/J keys after completion")
	_bot = bot_was
	badminton.close()
	await ticks(2)


func _set_key(held: Dictionary, key: Key, pressed: bool) -> void:
	if bool(held.get(key, false)) == pressed:
		return
	held[key] = pressed
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _release_keys(held: Dictionary) -> void:
	for key: Key in held.keys():
		_set_key(held, key, false)


func _wait_in_reach(drill: BadmintonDrillScreen, sim_ref: BadmintonMatch, max_ticks: int = 600) -> bool:
	var count := 0
	while drill.page == Page.LIVE and drill.sim == sim_ref and count < max_ticks:
		var pts: PackedVector2Array = drill.sim.forecast().points
		for i in range(drill.sim.params.windup_ticks, mini(drill.sim.params.windup_ticks + drill.sim.params.active_ticks, pts.size())):
			if drill.sim.in_reach(0, pts[i]):
				return true
		await physics_frame
		count += 1
	return false


func _swing_with_direction(held: Dictionary, drill: BadmintonDrillScreen, sim_ref: BadmintonMatch, dir_key: Key, delay_ticks: int) -> void:
	for _i in delay_ticks:
		if drill.page != Page.LIVE or drill.sim != sim_ref:
			return
		await physics_frame
	if dir_key != KEY_NONE:
		_set_key(held, dir_key, true)
	_set_key(held, KEY_J, true)
	await physics_frame
	_set_key(held, KEY_J, false)
	var count := 0
	while drill.page == Page.LIVE and drill.sim == sim_ref and count < 600:
		await physics_frame
		count += 1
	if dir_key != KEY_NONE:
		_set_key(held, dir_key, false)


## Lesson 2 (Bỏ nhỏ và phông cầu): neutral J fails step 0; holding D+J drops into DROP_ZONE and advances; holding A+J
## clears into CLEAR_ZONE and finishes; Tập lại restarts lesson 2.
func _test_lesson_two_keyboard() -> void:
	var held: Dictionary = {}
	var drill := await _open_lesson(BadmintonDrillScreen.Lesson.PLACE, 0)
	check(drill != null and drill.lesson == BadmintonDrillScreen.Lesson.PLACE and drill.court.target_zone == BadmintonDrillScreen.DROP_ZONE,
			"Lesson 2: opens from lesson picker with drop target zone")
	if drill == null:
		return
	check((drill.get_node("%Level") as Label).text == BadmintonDrillScreen.PLACE_TITLE
			and (drill.get_node("%Score") as Label).text == "Quả 1 / 2",
			"Lesson 2: strip shows title and Quả 1 / 2")
	# Wrong shot: neutral J does not pass step 0 (drop shot required).
	var wrong_sim := drill.sim
	check(await _wait_in_reach(drill, wrong_sim), "Lesson 2: shuttle enters reach for neutral swing check")
	await _swing_with_direction(held, drill, wrong_sim, KEY_NONE, 4)
	await ticks(2)
	check(drill.shuttle_index == 0 and drill.page == Page.LIVE and (drill.get_node("%Status") as Label).text.contains("Chưa đúng cú bỏ nhỏ"),
			"Lesson 2: neutral swing replays step 0 with drop feedback")
	# Correct step 0: hold D (toward net) + J simultaneously.
	var drop_sim := drill.sim
	check(await _wait_in_reach(drill, drop_sim), "Lesson 2: shuttle enters reach for drop shot")
	await _swing_with_direction(held, drill, drop_sim, KEY_D, 4)
	await ticks(2)
	check(drill.shuttle_index == 1 and drill.page == Page.LIVE
			and drill.court.target_zone == BadmintonDrillScreen.CLEAR_ZONE
			and (drill.get_node("%Score") as Label).text == "Quả 2 / 2",
			"Lesson 2: D+J drops into near zone and advances to Quả 2 / 2 with clear zone")
	# Correct step 1: hold A (away from net) + J simultaneously at Good/Perfect window (delay 10 ticks).
	var clear_sim := drill.sim
	check(await _wait_in_reach(drill, clear_sim), "Lesson 2: shuttle enters reach for clear shot")
	await _swing_with_direction(held, drill, clear_sim, KEY_A, 10)
	await ticks(2)
	check(drill.page == Page.RESULT and (drill.get_node("%BreakHeading") as Label).text == BadmintonDrillScreen.PLACE_DONE,
			"Lesson 2: A+J clears into deep zone and finishes")
	check(drill.court.target_zone.x < 0.0, "Lesson 2: hides target zone on completion card")
	await _press(drill.get_node("%Replay"))
	check(drill.page == Page.LIVE and drill.lesson == BadmintonDrillScreen.Lesson.PLACE and drill.shuttle_index == 0,
			"Lesson 2: Tập lại replays lesson 2 from step 0")
	_release_keys(held)
	await ticks(1)
	check(not Input.is_action_pressed(&"bd_left") and not Input.is_action_pressed(&"bd_right")
			and not Input.is_action_pressed(&"bd_swing"),
			"Lesson 2: releases all A/D/J keys")
	check(_reports.is_empty(), "Lesson 2: reports nothing to server")
	badminton.close()
	await ticks(2)


## Lesson 3 (Trượt cứu cầu): standing J misses, slide-only miss replays with full stamina, and D+Shift saves validly.
func _test_lesson_three_keyboard() -> void:
	var held: Dictionary = {}
	var drill := await _open_lesson(BadmintonDrillScreen.Lesson.SAVE, 1)
	check(drill != null and drill.lesson == BadmintonDrillScreen.Lesson.SAVE and drill.page == Page.LIVE,
			"Lesson 3: opens directly from court 2 lesson picker")
	if drill == null:
		return
	check((drill.get_node("%Level") as Label).text == BadmintonDrillScreen.SAVE_TITLE
			and (drill.get_node("%Score") as Label).text == "Quả 1 / 1"
			and not drill.court.show_reach,
			"Lesson 3: strip shows title, Quả 1 / 1 and hides normal reach ring")
	# Attempt 1: standing still and pressing J across the feed cannot save it.
	var swing_sim := drill.sim
	var count := 0
	while drill.page == Page.LIVE and drill.sim == swing_sim and drill.sim.phase == BadmintonMatch.Phase.SERVE and count < 120:
		await physics_frame
		count += 1
	count = 0
	while drill.page == Page.LIVE and drill.sim == swing_sim and count < 200:
		if count in [12, 24]:
			_set_key(held, KEY_J, true)
		elif count in [14, 26]:
			_set_key(held, KEY_J, false)
		await physics_frame
		count += 1
	_release_keys(held)
	await ticks(2)
	check(drill.page == Page.LIVE and drill.sim != swing_sim and drill.shuttle_index == 0,
			"Lesson 3: standing J-only attempt misses and replays")
	check_eq(drill.sim.players[0].stamina, drill.sim.params.stamina_max,
			"Lesson 3: retry restores full stamina")
	# Attempt 2: sliding too early (before the feed starts) misses, spends stamina, then retry restores full stamina.
	var miss_sim := drill.sim
	count = 0
	while drill.page == Page.LIVE and drill.sim == miss_sim and drill.sim.phase == BadmintonMatch.Phase.SERVE and count < 120:
		await physics_frame
		count += 1
	var stam_before_miss := drill.sim.players[0].stamina
	# Slide backward (A+Shift) so it misses completely.
	_set_key(held, KEY_A, true)
	_set_key(held, KEY_SHIFT, true)
	await ticks(2)
	_set_key(held, KEY_SHIFT, false)
	_set_key(held, KEY_A, false)
	check(drill.sim.players[0].stamina < stam_before_miss, "Lesson 3: slide still spends real stamina inside simulation")
	count = 0
	while drill.page == Page.LIVE and drill.sim == miss_sim and count < 240:
		await physics_frame
		count += 1
	await ticks(2)
	check(drill.page == Page.LIVE and drill.sim != miss_sim and drill.sim.players[0].stamina == drill.sim.params.stamina_max,
			"Lesson 3: missed slide replays with stamina restored to max")
	# Attempt 3: hold D + press Shift at the low feed window -> saves and completes Lesson 3.
	var save_sim := drill.sim
	count = 0
	while drill.page == Page.LIVE and drill.sim == save_sim and drill.sim.phase == BadmintonMatch.Phase.SERVE and count < 120:
		await physics_frame
		count += 1
	count = 0
	while drill.page == Page.LIVE and drill.sim == save_sim and count < 240:
		if count == 12:
			_set_key(held, KEY_D, true)
			_set_key(held, KEY_SHIFT, true)
		elif count == 14:
			_set_key(held, KEY_SHIFT, false)
			_set_key(held, KEY_D, false)
		await physics_frame
		count += 1
	_release_keys(held)
	await ticks(2)
	check(drill.page == Page.RESULT and (drill.get_node("%BreakHeading") as Label).text == BadmintonDrillScreen.SAVE_DONE,
			"Lesson 3: D+Shift slide save returns shuttle and finishes")
	await _press(drill.get_node("%Replay"))
	check(drill.page == Page.LIVE and drill.lesson == BadmintonDrillScreen.Lesson.SAVE and drill.shuttle_index == 0,
			"Lesson 3: Tập lại replays lesson 3")
	_release_keys(held)
	await ticks(1)
	check(not Input.is_action_pressed(&"bd_left") and not Input.is_action_pressed(&"bd_right")
			and not Input.is_action_pressed(&"bd_swing") and not Input.is_action_pressed(&"bd_dash"),
			"Lesson 3: releases all A/D/J/Shift keys")
	check(_reports.is_empty(), "Lesson 3: reports nothing to server")
	badminton.close()
	await ticks(2)


## The result page says what is known of the saving, and never holds Đấu lại back.
func _test_saving() -> void:
	badminton.settings.set_value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, true)
	await _open_court()
	badminton.difficulty = &"easy"
	badminton._start_match()
	var live := badminton.screen as BadmintonVersusScreen
	check(live.court.reduced_motion, "Cài đặt's less motion reaches the badminton court")
	badminton.settings.set_value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, false)
	live.sim.score = PackedInt32Array([11, 2])
	live.sim.winner = 0
	live._show_break(true)
	await ticks(2)
	var result := badminton.screen as VersusResult
	check_eq((result.get_node("%Rewards") as RewardStrip).text(), "Ngoại tuyến · kết quả không lưu", "Offline it says the result is not saved")
	check(Rect2(0, 0, 640, 360).encloses((result.get_node("Center/Card") as Control).get_global_rect()), "The card with the line fits the screen")
	badminton.close()
	_reports.clear()


## The page tells what its own match brought (PX-21): the stars, and nothing of an earlier match's answer.
func _test_late_answer() -> void:
	var real := badminton._net
	var net := FakeNet.new()
	badminton.bind_net(net)
	badminton.settings.set_value(BadmintonWiring.SETTINGS_SECTION, "marks_easy", 0)
	await _open_court()
	badminton.difficulty = &"easy"
	badminton._start_match()
	await _end_match()
	_answer(net, {"saved": true})
	check(_told().begins_with("Sao mới ở mức Dễ: "), "The first win tells its stars (%s)" % _told())
	await _press(badminton.screen.get_node("%Rematch"))
	await _end_match()
	await _press(badminton.screen.get_node("%Rematch"))
	check(badminton.screen is BadmintonVersusScreen, "Đấu lại starts the next match with an answer still missing")
	await _end_match()
	check_eq(net.results_sent, 3, "Each match is sent once")
	_answer(net, {"saved": true})
	check_eq(_told(), "Đang lưu…", "The earlier match's answer does not say this one was saved")
	check(not (badminton.screen.get_node("%Rematch") as Button).disabled, "and Đấu lại stays open")
	_answer(net, {"saved": false, "reason": ServerScores.Refusal.IMPOSSIBLE})
	check_eq(_told(), GameReport.REFUSED_OTHER, "This one's own answer does")
	await _press(badminton.screen.get_node("%Rematch"))
	await _end_match()
	_answer(net, {"saved": true})
	check_eq(_told(), "", "The same stars again are not news")
	badminton.close()
	badminton._net = real
	badminton.report.bind_net(real)
	net.free()
	_reports.clear()


func _told() -> String:
	return (badminton.screen.get_node("%Rewards") as RewardStrip).text()


## Ends the match on show 11–2.
func _end_match() -> void:
	var live := badminton.screen as BadmintonVersusScreen
	live.sim.score = PackedInt32Array([11, 2])
	live.sim.winner = 0
	live._show_break(true)
	await ticks(2)


func _answer(net: NetClient, answer: Dictionary) -> void:
	net.round_result.emit(answer.merged({"game": BadmintonScoreGame.GAME}))


func _test_flow() -> void:
	var menu := await _open_court()
	check(menu != null and gameplay.modes.current() == ModeController.Mode.MINIGAME, "E at a court opens Kiểu đấu in MINIGAME")
	if menu == null:
		return
	check_eq(badminton.court_id, &"loc_badminton_court_1", "It opened for the court the player stands at")
	check((menu.get_node("TitleFrame/Heading") as Label).text == "Sân cầu lông", "Vào trận is the badminton one")
	check(menu.get_node("CourtBack") is BadmintonCourtView and (menu.get_node("CourtBack") as BadmintonCourtView).athletes.is_empty(), "The badminton court is the backdrop, with nobody on it")
	check((menu.get_node("%Friend1v1") as Button).disabled, "Out of a room there is nobody to play")
	await _press(menu.get_node("%Tutorial"))
	var read := badminton.screen as VersusHowTo
	check(read != null and (read.get_node("Panel/Rows/Rules") as Label).text.contains("Chạm 11"), "Cách chơi opens the controls and badminton's rules to read")
	check((read.get_node("Panel/Rows/Columns/Right/Dash/Row/Name") as Label).text == "Trượt cứu cầu", "It names the slide on Shift")
	await tap_action(&"pause")
	check(badminton.screen is VersusModeMenu, "Esc on Cách chơi goes back to Kiểu đấu")
	await tap_action(&"pause")
	check(not badminton.is_open() and gameplay.modes.is_exploring(), "Esc on Kiểu đấu gives the campus back")
	menu = await _open_court(1)
	check_eq(badminton.court_id, &"loc_badminton_court_2", "The other court opens too")
	check((menu.get_node("%Npc1v1") as Button).text == "Chơi ngay · Minh (Dễ)", "Chơi ngay names the rival; Dễ at first")
	badminton.next_seed = 21
	await _press(menu.get_node("%Npc1v1"))
	check_eq(badminton.difficulty, &"easy", "The level lit is played")


func _test_match() -> void:
	var live := badminton.screen as BadmintonVersusScreen
	check(live != null and live.page == Page.LIVE and live.level != null and live.level.level_id == &"easy", "Chơi ngay starts a match at the chosen level")
	if live == null:
		return
	check(live.get_node("%HUD").visible and not live.get_node("%Shade").visible and live.sim.phase == BadmintonMatch.Phase.COUNTDOWN, "The match opens on its 3-2-1, with no card of the playtest scene")
	var hints := live.get_node_or_null("Coach") as MatchCoach
	check(hints != null and hints.visible and hints.get_global_rect().position.y > BadmintonMatch.FLOOR + 2.0, "The first match's hints lie under the players' feet")
	check_eq(live.settings_path, TEST_SETTINGS, "Stars and records go to the shell's settings file")
	check(gameplay.modes.current() == ModeController.Mode.MINIGAME, "The campus stays held while the match runs")
	_bot = BadmintonAI.new(load("res://data/minigames/badminton/ai_hard.tres"), 0, 5)
	await ticks(150)
	check(live.sim.ticks > 100 and live.sim.phase != BadmintonMatch.Phase.COUNTDOWN, "The match runs")
	# The score strip (playtest 2026-11-28: the Web build showed Tạm dừng at the top left and no score).
	var strip := (live.get_node("%HUD/Strip") as Control).get_global_rect()
	var score := (live.get_node("%Score") as Control).get_global_rect()
	var pause_rect := (live.get_node("%Pause") as Control).get_global_rect()
	check_eq(strip, Rect2(0, 0, 640, 32), "The score strip spans the top of the screen")
	check_eq(score, Rect2(0, 0, 640, 32), "The score is centred in the strip")
	check_eq(pause_rect, Rect2(588, 8, 44, 44), "The square pause key sits in the top right corner")
	check((live.get_node("%Score") as Label).text.begins_with("Bạn"), "The strip shows the score")
	# Esc: the shared pause, Cách chơi and back.
	var at := live.sim.ticks
	await tap_action(&"pause")
	var pause := live.get_node_or_null("VersusPause") as Control
	check(live.page == Page.PAUSED and pause != null and pause.visible, "Esc opens the shared pause")
	await ticks(10)
	check_eq(live.sim.ticks, at, "The match waits while paused")
	check(hints != null and not hints.is_physics_processing(), "and so do the first match's hints")
	await PauseSettingsCheck.check_over_match(self, game, pause, "Badminton")
	check(live.page == Page.PAUSED and live.sim.ticks == at, "Badminton: the match is still paused after Cài đặt")
	await _press(pause.get_node("%HowTo"))
	var controls := live.get_node_or_null("BadmintonHowTo") as Control
	check(controls != null and controls.visible and not pause.visible, "Cách chơi opens the controls over the match")
	await tap_action(&"pause")
	check(pause.visible and not controls.visible and live.page == Page.PAUSED, "Esc on the controls goes back to the pause")
	await _press(pause.get_node("%Resume"))
	check(live.page == Page.LIVE and not pause.visible and hints.is_physics_processing(), "Tiếp tục carries on")
	var count := 0
	while badminton.screen == live and count < 40000:
		await physics_frame
		count += 1
	await ticks(2)
	var result := badminton.screen as VersusResult
	check(result != null, "The last point shows the shared result")
	if result == null:
		return
	check_eq(_reports.size(), 1, "The match is reported once")
	var summary: Dictionary = _reports[0][1]
	check(_reports[0][0] == &"loc_badminton_court_2" and summary.difficulty == "easy" and summary.my_team == 0 and summary.rated == false, "The report says where and at which level")
	check(BadmintonScoreGame.new().is_possible(summary, "easy"), "The report is a round the server would take (%s)" % [summary.score])
	check(summary.stats.has("perfects") and summary.stats.has("whiffs") and summary.opponent_stats.has("hits"), "Both sides' statistics are in it, by plain names")
	check_eq((result.get_node("%Score") as Label).text, "%d – %d" % [summary.score[0], summary.score[1]], "The result shows the score")
	check(not result.stat_keys.has(""), "No empty stat key: the Web export drops an override that starts with one")
	check_eq((result.get_node("%ShotsValue") as Label).text, "%d/%d" % [summary.stats.perfects, summary.stats.hits], "It shows the player's Perfect contacts of its contacts")
	check_eq((result.get_node("%BlocksTheirs") as Label).text, str(summary.opponent_stats.whiffs), "And the rival's whiffs")
	check_eq((result.get_node("%Opponent") as Label).text, "Minh", "The rival is named")
	var kept := LocalSettings.new(TEST_SETTINGS)
	check(int(kept.value("badminton", "longest_rally", 0)) > 0, "The longest rally is kept on the device")
	if int(summary.winner) == 0:
		check(int(kept.value("badminton", "marks_easy", 0)) & StarRules.WIN, "A win keeps its stars")
	_bot = null
	await _press(result.get_node("%Rematch"))
	var again := badminton.screen as BadmintonVersusScreen
	check(again != null and again != live and again.page == Page.LIVE, "Đấu lại starts a new match")
	await tap_action(&"pause")
	await _press(again.get_node("VersusPause").get_node("%Leave"))
	check(not badminton.is_open() and gameplay.modes.is_exploring(), "Rời trận gives the campus back")



## On a touch screen Cách chơi shows the touch controls & diagram, lets the player start into BadmintonTouchHud,
## and Cách chơi from the pause also shows the touch controls.
func _test_touch() -> void:
	TouchSettings.set_mode(badminton.settings, TouchSettings.Mode.ON)
	var menu := await _open_court()
	check(menu != null, "Touch: E at a court opens Kiểu đấu")
	if menu == null:
		return
	await _press(menu.get_node("%Tutorial"))
	_check_touch_how_to(badminton.screen, "Touch: Cách chơi to read")
	await tap_action(&"pause")
	await _press((badminton.screen as Control).get_node("%Npc1v1"))
	var live := badminton.screen as BadmintonVersusScreen
	check(live != null and live.touch_enabled and live.get_node("%TouchHud").visible,
			"Touch: Badminton starts live match with BadmintonTouchHud visible")
	check(live != null and not (live.get_node("%Pause") as Control).visible,
			"Touch: PC Tạm dừng button hides when TouchHud II is active")
	if live != null:
		await tap_action(&"pause")
		await _press(live.get_node("VersusPause").get_node("%HowTo"))
		_check_touch_how_to(live.get_node_or_null("BadmintonHowTo"), "Touch: Cách chơi from the pause")
		await tap_action(&"pause")
		await _press(live.get_node("VersusPause").get_node("%Leave"))
	check(not badminton.is_open() and gameplay.modes.is_exploring(), "Touch: Rời trận gives the campus back")
	TouchSettings.set_mode(badminton.settings, TouchSettings.Mode.OFF)


func _check_touch_how_to(page: Node, what: String) -> void:
	var how_to := page as VersusHowTo
	check(how_to != null, "%s opens" % what)
	if how_to == null:
		return
	var soon := how_to.get_node("%TouchSoon") as Label
	check(not soon.visible, "%s hides TouchSoon notice" % what)
	check(not (how_to.get_node("Panel/Rows/Columns") as Control).visible and (how_to.get_node("%AndroidColumns") as Control).visible,
			"%s shows AndroidColumns instead of PC keys" % what)
	check(how_to.get_node("%AndroidColumns").get_node_or_null("DiagramWrap/MiniLayout") != null,
			"%s renders MiniLayout diagram" % what)

## What the server takes as a saved badminton round.
## An export stores every scene packed again from its nodes. Packed that way, the match scene (which inherits the
## playtest scene) must keep its score strip: a HUD node without a stored layout mode gets "position" as an override
## of the inherited scene, which is applied after its anchors and offsets and throws it to the top left corner
## (playtest 2026-11-28: the Web build showed Tạm dừng there and no score).
func _test_exported_layout() -> void:
	for path: String in [BadmintonWiring.MATCH, BadmintonWiring.DRILL]:
		var source := (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_MAIN_INHERITED)
		var exported := PackedScene.new()
		check_eq(exported.pack(source), OK, "%s packs" % path.get_file())
		source.free()
		var live := exported.instantiate() as BadmintonVersusScreen
		root.add_child(live)
		if live is BadmintonDrillScreen:
			(live as BadmintonDrillScreen).begin_drill()
		else:
			live.begin(&"easy", 5)
		await ticks(2)
		check_eq((live.get_node("%HUD/Strip") as Control).get_global_rect(), Rect2(0, 0, 640, 32), "Exported: the score strip spans the top")
		check_eq((live.get_node("%Score") as Control).get_global_rect(), Rect2(0, 0, 640, 32), "Exported: the score is centred in the strip")
		check_eq((live.get_node("%Pause") as Control).get_global_rect(), Rect2(588, 8, 44, 44), "Exported: the square pause key sits in the top right corner")
		check_eq((live.get_node("%Banner") as Control).get_global_rect().position, Vector2(0, 70), "Exported: the banner keeps its place")
		live.free()


func _test_server_rules() -> void:
	var rules := BadmintonScoreGame.new()
	check_eq(rules.game_id(), "badminton_npc", "The saved game is badminton_npc")
	check(rules.has_variant("hard") and not rules.has_variant("insane"), "Its variants are the three levels")
	check_eq(rules.min_seconds("easy"), BadmintonScoreGame.MIN_SECONDS, "A round is at least %d s" % BadmintonScoreGame.MIN_SECONDS)
	# [score, winner, taken]
	for case: Array in [[[11, 0], 0, true], [[11, 9], 0, true], [[9, 11], 1, true], [[13, 11], 0, true], [[15, 14], 0, true], [[13, 15], 1, true],
			[[11, 10], 0, false], [[7, 5], 0, false], [[10, 4], 0, false], [[16, 14], 0, false], [[11, 3], 1, false], [[11, 11], -1, false], [[3, 11], 0, false]]:
		var summary := {"score": case[0], "my_team": 0, "winner": case[1], "difficulty": "normal"}
		check_eq(rules.is_possible(summary, "normal"), case[2], "A final score of %s won by seat %d is %s" % [case[0], case[1], "taken" if case[2] else "refused"])
	check(not rules.is_possible({"score": [11, 2], "my_team": 0, "winner": 0, "difficulty": "easy"}, "hard"), "A round opened for another level is refused")
	check_eq([rules.score({"score": [11, 4], "my_team": 0, "winner": 0}), rules.accuracy({"score": [11, 4], "my_team": 0, "winner": 0})], [11, 1.0], "The player's points and the win are kept")
