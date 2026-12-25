extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/daily_test.gd
## PD-070 (audit Sprint 4): the daily challenges. DailyRules: the Vietnam day, three challenges a day from different
## games (the same for a day, whoever asks), progress from the day's saved rounds (rounds, score, accuracy, a detail;
## best round or the day's total). The shipped pool: IDs, games ServerScores knows, texts that fit
## the card. NpcMatchScoreGame: which summaries of a match against the computer are taken and what is kept.
## The quest card: the challenges wait behind a quest, then show with their progress, the "Thử thách" chip and a peek
## when one more is done. DailyWiring: the title and the notice. With a real server and two clients: the list arrives
## on entering the room, a match against the computer is saved and counted, a finished day puts the title on the
## player's node for the other client, and the title is kept on later days without the challenges (PD-081).

const HUD_SCENE := "res://scenes/ui/quest_hud.tscn"
const TOAST_SCENE := "res://scenes/ui/toast.tscn"
const POOL := "res://data/daily/daily_challenges.tres"
const COURT := &"loc_basketball_court_1"
const COURT_AT := Vector2(478, -1886)
const PITCH := &"loc_football_pitch"
const PITCH_AT := Vector2(118, -2268)
## Monday 2026-11-16 00:00 in Vietnam (UTC+7).
const MONDAY := 1794762000
## Wider than this a card row would wrap (the card is 320 px with its frame and padding).
const ROW_WIDTH := 300.0


func run_tests() -> void:
	_test_days()
	_test_pick()
	_test_progress()
	_test_pool()
	_test_npc_match()
	await _test_card()
	await _test_wiring()
	await _test_server()


func _challenge(id: StringName, game: String, metric: StringName, target: int, total: bool = false) -> DailyChallenge:
	var challenge := DailyChallenge.new()
	challenge.challenge_id = id
	challenge.text = String(id)
	challenge.game = game
	challenge.metric = metric
	challenge.target = target
	challenge.total = total
	return challenge


func _round(game: String, score: int, accuracy: float = 0.0, detail: Dictionary = {}) -> Dictionary:
	return {"game": game, "song_id": "", "score": score, "accuracy": accuracy, "detail": detail}


func _test_days() -> void:
	var day := DailyRules.day_of(MONDAY)
	check_eq(DailyRules.day_start(day), MONDAY, "00:00 in Vietnam starts its own day")
	check_eq(DailyRules.day_of(MONDAY + DailyRules.DAY - 1), day, "23:59:59 is still that day")
	check_eq(DailyRules.day_of(MONDAY - 1), day - 1, "One second earlier is the day before")
	check_eq(DailyRules.day_of(MONDAY + 3 * 3600), day, "03:00 in Vietnam is the day before in UTC, but the same day here")


func _test_pick() -> void:
	var pool: Array[DailyChallenge] = (load(POOL) as DailyChallengeList).challenges
	var day := DailyRules.day_of(MONDAY)
	var first := DailyRules.pick(pool, day)
	check_eq(first.size(), DailyRules.PER_DAY, "A day has three challenges")
	check_eq(DailyRules.pick(pool, day), first, "The same day gives the same three")
	var changes := 0
	var seen := {}
	for offset in 30:
		var picked := DailyRules.pick(pool, day + offset)
		var games := {}
		for challenge in picked:
			games[challenge.game] = true
			seen[challenge.challenge_id] = true
		check(picked.size() == DailyRules.PER_DAY and games.size() == DailyRules.PER_DAY,
				"Day %d: three challenges from three games" % offset)
		changes += int(picked != DailyRules.pick(pool, day + offset + 1))
	check(changes >= 20, "The list changes from day to day (%d of 30)" % changes)
	check_eq(seen.size(), pool.size(), "Over a month every challenge of the pool comes up")
	var all_games := {}
	for challenge in pool:
		all_games[challenge.game] = true
	check_eq(all_games.size(), 8, "The pool covers all eight games (PX-16)")
	for start in 14:
		var in_five := {}
		for offset in 5:
			for challenge in DailyRules.pick(pool, day + start + offset):
				in_five[challenge.game] = true
		check_eq(in_five.size(), 8, "Any five days in a row have every game (from day %d)" % start)
	var small: Array[DailyChallenge] = [_challenge(&"daily_a", "one", &"rounds", 1), _challenge(&"daily_b", "one", &"score", 5)]
	check_eq(DailyRules.pick(small, day).size(), 2, "A pool smaller than a day gives what it has, once each")
	var empty: Array[DailyChallenge] = []
	check(DailyRules.pick(empty, day).is_empty(), "An empty pool gives nothing")


