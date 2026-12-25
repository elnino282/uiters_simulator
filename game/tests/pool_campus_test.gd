extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/pool_campus_test.gd
## PD-102: UIT 8-Ball Pool on the campus. The four pool tables of Tòa A floor 2 have a MinigameEntry each; E there opens
## Kiểu đấu in the MINIGAME mode. Đấu máy 1v1 → a level → Đã hiểu, vào trận starts a match in which the player breaks.
## Esc opens the shared pause. The end shows the shared result with both sides' numbers, their groups, why the game
## ended and what is known of the saving, and reports the match; Đấu lại plays again, Rời bàn gives the floor back.
## The server's rules for a saved round (PoolScoreGame) take only a score a game of 8-ball can end on, played at a
## table of that floor.

const TEST_SETTINGS := "user://test_pool_campus_settings.cfg"
const GAME_SCENE := "res://scenes/main/game.tscn"
const FLOOR := &"level_toa_a_f2"
const Page = PoolScreen.Page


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
var pool: PoolWiring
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
	pool = game.minigames.pool
	pool.match_finished.connect(func(court: StringName, summary: Dictionary) -> void: _reports.append([court, summary]))
	game.level_host.enter(FLOOR, &"stair_3")
	await ticks(3)
	await _test_entries()
	await _test_flow()
	await _test_match()
	await _test_result_of_the_second_seat()
	await _test_saving()
	_test_server_rules()
	check(true, "Ran to the end")
	game.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _entries() -> Array[MinigameEntry]:
	var found: Array[MinigameEntry] = []
	for entry in game.level_host.facade().minigame_entries:
		if entry.game_id == &"pool":
			found.append(entry)
	return found


func _press(button: Node) -> void:
	(button as Button).pressed.emit()
	await ticks(2)


func _test_entries() -> void:
	var entries := _entries()
	check_eq(entries.size(), 4, "Each of the four pool tables has an entry")
	var places := PoolScoreGame.PLACES
	for i in entries.size():
		var entry := entries[i]
		var court := StringName("loc_pool_toa_a_%d" % (i + 1))
		check(entry.prompt == "Chơi bida" and entry.court_id == court, "Entry %d is pool table %d" % [i + 1, i + 1])
		var reach := entry.reach_rect
		reach.position += entry.global_position
		var server_area := places.areas[court].grow(places.margin)
		check(server_area.encloses(reach.grow(18.0)), "The server covers the full detector reach of table %d" % (i + 1))
		var center := reach.get_center()
		var near := reach.grow(10.0)
		# Only a narrow strip of free floor fits between the table and the south wall.
		for at: Vector2 in [Vector2(center.x, near.position.y), Vector2(center.x, reach.end.y + 3.0),
				Vector2(near.position.x, center.y), Vector2(near.end.x, center.y)]:
			gameplay.player.global_position = at
			# Face away to exercise proximity without using the facing bonus.
			gameplay.player.face_toward(at + (at - center))
			await ticks(4)
			check(gameplay.player.global_position.is_equal_approx(at) and gameplay.detector.focus == entry,
					"Table %d is reachable and focused at %s" % [i + 1, at])
			await tap_action(&"interact")
			check(pool.screen is VersusModeMenu and pool.court_id == court, "E opens the matching table from %s" % at)
			if pool.screen != null:
				pool.close()
				await ticks(3)
		check(not places.is_at_level(court, &"level_toa_a", entry.global_position), "but not one at the same point of floor 1")
		check(not places.is_at_level(court, &"", entry.global_position), "nor one on the campus")
		for other in entries.size():
			if other != i:
				check(not places.is_at_level(court, FLOOR, entries[other].global_position), "Table %d is not table %d" % [other + 1, i + 1])


func _open_table(index: int = 0) -> VersusModeMenu:
	gameplay.player.global_position = _entries()[index].global_position
	await ticks(6)
	await tap_action(&"interact")
	await ticks(2)
	return pool.screen as VersusModeMenu


