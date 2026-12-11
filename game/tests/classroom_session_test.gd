extends SceneTreeTest
## godot --headless --path game --script res://tests/classroom_session_test.gd
## C3 (PD-067): one room's classroom on the server, without nodes or network, on a hand-driven clock. Seats are first
## come, first served; the first real player starts the 60 s lobby and standing up empties it; NPCs fill the class up
## to 12; round 1 plays five questions (read 3 s without answers, then 10 s to answer, reveal, board) scored by
## ClassRules; the result, then a new lobby with the real players still seated; and a lesson nobody real is left in ends.
## C4: round 2 on the same clock. A hand raised while the question is read locks its player out for a second; hands
## are ordered as the server gets them and the second closes the window; the first hand answers while the others guess
## Right or Wrong (first guess only, never the one answering), who sees the tally; a wrong or missing first answer
## passes to the second hand; nobody raising scores nobody; the points follow ClassRules; a question counts for the
## grade book for whoever answered or guessed it right; the one answering leaving ends its turn; NPCs take turns too.
## Deadlines: an answer, a hand, a guess and a "Có!" count until the last millisecond and never at or after the mark,
## whether or not the server ticked in between, and whoever pressed hears which ("heard"); a guess of turn 1 or a hand of
## an earlier question never counts for the next.
## Audit MG-classroom-03: with eleven NPCs, a player whose hand reaches the server 900 ms after hands may go up is first
## in at least 70% of 200 round 2 questions on a fixed seed.

const PARAMS: ClassParams = preload("res://data/minigames/classroom/classroom.tres")
const SCHEDULE: ClassSchedule = preload("res://data/minigames/classroom/class_schedule.tres")
const PLACES: ClassroomPlaces = preload("res://data/minigames/classroom/classroom_places.tres")
## 2026-11-25 10:00 in Vietnam, a Wednesday (Mạng máy tính).
const WEDNESDAY := 1795366800 + 2 * 86400 + 10 * 3600
const A := 101
const B := 102
const WATCHER := 103

var _bank: QuestionBank
## peer → [[kind, payload], …]
var _inbox: Dictionary = {}
var _room: Array[int] = [A, B, WATCHER]


func run_tests() -> void:
	_bank = QuestionBank.load_bank(SCHEDULE.bank_subjects())
	check(_bank != null, "The question bank loads")
	_test_places()
	_test_seats_and_lobby()
	_test_lesson()
	_test_empty_lesson_ends()
	_test_start_now()
	_test_round2()
	_test_round2_leaver()
	_test_round2_with_bots()
	_test_player_gets_the_turn()
	_test_deadlines()
	_test_late_presses()
	_test_watchers_do_not_keep_a_lesson()
	_test_fixed_lesson_and_missed()
	_test_projector_question()


## A session of round 1 only (the C3 tests), or of the whole lesson.
func _new_session(rounds: int = 1) -> ClassSession:
	_inbox.clear()
	var params := PARAMS.duplicate() as ClassParams
	params.rounds_played = rounds
	params.golden_chance = 0.0
	params.roll_call_chance = 0.0
	params.podium_ms = 0
	var session := ClassSession.new(params, _bank, SCHEDULE, PLACES, _on_send, func() -> Array[int]: return _room, 7)
	session.now_unix = func() -> int: return WEDNESDAY
	return session


func _on_send(peer: int, kind: StringName, payload: Dictionary) -> void:
	if not _inbox.has(peer):
		_inbox[peer] = []
	_inbox[peer].append([kind, payload])


## The messages of `kind` `peer` got, oldest first.
func _got(peer: int, kind: StringName) -> Array:
	return (_inbox.get(peer, []) as Array).filter(func(m: Array) -> bool: return m[0] == kind).map(func(m: Array) -> Dictionary: return m[1])


func _last(peer: int, kind: StringName) -> Dictionary:
	var all := _got(peer, kind)
	return all[-1] if not all.is_empty() else {}


func _test_places() -> void:
	check_eq(PLACES.seats.size(), 36, "36 seats")
	check(PLACES.index_of(&"seat_00") == 0 and PLACES.index_of(&"seat_35") == 35, "Seat IDs map to indexes")
	check(PLACES.index_of(&"seat_36") == -1 and PLACES.index_of(&"seat_7") == -1 and PLACES.index_of(&"desk") == -1, "Other IDs do not")


func _test_seats_and_lobby() -> void:
	var session := _new_session()
	check_eq(session.state()["ends_in_ms"], -1, "An empty lobby does not count down")
	check_eq(session.sit(A, "Minh Khoa", 4, 1000), ClassSession.Refusal.NONE, "A sits on seat 4")
	var state := _last(WATCHER, &"state")
	check(state.get("seats") == [[4, A, "Minh Khoa", false, 0]] and state.get("phase") == "lobby", "The whole room sees A on seat 4")
	check_eq(state.get("ends_in_ms"), PARAMS.lobby_ms, "and the 60 s countdown")
	check(state.get("subject") == "net" and state.get("subject_name") == "Mạng máy tính", "Wednesday is Mạng máy tính")
	check_eq(session.sit(B, "Bảo Ngọc", 4, 2000), ClassSession.Refusal.TAKEN, "B cannot take A's seat")
	check_eq(session.sit(A, "Minh Khoa", 5, 2000), ClassSession.Refusal.ALREADY_SEATED, "A cannot hold two seats")
	check_eq(session.sit(B, "Bảo Ngọc", 36, 2000), ClassSession.Refusal.BAD_SEAT, "There is no seat 36")
	check_eq(session.sit(B, "Bảo Ngọc", 5, 2000), ClassSession.Refusal.NONE, "B sits next to A")
	check_eq(session.state()["ends_in_ms"], PARAMS.lobby_ms - 1000, "The countdown kept running from A")
	session.stand(A, 3000)
	session.stand(B, 3000)
	check(session.members().is_empty() and session.state()["ends_in_ms"] == -1, "Everyone stood up: the countdown stops")
	session.tick(1000 + PARAMS.lobby_ms)
	check_eq(session.phase, ClassSession.Phase.LOBBY, "and no lesson starts")