func _test_progress() -> void:
	var rounds: Array[Dictionary] = [_round("hoops", 12, 0.4, {"makes": 4}), _round("hoops", 20, 0.75, {"makes": 7}),
			_round("keys", 900, 0.9)]
	check_eq(DailyRules.progress(_challenge(&"daily_r", "hoops", &"rounds", 3), rounds), 2, "Rounds count the game's rounds")
	check_eq(DailyRules.progress(_challenge(&"daily_r", "hoops", &"rounds", 1), rounds), 1, "and stop at the target")
	check_eq(DailyRules.progress(_challenge(&"daily_s", "hoops", &"score", 25), rounds), 20, "Score takes the best round")
	check_eq(DailyRules.progress(_challenge(&"daily_s", "hoops", &"score", 30, true), rounds), 30, "or the day's total")
	check_eq(DailyRules.progress(_challenge(&"daily_a", "hoops", &"accuracy", 80), rounds), 75, "Accuracy is a percent")
	check_eq(DailyRules.progress(_challenge(&"daily_d", "hoops", &"makes", 10), rounds), 7, "A detail takes the best round")
	check_eq(DailyRules.progress(_challenge(&"daily_d", "hoops", &"makes", 10, true), rounds), 10, "or adds up")
	check_eq(DailyRules.progress(_challenge(&"daily_x", "hoops", &"missing", 2), rounds), 0, "A detail the round lacks counts nothing")
	check_eq(DailyRules.progress(_challenge(&"daily_o", "other", &"rounds", 1), rounds), 0, "Another game's rounds count nothing")
	var done := _challenge(&"daily_k", "keys", &"accuracy", 90)
	var open := _challenge(&"daily_m", "hoops", &"makes", 8)
	check(DailyRules.is_done(done, rounds) and not DailyRules.is_done(open, rounds), "Done at the target, not below it")
	var least := _challenge(&"daily_l", "keys", &"rounds", 1)
	least.min_accuracy = 50
	var weak: Array[Dictionary] = [_round("keys", 500, 0.49)]
	var enough: Array[Dictionary] = [_round("keys", 500, 0.49), _round("keys", 500, 0.5)]
	check_eq(DailyRules.progress(least, weak), 0, "A round below the challenge's least accuracy counts nothing")
	check_eq(DailyRules.progress(least, enough), 1, "and one that reaches it counts")


func _test_pool() -> void:
	var pool: Array[DailyChallenge] = (load(POOL) as DailyChallengeList).challenges
	var games := {}
	for game: ScoreGame in [ShootoutScoreGame.new(), PianoScoreGame.new(), NpcMatchScoreGame.basketball(), NpcMatchScoreGame.football(),
			ClassroomScoreGame.new(), PoolScoreGame.new(), PingpongScoreGame.new(), BadmintonScoreGame.new()]:
		games[game.game_id()] = true
	var ids := {}
	var used := {}
	for challenge in pool:
		var id := String(challenge.challenge_id)
		check(id.begins_with("daily_") and not ids.has(id), "%s: a daily_ ID of its own" % id)
		ids[id] = true
		used[challenge.game] = true
		check(games.has(challenge.game), "%s: a game the server saves rounds for" % id)
		check(QuickTravel.has(ReturnWiring.target_of(challenge.game)), "%s: Tới đó leads to its game" % id)
		check(challenge.target >= 1 and not challenge.text.is_empty(), "%s: a text and a target" % id)
		var longest := QuestHud.DAILY_ROW % [challenge.text, challenge.target, challenge.target]
		check(text_width(longest) <= ROW_WIDTH, "%s: its row fits the card (%d px)" % [id, text_width(longest)])
	check(used.size() >= DailyRules.PER_DAY, "The pool covers at least three games")
	# MG-piano-01: the piano's "đàn trọn một bài" needs 50 % accuracy.
	var play: Array = pool.filter(func(challenge: DailyChallenge) -> bool: return challenge.challenge_id == &"daily_piano_play")
	check_eq(play.size(), 1, "The pool has daily_piano_play")
	if play.size() == 1:
		var at_40: Array[Dictionary] = [_round("piano", 2000, 0.4)]
		var at_50: Array[Dictionary] = [_round("piano", 2500, 0.5)]
		var at_60: Array[Dictionary] = [_round("piano", 3000, 0.6)]
		check_eq(DailyRules.progress(play[0], at_40), 0, "A piano play of 40 % does not count for daily_piano_play")
		check(DailyRules.is_done(play[0], at_50) and DailyRules.is_done(play[0], at_60), "50 % and 60 % finish it")