func _test_flow() -> void:
	var menu := await _open_table()
	check(menu != null and gameplay.modes.current() == ModeController.Mode.MINIGAME, "E at a table opens Kiểu đấu in MINIGAME")
	if menu == null:
		return
	check_eq(pool.court_id, &"loc_pool_toa_a_1", "It opened for the table the player stands at")
	check((menu.get_node("TitleFrame/Heading") as Label).text == "Bàn bida", "Vào trận is the pool one")
	var backdrop := menu.get_node("CourtBack") as PoolTableView
	check(backdrop != null and backdrop.standalone and backdrop.game.shot_no == 0 and not backdrop.stick_shown, "The pool table is the backdrop: an untouched rack, no cue")
	check((menu.get_node("%Friend1v1") as Button).disabled, "Out of a room Bạn bè 1v1 cannot be chosen")
	check(Rect2(0, 0, 640, 360).encloses((menu.get_node("Cards") as Control).get_global_rect()), "The cards fit the screen")
	await _press(menu.get_node("%Tutorial"))
	var read := pool.screen as VersusHowTo
	check(read != null and (read.get_node("Panel/Rows/Rules") as Label).text.contains("bi 8"), "Cách chơi opens the controls and pool's rules to read")
	await tap_action(&"pause")
	check(pool.screen is VersusModeMenu, "Esc on Cách chơi goes back to Kiểu đấu")
	await tap_action(&"pause")
	check(not pool.is_open() and gameplay.modes.is_exploring(), "Esc on Kiểu đấu gives the floor back")
	# Luyện tập: straight to the table, alone, with nothing reported.
	menu = await _open_table()
	var reported := record(pool.match_finished)
	await _press(menu.get_node("%Practice"))
	var alone := pool.screen as PoolScreen
	check(alone != null and alone.is_practice() and alone.page == Page.LIVE and alone.my_turn(), "Luyện tập opens the table at once, the player alone")
	if alone != null:
		await _test_lesson(alone)
		check((alone.get_node("%Rerack") as Control).visible, "Xếp lại bàn shows")
		alone.ask_shot(1.0)
		for tick in 2400:
			await ticks(1)
			if alone.game.shot_no == 1 and alone.game.phase == PoolMatch.Phase.AIM:
				break
		check(alone.my_turn() and alone.game.turn == 0, "After the break it is still the player's shot")
		alone.leave_requested.emit()
		await ticks(2)
	check(not pool.is_open() and gameplay.modes.is_exploring() and reported.is_empty(), "Leaving it gives the floor back and reports no match")
	menu = await _open_table(3)
	check_eq(pool.court_id, &"loc_pool_toa_a_4", "The fourth table opens too")
	check(menu.level() == &"easy" and (menu.get_node("%Npc1v1") as Button).text == "Chơi ngay · Minh (Dễ)", "Chơi ngay names the rival; Dễ at first")
	(menu.get_node("%Hard") as Button).button_pressed = true
	pool.next_seed = 21
	await _press(menu.get_node("%Npc1v1"))
	check_eq(pool.difficulty, &"hard", "The level picked is played")


## Plays the shot on the table at `power`, `off` degrees away from the one that pots.
func _lesson_shot(table: PoolScreen, power: float, off: float = 0.0) -> void:
	var game := table.game
	var shot := PoolLesson.SHOTS[(table.get_node("Lesson") as PoolLesson).index]
	var ghost := game.sim.pos[PoolLesson.BALL] - game.table.pocket_axes[shot.pocket] * game.table.ball_radius * 2.0
	table.aim = (ghost - game.sim.pos[PoolSim.CUE]).angle() + deg_to_rad(off)
	table.ask_shot(power)
	await ticks(PoolScreen.STROKE_TICKS + 2)
	var count := 0
	while not table.my_turn() and count < 1500:
		await physics_frame
		count += 1