func _test_lesson() -> void:
	var session := _new_session()
	session.sit(A, "Minh Khoa", 0, 0)
	session.sit(B, "Bảo Ngọc", 1, 10000)
	var now := PARAMS.lobby_ms - 1
	session.tick(now)
	check_eq(session.phase, ClassSession.Phase.LOBBY, "The lobby lasts 60 s from the first sitter")
	now += 1
	session.tick(now)
	check_eq(session.phase, ClassSession.Phase.READ, "then the lesson starts")
	var state := _last(WATCHER, &"state")
	check(state.get("real") == 2 and state.get("bots") == 10 and (state.get("seats") as Array).size() == 12, "Ten NPCs fill the class up to 12")
	var bot_names: Array = (state.get("seats") as Array).filter(func(s: Array) -> bool: return s[3]).map(func(s: Array) -> String: return s[2])
	check(bot_names.all(func(n: String) -> bool: return n.begins_with("Bot ")), "NPCs are named Bot …")
	check_eq(bot_names.duplicate().filter(func(n: String) -> bool: return bot_names.count(n) == 1).size(), 10, "each name once")
	var question := _last(A, &"question")
	check(question.get("number") == 1 and question.get("total") == 5 and not question.has("choices"), "Question 1 of 5 shows without its answers")
	check(_got(WATCHER, &"question").is_empty(), "Only the class gets the questions")
	var taken: Array = (state.get("seats") as Array).map(func(s: Array) -> int: return s[0])
	var free := range(36).filter(func(seat: int) -> bool: return not taken.has(seat))
	check_eq(session.sit(WATCHER, "Gia Huy", free[0], now + 100), ClassSession.Refusal.NONE, "A late sitter takes a free seat")
	check(_got(WATCHER, &"question").is_empty(), "and watches this lesson")

	var total_a := 0
	var streak := 0
	for number in range(1, 6):
		now += PARAMS.read_ms - 1
		session.tick(now)
		check_eq(session.phase, ClassSession.Phase.READ, "Q%d: 3 s to read" % number)
		now += 1
		session.tick(now)
		var choices := _last(A, &"choices")
		check(session.phase == ClassSession.Phase.ANSWER and choices.get("number") == number and (choices.get("choices") as Array).size() == 4,
				"Q%d: then the four answers" % number)
		var right := _right_answer(session)
		# A answers right after 2.5 s on every question but the third; B never answers.
		var choice := right if number != 3 else (right + 1) % 4
		session.answer(WATCHER, number, right, now + 100)
		session.answer(A, number, choice, now + 2500)
		session.answer(A, number, right, now + 2600)
		check_eq(_last(A, &"progress").get("total"), 12, "Q%d: the answered count covers the class" % number)
		session.tick(now + PARAMS.r1_answer_ms - 1)
		check_eq(session.phase, ClassSession.Phase.ANSWER, "Q%d: B's silence keeps the 10 s running" % number)
		now += PARAMS.r1_answer_ms
		session.tick(now)
		check_eq(session.phase, ClassSession.Phase.REVEAL, "Q%d: then the reveal" % number)
		var reveal := _last(A, &"reveal")
		streak = streak + 1 if number != 3 else 0
		var expected := 0 if number == 3 else ClassRules.round1_points(true, 2500, false, PARAMS) + ClassRules.streak_bonus(streak, PARAMS)
		total_a += expected
		check(reveal.get("answer") == right and reveal.get("choice") == choice and reveal.get("points") == expected and reveal.get("ms") == 2500,
				"Q%d: A's first tap counts (%d points)" % [number, expected])
		check(_last(B, &"reveal").get("points") == 0 and _last(B, &"reveal").get("choice") == -1, "Q%d: no answer scores 0" % number)
		var counts: Array = reveal.get("counts")
		check(counts.reduce(func(a: int, b: int) -> int: return a + b, 0) == 11, "Q%d: the counts cover everyone who answered" % number)
		now += PARAMS.reveal_ms
		session.tick(now)
		var board := _last(A, &"board")
		check(session.phase == ClassSession.Phase.BOARD and board.get("score") == total_a and board.get("count") == 12, "Q%d: the board" % number)
		check((board.get("top") as Array).size() == 5 and board.get("rank") >= 1, "Q%d: top 5 and A's rank" % number)
		var me: Array = (board.get("top") as Array).filter(func(row: Dictionary) -> bool: return row.me)
		check(me.is_empty() or me[0].score == total_a, "Q%d: A is marked on the board" % number)
		now += PARAMS.board_ms
		session.tick(now)
	check_eq(total_a, 4 * (600 + 300) + 100 + 100, "A's lesson: four right answers at 2.5 s, the streak broken at Q3")
	check_eq(session.phase, ClassSession.Phase.RESULT, "After question 5 comes the result")
	var result := _last(A, &"result")
	check(result.get("score") == total_a and result.get("correct") == 4 and result.get("passed") == true, "A passes the lesson (4 of 5)")
	check(_last(B, &"result").get("passed") == false, "B does not (0 of 5)")
	check(_got(WATCHER, &"result").is_empty(), "The watcher gets no result")
	now += PARAMS.result_ms
	session.tick(now)
	state = _last(WATCHER, &"state")
	check(session.phase == ClassSession.Phase.LOBBY and state.get("bots") == 0 and state.get("real") == 3, "A new lobby: the NPCs left, the real players stay")
	check_eq(state.get("ends_in_ms"), PARAMS.lobby_ms, "and it counts down at once")
	var ids := {}
	for id: StringName in session.seen:
		ids[id] = true
	check_eq(ids.size(), 5, "The room remembers the five questions it saw")