func _match(mine: int, theirs: int, level: String = "normal", team: int = 0) -> Dictionary:
	var score := [mine, theirs] if team == 0 else [theirs, mine]
	var winner := -1 if mine == theirs else (team if mine > theirs else 1 - team)
	return {"winner": winner, "my_team": team, "score": score, "mode": "npc_1v1", "difficulty": level, "seconds": 61,
			"stats": {"shots": 9, "makes": 4, "note": "x"}, "opponent_stats": {"shots": 12}, "opponent": "Máy", "rated": false}


func _test_npc_match() -> void:
	var game := NpcMatchScoreGame.basketball()
	check_eq(game.game_id(), NpcMatchScoreGame.BASKETBALL, "The basketball match against the computer has its own game ID")
	check(game.has_variant("easy") and game.has_variant("hard") and not game.has_variant("") and not game.has_variant("pro"),
			"Its variants are the three levels")
	check_eq(game.min_seconds("normal"), 58, "A round is at least the match's length, minus a little")
	check(game.is_possible(_match(9, 27), "normal"), "A lost match is taken")
	check(not game.is_possible(_match(9, 27, "easy"), "normal"), "but not for another level than the round's")
	var broken := _match(9, 27)
	broken.score = [9]
	check(not game.is_possible(broken, "normal"), "nor with one score")
	check(not game.is_possible(_match(999, 2), "normal") and not game.is_possible(_match(-1, 2), "normal"), "nor with scores out of range")
	var halves := _match(9, 27)
	halves.score = [9.5, 27]
	check(not game.is_possible(halves, "normal") and not game.is_possible("nonsense", "normal"), "nor with half points or no dictionary")
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(_match(14, 9, "hard", 1)))
	check(game.is_possible(parsed, "hard"), "A summary that went through JSON is taken")
	check(game.score(parsed) == 14 and game.accuracy(parsed) == 1.0, "The score is the player's own side; a win is 1")
	var detail := game.detail(parsed)
	check(detail.against == 9 and detail.won == 1 and detail.seconds == 61, "The details keep the other side, the win and the length")
	check_eq(detail.stats, {"shots": 9, "makes": 4}, "and the whole-number statistics only")
	check(game.accuracy(_match(3, 3)) == 0.0 and game.detail(_match(3, 3)).won == 0, "A tie is not a win")
	var football := NpcMatchScoreGame.football()
	check(football.game_id() == NpcMatchScoreGame.FOOTBALL and football.min_seconds("easy") == 58, "Head football has its own, as long")


func _rows(done: int) -> Array:
	var rows := []
	for index in 3:
		rows.append({"id": "daily_%d" % index, "text": "Thử thách %d" % index, "progress": 2 if index < done else 1, "target": 2,
				"done": index < done})
	return rows