## 3 cú mẫu (PX-39): by itself the first time, then from its button; Enter skips.
func _test_lesson(table: PoolScreen) -> void:
	var lesson := table.get_node("Lesson") as PoolLesson
	var again := table.get_node("%Shots") as Button
	var rack := table.get_node("%Rerack") as Button
	check(lesson.is_running() and lesson.index == 0 and rack.text == "Bỏ qua" and not again.visible, "The first Luyện tập starts with the three shots")
	check_eq(lesson._coach.line(), PoolLesson.SHOTS[0].line, "with a line on what to do")
	await _lesson_shot(table, 0.4, 20.0)
	check_eq([lesson.index, lesson.tries], [0, 1], "A miss sets the same shot again")
	await _lesson_shot(table, 0.4)
	check_eq([lesson.index, lesson.tries], [1, 0], "The straight one potted: the next")
	await _lesson_shot(table, 0.4)
	check_eq(lesson.index, 2, "The cut potted: the last")
	await _lesson_shot(table, 0.4)
	check_eq([lesson.index, lesson.tries], [2, 1], "Too hard, the cue ball follows it down: again")
	await _lesson_shot(table, 0.15)
	check(not lesson.is_running() and table.game.balls_left() == 15 and table.my_turn(), "The soft one ends it, and the table is racked for free practice")
	check(again.visible and rack.text == "Xếp lại bàn" and lesson._coach.line() == "", "Its button is there now")
	await _press(again)
	check(lesson.is_running() and lesson.index == 0, "It starts them again")
	for miss in PoolLesson.TRIES:
		await _lesson_shot(table, 0.4, 20.0)
	check_eq(lesson.index, 1, "Three misses go on to the next one")
	await tap_action(&"ui_accept")
	check(not lesson.is_running() and table.game.balls_left() == 15, "Enter skips the rest")


func _test_match() -> void:
	var live := pool.screen as PoolScreen
	check(live != null and live.page == Page.LIVE and live.level != null and live.level.level_id == &"hard", "Chơi ngay starts a match at the chosen level")
	if live == null:
		return
	check(live.my_turn() and live.game.breaking and live.game.in_hand, "The player breaks, cue ball in hand")
	check_eq(live.settings_path, TEST_SETTINGS, "Stars go to the shell's settings file")
	check(live.team_looks[0] == gameplay.player.paperdoll().look, "The player's head in the HUD wears the player's look")
	check(gameplay.modes.current() == ModeController.Mode.MINIGAME, "The floor stays held while the match runs")
	await tap_action(&"pause")
	var pause := live.get_node("VersusPause") as Control
	check(live.page == Page.PAUSED and pause.visible, "Esc pauses the match")
	await PauseSettingsCheck.check_over_match(self, game, pause, "Pool")
	check_eq(live.page, Page.PAUSED, "Pool: the match is still paused after Cài đặt")
	await _press(pause.get_node("%Resume"))
	check_eq(live.page, Page.LIVE, "Tiếp tục goes on")
	# The player owns the solids, has potted five of them, and the rival pots the 8 too soon.
	live.game.groups = PackedInt32Array([PoolRules.Group.SOLIDS, PoolRules.Group.STRIPES])
	live.game.stats[0][&"shots"] = 9
	live.game.stats[0][&"potted"] = 5
	live.game.stats[0][&"best_run"] = 3
	live.game.stats[1][&"fouls"] = 2
	for ball in range(1, 6):
		live.game.sim.potted[ball] = 1
	live.game._finish(0, PoolRules.Ending.EIGHT_EARLY)
	await ticks(maxi(PoolScreen.FINISH_TICKS, GameFeel.hold_frames()) + 4)
	var result := pool.screen as PoolResult
	check(result != null, "The end of the game shows the result")
	if result == null:
		return
	check_eq(_reports.size(), 1, "The match is reported once")
	var summary: Dictionary = _reports[0][1]
	check(_reports[0][0] == &"loc_pool_toa_a_4" and summary.winner == 0 and summary.difficulty == "hard", "for its table, winner and level")
	check_eq(summary.score, [5, 0], "The score is each side's balls of its group")
	check_eq((result.get_node("%Heading") as Label).text, "Thắng!", "The page says the player won")
	check_eq((result.get_node("%Score") as Label).text, "5 – 0", "with the score")
	check_eq([(result.get_node(PoolResult.CHIP_PATH % "RedChip") as Label).text, (result.get_node(PoolResult.CHIP_PATH % "GreenChip") as Label).text],
			["BI TRƠN", "BI SỌC"], "Each side's chip names its group")
	check_eq([(result.get_node("%ShotsValue") as Label).text, (result.get_node("%ThreesValue") as Label).text,
			(result.get_node("%DunksTheirs") as Label).text, (result.get_node("%SupersValue") as Label).text], ["9", "5", "2", "3"],
			"The table shows shots, balls potted, the rival's fouls and the longest run")
	check(not (result.get_node("Center/Card/Columns/Left/Table/TableRows/Steals") as Control).visible, "Rows pool has no number for are hidden")
	var why := result.get_node("%Why") as Label
	check(why.is_visible_in_tree() and why.text == "Bi 8 rơi khi nhóm chưa hết", "A line says how the game ended")
	check_eq((result.get_node("%Rewards") as RewardStrip).text(), "Ngoại tuyến · kết quả không lưu", "Offline it says the result is not saved")
	check((result.get_node("%Unrated") as Label).text == "Bida không tính Elo" and not (result.get_node("%EloColumn") as Control).visible, "Nothing is rated")
	check(Rect2(0, 0, 640, 360).encloses((result.get_node("Center/Card") as Control).get_global_rect()), "The card fits the screen")
	check(result.get_node("%RedFace").visible and result.get_node("%GreenFace").visible, "Both heads are beside the chips")
	check_eq((result.get_node("%Leave") as Button).text, "Rời bàn", "The way out is Rời bàn")
	await _press(result.get_node("%Rematch"))
	live = pool.screen as PoolScreen
	check(live != null and live.page == Page.LIVE and live.game.shot_no == 0 and live.level.level_id == &"hard", "Đấu lại starts a new rack at the same level")
	live.game.forfeit(1)
	await ticks(maxi(PoolScreen.FINISH_TICKS, GameFeel.hold_frames()) + 4)
	result = pool.screen as PoolResult
	check(result != null and (result.get_node("%Why") as Label).text == "Một bên bỏ cuộc"
			and (result.get_node(PoolResult.CHIP_PATH % "RedChip") as Label).text == "BÀN MỞ", "A game given up before the groups are settled says so")
	await _press(result.get_node("%Leave"))
	check(not pool.is_open() and gameplay.modes.is_exploring(), "Rời bàn gives the floor back")
	await ticks(2)
	check(game.minigame_host.get_child_count() == 0, "and nothing stays in the minigame host")
	_reports.clear()