func _test_empty_lesson_ends() -> void:
	var session := _new_session()
	session.sit(A, "Minh Khoa", 0, 0)
	session.tick(PARAMS.lobby_ms)
	check_eq(session.phase, ClassSession.Phase.READ, "A lesson started with A and 11 NPCs")
	session.stand(A, PARAMS.lobby_ms + 10)
	check(session.phase == ClassSession.Phase.LOBBY and session.members().is_empty() and session.state()["ends_in_ms"] == -1,
			"A leaves: the NPCs do not play on alone")


## Vào học ngay (audit Sprint 3): once every seated real player asked, the lobby ends without the 60 s wait.
func _test_start_now() -> void:
	var session := _new_session()
	session.sit(A, "Minh Khoa", 0, 0)
	session.ready_up(WATCHER, 500)
	check_eq(session.state()["ready"], 0, "Someone who is not seated cannot ask")
	session.ready_up(A, 2000)
	check(session.state()["ready"] == 1 and session.state()["ends_in_ms"] == 0, "Alone: asking ends the countdown at once")
	session.tick(2001)
	check_eq(session.phase, ClassSession.Phase.READ, "and the lesson starts with the NPC classmates, 58 s early")
	session.ready_up(A, 2500)
	check_eq(session.state()["ready"], 1, "Asking during a lesson changes nothing")

	session = _new_session()
	session.sit(A, "Minh Khoa", 0, 0)
	session.sit(B, "Lan", 1, 0)
	session.ready_up(A, 1000)
	session.ready_up(A, 1100)
	session.tick(1200)
	check(session.phase == ClassSession.Phase.LOBBY and session.state()["ready"] == 1, "With two players, one asking is not enough (and asking twice counts once)")
	check_eq(session.state()["ends_in_ms"], PARAMS.lobby_ms - 1200, "The countdown runs on")
	check_eq(_last(B, &"state").get("ready"), 1, "The other player is told how many asked")
	session.ready_up(B, 3000)
	session.tick(3001)
	check_eq(session.phase, ClassSession.Phase.READ, "When both asked, the lesson starts")

	session = _new_session()
	session.sit(A, "Minh Khoa", 0, 0)
	session.sit(B, "Lan", 1, 0)
	session.ready_up(A, 500)
	session.stand(B, 800)
	session.tick(801)
	check_eq(session.phase, ClassSession.Phase.READ, "The one who had not asked leaves: those who asked start")


## The right answer of the question on screen (the server's own copy).
func _right_answer(session: ClassSession) -> int:
	return session.current_question().answer


## A two-player lesson without NPCs, taken to the reading time of question 6 (the first of round 2). Returns [session, now].
func _at_round2() -> Array:
	_inbox.clear()
	var params := PARAMS.duplicate() as ClassParams
	params.min_class = 2
	params.golden_chance = 0.0
	params.roll_call_chance = 0.0
	params.podium_ms = 0
	var session := ClassSession.new(params, _bank, SCHEDULE, PLACES, _on_send, func() -> Array[int]: return _room, 11)
	session.now_unix = func() -> int: return WEDNESDAY
	var now := 0
	session.sit(A, "Lan", 3, now)
	session.sit(B, "Huy", 4, now)
	now += PARAMS.lobby_ms
	session.tick(now)
	for index in PARAMS.questions_per_round:
		for step: int in [PARAMS.read_ms, PARAMS.r1_answer_ms, PARAMS.reveal_ms, PARAMS.board_ms]:
			now += step
			session.tick(now)
	return [session, now]


## From a round 2 reveal to the reading time of the next question (or the result).
func _next(session: ClassSession, now: int) -> int:
	session.tick(now + PARAMS.r2_reveal_ms - 1)
	check_eq(session.phase, ClassSession.Phase.REVEAL, "Round 2's reveal stays its own time")
	now += PARAMS.r2_reveal_ms
	session.tick(now)
	now += PARAMS.board_ms
	session.tick(now)
	return now


