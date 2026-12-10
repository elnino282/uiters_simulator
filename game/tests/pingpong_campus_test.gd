extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/pingpong_campus_test.gd
## PD-104: table tennis on the campus. The four table-tennis tables of Tòa A floor 2 have a MinigameEntry each; E
## there opens Kiểu đấu in the MINIGAME mode. Đấu máy 1v1 → a level → Đã hiểu, vào trận starts a match with both
## sides' heads in the HUD. Esc opens the shared pause. The end shows the shared result with both sides' numbers and
## what is known of the saving, and reports the match; Đấu lại plays again, Rời bàn gives the floor back. The
## server's rules for a saved round (PingpongScoreGame) take only a score a match can end on, played at a table of
## that floor.

const TEST_SETTINGS := "user://test_pingpong_campus_settings.cfg"
const GAME_SCENE := "res://scenes/main/game.tscn"
const FLOOR := &"level_toa_a_f2"
const Page = PingpongScreen.Page


## A connection that is always open and only counts what is sent; the test gives the server's answers.
class FakeNet extends NetClient:
	var results_sent: int = 0
	var opened: Array = []

	func is_online() -> bool:
		return true

	func open_round(game: String, court: StringName, variant: String = "") -> void:
		opened.append([game, court, variant])

	func finish_round(_game: String, _summary: Dictionary) -> void:
		results_sent += 1


