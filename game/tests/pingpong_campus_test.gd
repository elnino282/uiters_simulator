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
## How far from the net the drill test meets the ball (metres).
const MEET := 1.0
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
	await _test_entries()
	await _test_drill()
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
		var reach := entry.reach_rect
		reach.position += entry.global_position
		var server_area := places.areas[court].grow(places.margin)
		check(server_area.encloses(reach.grow(18.0)), "The server covers the full detector reach of table %d" % (i + 1))
		var center := reach.get_center()
		var near := reach.grow(10.0)
		for at: Vector2 in [Vector2(center.x, near.position.y), Vector2(center.x, near.end.y),
				Vector2(near.position.x, center.y), Vector2(near.end.x, center.y)]:
			gameplay.player.global_position = at
			# Face away to exercise proximity without using the facing bonus.
			gameplay.player.face_toward(at + (at - center))
			await ticks(4)
			check(gameplay.player.global_position.is_equal_approx(at) and gameplay.detector.focus == entry,
					"Table %d is reachable and focused at %s" % [i + 1, at])
			await tap_action(&"interact")
			check(flow.screen is VersusModeMenu and flow.court_id == court, "E opens the matching table from %s" % at)
			if flow.screen != null:
				flow.close()
				await ticks(3)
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


## Plays the ball on show with a swing (across, to the net; m/s) that passes where the ball comes up; `skip_it` lets it go
## by. Returns the ticks until the next ball, or the card.
func _play_ball(drill: PingpongDrillScreen, swing: Vector2, skip_it: bool = false) -> int:
	var params := PingpongScreen.PARAMS
	var ball := drill.game
	var count := 0
	drill.pad.known = true
	while drill.game == ball and drill.page == PingpongScreen.Page.LIVE and count < 900:
		var at := ball.sim.position
		var until := (MEET - at.z) / maxf(ball.sim.velocity.z, 1.0)
		var left := clampf(until, 0.0, 0.2) if ball.rules.striker == 1 else 0.2
		var meet := params.cover_point(0, Vector3(at.x + ball.sim.velocity.x * until, 0.2, MEET))
		var place := Vector2(1.1, 2.0) if skip_it else meet - Vector2(swing.x, -swing.y) * left
		drill.pad.at = drill.camera.project(params.seat_point(0, place.x, place.y))
		await physics_frame
		count += 1
	return count


## Tập 5 quả (PX-39): the menu speaks of it the first time; five balls, each its own thing; Enter skips.
func _test_drill() -> void:
	var menu := await _open_table()
	var line := menu.get_node("Cards/TutorialCard/Row/Line1") as Label
	check(line.text.begins_with("Mới chơi?"), "The menu speaks of the practice to a new player")
	await _press(menu.get_node("%Drill"))
	var drill := flow.screen as PingpongDrillScreen
	check(drill != null and drill.page == PingpongScreen.Page.LIVE and drill.ai == null, "Tập 5 quả opens at once, with nobody playing against")
	if drill == null:
		return
	var swings := [Vector2.ZERO, Vector2(0.8, 2.0), Vector2(0.0, 5.5), Vector2(0.0, -1.0), Vector2.ZERO]
	var total := 0
	for i in swings.size():
		check_eq([drill.ball_index, drill.tries], [i, 0], "Ball %d is on, for the first time" % (i + 1))
		check(drill._coach.line() == PingpongDrillScreen.BALLS[i].line and drill.hud._score.text == "Quả %d / 5" % (i + 1), "The line says what to try")
		total += await _play_ball(drill, swings[i])
	check(drill.page == PingpongScreen.Page.RESULT and drill.ball_index == 5, "Five balls played as asked end it (%d)" % drill.ball_index)
	check(total < 40 * 60, "in less than 40 seconds (%.1f)" % (total / 60.0))
	check(_reports.is_empty(), "Nothing is reported")
	var card := drill.get_node("Done") as VersusPause
	check(card.visible and (card.get_node("%Resume") as Button).text == "Vào trận máy Dễ", "The card leads to a match at Dễ")
	# A player who meets nothing: each ball twice, and still less than 40 seconds.
	await _press(card.get_node("%HowTo"))
	total = await _play_ball(drill, Vector2.ZERO, true)
	check_eq([drill.ball_index, drill.tries], [0, 1], "A ball let by is served once more")
	while drill.page == PingpongScreen.Page.LIVE and total < 6000:
		total += await _play_ball(drill, Vector2.ZERO, true)
	check(drill.page == PingpongScreen.Page.RESULT and total < 40 * 60, "Missing them all still ends within 40 seconds (%.1f)" % (total / 60.0))
	# A return that is not the thing asked is said so and served again.
	await _press(card.get_node("%HowTo"))
	await _play_ball(drill, Vector2.ZERO)
	await _play_ball(drill, Vector2.ZERO)
	check_eq([drill.ball_index, drill.tries], [1, 1], "A straight return is not a cross one: once more")
	# The pause, and Enter as the one key that skips.
	drill.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(drill.page == PingpongScreen.Page.PAUSED, "Leaving the window pauses it")
	await _press(drill._pause_menu.get_node("%Resume"))
	await tap_action(&"ui_accept")
	await ticks(1)
	check(drill.page == PingpongScreen.Page.RESULT and card.visible, "Enter skips to the card")
	await tap_action(&"pause")
	menu = flow.screen as VersusModeMenu
	check(menu != null, "Esc on the card goes back to the menu")
	check(not (menu.get_node("Cards/TutorialCard/Row/Line1") as Label).text.begins_with("Mới chơi?"), "which speaks of it no more")
	check((menu.get_node("%Drill") as Button).is_visible_in_tree(), "but keeps the button")
	flow.close()
	await ticks(2)