func _test_round2() -> void:
	var start := _at_round2()
	var session: ClassSession = start[0]
	var now: int = start[1]
	check(session.phase == ClassSession.Phase.READ and session.round_number() == 2 and session.state()["question"] == 6,
			"After five questions round 2 opens on question 6")
	check(int(_last(A, &"question").round) == 2 and int(_last(A, &"question").rounds) == 2 and int(_last(A, &"question").total) == 10,
			"The question says it is round 2 of 2, question 6 of 10")
	check_eq(session.members().size(), 2, "No NPC in this class of two")
	var scores := func() -> Array: return [_score(session, A), _score(session, B)]
	check_eq(scores.call(), [0, 0], "Nobody answered in round 1")

	# Question 6: A raises too early and is locked out; B is first, A second once the lock is over; B answers right.
	session.raise_hand(A, 6, now + 500)
	session.raise_hand(WATCHER, 6, now + 600)
	now += PARAMS.read_ms
	session.tick(now)
	check(session.phase == ClassSession.Phase.HAND and _last(A, &"choices").has("hand_ms") and not _last(A, &"choices").has("answer_ms"),
			"After the reading time hands may go up and the answers show")
	session.raise_hand(B, 6, now + 200)
	check_eq(_last(WATCHER, &"hands").seats, [4], "The whole room sees B's hand")
	session.raise_hand(A, 6, now + 500)
	check_eq(_last(A, &"hands").seats, [4], "A raised during the reading: locked out for a second")
	session.raise_hand(B, 6, now + 600)
	check_eq(_last(A, &"hands").seats, [4], "A hand goes up once")
	session.raise_hand(A, 6, now + PARAMS.r2_early_lock_ms)
	check_eq(_last(A, &"hands").names, ["Huy", "Lan"], "After the lock A is second")
	check(session.phase == ClassSession.Phase.TURN and int(_last(A, &"hands").answering) == 4, "The second hand closes the window: B's turn")
	now += PARAMS.r2_early_lock_ms
	var turn_a := _last(A, &"turn")
	var turn_b := _last(B, &"turn")
	check(turn_a.name == "Huy" and turn_a.me == false and turn_b.me == true and int(turn_b.order) == 1 and int(turn_b.answer_ms) == PARAMS.r2_answer_ms,
			"Everyone is told whose turn it is; B is told it is its own")
	var right := session.current_question().answer
	session.answer(A, 6, right, now + 100)
	check(session.phase == ClassSession.Phase.TURN, "Only the one whose turn it is may answer")
	session.guess(B, 6, 1, true, now + 150)
	check_eq(int(_last(B, &"guesses").right), 0, "nor may it guess on itself")
	session.guess(A, 6, 1, true, now + 200)
	check(int(_last(B, &"guesses").right) == 1 and int(_last(B, &"guesses").wrong) == 0 and int(_last(B, &"guesses").total) == 1,
			"The one answering sees the class's guesses")
	session.guess(A, 6, 1, false, now + 300)
	check_eq(int(_last(B, &"guesses").right), 1, "The first guess counts")
	session.answer(B, 6, right, now + 2000)
	check_eq(session.phase, ClassSession.Phase.REVEAL, "B's answer ends the turn")
	var reveal_a := _last(A, &"reveal")
	var reveal_b := _last(B, &"reveal")
	check(int(reveal_b.round) == 2 and int(reveal_b.points) == 1000 and int(reveal_b.my_turn) == 1 and reveal_b.counted == true, "First hand right: +1000")
	check(int(reveal_a.points) == 100 and int(reveal_a.my_turn) == 0 and reveal_a.counted == true, "A guessed Right: +100, and the question counts for A too")
	check(reveal_a.turns.size() == 1 and reveal_a.turns[0].name == "Huy" and reveal_a.turns[0].correct == true
			and int(reveal_a.turns[0].guessed_right) == 1, "The reveal tells the turn and the guesses on it")
	check_eq(_last(WATCHER, &"hands").answering, -1, "At the reveal nobody is answering")
	now = _next(session, now + 2000)

	# Question 7: only A raises; the window runs its 5 s; A answers wrong; B guessed Wrong.
	check_eq(_last(WATCHER, &"hands").seats, [], "A new question starts with no hands up")
	now += PARAMS.read_ms
	session.tick(now)
	session.raise_hand(A, 7, now + 300)
	session.tick(now + PARAMS.r2_hand_ms - 1)
	check_eq(session.phase, ClassSession.Phase.HAND, "One hand does not close the window")
	now += PARAMS.r2_hand_ms
	session.tick(now)
	check(session.phase == ClassSession.Phase.TURN and _last(A, &"turn").me == true, "After 5 s it is A's turn")
	session.guess(B, 7, 1, false, now + 100)
	session.answer(A, 7, (session.current_question().answer + 1) % 4, now + 500)
	check_eq(session.phase, ClassSession.Phase.REVEAL, "A wrong answer with no second hand goes to the reveal")
	check(int(_last(A, &"reveal").points) == -300 and _last(A, &"reveal").counted == false, "First hand wrong: -300")
	check(int(_last(B, &"reveal").points) == 100 and _last(B, &"reveal").counted == true, "B guessed Wrong: +100")
	now = _next(session, now + 500)

	# Question 8: A then B; A is wrong, the turn passes, B is right; A guessed Right on B.
	now += PARAMS.read_ms
	session.tick(now)
	session.raise_hand(A, 8, now + 100)
	session.raise_hand(B, 8, now + 150)
	now += 150
	session.guess(B, 8, 1, true, now + 50)
	session.answer(A, 8, (session.current_question().answer + 2) % 4, now + 400)
	check_eq(session.phase, ClassSession.Phase.PASS, "A wrong first answer passes the turn")
	var passed := _last(B, &"pass")
	check(passed.name == "Lan" and passed.next == "Huy" and passed.me_next == true and _last(A, &"pass").me_next == false
			and _last(A, &"pass").my_guesses.is_empty(), "Both are told A was wrong and B is next")
	check(passed.my_guesses.size() == 1 and passed.my_guesses[0].correct == false and int(passed.my_guesses[0].points) == 0,
			"and B that its guess was wrong")
	now += 400 + PARAMS.r2_pass_ms
	session.tick(now)
	check(session.phase == ClassSession.Phase.TURN and _last(B, &"turn").me == true and int(_last(B, &"turn").order) == 2, "After the pause it is B's turn")
	session.guess(A, 8, 2, true, now + 100)
	session.answer(B, 8, session.current_question().answer, now + 900)
	check(int(_last(B, &"reveal").points) == 700 and int(_last(A, &"reveal").points) == -300 + 100, "Second hand right: +700; A lost 300 and won 100 on its guess")
	check_eq(_last(A, &"reveal").my_guesses, [{"order": 2, "right": true, "correct": true, "points": 100}], "The reveal tells A its guess apart")
	check(_last(A, &"reveal").turns.size() == 2 and _last(A, &"reveal").turns[0].correct == false and _last(A, &"reveal").turns[1].correct == true
			and int(_last(B, &"reveal").my_turn) == 2, "The reveal tells both turns")
	now = _next(session, now + 900)

	# Question 9: nobody raises.
	now += PARAMS.read_ms
	session.tick(now)
	now += PARAMS.r2_hand_ms
	session.tick(now)
	check(session.phase == ClassSession.Phase.REVEAL and _last(A, &"reveal").turns.is_empty() and int(_last(A, &"reveal").points) == 0,
			"Nobody raises: the answer is given and nobody scores")
	now = _next(session, now)

	# Question 10: A lets its 8 s run out; B (second) guessed Wrong on A, then answers wrong.
	now += PARAMS.read_ms
	session.tick(now)
	session.raise_hand(A, 10, now + 100)
	session.raise_hand(B, 10, now + 200)
	now += 200
	session.guess(B, 10, 1, false, now + 100)
	now += PARAMS.r2_answer_ms
	session.tick(now)
	check(session.phase == ClassSession.Phase.PASS and _last(B, &"pass").answered == false, "Time running out passes the turn too")
	now += PARAMS.r2_pass_ms
	session.tick(now)
	session.answer(B, 10, (session.current_question().answer + 1) % 4, now + 300)
	check(int(_last(A, &"reveal").points) == 0 and int(_last(B, &"reveal").points) == 100, "No answer costs nothing; a wrong second answer is 0; B's guess still paid")
	now = _next(session, now + 300)
	check_eq(session.phase, ClassSession.Phase.RESULT, "After question 10 the result")
	check_eq(scores.call(), [100 - 300 - 200, 1000 + 100 + 700 + 100], "The scores add up by ClassRules")
	var result_a := _last(A, &"result")
	var result_b := _last(B, &"result")
	check(int(result_a.correct) == 2 and int(result_b.correct) == 4 and int(result_a.total) == 10, "Right answers and right guesses count for the grade book, once a question")
	check(result_a.passed == false and result_b.passed == false and int(result_b.rank) == 1, "Four of ten does not pass; B leads")