func _test_card() -> void:
	var quest := QuestDefinition.new()
	quest.quest_id = &"quest_test"
	quest.title = "Trở thành Uiter"
	quest.giver_id = &"npc_giver"
	var objective := QuestObjective.new()
	objective.kind = QuestObjective.Kind.VISIT
	objective.target_id = &"loc_step"
	objective.description = "Đi tới cổng"
	quest.objectives.append(objective)
	var quests: Array[QuestDefinition] = [quest]
	var tracker := QuestTracker.new(GameState.new(), quests)
	var hud := (load(HUD_SCENE) as PackedScene).instantiate() as QuestHud
	hud.peek_seconds = 0.2
	root.add_child(hud)
	hud.bind(tracker)
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	await ticks(1)
	hud.show_daily(_rows(0))
	check(hud.visible and not hud.text.contains("Thử thách"), "While a quest is active the card stays the quest's")
	await ticks(20)
	check(hud.view == QuestHud.View.CHIP and (hud.get_node("%Chip/Label") as Label).text.ends_with(" · Tab") and not (hud.get_node("%Chip/Label") as Label).text.begins_with("Hôm nay"), "and its chip reads the quest's step")
	tracker.record_event(QuestTracker.VISITED, &"loc_step")
	check(hud.text.begins_with("Hoàn thành"), "The finished quest says so first")
	await ticks(20)
	check(hud.visible and hud.view == QuestHud.View.CHIP and (hud.get_node("%Chip/Label") as Label).text == "Hôm nay 0/3 · Tab",
			"then the day's challenges take the card, folded to a 'Hôm nay 0/3 · Tab' chip")
	# HUD-01: the chip says how to open it in the current input mode.
	hud.set_touch_enabled(true)
	check_eq((hud.get_node("%Chip/Label") as Label).text, "Hôm nay 0/3 · chạm để mở", "On a touch screen it says to tap it")
	hud.set_touch_enabled(false)
	check_eq((hud.get_node("%Chip/Label") as Label).text, "Hôm nay 0/3 · Tab", "and Tab again with a keyboard")
	check(hud.toggle() and hud.view == QuestHud.View.CARD, "Tab opens it")
	var lines := hud.text.split("\n")
	check_eq(lines.size(), 5, "The card has its header, its count and three rows")
	check(lines[0] == QuestHud.DAILY_META % hud.period and lines[1] == QuestHud.DAILY_TITLE % [0, 3], "The count starts at 0/3")
	check_eq(lines[2], "Thử thách 0 (1/2)", "A row shows its progress")
	hud.set_period("Tối")
	check(hud.text.begins_with("Tối · Thử thách hôm nay"), "The clock's period shows on the card")
	check(hud.toggle() and hud.view == QuestHud.View.CHIP, "Tab folds it again")
	hud.show_daily(_rows(1))
	check(hud.view == QuestHud.View.CARD and hud.text.contains(QuestHud.DAILY_TITLE % [1, 3]) and hud.text.contains("Thử thách 0 · Xong"),
			"One more done opens the card by itself with the new count")
	await ticks(20)
	check(hud.view == QuestHud.View.CHIP, "and it folds back")
	hud.show_daily(_rows(1))
	check(hud.view == QuestHud.View.CHIP, "The same list again does not open it")
	hud.show_daily([])
	check(not hud.visible and hud.view == QuestHud.View.HIDDEN, "Without a list the card goes away")
	hud.show_daily(_rows(3))
	check(hud.visible and hud.view == QuestHud.View.CARD, "A list arriving with no quest left opens the card")
	hud.show_current()
	check(hud.visible and hud.view == QuestHud.View.CHIP, "Loaded progress with every quest done keeps the challenges as a chip")
	hud.queue_free()
	await ticks(1)


func _test_wiring() -> void:
	var net := NetClient.new()
	var hud := (load(HUD_SCENE) as PackedScene).instantiate() as QuestHud
	var toast := (load(TOAST_SCENE) as PackedScene).instantiate() as Toast
	root.add_child(hud)
	root.add_child(toast)
	var none: Array[QuestDefinition] = []
	hud.bind(QuestTracker.new(GameState.new(), none))
	var wiring := DailyWiring.new(net, hud, toast)
	var changes := record(wiring.changed)
	net.daily_received.emit({"day": 1, "challenges": _rows(3), "done": 3, "total": 3, "title": DailyRules.TITLE})
	check(wiring.title == DailyRules.TITLE and hud.visible and changes.size() == 1, "A list from the server reaches the card and the title")
	check(toast.current().is_empty() and toast.pending() == 0, "A day already finished when the room is entered says nothing")
	wiring.clear()
	check(wiring.title.is_empty() and not hud.visible, "Leaving the room clears the card and the title")
	net.daily_received.emit({"day": 1, "challenges": _rows(2), "done": 2, "total": 3, "title": ""})
	net.daily_received.emit({"day": 1, "challenges": _rows(3), "done": 3, "total": 3, "title": DailyRules.TITLE})
	await ticks(2)
	check_eq(toast.current(), DailyWiring.DONE_FORMAT % DailyRules.TITLE, "Finishing the last challenge says so, with the title")
	net.daily_received.emit({"day": 1, "challenges": _rows(3), "done": 3, "total": 3, "title": DailyRules.TITLE})
	check_eq(toast.pending(), 0, "but only once")
	hud.queue_free()
	toast.queue_free()
	net.free()
	await ticks(1)


## Puts `peer` at `where` on the server and on its client.
func _stand(server: NetServer, client: Dictionary, peer: int, where: Vector2) -> void:
	(client.player as Node2D).position = where
	server.lobby.room(RoomRules.PUBLIC_CODE).player_node(peer).net_position = where


