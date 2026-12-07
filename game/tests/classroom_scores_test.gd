extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/classroom_scores_test.gd
## C7 (PD-067 point 7): the classroom's lessons are saved by the server. AccountStore: the summed leaderboard (a week
## of lessons), a player's place on it, and the grade book counted from accuracy. ClassroomScoreGame: its subjects,
## that no client can open a round of it, the grade book and the champion of last week ("Thủ khoa"). ClassSession:
## the result hook reports real players only and its answer joins the result. With a real server and two clients: a
## lesson played to the end is saved for the real player (not for the NPCs), the result says so with the record, the
## week and the grade book; a second lesson adds up in the week while all time keeps the best; the daily list comes
## again; a client cannot open a classroom round; last week's first place wears "Thủ khoa" before "Chăm chỉ".

const PARAMS: ClassParams = preload("res://data/minigames/classroom/classroom.tres")
const SCHEDULE: ClassSchedule = preload("res://data/minigames/classroom/class_schedule.tres")
const PLACES: ClassroomPlaces = preload("res://data/minigames/classroom/classroom_places.tres")
const GAME := ClassRules.GAME_ID
## Monday 2026-11-16 00:00 in Vietnam (UTC+7), and the Wednesday of that week at 10:00 (Mạng máy tính).
const MONDAY := 1794762000
const WEDNESDAY := MONDAY + 2 * 86400 + 10 * 3600
const WEEK := 7 * 86400
const SEAT := 9

var _reported: Array = []


func run_tests() -> void:
	_test_store()
	_test_score_game()
	_test_session_hook()
	await _test_server()


func _test_store() -> void:
	var store := AccountStore.new()
	check(store.open(AccountStore.MEMORY), "A database opens")
	var lan: int = store.find_or_create("dev:lan", "Lan").id
	var huy: int = store.find_or_create("dev:huy", "Huy").id
	var an: int = store.find_or_create("dev:an", "An").id
	store.add_score(lan, GAME, 3000, 0.6, "{}", MONDAY + 10, "net")
	store.add_score(lan, GAME, 2500, 0.4, "{}", MONDAY + 20, "net")
	store.add_score(huy, GAME, 5000, 1.0, "{}", MONDAY + 30, "net")
	store.add_score(an, GAME, 5500, 0.8, "{}", MONDAY + 40, "net")
	store.add_score(an, GAME, 9000, 1.0, "{}", MONDAY + 50, "db")
	store.add_score(huy, GAME, 9000, 1.0, "{}", MONDAY - 100, "net")
	var week := store.sum_board(GAME, MONDAY, MONDAY + WEEK, 5, "net")
	check_eq(week.map(func(row: Dictionary) -> String: return "%s %d" % [row.name, row.score]), ["Lan 5500", "An 5500", "Huy 5000"],
			"The week adds up each player's lessons of the subject; on a tie whoever got there first leads")
	check_eq(store.sum_board(GAME, MONDAY, MONDAY + WEEK, 1, "net").size(), 1, "The board stops at its limit")
	check_eq(store.sum_board(GAME, MONDAY - WEEK, MONDAY, 5, "net").map(func(row: Dictionary) -> String: return row.name), ["Huy"],
			"The week before holds only its own lessons")
	check_eq(store.sum_place(an, GAME, MONDAY, MONDAY + WEEK, "net"), {"rank": 2, "score": 5500}, "A player's place and sum")
	check_eq(store.sum_place(an, GAME, MONDAY - WEEK, MONDAY, "net"), {"rank": 0, "score": -1}, "No lesson: no place")
	check_eq(store.board(GAME, 0, 5, "net").map(func(row: Dictionary) -> String: return "%s %d" % [row.name, row.score]),
			["Huy 9000", "An 5500", "Lan 3000"], "All time is still each player's best lesson")
	check_eq(store.passed_count(lan, GAME, "net", 0.5), 1, "The grade book counts lessons at or above the pass share")
	check_eq(store.passed_count(huy, GAME, "net", 0.5), 2, "over all time")
	check_eq(store.passed_count(an, GAME, "os", 0.5), 0, "and per subject")
	store.add_score(lan, GAME, 100, 0.5, "{}", MONDAY + 60, "net")
	check_eq(store.passed_count(lan, GAME, "net", 0.5), 2, "Exactly the pass share counts")
	store.close()