func _score(session: ClassSession, peer: int) -> int:
	for member: ClassSession.Member in session.members():
		if member.peer == peer:
			return member.score
	return 0


func _test_round2_leaver() -> void:
	var start := _at_round2()
	var session: ClassSession = start[0]
	var now: int = start[1] + PARAMS.read_ms
	session.tick(now)
	session.raise_hand(A, 6, now + 100)
	session.raise_hand(B, 6, now + 200)
	check(session.phase == ClassSession.Phase.TURN and _last(A, &"turn").me == true, "A's turn")
	session.stand(A, now + 500)
	check(session.phase == ClassSession.Phase.PASS and _last(B, &"pass").me_next == true, "The one answering gets up: the turn passes to B")
	session.tick(now + 500 + PARAMS.r2_pass_ms)
	check(session.phase == ClassSession.Phase.TURN and _last(B, &"turn").me == true and _last(B, &"hands").seats == [4], "and B answers alone")
	session.stand(B, now + 3000)
	check(session.phase == ClassSession.Phase.LOBBY and _last(WATCHER, &"hands").seats.is_empty(), "The last player leaving ends the lesson and clears the hands")


## A whole lesson with ten NPCs and one idle player: it reaches the result, NPCs take turns, and every reveal's
## points follow the table.
func _test_round2_with_bots() -> void:
	var session := _new_session(2)
	var now := 0
	session.sit(A, "Lan", 3, now)
	now += PARAMS.lobby_ms
	session.tick(now)
	check_eq(session.members().size(), 12, "The class of twelve")
	var steps := 0
	var hand_phases := 0
	var turn_seen := false
	while session.phase != ClassSession.Phase.RESULT and steps < 20000:
		now += 50
		session.tick(now)
		steps += 1
		hand_phases += 1 if session.phase == ClassSession.Phase.HAND else 0
		turn_seen = turn_seen or session.phase == ClassSession.Phase.TURN
	check(session.phase == ClassSession.Phase.RESULT and now < 6 * 60 * 1000, "A lesson of ten questions ends in under six minutes (%d s)" % (now / 1000))
	check(turn_seen and hand_phases > 0, "NPCs raise hands and take turns")
	var reveals := _got(A, &"reveal").filter(func(reveal: Dictionary) -> bool: return int(reveal.round) == 2)
	check_eq(reveals.size(), 5, "Five round 2 reveals")
	var by_table := true
	var answered_by_bot := 0
	for reveal: Dictionary in reveals:
		by_table = by_table and reveal.turns.size() <= 2 and int(reveal.points) == 0 and int(reveal.my_turn) == 0
		for turn: Dictionary in reveal.turns:
			answered_by_bot += 1 if bool(turn.bot) else 0
			var expected := ClassRules.round2_points(int(turn.order), bool(turn.correct), false, PARAMS) if int(turn.choice) >= 0 else 0
			by_table = by_table and int(turn.points) == expected
		if reveal.turns.size() == 2:
			by_table = by_table and reveal.turns[0].correct == false
	check(by_table and answered_by_bot >= 3, "Each turn scored by the table; an idle player gains nothing (%d NPC turns)" % answered_by_bot)
	check(int(_last(A, &"result").total) == 10 and int(_last(A, &"result").count) == 12, "The result covers ten questions and twelve classmates")