## Online the player may hold the second seat: the page puts it on the left all the same, as the table did.
func _test_result_of_the_second_seat() -> void:
	var result := (load("res://scenes/minigames/pool/pool_result.tscn") as PackedScene).instantiate() as PoolResult
	root.add_child(result)
	await ticks(1)
	result.show_result({"winner": 1, "my_team": 1, "score": [4, 8], "opponent": "An", "stats": {}, "opponent_stats": {}, "rated": false,
			"ending": PoolRules.Ending.EIGHT, "groups": [PoolRules.Group.STRIPES, PoolRules.Group.SOLIDS]})
	result.show_faces([VersusArt.look_for("a"), VersusArt.look_for("b")])
	check_eq([(result.get_node("%Heading") as Label).text, (result.get_node("%Score") as Label).text], [VersusResult.WON, "8 – 4"],
			"The second seat's win reads from its own side")
	check_eq([(result.get_node(PoolResult.CHIP_PATH % "RedChip") as Label).text, (result.get_node(PoolResult.CHIP_PATH % "GreenChip") as Label).text],
			["BI TRƠN", "BI SỌC"], "with its group on its side")
	check((result.get_node("%RedFace") as AthleteFace).star and not (result.get_node("%GreenFace") as AthleteFace).star, "and the winner's star on its face")
	result.queue_free()
	await ticks(1)