var game: GameShell
var gameplay: GameplayRoot
var flow: PingpongWiring
var _reports: Array = []


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	TouchSettings.reset_session_touch()
	game = (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	current_scene = game
	await ticks(3)
	gameplay = game.gameplay
	flow = game.minigames.pingpong
	flow.match_finished.connect(func(court: StringName, summary: Dictionary) -> void: _reports.append([court, summary]))
	game.level_host.enter(FLOOR, &"stair_3")
	await ticks(3)
	_test_entries()
	await _test_flow()
	await _test_match()
	await _test_saving()
	_test_server_rules()
	check(true, "Ran to the end")
	game.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _entries() -> Array[MinigameEntry]:
	var found: Array[MinigameEntry] = []
	for entry in game.level_host.facade().minigame_entries:
		if entry.game_id == &"pingpong":
			found.append(entry)
	return found


func _press(button: Node) -> void:
	(button as Button).pressed.emit()
	await ticks(2)


func _test_entries() -> void:
	var entries := _entries()
	check_eq(entries.size(), 4, "Each of the four table-tennis tables has an entry")
	var places := PingpongScoreGame.PLACES
	for i in entries.size():
		var entry := entries[i]
		var court := StringName("loc_pingpong_toa_a_%d" % (i + 1))
		check(entry.prompt == "Chơi bóng bàn" and entry.court_id == court, "Entry %d is table %d" % [i + 1, i + 1])
		var reach := ((entry.get_node("Reach") as CollisionShape2D).shape as CircleShape2D).radius
		var all_in := true
		for step in 8:
			var at := entry.global_position + Vector2.RIGHT.rotated(TAU * step / 8.0) * (reach + 6.0)
			all_in = all_in and places.is_at_level(court, FLOOR, at)
		check(all_in, "The server takes a player anywhere in reach of entry %d as at its table" % (i + 1))
		check(not places.is_at_level(court, &"level_toa_a", entry.global_position), "but not one at the same point of floor 1")
		check(not places.is_at_level(court, &"", entry.global_position), "nor one on the campus")
		for other in entries.size():
			if other != i:
				check(not places.is_at_level(court, FLOOR, entries[other].global_position), "Table %d is not table %d" % [other + 1, i + 1])
	check(not ResourceLoader.exists("res://data/dialogue/toa_a_pingpong.tres"), "The line that said the minigame was coming is gone")


func _open_table(index: int = 0) -> VersusModeMenu:
	gameplay.player.global_position = _entries()[index].global_position + Vector2(0, 8)
	await ticks(6)
	await tap_action(&"interact")
	await ticks(2)
	return flow.screen as VersusModeMenu


func _test_flow() -> void:
	var menu := await _open_table()
	check(menu != null and gameplay.modes.current() == ModeController.Mode.MINIGAME, "E at a table opens Kiểu đấu in MINIGAME")
	if menu == null:
		return
	check_eq(flow.court_id, &"loc_pingpong_toa_a_1", "It opened for the table the player stands at")
	check((menu.get_node("TitleFrame/Heading") as Label).text == "Bàn bóng bàn" and not menu.offer_shown(), "Kiểu đấu is the table-tennis one, with nothing asked")
	var backdrop := menu.get_node("Backdrop") as PingpongBackdrop
	check(backdrop != null and backdrop.court != null and not (menu.get_node("CourtBack") as Node2D).visible, "The table-tennis room is the backdrop")
	check((menu.get_node("%Friend1v1") as Button).disabled, "Bạn bè 1v1 cannot be chosen")
	await _press(menu.get_node("%Tutorial"))
	var read := flow.screen as PingpongHowTo
	check(read != null and not (read.get_node("%Start") as Button).visible, "Cách chơi opens the controls to read, with only the way back")
	check((read.get_node("Panel/Rows/Columns/Left/Run/Row/Name") as Label).text.contains("con trỏ")
			and not (read.get_node("Panel/Rows/Columns/Left/Run/Row/Keys") as Control).visible, "The controls are table tennis' own, with no key")
	read.set_touch_enabled(true)
	check(not (read.get_node("%AndroidColumns/DiagramWrap") as Control).visible and (read.get_node("%AndroidColumns") as Control).visible,
			"On a touch screen the lines show without a diagram of buttons")
	await tap_action(&"pause")
	check(flow.screen is VersusModeMenu, "Esc on Cách chơi goes back to Kiểu đấu")
	await tap_action(&"pause")
	check(not flow.is_open() and gameplay.modes.is_exploring(), "Esc on Kiểu đấu gives the floor back")
	menu = await _open_table(3)
	check_eq(flow.court_id, &"loc_pingpong_toa_a_4", "The fourth table opens too")
	await _press(menu.get_node("%Npc1v1"))
	var levels := flow.screen as VersusDifficulty
	check(levels != null and levels.level() == &"normal", "Đấu máy 1v1 opens the levels, Vừa first")
	check((levels.get_node("RulesPanel/Rows/Rule1") as Label).text.contains("11 điểm"), "The rules are table tennis'")
	(levels.get_node("%Easy") as Button).button_pressed = true
	await _press(levels.get_node("%Start"))
	var page := flow.screen as VersusHowTo
	check(page != null and (page.get_node("%Start") as Button).visible and not (page.get_node("%Tutorial") as Button).visible, "A level shows the controls with Đã hiểu, vào trận")
	await tap_action(&"pause")
	check(flow.screen is VersusDifficulty, "Esc on the controls goes back to the levels")
	((flow.screen as Control).get_node("%Hard") as Button).button_pressed = true
	await _press((flow.screen as Control).get_node("%Start"))
	check_eq(flow.difficulty, &"hard", "The level picked is kept")
	flow.next_seed = 21
	await _press((flow.screen as Control).get_node("%Start"))


## Ends the match on show at `mine` points to `theirs`.
func _end(live: PingpongScreen, mine: int, theirs: int) -> void:
	live.game.score[0] = mine
	live.game.score[1] = theirs
	live.game._next_point()
	await ticks(PingpongScreen.FINISH_TICKS + 4)


func _test_match() -> void:
	var live := flow.screen as PingpongScreen
	check(live != null and live.page == Page.LIVE and live.level != null and live.difficulty == &"hard", "Đã hiểu, vào trận starts a match at the chosen level")
	if live == null:
		return
	check(live.team_looks[0] == gameplay.player.paperdoll().look and live.team_looks[1] != null, "The player's head in the HUD wears the player's look")
	var faces: Array[TextureRect] = [live.get_node("%FaceMine") as TextureRect, live.get_node("%FaceTheirs") as TextureRect]
	check(faces[0].texture != null and faces[1].texture != null and faces[0].is_visible_in_tree(), "Both sides' heads are on the score plate")
	check(Rect2(0, 0, 640, 360).encloses((live.get_node("HUD/ScorePlate") as Control).get_global_rect())
			and not (live.get_node("HUD/ScorePlate") as Control).get_global_rect().intersects((live.get_node("%Pause") as Control).get_global_rect()),
			"The score plate fits beside the Dừng button")
	check(gameplay.modes.current() == ModeController.Mode.MINIGAME, "The floor stays held while the match runs")
	await tap_action(&"pause")
	var pause := live.get_node("VersusPause") as Control
	check(live.page == Page.PAUSED and pause.visible, "Esc pauses the match")
	await _press(pause.get_node("%Resume"))
	check_eq(live.page, Page.LIVE, "Tiếp tục goes on")
	live.game.stats[0].strokes = 31
	live.game.stats[0].winners = 6
	live.game.stats[0].best_rally = 9
	live.game.stats[1].errors = 5
	await _end(live, 11, 7)
	var result := flow.screen as BadmintonResult
	check(result != null, "The end of the match shows the result")
	if result == null:
		return
	check_eq(_reports.size(), 1, "The match is reported once")
	var summary: Dictionary = _reports[0][1]
	check(_reports[0][0] == &"loc_pingpong_toa_a_4" and summary.winner == 0 and summary.difficulty == "hard", "for its table, winner and level")
	check_eq(summary.score, [11, 7], "with the score")
	check(PingpongScoreGame.new().is_possible(summary, "hard"), "The server takes the screen's own summary")
	check_eq((result.get_node("%Heading") as Label).text, "Thắng!", "The page says the player won")
	check_eq((result.get_node("%Score") as Label).text, "11 – 7", "with the score")
	check_eq([(result.get_node("%ShotsValue") as Label).text, (result.get_node("%ThreesValue") as Label).text,
			(result.get_node("%DunksTheirs") as Label).text, (result.get_node("%SupersValue") as Label).text], ["31", "6", "5", "9"],
			"The table shows strokes, winners, the rival's errors and the longest rally")
	check(not (result.get_node("Center/Card/Columns/Left/Table/TableRows/Steals") as Control).visible, "Rows table tennis has no number for are hidden")
	var line := result.get_node("%Saving") as Label
	check(line.text == "Ngoại tuyến · kết quả không lưu" and line.is_visible_in_tree(), "Offline it says the result is not saved")
	check((result.get_node("%Unrated") as Label).text == "Bóng bàn không tính Elo" and not (result.get_node("%EloColumn") as Control).visible, "Nothing is rated")
	check(Rect2(0, 0, 640, 360).encloses((result.get_node("Center/Card") as Control).get_global_rect()), "The card fits the screen")
	check(result.get_node("%RedFace").visible and result.get_node("%GreenFace").visible, "Both heads are beside the chips")
	check_eq((result.get_node("%Leave") as Button).text, "Rời bàn", "The way out is Rời bàn")
	await _press(result.get_node("%Rematch"))
	live = flow.screen as PingpongScreen
	check(live != null and live.page == Page.LIVE and live.game.score == [0, 0] and live.difficulty == &"hard", "Đấu lại starts a new match at the same level")
	await tap_action(&"pause")
	await _press(live.get_node("VersusPause/%Leave"))
	check(not flow.is_open() and gameplay.modes.is_exploring() and _reports.size() == 1, "Leaving from the pause gives the floor back and reports nothing")
	await ticks(2)
	check(game.minigame_host.get_child_count() == 0, "and nothing stays in the minigame host")
	check_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE, "The mouse's arrow is back")
	_reports.clear()


