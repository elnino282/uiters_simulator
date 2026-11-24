extends SceneTreeTest
## godot --headless --path game --script res://tests/classroom_session_test.gd
## C3 (PD-067): one room's classroom on the server, without nodes or network, on a hand-driven clock. Seats are first
## come, first served; the first real player starts the 60 s lobby and standing up empties it; NPCs fill the class up
## to 12; round 1 plays five questions (read 3 s without answers, then 10 s to answer, reveal, board) scored by
## ClassRules; the result, then a new lobby with the real players still seated; and a lesson nobody real is left in ends.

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


func _new_session() -> ClassSession:
	_inbox.clear()
	var session := ClassSession.new(PARAMS, _bank, SCHEDULE, PLACES, _on_send, func() -> Array[int]: return _room, 7)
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