## Online, each match against the computer opens a round and is sent once; the page shows the server's answer.
func _test_saving() -> void:
	var real := pool._net
	var net := FakeNet.new()
	pool.bind_net(net)
	await _open_table(1)
	pool.difficulty = &"easy"
	pool._start_match()
	check_eq(net.opened, [[PoolScoreGame.GAME, &"loc_pool_toa_a_2", "easy"]], "A match opens a pool_npc round at its table and level")
	(pool.screen as PoolScreen).game.forfeit(1)
	await ticks(maxi(PoolScreen.FINISH_TICKS, GameFeel.hold_frames()) + 4)
	var result := pool.screen as PoolResult
	var strip := result.get_node("%Rewards") as RewardStrip
	check(net.results_sent == 1 and strip.text() == "Đang lưu…", "The result is sent once and the page waits for the server")
	net.round_result.emit({"game": BadmintonScoreGame.GAME, "saved": true})
	check_eq(strip.text(), "Đang lưu…", "Another minigame's answer is not its own")
	net.round_result.emit({"game": PoolScoreGame.GAME, "saved": false, "reason": ServerScores.Refusal.NOT_AT_COURT})
	check_eq(strip.text(), "Đang lưu…", "Nor is the refusal of the round's opening")
	net.round_result.emit({"game": PoolScoreGame.GAME, "saved": true})
	check(strip.text().begins_with("Sao mới ở mức Dễ: ") and not strip.text().contains("\n"), "Saved, it tells the stars and nothing about the saving (%s)" % strip.text())
	await _press(result.get_node("%Rematch"))
	(pool.screen as PoolScreen).game.forfeit(0)
	await ticks(maxi(PoolScreen.FINISH_TICKS, GameFeel.hold_frames()) + 4)
	result = pool.screen as PoolResult
	check_eq((result.get_node("%Heading") as Label).text, "Thua!", "A game the player gives up is lost")
	net.round_result.emit({"game": PoolScoreGame.GAME, "saved": false, "reason": ServerScores.Refusal.IMPOSSIBLE})
	check_eq((result.get_node("%Rewards") as RewardStrip).text(), GameReport.REFUSED_OTHER, "A refusal says the round does not count")
	check_eq(net.results_sent, 2, "Nothing was sent again")
	pool.close()
	pool._net = real
	pool.report.bind_net(real)
	net.free()
	_reports.clear()


func _test_server_rules() -> void:
	var rules := PoolScoreGame.new()
	check_eq(rules.game_id(), "pool_npc", "The saved game is pool_npc")
	check(rules.has_variant("hard") and not rules.has_variant("insane"), "Its variants are the three levels")
	check_eq(rules.min_seconds("easy"), PoolScoreGame.MIN_SECONDS, "A round is at least %d s" % PoolScoreGame.MIN_SECONDS)
	# [score, winner, taken]
	for case: Array in [[[8, 3], 0, true], [[8, 7], 0, true], [[2, 8], 1, true], [[0, 0], 0, true], [[5, 7], 0, true], [[7, 0], 1, true],
			[[8, 8], 0, false], [[3, 8], 0, false], [[9, 2], 0, false], [[8, 3], -1, false], [[-1, 3], 1, false], [[2.5, 3], 1, false]]:
		var summary := {"score": case[0], "my_team": 0, "winner": case[1], "difficulty": "normal"}
		check_eq(rules.is_possible(summary, "normal"), case[2], "A final score of %s won by seat %d is %s" % [case[0], case[1], "taken" if case[2] else "refused"])
	check(not rules.is_possible({"score": [8, 2], "my_team": 0, "winner": 0, "difficulty": "easy"}, "hard"), "A round opened for another level is refused")
	var won := {"score": [8, 4], "my_team": 0, "winner": 0, "seconds": 190, "stats": {"shots": 14, "potted": 8, "fouls": 1, "best_run": 3},
			"opponent_stats": {"shots": 9, "potted": 4, "fouls": 0, "best_run": 2}}
	check_eq([rules.score(won), rules.accuracy(won)], [8, 1.0], "The player's balls and the win are kept")
	var detail := rules.detail(won)
	check(detail.against == 4 and detail.won == 1 and detail.seconds == 190 and detail.stats.fouls == 1 and detail.opponent_stats.shots == 9,
			"with the rival's balls, the time and both sides' numbers")
	# The screen's own summary of a finished game is one the server takes.
	var played := PoolMatch.new()
	played.groups = PackedInt32Array([PoolRules.Group.STRIPES, PoolRules.Group.SOLIDS])
	for ball in range(9, 16):
		played.sim.potted[ball] = 1
	played._finish(0, PoolRules.Ending.EIGHT)
	var score := [PoolScreen.score_of(played, 0), PoolScreen.score_of(played, 1)]
	check_eq(score, [8, 0], "A win with the 8 after the group's seven is 8 to the balls the rival potted")
	check(rules.is_possible({"score": score, "my_team": 0, "winner": 0, "difficulty": "easy"}, "easy"), "and the server takes it")