func _test_score_game() -> void:
	var game := ClassroomScoreGame.new()
	check_eq(game.game_id(), "classroom", "The classroom's game ID")
	check(game.has_variant("net") and game.has_variant("review") and not game.has_variant("uit") and not game.has_variant(""),
			"Its variants are the subjects a lesson can be on")
	check(game.week_adds_up() and not ShootoutScoreGame.new().week_adds_up(), "Its week adds up; Ném bóng's does not")
	check(not game.is_possible({"score": 5000}, "net"), "No client summary ever fits it")
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	var lan: int = store.find_or_create("dev:lan", "Lan").id
	var huy: int = store.find_or_create("dev:huy", "Huy").id
	store.add_score(lan, GAME, 4000, 0.8, "{}", MONDAY - 3 * 86400, "net")
	store.add_score(huy, GAME, 3000, 0.4, "{}", MONDAY - 2 * 86400, "net")
	store.add_score(huy, GAME, 2000, 0.6, "{}", MONDAY - 86400, "net")
	store.add_score(huy, GAME, 2500, 0.6, "{}", MONDAY - 86400, "review")
	check_eq(game.champion_title(store, huy, MONDAY), "Thủ khoa Mạng", "Last week's first place of a subject holds its title, by its short name")
	check_eq(game.champion_title(store, lan, MONDAY), "", "The others hold none")
	check_eq(game.champion_title(store, huy, MONDAY + WEEK), "", "The title lasts one week")
	check_eq(game.champion_title(store, huy, MONDAY - WEEK), "", "and does not reach back")
	store.add_score(lan, GAME, 9000, 1.0, "{}", MONDAY - 86400, "net")
	check_eq(game.champion_title(store, huy, MONDAY), "Thủ khoa Ôn tập", "A player who lost one subject may still hold another")
	check_eq(game.passed_lessons(store, huy, "net"), 1, "The grade book counts passed lessons of the subject")
	var extra := game.board_extra(store, huy, "net", MONDAY)
	check(extra.passed == 1 and extra.lessons_to_pass == PARAMS.lessons_to_pass and extra.champion == "Lan",
			"The board carries the grade book and last week's first place")
	for subject in SCHEDULE.taught_subjects() + [SCHEDULE.review_subject]:
		var entry := SCHEDULE.subject(subject)
		check(not entry.short_name.is_empty() and text_width(ClassroomScoreGame.TITLE_FORMAT % entry.short_name) <= 120.0,
				"%s: a short name whose title fits over a name tag" % subject)
	store.close()


func _on_result(peer: int, row: Dictionary) -> Dictionary:
	_reported.append([peer, row])
	return {"saved": true, "week_rank": 7}


func _test_session_hook() -> void:
	var bank := QuestionBank.load_bank(SCHEDULE.bank_subjects())
	var inbox := {}
	var room: Array[int] = [101, 102]
	var round1 := PARAMS.duplicate() as ClassParams
	round1.rounds_played = 1
	round1.golden_chance = 0.0
	round1.roll_call_chance = 0.0
	round1.podium_ms = 0
	var session := ClassSession.new(round1, bank, SCHEDULE, PLACES, func(peer: int, kind: StringName, payload: Dictionary) -> void:
		if not inbox.has(peer):
			inbox[peer] = []
		inbox[peer].append([kind, payload]), func() -> Array[int]: return room, 7)
	session.now_unix = func() -> int: return WEDNESDAY
	session.on_result = _on_result
	_reported.clear()
	var now := 0
	session.sit(101, "Lan", 3, now)
	now += PARAMS.lobby_ms
	session.tick(now)
	for index in PARAMS.questions_per_round:
		now += PARAMS.read_ms
		session.tick(now)
		if index < 3:
			session.answer(101, index + 1, session.current_question().answer, now + 100)
		now += PARAMS.r1_answer_ms
		session.tick(now)
		now += PARAMS.reveal_ms
		session.tick(now)
		now += PARAMS.board_ms
		session.tick(now)
	check_eq(session.phase, ClassSession.Phase.RESULT, "The lesson reaches its result")
	check_eq(_reported.size(), 1, "The hook is called once: for the real player, never for an NPC or a watcher")
	var row: Dictionary = _reported[0][1]
	check(_reported[0][0] == 101 and row.subject == "net" and row.correct == 3 and row.total == 5 and row.passed == true
			and row.count == 12 and row.rank >= 1 and row.score > 0, "It reports the subject, the score, the right answers and the rank")
	var result: Dictionary = (inbox[101] as Array).filter(func(m: Array) -> bool: return m[0] == &"result")[-1][1]
	check(result.saved == true and result.week_rank == 7 and result.correct == 3, "What the hook answers joins the player's result")


