extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/badminton_campus_test.gd
## PD-074 part b: UIT Badminton on the campus, laid out like the head-football flow. The two court areas the owner
## named have their painted courts and a sign with a MinigameEntry each, at the edge of the area; E there opens Kiểu đấu in the MINIGAME mode (asking once
## whether to read Cách chơi). Đấu máy 1v1 → a level → Đã hiểu, vào trận starts a match in which the player's bd_*
## keys drive seat 0. Esc opens the shared pause (Cách chơi goes to the controls and back). The last point shows the
## shared result with both sides' statistics and reports the match; Đấu lại plays again, Rời sân gives the campus
## back. On a touch screen Cách chơi says badminton needs a keyboard, before and during a match. The server's rules for a saved round (BadmintonScoreGame) take only a finished badminton score at a court.

const TEST_SETTINGS := "user://test_badminton_campus_settings.cfg"
const GAME_SCENE := "res://scenes/main/game.tscn"
const Page = BadmintonScreen.Page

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
	badminton = game.badminton
	badminton.match_finished.connect(func(court: StringName, summary: Dictionary) -> void: _reports.append([court, summary]))
	physics_frame.connect(_drive)
	_test_entries()
	await _test_nameplate_height()
	await _test_keys_idle()
	await _test_flow()
	await _test_match()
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
		check(places.is_at(entry.court_id, entry.global_position + Vector2(0, 12)), "The server takes a player at the sign of court %d as at the court" % (i + 1))
	var painted_courts := game.level_host.current.get_node("BadmintonCourtMarkings1") as Node2D
	check_eq([painted_courts.get_node("Mats").get_child_count(), painted_courts.get_node("Nets").get_child_count()], [3, 12], "Three courts are painted in an area, each with its net and posts")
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


func _test_flow() -> void:
	var menu := await _open_court()
	check(menu != null and gameplay.modes.current() == ModeController.Mode.MINIGAME, "E at a court opens Kiểu đấu in MINIGAME")
	if menu == null:
		return
	check_eq(badminton.court_id, &"loc_badminton_court_1", "It opened for the court the player stands at")
	check((menu.get_node("TitleFrame/Heading") as Label).text == "Sân cầu lông" and menu.offer_shown(), "Kiểu đấu is the badminton one and asks once whether to read Cách chơi")
	check(menu.get_node("CourtBack") is BadmintonCourtView and (menu.get_node("CourtBack") as BadmintonCourtView).athletes.is_empty(), "The badminton court is the backdrop, with nobody on it")
	await _press(menu.get_node("%OfferNo"))
	check(not menu.offer_shown() and (menu.get_node("%Friend1v1") as Button).disabled, "Để sau closes the question; Bạn bè 1v1 is not there yet")
	await _press(menu.get_node("%Tutorial"))
	var read := badminton.screen as VersusHowTo
	check(read != null and not (read.get_node("%Start") as Button).visible, "Cách chơi opens the controls to read, with only the way back")
	check((read.get_node("Panel/Rows/Columns/Right/Dash/Row/Name") as Label).text == "Trượt cứu cầu", "It names the slide on Shift")
	await tap_action(&"pause")
	check(badminton.screen is VersusModeMenu, "Esc on Cách chơi goes back to Kiểu đấu")
	await tap_action(&"pause")
	check(not badminton.is_open() and gameplay.modes.is_exploring(), "Esc on Kiểu đấu gives the campus back")
	menu = await _open_court(1)
	check(not menu.offer_shown() and badminton.court_id == &"loc_badminton_court_2", "The question is asked only once; the other court opens too")
	await _press(menu.get_node("%Npc1v1"))
	var levels := badminton.screen as VersusDifficulty
	check(levels != null and levels.level() == &"normal", "Đấu máy 1v1 opens the levels, Vừa first")
	(levels.get_node("%Easy") as Button).button_pressed = true
	await _press(levels.get_node("%Start"))
	var page := badminton.screen as VersusHowTo
	check(page != null and (page.get_node("%Start") as Button).visible and not (page.get_node("%Tutorial") as Button).visible, "A level shows the controls with Đã hiểu, vào trận")
	await tap_action(&"pause")
	check(badminton.screen is VersusDifficulty, "Esc on the controls goes back to the levels")
	((badminton.screen as Control).get_node("%Easy") as Button).button_pressed = true
	await _press((badminton.screen as Control).get_node("%Start"))
	check_eq(badminton.difficulty, &"easy", "The level picked is kept")
	badminton.next_seed = 21
	await _press((badminton.screen as Control).get_node("%Start"))