## One player and eleven NPCs, lesson after lesson on a fixed seed: in each round 2 question the player's hand reaches
## the server 900 ms after hands may go up. It is the first hand (it answers first) in at least 70% of 200 questions.
func _test_player_gets_the_turn(questions: int = 200, reaction_ms: int = 900) -> void:
	var session := _new_session(2)
	var now := 0
	session.sit(A, "Lan", 3, now)
	var asked := 0
	var first := 0
	var in_two := 0
	var raised_for := 0
	var steps := 0
	while asked < questions and steps < 5000000:
		steps += 1
		if session.phase == ClassSession.Phase.LOBBY:
			session.ready_up(A, now)
		now += 50
		session.tick(now)
		var number := int(session.state()["question"])
		if session.phase != ClassSession.Phase.HAND or number == raised_for:
			continue
		raised_for = number
		_inbox.clear()
		now = session._answer_start_ms + reaction_ms
		session.raise_hand(A, number, now)
		asked += 1
		var seats: Array = _last(A, &"hands").get("seats", [])
		first += 1 if not seats.is_empty() and int(seats[0]) == 3 else 0
		in_two += 1 if seats.has(3) else 0
	var share := float(first) / maxf(asked, 1)
	print("Classroom hands: a hand at %d ms is first in %d/%d round 2 questions, one of the two hands in %d" % [reaction_ms, first, asked, in_two])
	check(asked == questions and share >= 0.7,
			"A hand at %d ms is first in %d of %d round 2 questions (%.0f%%, at least 70%%); one of the two hands in %d" % [
			reaction_ms, first, asked, share * 100.0, in_two])


func _heard(peer: int) -> Array:
	var last := _last(peer, &"heard")
	return [last.get("what", ""), last.get("ok"), last.get("reason", "")]