func _test_server() -> void:
	var server := NetTestSupport.start_server(self)
	var now := [WEDNESDAY]
	var clock := func() -> int: return now[0]
	server.scores.clock = clock
	server.daily.clock = clock
	server.classroom.now_unix = clock
	var fast := PARAMS.duplicate() as ClassParams
	fast.lobby_ms = 30000
	fast.read_ms = 100
	fast.r1_answer_ms = 400
	fast.reveal_ms = 80
	fast.clip_reveal_ms = 80
	fast.board_ms = 80
	fast.result_ms = 500
	fast.min_class = 4
	fast.rounds_played = 1
	fast.golden_chance = 0.0
	fast.roll_call_chance = 0.0
	fast.podium_ms = 0
	fast.bot_answer_min_ms = PackedInt32Array([50, 50, 50, 50])
	fast.bot_answer_max_ms = PackedInt32Array([120, 120, 120, 120])
	server.classroom.params = fast
	var a: Dictionary = NetTestSupport.make_client(self, "A")
	var b: Dictionary = NetTestSupport.make_client(self, "B")
	var net_a := a.net as NetClient
	var net_b := b.net as NetClient
	for net: NetClient in [net_a, net_b]:
		net.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_a.is_online() and net_b.is_online()), "Two clients connect")
	check(await NetTestSupport.login(self, a, "Minh Khoa") and await NetTestSupport.login(self, b, "Bao Ngoc"), "and log in")
	net_a.join("Minh Khoa", RoomRules.PUBLIC_CODE)
	net_b.join("Bao Ngoc", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_a.room != null and net_b.room != null), "and join the room")
	var a_id := net_a.api.get_unique_id()
	var room := server.lobby.room(RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return room.player_node(a_id) != null), "A is in the room")
	var account := server.login.account_of(a_id)
	var got := record(net_a.room.classroom.received)
	var lists := record(net_a.daily_received)
	var answers := record(net_a.round_result)
	var boards := record(net_a.board_received)
	var results := func() -> Array:
		return got.filter(func(m: Array) -> bool: return m[0] == &"result").map(func(m: Array) -> Dictionary: return m[1])

	# A client cannot open a classroom round itself.
	net_a.open_round(GAME, &"", "net")
	check(await NetTestSupport.wait_until(self, func() -> bool: return answers.size() >= 1)
			and int(answers[0][0].get("reason", -1)) == ServerScores.Refusal.NOT_AT_COURT, "A client cannot open a classroom round")

	# A walks into the classroom, sits and plays a lesson, answering right every time.
	var node := room.player_node(a_id)
	(a.player as Node2D).position = PLACES.seats[SEAT] + PLACES.stand_offset
	net_a.set_level(PLACES.level_id)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return node.level_id == PLACES.level_id and node.net_position.distance_to((a.player as Node2D).position) < 2.0), "A walks to a seat of the classroom")
	net_a.room.classroom.sit(SEAT)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return server.classroom.session(RoomRules.PUBLIC_CODE) != null and server.classroom.session(RoomRules.PUBLIC_CODE).seat_of(a_id) == SEAT), "A sits")
	var session := server.classroom.session(RoomRules.PUBLIC_CODE)
	var play := func(right: int) -> void:
		var asked := 0
		net_a.room.classroom.start_now()
		var before: int = results.call().size()
		while results.call().size() == before:
			if session.phase == ClassSession.Phase.ANSWER and session.state().question > asked:
				asked = session.state().question
				var answer := session.current_question().answer
				net_a.room.classroom.answer(asked, answer if asked <= right else (answer + 1) % 4)
			await ticks(1)
	var daily_before := lists.size()
	await play.call(5)
	var first: Dictionary = results.call()[-1]
	check(first.saved == true and first.new_record == true and int(first.best) == int(first.score) and int(first.score) > 0,
			"The result says the lesson was saved, as a new record")
	check(int(first.week_total) == int(first.score) and int(first.week_rank) == 1, "with the week's total and rank")
	check(int(first.passed_lessons) == 1 and int(first.lessons_to_pass) == 5 and first.passed == true, "and the grade book: 1 of 5")
	var rows := server.accounts.rounds_between(account, WEDNESDAY - 86400, WEDNESDAY + 86400)
	check(rows.size() == 1 and rows[0].game == GAME and rows[0].song_id == "net" and is_equal_approx(rows[0].accuracy, 1.0)
			and int(rows[0].detail.correct) == 5 and int(rows[0].detail.total) == 5 and int(rows[0].detail.passed) == 1,
			"One row is saved: the subject, the accuracy and the details")
	check_eq(server.accounts.board(GAME, 0, 10, "net").size(), 1, "The NPC classmates are not saved")
	check(lists.size() > daily_before, "A saved lesson sends the daily list again")

	# A second lesson with two right answers: the week adds up, all time keeps the best, the grade book stays at 1.
	check(await NetTestSupport.wait_until(self, func() -> bool: return session.phase == ClassSession.Phase.LOBBY), "The next lobby opens")
	now[0] += 600
	await play.call(2)
	var second: Dictionary = results.call()[-1]
	check(second.saved == true and second.new_record == false and int(second.best) == int(first.score), "A weaker lesson is saved without a record")
	check_eq(int(second.week_total), int(first.score) + int(second.score), "The week's total adds both lessons")
	check(int(second.passed_lessons) == 1 and second.passed == false, "Two of five right does not count for the grade book")
	boards.clear()
	net_a.request_board(GAME, &"", "net")
	check(await NetTestSupport.wait_until(self, func() -> bool: return boards.size() >= 1), "The subject's board answers")
	var board: Dictionary = boards[0][0]
	check(board.week.top.size() == 1 and int(board.week.top[0].score) == int(first.score) + int(second.score) and bool(board.week.top[0].mine)
			and int(board.week.own.rank) == 1, "This week is the sum")
	check(int(board.all.top[0].score) == int(first.score) and int(board.best) == int(first.score), "All time is the best lesson")
	check(int(board.passed) == 1 and int(board.lessons_to_pass) == 5 and str(board.champion).is_empty(), "with the grade book and no champion yet")

	# Next week A led last week's Mạng máy tính: the title, before "Chăm chỉ".
	check(room.player_node(a_id).title.is_empty(), "This week A holds no title")
	now[0] += WEEK
	server._refresh_daily(a_id)
	check_eq(room.player_node(a_id).title, "Thủ khoa Mạng", "The week after, the first place of the subject is its Thủ khoa")
	check(await NetTestSupport.wait_until(self, func() -> bool: return str(lists.back()[0].title) == "Thủ khoa Mạng"), "and the client is told")
	var day := DailyRules.day_of(now[0])
	for challenge in DailyRules.pick(server.daily.pool.challenges, day):
		var detail := {} if challenge.metric in [&"rounds", &"score", &"accuracy"] else {String(challenge.metric): challenge.target}
		server.accounts.add_score(account, challenge.game, challenge.target, 1.0, JSON.stringify(detail), now[0],
				"db" if challenge.game == GAME else "")
	server._refresh_daily(a_id)
	check(await NetTestSupport.wait_until(self, func() -> bool: return int(lists.back()[0].done) == 3), "With the day's challenges done")
	check_eq(room.player_node(a_id).title, "Thủ khoa Mạng", "the rarer title stays")
	var seen_by_b := func() -> RemotePlayer:
		return (b.lobby as NetLobby).room(RoomRules.PUBLIC_CODE).players.get_node_or_null(str(a_id)) as RemotePlayer
	check(await NetTestSupport.wait_until(self, func() -> bool: return seen_by_b.call() != null and seen_by_b.call().title == "Thủ khoa Mạng"),
			"The other client sees it over A's name")
	now[0] += WEEK
	server._refresh_daily(a_id)
	check_eq(room.player_node(a_id).title, "", "Two weeks later it is gone")
	NetTestSupport.cleanup(server, [a, b])
	await ticks(2)