func _test_match() -> void:
	var live := badminton.screen as BadmintonVersusScreen
	check(live != null and live.page == Page.LIVE and live.level != null and live.level.level_id == &"easy", "Đã hiểu, vào trận starts a match at the chosen level")
	if live == null:
		return
	check(live.get_node("%HUD").visible and not live.get_node("%Shade").visible and live.sim.phase == BadmintonMatch.Phase.COUNTDOWN, "The match opens on its 3-2-1, with no card of the playtest scene")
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
	check_eq(pause_rect, Rect2(529, 3, 105, 26), "Tạm dừng sits at the strip's right end")
	check((live.get_node("%Score") as Label).text.begins_with("Bạn"), "The strip shows the score")
	# Esc: the shared pause, Cách chơi and back.
	var at := live.sim.ticks
	await tap_action(&"pause")
	var pause := live.get_node_or_null("VersusPause") as Control
	check(live.page == Page.PAUSED and pause != null and pause.visible, "Esc opens the shared pause")
	await ticks(10)
	check_eq(live.sim.ticks, at, "The match waits while paused")
	await _press(pause.get_node("%HowTo"))
	var controls := live.get_node_or_null("BadmintonHowTo") as Control
	check(controls != null and controls.visible and not pause.visible, "Cách chơi opens the controls over the match")
	await tap_action(&"pause")
	check(pause.visible and not controls.visible and live.page == Page.PAUSED, "Esc on the controls goes back to the pause")
	await _press(pause.get_node("%Resume"))
	check(live.page == Page.LIVE and not pause.visible, "Tiếp tục carries on")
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
		check(int(kept.value("badminton", "stars_easy", 0)) >= 1, "A win keeps its stars")
	_bot = null
	await _press(result.get_node("%Rematch"))
	var again := badminton.screen as BadmintonVersusScreen
	check(again != null and again != live and again.page == Page.LIVE, "Đấu lại starts a new match")
	await tap_action(&"pause")
	await _press(again.get_node("VersusPause").get_node("%Leave"))
	check(not badminton.is_open() and gameplay.modes.is_exploring(), "Rời trận gives the campus back")



## Badminton has no touch controls yet (owner, 2026-12-02): on a touch screen Cách chơi shows neither the keys nor
## another game's buttons, only that it needs a keyboard, before a match and from the pause, and it has no Đã hiểu, vào
## trận: a touch screen cannot start a match it cannot play.
func _test_touch() -> void:
	TouchSettings.set_mode(badminton.settings, TouchSettings.Mode.ON)
	var menu := await _open_court()
	check(menu != null, "Touch: E at a court opens Kiểu đấu")
	if menu == null:
		return
	await _press(menu.get_node("%Tutorial"))
	_check_keyboard_only(badminton.screen, "Touch: Cách chơi to read")
	await tap_action(&"pause")
	await _press((badminton.screen as Control).get_node("%Npc1v1"))
	await _press((badminton.screen as Control).get_node("%Start"))
	_check_keyboard_only(badminton.screen, "Touch: Cách chơi before a match")
	var page := badminton.screen as VersusHowTo
	check(page != null and not (page.get_node("%Start") as Control).visible and not (page.get_node("%Tutorial") as Control).visible,
			"Touch: no Đã hiểu, vào trận into a match without touch buttons")
	check(page != null and (page.get_node("%Back") as Control).visible, "Touch: only the way back")
	if page != null:
		var panel := page.get_node("Panel") as Control
		var tips := page.get_node("Panel/Rows/Tips") as Control
		await ticks(2)
		var short := panel.size.y
		check(panel.get_global_rect().end.y - tips.get_global_rect().end.y <= 16.0,
				"Touch: the paper ends under the tips (%.0f px below them)" % (panel.get_global_rect().end.y - tips.get_global_rect().end.y))
		page.set_touch_enabled(false)
		await ticks(2)
		check((page.get_node("%Start") as Control).visible, "The keyboard brings Đã hiểu, vào trận back")
		check(panel.size.y > short + 40.0, "and the full paper (%.0f px, %.0f on touch)" % [panel.size.y, short])
		page.set_touch_enabled(true)
		await ticks(2)
		check(not (page.get_node("%Start") as Control).visible and is_equal_approx(panel.size.y, short), "and touch hides it and shortens the paper again")
		# The match itself still knows the touch screen (its pause page), reached here through the page's signal.
		page.start_requested.emit()
		await ticks(2)
	var live := badminton.screen as BadmintonVersusScreen
	check(live != null and live.touch_enabled, "Touch: the match knows it is on a touch screen")
	if live != null:
		await tap_action(&"pause")
		await _press(live.get_node("VersusPause").get_node("%HowTo"))
		_check_keyboard_only(live.get_node_or_null("BadmintonHowTo"), "Touch: Cách chơi from the pause")
		await tap_action(&"pause")
		await _press(live.get_node("VersusPause").get_node("%Leave"))
	check(not badminton.is_open() and gameplay.modes.is_exploring(), "Touch: Rời trận gives the campus back")
	TouchSettings.set_mode(badminton.settings, TouchSettings.Mode.OFF)