## Both press around the mark (no tick in between): one a millisecond before it, the other on it or after it.
func _test_deadlines() -> void:
	for late: int in [0, 1]:
		var at := "on the mark" if late == 0 else "1 ms after it"
		# Round 1's answer.
		_inbox.clear()
		var session := _new_session()
		session.sit(A, "Lan", 3, 0)
		session.sit(B, "Huy", 4, 0)
		session.tick(PARAMS.lobby_ms)
		var now := PARAMS.lobby_ms + PARAMS.read_ms
		session.tick(now)
		session.answer(A, 1, 0, now + PARAMS.r1_answer_ms - 1)
		session.answer(B, 1, 0, now + PARAMS.r1_answer_ms + late)
		check(_heard(A) == ["answer", true, ""] and _last(A, &"reveal").choice == 0, "Answer 1 ms before the mark: counts")
		check(_heard(B) == ["answer", false, "late"] and _last(B, &"reveal").choice == -1, "Answer %s: too late" % at)
		check_eq(session.phase, ClassSession.Phase.REVEAL, "and the late press itself found the time closed")

		# Round 2's hand.
		var start := _at_round2()
		session = start[0]
		now = start[1] + PARAMS.read_ms
		session.tick(now)
		session.raise_hand(A, 6, now + PARAMS.r2_hand_ms - 1)
		session.raise_hand(B, 6, now + PARAMS.r2_hand_ms + late)
		check(_heard(A) == ["hand", true, ""] and _heard(B) == ["hand", false, "late"] and _last(A, &"hands").names == ["Lan"],
				"Hands 1 ms before the mark and %s: only the first is up" % at)

		# Round 2's guess and the answer on a turn, then the second turn.
		start = _at_round2()
		session = start[0]
		now = start[1] + PARAMS.read_ms
		session.tick(now)
		session.raise_hand(A, 6, now + 1)
		session.raise_hand(B, 6, now + 2)
		now += 2
		session.guess(B, 6, 1, false, now + PARAMS.r2_answer_ms - 1)
		check_eq(_heard(B), ["guess", true, ""], "Guess 1 ms before the mark: counts")
		session.answer(A, 6, session.current_question().answer, now + PARAMS.r2_answer_ms + late)
		check(_heard(A) == ["answer", false, "late"] and session.phase == ClassSession.Phase.PASS and _last(B, &"pass").answered == false,
				"Turn 1's answer %s: its time ran out and turn 2 is next" % at)
		now += PARAMS.r2_answer_ms + late + PARAMS.r2_pass_ms
		session.tick(now)
		check(session.phase == ClassSession.Phase.TURN and _last(B, &"turn").me == true and int(_last(B, &"turn").order) == 2, "Turn 2 is B's")
		session.guess(A, 6, 2, true, now + PARAMS.r2_answer_ms + late)
		check(_heard(A) == ["guess", false, "late"] and int(_last(A, &"reveal").points) == 0, "Guess %s: too late" % at)

		# The roll call.
		var params := PARAMS.duplicate() as ClassParams
		params.min_class = 2
		params.golden_chance = 0.0
		params.roll_call_chance = 1.0
		_inbox.clear()
		session = ClassSession.new(params, _bank, SCHEDULE, PLACES, _on_send, func() -> Array[int]: return _room, 5)
		session.now_unix = func() -> int: return WEDNESDAY
		session.sit(A, "Lan", 3, 0)
		now = PARAMS.lobby_ms
		session.tick(now)
		while _got(A, &"roll_call").is_empty() and now < 600000:
			now += 10
			session.tick(now)
		session.present(A, now + PARAMS.roll_call_ms - (1 if late == 1 else 0))
		check_eq(_heard(A), ["present", late == 1, "" if late == 1 else "late"],
				"Có! %s" % ("1 ms before the mark: counts" if late == 1 else "on the mark: too late"))

	# The reading time ends while a hand is on its way: the hand goes up instead of locking its player out.
	var edge := _at_round2()
	var read: ClassSession = edge[0]
	read.raise_hand(A, 6, int(edge[1]) + PARAMS.read_ms)
	check(_heard(A) == ["hand", true, ""] and read.phase == ClassSession.Phase.HAND, "A hand on the first millisecond of the window goes up")


## What was pressed for an earlier turn or question never counts for the one that runs now.
func _test_late_presses() -> void:
	var start := _at_round2()
	var session: ClassSession = start[0]
	var now: int = start[1] + PARAMS.read_ms
	session.tick(now)
	session.raise_hand(A, 5, now + 50)
	check(_heard(A) == ["hand", false, "late"] and _last(A, &"hands").seats.is_empty(), "A hand of question 5 does not go up in question 6")
	session.raise_hand(A, 6, now + 100)
	session.raise_hand(B, 6, now + 200)
	now += 200
	session.answer(A, 6, (session.current_question().answer + 1) % 4, now + 300)
	now += 300 + PARAMS.r2_pass_ms
	session.tick(now)
	session.guess(A, 6, 1, true, now + 50)
	check_eq(_heard(A), ["guess", false, "late"], "A guess of turn 1 does not count in turn 2")
	session.guess(A, 6, 2, false, now + 100)
	check_eq(_heard(A), ["guess", true, ""], "A may still guess on turn 2")
	session.answer(B, 6, session.current_question().answer, now + 200)
	check_eq(int(_last(A, &"reveal").points), PARAMS.r2_first_wrong, "and only that guess was scored")
	session.raise_hand(B, 6, now + 300)
	session.raise_hand(WATCHER, 6, now + 300)
	check(_got(WATCHER, &"heard").is_empty(), "Someone outside the lesson hears nothing")


func _test_watchers_do_not_keep_a_lesson() -> void:
	var start := _at_round2()
	var session: ClassSession = start[0]
	var now: int = start[1]
	session.sit(WATCHER, "Gia Huy", 20, now)
	now += PARAMS.read_ms
	session.tick(now)
	session.raise_hand(A, 6, now + 100)
	session.stand(A, now + 200)
	check_eq(_last(WATCHER, &"hands").seats, [], "Someone with a hand up leaves: the room sees the hand go down")
	session.stand(B, now + 300)
	check(session.phase == ClassSession.Phase.LOBBY and session.state()["real"] == 1 and session.state()["ends_in_ms"] == PARAMS.lobby_ms,
			"The players of the lesson left: it ends, and the one who watched gets a new lobby")