func _test_flow() -> void:
	var menu := await _open_table()
	check(menu != null and gameplay.modes.current() == ModeController.Mode.MINIGAME, "E at a table opens Kiểu đấu in MINIGAME")
	if menu == null:
		return
	check_eq(flow.court_id, &"loc_pingpong_toa_a_1", "It opened for the table the player stands at")
	check((menu.get_node("TitleFrame/Heading") as Label).text == "Bàn bóng bàn", "Vào trận is the table-tennis one")
	var backdrop := menu.get_node("Backdrop") as PingpongBackdrop
	check(backdrop != null and backdrop.court != null and not (menu.get_node("CourtBack") as Node2D).visible, "The table-tennis room is the backdrop")
	check((menu.get_node("%Friend1v1") as Button).disabled and (menu.get_node("%Matches") as Button).disabled,
			"Same-table play and the code menu are both unavailable offline")
	await _press(menu.get_node("%Tutorial"))
	var read := flow.screen as PingpongHowTo
	check(read != null and (read.get_node("Panel/Rows/Rules") as Label).text.contains("11 điểm"), "Cách chơi opens the controls and table tennis' rules to read")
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
	check_eq(menu.level(), &"easy", "Dễ is lit at first")
	(menu.get_node("%Hard") as Button).button_pressed = true
	flow.next_seed = 21
	await _press(menu.get_node("%Npc1v1"))
	check_eq(flow.difficulty, &"hard", "The level picked is played")


## Ends the match on show at `mine` points to `theirs`.
func _end(live: PingpongScreen, mine: int, theirs: int) -> void:
	live.game.score[0] = mine
	live.game.score[1] = theirs
	live.game._next_point()
	await ticks(maxi(PingpongScreen.FINISH_TICKS, GameFeel.hold_frames()) + 4)


func _test_match() -> void:
	var live := flow.screen as PingpongScreen
	check(live != null and live.page == Page.LIVE and live.level != null and live.difficulty == &"hard", "Chơi ngay starts a match at the chosen level")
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
	check(how_to != null and how_to.visible and not pause.visible and (how_to.get_node("%AndroidColumns") as Control).visible,
			"Cách chơi in the pause opens the touch guide")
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
	var result := flow.screen as VersusResult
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
	check_eq((result.get_node("%Rewards") as RewardStrip).text(), "Ngoại tuyến · kết quả không lưu", "Offline it says the result is not saved")
	check((result.get_node("%Unrated") as Label).text == "Bóng bàn không tính Elo" and not (result.get_node("%EloColumn") as Control).visible, "Nothing is rated")
	check(Rect2(0, 0, 640, 360).encloses((result.get_node("Center/Card") as Control).get_global_rect()), "The card fits the screen")
	check(result.get_node("%RedFace").visible and result.get_node("%GreenFace").visible, "Both heads are beside the chips")
	check_eq((result.get_node("%Leave") as Button).text, "Rời bàn", "The way out is Rời bàn")
	check((result.get_node("%Advice") as Label).visible and not (result.get_node("%Level") as Button).visible, "It says what went well; there is no level above Khó")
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
	var result := flow.screen as VersusResult
	var strip := result.get_node("%Rewards") as RewardStrip
	check(net.results_sent == 1 and strip.text() == "Đang lưu…", "The result is sent once and the page waits for the server")
	net.round_result.emit({"game": PoolScoreGame.GAME, "saved": true})
	check_eq(strip.text(), "Đang lưu…", "Another minigame's answer is not its own")
	net.round_result.emit({"game": PingpongScoreGame.GAME, "saved": false, "reason": ServerScores.Refusal.NOT_AT_COURT})
	check_eq(strip.text(), "Đang lưu…", "Nor is the refusal of the round's opening")
	net.round_result.emit({"game": PingpongScoreGame.GAME, "saved": true})
	check_eq(strip.text(), "Sao mới ở mức Dễ: 2/3 sao", "Saved, it tells the stars and nothing about the saving")
	await _press(result.get_node("%Rematch"))
	await _end(flow.screen as PingpongScreen, 9, 11)
	result = flow.screen as VersusResult
	check_eq((result.get_node("%Heading") as Label).text, "Thua!", "A match the computer wins is lost")
	check((result.get_node("%Level") as Button).visible and (result.get_node("%Level") as Button).text == "Tập 5 quả", "at Dễ, the lowest level, the short practice is offered (PX-20)")
	net.round_result.emit({"game": PingpongScoreGame.GAME, "saved": false, "reason": ServerScores.Refusal.IMPOSSIBLE})
	check_eq((result.get_node("%Rewards") as RewardStrip).text(), GameReport.REFUSED_OTHER, "A refusal says the round does not count")
	check_eq(net.results_sent, 2, "Nothing was sent again")
	flow.close()
	flow._net = real
	flow.report.bind_net(real)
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
	var at := Vector2(80, 260)  # Above table 3, on the opposite side from its entry anchor.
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
