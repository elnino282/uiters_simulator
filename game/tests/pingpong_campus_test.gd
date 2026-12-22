extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/pingpong_campus_test.gd
## PD-104: table tennis on the campus. The four table-tennis tables of Tòa A floor 2 have a MinigameEntry each; E
## there opens Kiểu đấu in the MINIGAME mode. Đấu máy 1v1 → a level → Đã hiểu, vào trận starts a match with both
## sides' heads in the HUD. Esc opens the shared pause. The end shows the shared result with both sides' numbers and
## what is known of the saving, and reports the match; Đấu lại plays again, Rời bàn gives the floor back. The
## server's rules for a saved round (PingpongScoreGame) take only a score a match can end on, played at a table of
## that floor. With a real server and a client: a match at a table of floor 2 is saved as pingpong_npc with its
## numbers and earns ĐRL; one reported from the campus or with a score no match ends on is refused.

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
	await _test_real_server()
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
	await ticks(maxi(PingpongScreen.FINISH_TICKS, GameFeel.hold_frames()) + 4)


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
	await PauseSettingsCheck.check_over_match(self, game, pause, "Table tennis")
	check_eq(live.page, Page.PAUSED, "Table tennis: the match is still paused after Cài đặt")
	await _press(pause.get_node("%Settings"))
	var settings := game.game_menu.page(GameMenu.Tab.SETTINGS)
	(settings.get_node("%TouchOn") as Button).button_pressed = true
	await ticks(2)
	check(live.touch_enabled and (pause.get_node("%Resume") as Control).size.y >= 44.0,
			"Changing Cảm ứng from the settings overlay updates the same paused match")
	game.handle_back_request()
	await ticks(2)
	check(not game.game_menu.visible and pause.visible and live.page == Page.PAUSED, "Android Back returns to the match pause")
	await _press(pause.get_node("%HowTo"))
	var how_to := live.get_node_or_null("PingpongHowTo") as PingpongHowTo
	check(how_to != null and how_to.visible and not pause.visible and (how_to.get_node("%AndroidColumns") as Control).visible
			and not (how_to.get_node("%Start") as Control).visible, "Cách chơi in the pause opens the touch guide")
	var lines := (how_to.get_node("%AndroidColumns/Right") as Control).get_children().map(func(line: Label) -> String: return line.text if line.visible else "")
	check("Bóng nảy bên mình : Rồi mới đánh được" in lines and not str(lines).contains("Giả ném"), "It has table tennis' own lines (%s)" % [lines])
	game.handle_back_request()
	await ticks(2)
	check(how_to != null and not how_to.visible and pause.visible and live.page == Page.PAUSED,
			"Android Back from the touch guide returns to the pause")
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


## A real server and one client: the round is opened at a table, finished with a summary, saved and paid in ĐRL.
func _test_real_server() -> void:
	var server := NetTestSupport.start_server(self)
	var now := [1794762000 + 3600]
	var clock := func() -> int: return now[0]
	server.scores.clock = clock
	server.daily.clock = clock
	server.drl.clock = clock
	var client: Dictionary = NetTestSupport.make_client(self, "A")
	var net := client.net as NetClient
	net.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net.is_online()), "A client connects to a real server")
	check(await NetTestSupport.login(self, client, "Minh Khoa"), "and logs in")
	var answers := record(net.round_result)
	net.join("Minh Khoa", RoomRules.PUBLIC_CODE)
	var peer := net.api.get_unique_id()
	var in_room := func() -> bool:
		var room := server.lobby.room(RoomRules.PUBLIC_CODE)
		return room != null and room.player_node(peer) != null
	check(await NetTestSupport.wait_until(self, in_room), "and is in the room")
	var account := server.login.account_of(peer)
	var node := server.lobby.room(RoomRules.PUBLIC_CODE).player_node(peer)
	var court := &"loc_pingpong_toa_a_3"
	var at := PingpongScoreGame.PLACES.areas[court].get_center()
	var summary := {"winner": 0, "my_team": 0, "score": [11, 6], "mode": "npc_1v1", "difficulty": "normal", "level_name": "Vừa",
			"opponent": "Vừa", "seconds": 95, "stats": {"strokes": 40, "winners": 7, "errors": 3, "best_rally": 12},
			"opponent_stats": {"strokes": 36, "winners": 3, "errors": 4, "best_rally": 12}}
	# On the campus, at the same point: not at the table.
	(client.player as Node2D).position = at
	node.net_position = at
	node.level_id = &""
	await ticks(5)
	net.open_round(PingpongScoreGame.GAME, court, "normal")
	check(await NetTestSupport.wait_until(self, func() -> bool: return answers.size() >= 1)
			and int(answers[0][0].get("reason", -1)) == ServerScores.Refusal.NOT_AT_COURT, "A round opened from the campus is refused")
	# On floor 2, at the table.
	node.level_id = FLOOR
	await ticks(5)
	net.open_round(PingpongScoreGame.GAME, court, "normal")
	await ticks(10)
	now[0] += 95
	var impossible := summary.duplicate(true)
	impossible.score = [11, 10]
	net.finish_round(PingpongScoreGame.GAME, impossible)
	check(await NetTestSupport.wait_until(self, func() -> bool: return answers.size() >= 2)
			and not bool(answers[1][0].get("saved", false)) and int(answers[1][0].get("reason", -1)) == ServerScores.Refusal.IMPOSSIBLE,
			"A score no match ends on is refused")
	var before := int(server.drl.state(account, now[0]).drl)
	net.open_round(PingpongScoreGame.GAME, court, "normal")
	await ticks(10)
	now[0] += 95
	net.finish_round(PingpongScoreGame.GAME, summary)
	check(await NetTestSupport.wait_until(self, func() -> bool: return answers.size() >= 3) and bool(answers[2][0].get("saved", false))
			and str(answers[2][0].get("game", "")) == PingpongScoreGame.GAME and int(answers[2][0].get("score", 0)) == 11,
			"A match at a table of floor 2 is saved with the player's points (%s)" % [answers[-1]])
	var day := DailyRules.day_of(now[0])
	var saved := server.accounts.rounds_between(account, DailyRules.day_start(day), DailyRules.day_start(day + 1))
	check(saved.size() == 1 and saved[0].game == PingpongScoreGame.GAME and saved[0].song_id == "normal" and int(saved[0].detail.against) == 6
			and int(saved[0].detail.won) == 1 and int(saved[0].detail.stats.winners) == 7, "The row keeps the level, the rival's points and the numbers")
	await ticks(10)
	var after := int(server.drl.state(account, now[0]).drl)
	check_eq(after - before, DrlRules.capped_minigame(DrlRules.minigame_points(true, false, 1.0), 0), "A saved win earns the minigame ĐRL (%d)" % (after - before))
	net.disconnect_from_server()
	await ticks(5)
	server.queue_free()
	await ticks(2)