## The demo set: its questions in order; the room hears which question is on; the result carries what each player missed
## (wrong answers first, then unanswered ones, two at most) and the reveals say why.
func _test_fixed_lesson_and_missed() -> void:
	var session := _new_session()
	for id in 5:
		var question := ClassQuestion.new()
		question.id = StringName("q_test_%03d" % id)
		question.text = "Câu %d" % (id + 1)
		question.choices = PackedStringArray(["a%d" % id, "b%d" % id, "c%d" % id, "d%d" % id])
		question.why = "Vì %d" % (id + 1)
		session.fixed_lesson.append(question)
	session.sit(A, "Lan", 3, 0)
	session.sit(B, "Huy", 4, 0)
	session.tick(PARAMS.lobby_ms)
	var now := PARAMS.lobby_ms
	for number in range(1, 6):
		check(_last(A, &"question").text == "Câu %d" % number and int(_last(WATCHER, &"state").question) == number,
				"Question %d of the set, and the room knows" % number)
		now += PARAMS.read_ms
		session.tick(now)
		var right := session.current_question().answer
		# A: question 1 unanswered, 2 right, 3 wrong, the others unanswered. B: all right.
		session.answer(B, number, right, now + 10)
		if number in [2, 3]:
			session.answer(A, number, right if number == 2 else (right + 1) % 4, now + 10)
		now += PARAMS.r1_answer_ms
		session.tick(now)
		check_eq(_last(A, &"reveal").why, "Vì %d" % number, "The reveal says why")
		now += PARAMS.reveal_ms
		session.tick(now)
		now += PARAMS.board_ms
		session.tick(now)
	var missed: Array = _last(A, &"result").missed
	check(missed.size() == 2 and int(missed[0].number) == 3 and int(missed[1].number) == 1, "A missed question 3 (wrong, first) and question 1")
	check(missed[0].answer == "a2" and missed[0].mine != "" and missed[0].mine != "a2" and missed[1].mine == "" and missed[1].why == "Vì 1",
			"with the right answer, A's own and why")
	check(_last(B, &"result").missed.is_empty(), "B missed none")


## The projector question (C8): asked in round 1 and never golden, wherever it was drawn; the room's state carries its clip
## and beat, only while it is on; its reveal stays longer.
func _test_projector_question() -> void:
	var clip := {"kind": "binary_search", "numbers": [3, 8, 12, 19, 25, 31, 40], "target": 31}
	for place: int in [1, 8]:
		for rng_seed in range(1, 21):
			var session := _new_session(2)
			session._params.golden_chance = 1.0
			session._rng.seed = rng_seed
			for id in 10:
				var question := ClassQuestion.new()
				question.id = StringName("q_test_%03d" % id)
				question.text = "Câu %d" % id
				question.choices = PackedStringArray(["Bên trái", "Bên phải", "c", "d"])
				question.answer = 1
				question.clip = clip if id == place else {}
				session.fixed_lesson.append(question)
			session.sit(A, "Lan", 3, 0)
			session.tick(PARAMS.lobby_ms)
			var at := range(10).filter(func(i: int) -> bool: return not session._questions[i].clip.is_empty())
			check(at == [1 if place == 1 else 4] and session._golden_index >= 1 and session._golden_index != at[0],
					"Drawn %d (seed %d): asked in round 1, and another question is golden" % [place, rng_seed])
			var ids := {}
			for question in session._questions:
				ids[question.id] = true
			check_eq(ids.size(), 10, "No question is lost")
	var session := _new_session()
	session._params.golden_chance = 0.0
	for id in 5:
		var question := ClassQuestion.new()
		question.id = StringName("q_test_%03d" % id)
		question.choices = PackedStringArray(["Bên trái", "Bên phải", "c", "d"])
		question.answer = 1
		question.clip = clip if id == 1 else {}
		session.fixed_lesson.append(question)
	session.sit(A, "Lan", 3, 0)
	session.tick(PARAMS.lobby_ms)
	var now := PARAMS.lobby_ms
	check(_last(A, &"question").clip.is_empty() and session.state().screen.is_empty(), "An ordinary question: the projector is off")
	now += PARAMS.read_ms
	session.tick(now)
	for step: int in [PARAMS.r1_answer_ms, PARAMS.reveal_ms, PARAMS.board_ms]:
		now += step
		session.tick(now)
	check_eq(_last(A, &"question").clip, clip, "The projector question carries its clip")
	check_eq(_last(WATCHER, &"state").screen, {"beat": 1, "clip": clip, "age_ms": 0}, "The room sees beat 1")
	session.tick(now + 700)
	check_eq(session.state().screen.age_ms, 700, "whoever walks in later joins it where it is")
	now += PARAMS.read_ms
	session.tick(now)
	check_eq(session.state().screen.beat, 1, "Beat 1 stays while the class answers")
	now += PARAMS.r1_answer_ms
	session.tick(now)
	check(session.phase == ClassSession.Phase.REVEAL and _last(WATCHER, &"state").screen == {"beat": 2, "clip": clip, "age_ms": 0}, "The reveal plays beat 2")
	session.tick(now + PARAMS.clip_reveal_ms - 1)
	check_eq(session.phase, ClassSession.Phase.REVEAL, "for its own, longer time")
	now += PARAMS.clip_reveal_ms
	session.tick(now)
	check_eq(session.phase, ClassSession.Phase.BOARD, "then the board")
	now += PARAMS.board_ms
	session.tick(now)
	check(_last(WATCHER, &"state").screen.is_empty() and int(_last(WATCHER, &"state").question) == 3, "The next question turns it off")
	session.stand(A, now)
	check(session.state().screen.is_empty(), "and so does an empty class")