func _check_keyboard_only(page: Node, what: String) -> void:
	var how_to := page as VersusHowTo
	check(how_to != null, "%s opens" % what)
	if how_to == null:
		return
	var soon := how_to.get_node("%TouchSoon") as Label
	check(soon.visible and soon.text == "Cầu lông cần bàn phím · Bản cảm ứng sắp có", "%s says it needs a keyboard" % what)
	check(not (how_to.get_node("Panel/Rows/Columns") as Control).visible and not (how_to.get_node("%AndroidColumns") as Control).visible, "%s shows no controls" % what)

## What the server takes as a saved badminton round.
## An export stores every scene packed again from its nodes. Packed that way, the match scene (which inherits the
## playtest scene) must keep its score strip: a HUD node without a stored layout mode gets "position" as an override
## of the inherited scene, which is applied after its anchors and offsets and throws it to the top left corner
## (playtest 2026-11-28: the Web build showed Tạm dừng there and no score).
func _test_exported_layout() -> void:
	var source := (load(BadmintonWiring.MATCH) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_MAIN_INHERITED)
	var exported := PackedScene.new()
	check_eq(exported.pack(source), OK, "The match scene packs")
	source.free()
	var live := exported.instantiate() as BadmintonVersusScreen
	root.add_child(live)
	live.begin(&"easy", 5)
	await ticks(2)
	check_eq((live.get_node("%HUD/Strip") as Control).get_global_rect(), Rect2(0, 0, 640, 32), "Exported: the score strip spans the top")
	check_eq((live.get_node("%Score") as Control).get_global_rect(), Rect2(0, 0, 640, 32), "Exported: the score is centred in the strip")
	check_eq((live.get_node("%Pause") as Control).get_global_rect(), Rect2(529, 3, 105, 26), "Exported: Tạm dừng sits at the strip's right end")
	check_eq((live.get_node("%Banner") as Control).get_global_rect().position, Vector2(0, 70), "Exported: the banner keeps its place")
	live.free()


func _test_server_rules() -> void:
	var rules := BadmintonScoreGame.new()
	check_eq(rules.game_id(), "badminton_npc", "The saved game is badminton_npc")
	check(rules.has_variant("hard") and not rules.has_variant("insane"), "Its variants are the three levels")
	check_eq(rules.min_seconds("easy"), BadmintonScoreGame.MIN_SECONDS, "A round is at least %d s" % BadmintonScoreGame.MIN_SECONDS)
	# [score, winner, taken]
	for case: Array in [[[7, 0], 0, true], [[7, 5], 0, true], [[5, 7], 1, true], [[9, 7], 0, true], [[10, 9], 0, true], [[8, 10], 1, true],
			[[7, 6], 0, false], [[6, 4], 0, false], [[11, 9], 0, false], [[7, 3], 1, false], [[7, 7], -1, false], [[3, 7], 0, false]]:
		var summary := {"score": case[0], "my_team": 0, "winner": case[1], "difficulty": "normal"}
		check_eq(rules.is_possible(summary, "normal"), case[2], "A final score of %s won by seat %d is %s" % [case[0], case[1], "taken" if case[2] else "refused"])
	check(not rules.is_possible({"score": [7, 2], "my_team": 0, "winner": 0, "difficulty": "easy"}, "hard"), "A round opened for another level is refused")
	check_eq([rules.score({"score": [7, 4], "my_team": 0, "winner": 0}), rules.accuracy({"score": [7, 4], "my_team": 0, "winner": 0})], [7, 1.0], "The player's points and the win are kept")