## Online, each match opens a round and is sent once; the page shows the server's answer.
func _test_saving() -> void:
	var real := flow._net
	var net := FakeNet.new()
	flow.bind_net(net)
	await _open_table(1)
	flow.difficulty = &"easy"
	flow._start_match()
	check_eq(net.opened, [[PingpongScoreGame.GAME, &"loc_pingpong_toa_a_2", "easy"]], "A match opens a pingpong_npc round at its table and level")
	await _end(flow.screen as PingpongScreen, 11, 3)
	var result := flow.screen as BadmintonResult
	var line := result.get_node("%Saving") as Label
	check(net.results_sent == 1 and line.text == "Đang lưu…", "The result is sent once and the page waits for the server")
	net.round_result.emit({"game": PoolScoreGame.GAME, "saved": true})
	check_eq(line.text, "Đang lưu…", "Another minigame's answer is not its own")
	net.round_result.emit({"game": PingpongScoreGame.GAME, "saved": false, "reason": ServerScores.Refusal.NOT_AT_COURT})
	check_eq(line.text, "Đang lưu…", "Nor is the refusal of the round's opening")
	net.round_result.emit({"game": PingpongScoreGame.GAME, "saved": true})
	check_eq(line.text, "Máy chủ đã nhận kết quả", "The server's answer is shown")
	await _press(result.get_node("%Rematch"))
	await _end(flow.screen as PingpongScreen, 9, 11)
	result = flow.screen as BadmintonResult
	check_eq((result.get_node("%Heading") as Label).text, "Thua!", "A match the computer wins is lost")
	net.round_result.emit({"game": PingpongScoreGame.GAME, "saved": false, "reason": ServerScores.Refusal.IMPOSSIBLE})
	check_eq((result.get_node("%Saving") as Label).text, ShootoutResult.REFUSED_OTHER, "A refusal says the round does not count")
	check_eq(net.results_sent, 2, "Nothing was sent again")
	flow.close()
	flow._net = real
	net.free()
	_reports.clear()