## Saves a round that finishes `challenge` at Unix time `at`.
func _finish(store: AccountStore, player_id: int, challenge: DailyChallenge, at: int) -> void:
	var score := challenge.target if challenge.metric == &"score" else 1
	var accuracy := challenge.target / 100.0 if challenge.metric == &"accuracy" else 0.0
	var detail := {} if challenge.metric in [&"rounds", &"score", &"accuracy"] else {String(challenge.metric): challenge.target}
	store.add_score(player_id, challenge.game, score, accuracy, JSON.stringify(detail), at)


func _test_server() -> void:
	var server := NetTestSupport.start_server(self)
	var now := [MONDAY + 3600]
	var clock := func() -> int: return now[0]
	server.scores.clock = clock
	server.daily.clock = clock
	server.drl.clock = clock
	var a: Dictionary = NetTestSupport.make_client(self, "A")
	var b: Dictionary = NetTestSupport.make_client(self, "B")
	var net_a := a.net as NetClient
	var net_b := b.net as NetClient
	for net: NetClient in [net_a, net_b]:
		net.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_a.is_online() and net_b.is_online()), "Two clients connect")
	check(await NetTestSupport.login(self, a, "Minh Khoa") and await NetTestSupport.login(self, b, "Bao Ngoc"), "and log in")
	var lists := record(net_a.daily_received)
	var answers := record(net_a.round_result)
	net_a.join("Minh Khoa", RoomRules.PUBLIC_CODE)
	net_b.join("Bao Ngoc", RoomRules.PUBLIC_CODE)
	var a_id := net_a.api.get_unique_id()
	var room := server.lobby.room(RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return lists.size() >= 1), "Entering the room brings the day's list")
	var list: Dictionary = lists[0][0]
	check(list.challenges.size() == 3 and int(list.done) == 0 and int(list.total) == 3 and str(list.title).is_empty(),
			"Three challenges, none done, no title")
	check(int(list.day) == DailyRules.day_of(now[0]), "for the server's day")
	var account := server.login.account_of(a_id)
	var day := DailyRules.day_of(now[0])
	check_eq(list.stars, {}, "and no star yet")

	# The stars come from the saved matches (PX-36), each on its own, and only from the account's own wins.
	var games := {NpcMatchScoreGame.BASKETBALL: {"score": 9, "against": 7, "stats": {"shots": 9, "makes": 5}},
			PoolScoreGame.GAME: {"score": 8, "against": 3, "stats": {"fouls": 2, "best_run": 4}}}
	for game: String in games:
		var row: Dictionary = games[game]
		server.accounts.add_score(account, game, row.score, 1.0, JSON.stringify({"against": row.against, "stats": row.stats}), now[0] - 90000, "easy")
	check_eq(server.daily.stars(account), {"versus_npc": {"easy": 3}, "pool_npc": {"easy": 5}}, "Two wins on an earlier day hold two stars each")
	server.accounts.add_score(account, NpcMatchScoreGame.BASKETBALL, 5, 0.0, JSON.stringify({"against": 7, "stats": {"blocks": 3}}), now[0] - 90000, "easy")
	expect_error("Parse JSON failed. Error at line 0: Unknown error getting token")
	server.accounts.add_score(account, NpcMatchScoreGame.BASKETBALL, 8, 1.0, "", now[0] - 90000, "hard")
	check_eq(server.daily.stars(account).versus_npc, {"easy": 3, "hard": 1}, "A loss adds none, a win without details its first")
	check_eq(ServerDaily.new(server.lobby, server.accounts, server.login).stars(account), server.daily.stars(account), "A server started again reads the same")
	check_eq(server.daily.stars(server.login.account_of(net_b.api.get_unique_id())), {}, "Another account has its own")

	# A match against the computer is saved and the list comes again.
	_stand(server, a, a_id, COURT_AT)
	await ticks(5)
	net_a.open_round(NpcMatchScoreGame.BASKETBALL, COURT, "normal")
	await ticks(10)
	now[0] += 61
	net_a.finish_round(NpcMatchScoreGame.BASKETBALL, _match(9, 27, "hard"))
	check(await NetTestSupport.wait_until(self, func() -> bool: return answers.size() >= 1)
			and int(answers[0][0].get("reason", -1)) == ServerScores.Refusal.IMPOSSIBLE, "A summary for another level is refused")
	net_a.open_round(NpcMatchScoreGame.BASKETBALL, COURT, "normal")
	await ticks(10)
	now[0] += 61
	net_a.finish_round(NpcMatchScoreGame.BASKETBALL, _match(9, 27))
	check(await NetTestSupport.wait_until(self, func() -> bool: return answers.size() >= 2) and bool(answers[1][0].saved)
			and int(answers[1][0].score) == 9, "A match against the computer is saved with the player's points")
	check(await NetTestSupport.wait_until(self, func() -> bool: return lists.size() >= 2), "and the list is sent again")
	var saved := server.accounts.rounds_between(account, DailyRules.day_start(day), DailyRules.day_start(day + 1))
	check(saved.size() == 1 and saved[0].game == NpcMatchScoreGame.BASKETBALL and saved[0].song_id == "normal"
			and int(saved[0].detail.against) == 27 and int(saved[0].detail.won) == 0 and int(saved[0].detail.stats.shots) == 9,
			"The row keeps the level, the other side's points and the statistics")
	_stand(server, a, a_id, PITCH_AT)
	await ticks(5)
	net_a.open_round(NpcMatchScoreGame.FOOTBALL, PITCH, "easy")
	await ticks(10)
	now[0] += 61
	net_a.finish_round(NpcMatchScoreGame.FOOTBALL, _match(4, 2, "easy"))
	check(await NetTestSupport.wait_until(self, func() -> bool: return answers.size() >= 3) and bool(answers[2][0].saved),
			"A football match at the pitch is saved too")
	check_eq(server.accounts.rounds_between(account, DailyRules.day_start(day), DailyRules.day_start(day + 1)).size(), 2, "Two rounds today")
	check(server.accounts.rounds_between(account, DailyRules.day_start(day + 1), DailyRules.day_start(day + 2)).is_empty(), "none tomorrow")

	# Finishing the day's three gives the title, which the other client sees.
	for challenge in DailyRules.pick(server.daily.pool.challenges, day):
		_finish(server.accounts, account, challenge, now[0])
	server._refresh_daily(a_id)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return not lists.is_empty() and int(lists.back()[0].done) == 3), "With the three done the list says 3/3")
	check_eq(str(lists.back()[0].title), DailyRules.TITLE, "and gives the title")
	check_eq(room.player_node(a_id).title, DailyRules.TITLE, "The server puts it on the player's node")
	var seen_by_b := func() -> RemotePlayer:
		var room_b := (b.lobby as NetLobby).room(RoomRules.PUBLIC_CODE)
		return room_b.players.get_node_or_null(str(a_id)) as RemotePlayer if room_b != null else null
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return seen_by_b.call() != null and seen_by_b.call().title == DailyRules.TITLE), "The other client receives it")
	check(seen_by_b.call().overhead().title().is_empty() and seen_by_b.call().overhead().display_name() == "Minh Khoa",
			"and keeps it for the card: over the head is the name alone (owner, 2026-12-08)")
	check(server.daily.title_of(net_b.api.get_unique_id()).is_empty(), "The other player has no title")
	for peer: int in [a_id, net_b.api.get_unique_id(), 1]:
		check_eq(server.daily.send(peer), server.daily.title_of(peer), "send() returns the title title_of() gives (peer 1: not logged in)")

	# The finished day is in the ĐRL ledger (ServerDrl, after a saved round), and the title is kept for good (PD-081).
	check_eq(server.accounts.drl_count(account, DrlRules.DAILY_ALL, day, day), 0, "Rounds written past the server leave no ledger row")
	server.drl.on_round(a_id, NpcMatchScoreGame.BASKETBALL, {})
	check_eq(server.accounts.drl_count(account, DrlRules.DAILY_ALL, day, day), 1, "A saved round with the three done writes the day's row")
	now[0] += DailyRules.DAY
	server._refresh_daily(a_id)
	check(await NetTestSupport.wait_until(self, func() -> bool: return int(lists.back()[0].day) == day + 1), "The next day brings its own list")
	check(int(lists.back()[0].done) == 0 and str(lists.back()[0].title) == DailyRules.TITLE, "with nothing done, and the title still held")
	now[0] += 30 * DailyRules.DAY
	server._refresh_daily(a_id)
	check(await NetTestSupport.wait_until(self, func() -> bool: return int(lists.back()[0].day) == day + 31)
			and int(lists.back()[0].done) == 0 and str(lists.back()[0].title) == DailyRules.TITLE,
			"A month without the challenges keeps the title")
	check_eq(room.player_node(a_id).title, DailyRules.TITLE, "on the player's node")
	check(seen_by_b.call().title == DailyRules.TITLE and seen_by_b.call().overhead().title().is_empty(), "and for the other client")
	check(server.daily.title_of(net_b.api.get_unique_id()).is_empty(), "A player who never finished a day still has none")
	NetTestSupport.cleanup(server, [a, b])
	await ticks(2)