func _test_server_rules() -> void:
	var rules := PingpongScoreGame.new()
	check_eq(rules.game_id(), "pingpong_npc", "The saved game is pingpong_npc")
	check(rules.has_variant("hard") and not rules.has_variant("insane"), "Its variants are the three levels")
	check_eq(rules.min_seconds("easy"), PingpongScoreGame.MIN_SECONDS, "A round is at least %d s" % PingpongScoreGame.MIN_SECONDS)
	# [score, winner, taken]
	for case: Array in [[[11, 0], 0, true], [[11, 9], 0, true], [[12, 10], 0, true], [[7, 11], 1, true], [[21, 20], 0, true], [[19, 21], 1, true],
			[[11, 10], 0, false], [[12, 9], 0, false], [[10, 8], 0, false], [[11, 5], 1, false], [[22, 20], 0, false], [[11, 5], -1, false],
			[[-1, 11], 1, false], [[11, 4.5], 0, false]]:
		var summary := {"score": case[0], "my_team": 0, "winner": case[1], "difficulty": "normal"}
		check_eq(rules.is_possible(summary, "normal"), case[2], "A final score of %s won by seat %d is %s" % [case[0], case[1], "taken" if case[2] else "refused"])
	check(not rules.is_possible({"score": [11, 2], "my_team": 0, "winner": 0, "difficulty": "easy"}, "hard"), "A round opened for another level is refused")
	var won := {"score": [11, 6], "my_team": 0, "winner": 0, "seconds": 95, "stats": {"strokes": 40, "winners": 7, "errors": 3, "best_rally": 12},
			"opponent_stats": {"strokes": 36, "winners": 3, "errors": 4, "best_rally": 12}}
	check_eq([rules.score(won), rules.accuracy(won)], [11, 1.0], "The player's points and the win are kept")
	var detail := rules.detail(won)
	check(detail.against == 6 and detail.won == 1 and detail.seconds == 95 and detail.stats.winners == 7 and detail.opponent_stats.strokes == 36,
			"with the rival's points, the time and both sides' numbers")
