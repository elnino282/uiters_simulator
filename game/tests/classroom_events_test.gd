extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/classroom_events_test.gd
## C6 (PD-067): the lesson's events. TeacherLines: every event has lines, only the named ones hold a "%s", every line
## fits a chat bubble and the HUD bar. ClassSession on a hand clock: at most one golden question a lesson and never the
## first, its points tripled and a wrong answer costing 500 in both rounds; at most one roll call, on a board that
## then lasts its own time, answered in time or -200, only by whoever was called; the lecturer's lines at the lesson's
## moments, to the whole room; the podium before the result. The classroom level has the lecturer, whose bubble shows
## a line. The HUD: the golden chip, the roll call's button on Space, the lecturer's bar, the podium.

const PARAMS: ClassParams = preload("res://data/minigames/classroom/classroom.tres")
const SCHEDULE: ClassSchedule = preload("res://data/minigames/classroom/class_schedule.tres")
const PLACES: ClassroomPlaces = preload("res://data/minigames/classroom/classroom_places.tres")
const LINES: TeacherLines = preload("res://data/minigames/classroom/teacher_lines.tres")
const LEVEL_SCENE := "res://scenes/levels/toa_c_classroom.tscn"
const SCREEN := preload("res://scenes/minigames/classroom/classroom_screen.tscn")
const WEDNESDAY := 1795366800 + 2 * 86400 + 10 * 3600
const A := 101
const B := 102
const WATCHER := 103

var _bank: QuestionBank
var _inbox: Dictionary = {}
var _room: Array[int] = [A, B, WATCHER]


func run_tests() -> void:
	_bank = QuestionBank.load_bank(SCHEDULE.bank_subjects())
	_test_lines()
	_test_golden_placement()
	_test_golden_round1()
	_test_golden_round2()
	_test_roll_call()
	_test_roll_call_with_bots()
	_test_teacher_and_podium()
	await _test_level()
	await _test_screen()
	await _test_newcomer_screen()
	await _test_projector_screen()


func _on_send(peer: int, kind: StringName, payload: Dictionary) -> void:
	if not _inbox.has(peer):
		_inbox[peer] = []
	_inbox[peer].append([kind, payload])


func _got(peer: int, kind: StringName) -> Array:
	return (_inbox.get(peer, []) as Array).filter(func(m: Array) -> bool: return m[0] == kind).map(func(m: Array) -> Dictionary: return m[1])


func _last(peer: int, kind: StringName) -> Dictionary:
	var all := _got(peer, kind)
	return all[-1] if not all.is_empty() else {}


## A lesson of A and B (no NPC unless `min_class` asks) with the chances given, at the reading time of question 1.
func _lesson(rng_seed: int, golden: float, roll_call: float, min_class: int = 2, lines: TeacherLines = null) -> Array:
	_inbox.clear()
	var params := PARAMS.duplicate() as ClassParams
	params.min_class = min_class
	params.golden_chance = golden
	params.roll_call_chance = roll_call
	var session := ClassSession.new(params, _bank, SCHEDULE, PLACES, _on_send, func() -> Array[int]: return _room, rng_seed)
	session.now_unix = func() -> int: return WEDNESDAY
	session.teacher_lines = lines
	session.avatar_of = func(peer: int) -> String: return "look of %d" % peer
	session.sit(A, "Lan", 3, 0)
	session.sit(B, "Huy", 4, 0)
	session.tick(PARAMS.lobby_ms)
	return [session, PARAMS.lobby_ms]


## Plays the question being read to the end of its board without anyone doing anything; returns the new time.
func _idle_question(session: ClassSession, now: int) -> int:
	var number: int = session.state()["question"]
	while session.state()["question"] == number and session.phase != ClassSession.Phase.PODIUM and session.phase != ClassSession.Phase.RESULT:
		now += 100
		session.tick(now)
	return now


func _test_lines() -> void:
	for event in TeacherLines.EVENTS:
		var lines := LINES.lines(event)
		check(lines.size() >= 2, "%s: at least two lines" % event)
		for line in lines:
			var named := TeacherLines.NAMED.has(event)
			check(line.count("%s") == (1 if named else 0), "%s: %s" % [event, "one name in the line" if named else "no name in the line"])
			var shown := line.replace("%s", "Nguyễn Minh Khoa")
			check(text_width(shown) <= OverheadLabels.BUBBLE_MAX_WIDTH * OverheadLabels.BUBBLE_MAX_LINES - 24.0,
					"%s: fits a two-line bubble (%s)" % [event, shown])
			check(text_width("%s: %s" % [LINES.speaker, shown]) <= 528.0, "%s: fits the HUD bar" % event)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	check(LINES.pick(TeacherLines.STREAK, rng, "Lan").contains("Lan") and not LINES.pick(TeacherLines.STREAK, rng, "Lan").contains("%s"),
			"A named line carries the player's name")
	check(LINES.pick(&"nonsense", rng).is_empty() and LINES.lines(&"nonsense").is_empty(), "An unknown event has no line")
	check_eq(LINES.speaker, "Thầy Toàn", "The lecturer's name")


func _test_golden_placement() -> void:
	var with_golden := 0
	var ok := true
	var numbers := {}
	for rng_seed in range(1, 41):
		var start := _lesson(rng_seed, 1.0 if rng_seed <= 30 else 0.0, 0.0)
		var session: ClassSession = start[0]
		var now: int = start[1]
		while session.phase != ClassSession.Phase.PODIUM and session.phase != ClassSession.Phase.RESULT:
			now = _idle_question(session, now)
		var golden := _got(A, &"question").filter(func(q: Dictionary) -> bool: return bool(q.golden))
		if rng_seed <= 30:
			ok = ok and golden.size() == 1 and int(golden[0].number) >= 2
			with_golden += golden.size()
			if golden.size() == 1:
				numbers[int(golden[0].number)] = true
		else:
			ok = ok and golden.is_empty()
	check(ok and with_golden == 30, "A lesson has one golden question at most, never the first; none when the chance is 0")
	check(numbers.size() >= 5, "It falls on different questions (%s)" % [numbers.keys()])


## A lesson (seeds tried in turn) whose golden question is in round `wanted`, taken to that question's reading time.
func _to_golden(wanted: int) -> Array:
	for rng_seed in range(1, 200):
		var start := _lesson(rng_seed, 1.0, 0.0)
		var session: ClassSession = start[0]
		var now: int = start[1]
		while not session.is_golden() and session.phase == ClassSession.Phase.READ:
			now = _idle_question(session, now)
		if session.is_golden() and session.round_number() == wanted:
			return [session, now]
	return []


func _test_golden_round1() -> void:
	var start := _to_golden(1)
	check(not start.is_empty(), "A lesson with its golden question in round 1")
	if start.is_empty():
		return
	var session: ClassSession = start[0]
	var now: int = start[1] + PARAMS.read_ms
	session.tick(now)
	var number: int = session.state()["question"]
	session.answer(A, number, session.current_question().answer, now + 2500)
	session.answer(B, number, (session.current_question().answer + 1) % 4, now + 3000)
	session.tick(now + PARAMS.r1_answer_ms)
	check_eq(int(_last(A, &"reveal").points), 3 * ClassRules.round1_points(true, 2500, false, PARAMS), "A right answer to the golden question is tripled")
	check(int(_last(B, &"reveal").points) == PARAMS.golden_wrong and _last(B, &"reveal").golden == true, "A wrong one costs 500")
	var again := _to_golden(1)
	var session2: ClassSession = again[0]
	var now2: int = again[1] + PARAMS.read_ms
	session2.tick(now2)
	session2.tick(now2 + PARAMS.r1_answer_ms)
	check_eq(int(_last(A, &"reveal").points), 0, "Not answering the golden question costs nothing")


func _test_golden_round2() -> void:
	var start := _to_golden(2)
	check(not start.is_empty(), "A lesson with its golden question in round 2")
	if start.is_empty():
		return
	var session: ClassSession = start[0]
	var now: int = start[1] + PARAMS.read_ms
	session.tick(now)
	var number: int = session.state()["question"]
	session.raise_hand(A, number, now + 100)
	session.raise_hand(B, number, now + 200)
	session.answer(A, number, (session.current_question().answer + 1) % 4, now + 600)
	now += 600 + PARAMS.r2_pass_ms
	session.tick(now)
	session.answer(B, number, session.current_question().answer, now + 500)
	check(int(_last(A, &"reveal").points) == PARAMS.golden_wrong and int(_last(B, &"reveal").points) == 3 * PARAMS.r2_second_correct,
			"Round 2's golden question: the first hand wrong loses 500, the second right wins 2100")


## A lesson with a roll call (and no golden question), played idle up to the board that carries it. Returns
## [session, now at the board's start, the open message A got].
func _to_roll_call(rng_seed: int, min_class: int = 2, lines: TeacherLines = null) -> Array:
	var start := _lesson(rng_seed, 0.0, 1.0, min_class, lines)
	var session: ClassSession = start[0]
	var now: int = start[1]
	while _got(A, &"roll_call").is_empty() and session.phase != ClassSession.Phase.PODIUM and session.phase != ClassSession.Phase.RESULT:
		now += 50
		session.tick(now)
	return [session, now, _last(A, &"roll_call")]


func _test_roll_call() -> void:
	var start := _to_roll_call(5)
	var session: ClassSession = start[0]
	var now: int = start[1]
	var open: Dictionary = start[2]
	check(session.phase == ClassSession.Phase.BOARD and not open.is_empty(), "The roll call comes on a board, never while anyone answers")
	var called := A if bool(open.me) else B
	var other := B if called == A else A
	check(open.names.size() == 1 and int(open.ms) == PARAMS.roll_call_ms and bool(_last(other, &"roll_call").me) == false, "One real player is called")
	var before := _score(session, called)
	session.present(other, now + 100)
	check(_last(other, &"heard").get("ok", true) == false, "Someone who was not called cannot answer")
	session.tick(now + PARAMS.board_ms + 100)
	check_eq(session.phase, ClassSession.Phase.BOARD, "The board stays for the roll call's time")
	session.present(called, now + 1500)
	check(_last(called, &"heard").get("what") == "present" and _last(called, &"heard").get("ok") == true, "The called player answers Có")
	session.tick(now + PARAMS.roll_call_ms)
	var done: Dictionary = _got(called, &"roll_call").filter(func(m: Dictionary) -> bool: return m.has("done"))[-1]
	check(done.results[0].present == true and int(done.points) == 0 and _score(session, called) == before, "Answered in time: no points lost")
	check_eq(_got(A, &"roll_call").filter(func(m: Dictionary) -> bool: return m.has("names")).size(), 1, "Once")
	while session.phase != ClassSession.Phase.PODIUM:
		now += 100
		session.tick(now)
	check_eq(_got(A, &"roll_call").filter(func(m: Dictionary) -> bool: return m.has("names")).size(), 1, "and only once in the lesson")

	# The same lesson, nobody answers.
	start = _to_roll_call(5, 2, LINES)
	session = start[0]
	now = start[1]
	called = A if bool(start[2].me) else B
	before = _score(session, called)
	session.tick(now + PARAMS.roll_call_ms)
	done = _got(called, &"roll_call").filter(func(m: Dictionary) -> bool: return m.has("done"))[-1]
	check(done.results[0].present == false and int(done.points) == PARAMS.roll_call_miss and _score(session, called) == before + PARAMS.roll_call_miss,
			"Not answering in time costs 200")
	var said := _got(WATCHER, &"teacher").filter(func(m: Dictionary) -> bool: return m.event == "roll_call_miss")
	check(said.size() == 1 and str(said[0].text).contains("Lan" if called == A else "Huy"), "and the lecturer names the absent one")
	var without := _lesson(5, 0.0, 0.0)
	var quiet: ClassSession = without[0]
	var t: int = without[1]
	while quiet.phase != ClassSession.Phase.PODIUM:
		t += 100
		quiet.tick(t)
	check(_got(A, &"roll_call").is_empty(), "With the chance at 0 there is no roll call")


func _test_roll_call_with_bots() -> void:
	var start := _to_roll_call(9, 12)
	var open: Dictionary = start[2]
	check(open.names.size() == 2 and not str(open.names[0]).begins_with("Bot") and str(open.names[1]).begins_with("Bot"),
			"With NPCs in class one real player and one NPC are called")


func _score(session: ClassSession, peer: int) -> int:
	for member: ClassSession.Member in session.members():
		if member.peer == peer:
			return member.score
	return 0


func _test_teacher_and_podium() -> void:
	var start := _lesson(21, 1.0, 0.0, 2, LINES)
	var session: ClassSession = start[0]
	var now: int = start[1]
	var events := func() -> Array: return _got(WATCHER, &"teacher").map(func(m: Dictionary) -> String: return m.event)
	check(events.call() == ["open"] and _last(WATCHER, &"teacher").speaker == "Thầy Toàn" and not str(_last(WATCHER, &"teacher").text).is_empty(),
			"The lecturer opens the lesson, for the whole room")
	# Round 1: A answers right three times in a row (a named line), then both stay silent.
	for index in 3:
		now += PARAMS.read_ms
		session.tick(now)
		session.answer(A, index + 1, session.current_question().answer, now + 500)
		session.answer(B, index + 1, (session.current_question().answer + 1) % 4, now + 600)
		now += PARAMS.r1_answer_ms
		session.tick(now)
		now += PARAMS.reveal_ms
		session.tick(now)
		now += PARAMS.board_ms
		session.tick(now)
	var streak := _got(WATCHER, &"teacher").filter(func(m: Dictionary) -> bool: return m.event == "streak")
	check(streak.size() == 1 and str(streak[0].text).contains("Lan"), "Three right in a row: the lecturer names the player")
	while session.phase != ClassSession.Phase.PODIUM:
		now += 100
		session.tick(now)
	var said: Array = events.call()
	check(said.has("all_wrong") and said.has("no_hands") and said.count("golden") == 1 and said[-1] == "close",
			"and speaks when nobody is right, when nobody raises a hand, at the golden question and to close (%s)" % [said])
	var podium := _last(A, &"podium")
	check(session.state()["phase"] == "podium" and podium.top.size() == 2 and podium.top[0].me == true and int(podium.rank) == 1
			and int(podium.ms) == PARAMS.podium_ms, "After the last board the podium: the top players, A first")
	check(_got(A, &"result").is_empty(), "The result waits for the podium")
	session.tick(now + PARAMS.podium_ms - 1)
	check_eq(session.phase, ClassSession.Phase.PODIUM, "The podium stays its time")
	session.tick(now + PARAMS.podium_ms)
	check(session.phase == ClassSession.Phase.RESULT and _got(A, &"result").size() == 1, "then the result")
	var crowded := _lesson(22, 0.0, 0.0, 12)
	var big: ClassSession = crowded[0]
	var t: int = crowded[1]
	while big.phase != ClassSession.Phase.PODIUM:
		t += 100
		big.tick(t)
	check_eq(_last(A, &"podium").top.size(), 3, "In a full class the podium holds three")
	var seeds := {}
	for seat: Array in big.state()["seats"]:
		seeds[str(seat[2])] = int(seat[4])
	var dressed := true
	for row: Dictionary in _last(A, &"podium").top:
		var wanted: String = "" if bool(row.bot) else "look of %d" % (A if row.name == "Lan" else B)
		dressed = dressed and str(row.look) == wanted and int(row.look_seed) == int(seeds.get(str(row.name), -1))
	check(dressed, "Each podium row carries its look: a person's avatar_json, an NPC's look_seed (character sync S6)")


func _test_level() -> void:
	var level := (load(LEVEL_SCENE) as PackedScene).instantiate()
	root.add_child(level)
	await ticks(2)
	var facade := level.get_node("LevelFacade") as LevelFacade
	var lecturer := facade.npcs.get_node_or_null("ThayBien") as NPC
	check(lecturer != null and lecturer.npc_id() == &"npc_lecturer_bien" and lecturer.definition.display_name == "Thầy Toàn",
			"The classroom has its lecturer, a made-up character")
	check(lecturer != null and lecturer.get_node_or_null("Paperdoll") != null and Rect2(-112, -144, 224, 60).has_point(lecturer.position),
			"drawn as a 16x32 paperdoll in the front of the room")
	var crowd := facade.classroom_crowd
	check(crowd.teacher_talk != null and crowd.teacher_talk.bubble_text().is_empty(), "The crowd knows the lecturer's bubble, empty at first")
	crowd.teacher_say("Cả lớp ổn định, mình bắt đầu nhé.")
	check_eq(crowd.teacher_talk.bubble_text(), "Cả lớp ổn định, mình bắt đầu nhé.", "A line shows in the bubble over the lecturer")
	level.queue_free()
	await ticks(1)


func _texts(screen: ClassroomScreen) -> Array:
	return screen.find_children("*", "Label", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()) \
			.map(func(n: Node) -> String: return (n as Label).text)


func _test_screen() -> void:
	check(InputMap.has_action(ClassroomScreen.PRESENT_ACTION), "cl_present is an InputMap action")
	var screen := SCREEN.instantiate() as ClassroomScreen
	root.add_child(screen)
	await ticks(1)
	screen.show_question({"number": 4, "total": 10, "round": 1, "golden": true, "text": "Câu hỏi?", "read_ms": 3000})
	check(_texts(screen).has(ClassroomScreen.GOLDEN_CHIP), "The golden question wears its chip")
	screen.show_question({"number": 5, "total": 10, "round": 1, "golden": false, "text": "Câu hỏi?", "read_ms": 3000})
	await ticks(1)
	check(not _texts(screen).has(ClassroomScreen.GOLDEN_CHIP), "An ordinary question does not")
	# The roll call: the button, Space, once.
	var pressed := record(screen.present_pressed)
	screen.show_roll_call({"number": 5, "names": ["Lan", "Bot Ngủ gật"], "me": true, "ms": 3000})
	await ticks(1)
	check(_texts(screen).has("Thầy gọi: Lan, Bot Ngủ gật"), "The roll call names who is called")
	await tap_action(ClassroomScreen.PRESENT_ACTION)
	await tap_action(ClassroomScreen.PRESENT_ACTION)
	check_eq(pressed.size(), 1, "Space answers Có, once")
	screen.show_heard({"what": "present", "number": 5, "ok": true})
	check_eq(screen._present_button.text, ClassroomScreen.PRESENT_DONE, "and the button says so once the server heard it")
	screen.show_question({"number": 6, "total": 10, "round": 2, "golden": false, "text": "Câu hỏi?", "read_ms": 3000})
	screen.show_roll_call({"number": 6, "names": ["Huy"], "me": false, "ms": 3000})
	await ticks(1)
	await tap_action(ClassroomScreen.PRESENT_ACTION)
	check(pressed.size() == 1 and _texts(screen).has("Thầy không gọi tên bạn."), "A player who is not called has no button")
	# Đang gửi, then what the server made of it; a countdown that ran out.
	var answered := record(screen.answer_chosen)
	for outcome: Array in [[{"ok": true}, ClassroomScreen.HEARD], [{"ok": false, "reason": "late"}, ClassroomScreen.TIME_UP]]:
		screen.show_question({"number": 2, "total": 10, "round": 1, "text": "Câu hỏi?", "read_ms": 3000})
		screen.show_choices({"number": 2, "choices": ["a", "b", "c", "d"], "answer_ms": 9000})
		screen.pick(1)
		check_eq(screen._status_label.text, ClassroomScreen.SENDING, "A tap says it is being sent")
		screen.show_heard({"what": "answer", "number": 1, "ok": true})
		check_eq(screen._status_label.text, ClassroomScreen.SENDING, "News of another question changes nothing")
		screen.show_heard(({"what": "answer", "number": 2} as Dictionary).merged(outcome[0]))
		check_eq(screen._status_label.text, outcome[1], "then: %s" % outcome[1])
	answered.clear()
	screen.show_question({"number": 2, "total": 10, "round": 1, "text": "Câu hỏi?", "read_ms": 3000})
	screen.show_choices({"number": 2, "choices": ["a", "b", "c", "d"], "answer_ms": 9000})
	screen.sync_clock({"ends_in_ms": 0})
	await ticks(2)
	screen.pick(0)
	check(screen._status_label.text == ClassroomScreen.TIME_UP and screen._tiles[0].disabled and answered.is_empty(),
			"When the time is up nothing can be tapped any more")
	screen.show_question({"number": 6, "total": 10, "round": 2, "text": "Câu hỏi?", "read_ms": 3000})
	screen.show_choices({"number": 6, "choices": ["a", "b", "c", "d"], "hand_ms": 5000})
	screen.raise_hand()
	screen.show_heard({"what": "hand", "number": 6, "ok": false, "reason": "early"})
	check(not screen._hand_button.disabled, "A hand that was locked out can be raised again")
	# The lecturer's bar outlives the frames and hides by itself.
	screen.show_teacher("Thầy Toàn", "Cả lớp ổn định, mình bắt đầu nhé.")
	screen.show_question({"number": 7, "total": 10, "round": 2, "golden": false, "text": "Câu hỏi?", "read_ms": 3000})
	await ticks(1)
	check(_texts(screen).has("Thầy Toàn: Cả lớp ổn định, mình bắt đầu nhé."), "The lecturer's line stays in its bar across frames")
	await ticks(int(ClassroomScreen.TEACHER_SECONDS * 60) + 10)
	check(not screen._teacher_bar.visible, "and hides after a few seconds")
	# The podium.
	screen.show_podium({"top": [{"name": "Bot Mọt sách", "score": 5200, "bot": true, "me": false}, {"name": "Lan", "score": 4100, "bot": false, "me": true},
			{"name": "Bot Hăng hái", "score": 3900, "bot": true, "me": false}], "rank": 2, "count": 12, "ms": 6000})
	await ticks(1)
	var texts := _texts(screen)
	check(texts.has(ClassroomScreen.PODIUM_TITLE) and texts.has("Bot Mọt sách") and texts.has("Bạn") and texts.has("Bot Hăng hái")
			and texts.has("Hạng của bạn: 2/12"), "The podium names the top three, the player as Bạn, and the player's rank")
	screen.queue_free()
	await ticks(1)


func _button(screen: ClassroomScreen, text: String) -> Button:
	for node in screen.find_children("*", "Button", true, false):
		if (node as Button).text == text and not node.is_queued_for_deletion():
			return node
	return null


## What a newcomer reads: the lobby, coming late, the two roles of round 2, the reveal and the questions to read again.
func _test_newcomer_screen() -> void:
	check_eq(ClassroomScreen.waiting_text(17400, 1, 2), "1/2 bạn sẵn sàng · tự mở sau 18 giây", "Who the class waits for")
	check_eq(ClassroomScreen.class_text(2, 12), "2 bạn thật · 10 bạn NPC sẽ vào cho đủ 12", "Real classmates and NPCs apart")
	check_eq(ClassroomScreen.class_text(12, 12), "12 bạn thật · đủ lớp, không cần NPC", "A full class")
	check_eq(ClassroomScreen.late_text({"phase": "reveal", "question": 6, "questions": 10}), "Đang học câu 6/10 · bạn vào buổi sau", "Coming late")
	check_eq(ClassroomScreen.late_text({"phase": "podium"}), "Buổi này vừa xong · bạn vào buổi sau", "or at the very end")
	for touch: int in [0, 1]:
		var screen := SCREEN.instantiate() as ClassroomScreen
		screen.touch_override = touch
		root.add_child(screen)
		await ticks(1)
		# The lobby.
		var room := {"phase": "lobby", "ends_in_ms": 17400, "ready": 1, "real": 2, "min_class": 12, "subject": "net", "subject_name": "Mạng máy tính"}
		screen.show_state(room, true, false)
		await ticks(1)
		check(_texts(screen).any(func(t: String) -> bool: return t.begins_with("1/2 bạn sẵn sàng · tự mở sau 1")), "The lobby counts who is ready (touch %d)" % touch)
		check(_button(screen, ClassroomScreen.START_NOW) != null and _button(screen, ClassroomScreen.EXIT) == null, "with Vào học ngay")
		# Coming late: watch, or go out.
		var exits := record(screen.exit_requested)
		var late := {"phase": "answer", "question": 6, "questions": 10, "real": 2, "bots": 10, "subject": "net", "subject_name": "Mạng máy tính"}
		screen.show_state(late, true, false)
		await ticks(1)
		check(_texts(screen).has("Đang học câu 6/10 · bạn vào buổi sau") and _texts(screen).has("2 bạn thật · 10 bạn NPC")
				and _button(screen, ClassroomScreen.START_NOW) == null, "Late: which question is on, and no Vào học ngay")
		for name: String in [ClassroomScreen.WATCH, ClassroomScreen.EXIT]:
			check(_button(screen, name) != null and _button(screen, name).size.y >= (44.0 if touch else 24.0), "%s is big enough to press" % name)
		_button(screen, ClassroomScreen.WATCH).pressed.emit()
		await ticks(1)
		check(_button(screen, ClassroomScreen.WATCH) == null and not _texts(screen).has(ClassroomScreen.GRADES_TITLE), "Xem lớp folds the panels")
		late.question = 7
		screen.show_state(late, true, false)
		await ticks(1)
		check(_texts(screen).has("Đang học câu 7/10 · bạn vào buổi sau"), "The bar follows the lesson")
		_button(screen, ClassroomScreen.EXIT).pressed.emit()
		check_eq(exits.size(), 1, "Ra sảnh asks to leave")
		screen.show_state(room, true, false)
		await ticks(1)
		check(_button(screen, ClassroomScreen.START_NOW) != null, "The next lobby opens the panels again")
		# The two roles of round 2.
		var guessed := record(screen.guess_chosen)
		screen.show_question({"number": 6, "total": 10, "round": 2, "text": "Câu hỏi?", "read_ms": 3000})
		screen.show_choices({"number": 6, "choices": ["a", "b", "c", "d"], "hand_ms": 5000})
		screen.show_turn({"number": 6, "order": 1, "me": true, "name": "Lan", "answer_ms": 8000})
		await ticks(1)
		check(_texts(screen).has("Lượt của bạn · chạm đáp án" if touch else "Lượt của bạn · chọn 1–4"), "The player's turn says so")
		screen.show_turn({"number": 6, "order": 1, "me": false, "name": "Minh", "answer_ms": 8000})
		await ticks(1)
		check(_texts(screen).has("Minh đang trả lời · %s" % ("chạm Đúng hoặc Sai" if touch else "bạn đoán 1 Đúng / 2 Sai")), "Someone else's turn says who and what to do")
		check(screen._guess_buttons.size() == 2 and screen._guess_buttons.all(func(b: Button) -> bool:
			return b.size.y >= 44.0 and b.size.x >= screen._tiles[0].size.x), "The two guesses are as big as the answers")
		check(screen._tiles.all(func(tile: Button) -> bool:
			return tile.disabled and tile.get_children().all(func(n: Node) -> bool: return not n is Label or not (n as Label).visible or (n as Label).text.length() > 1)),
				"whose keys 1–4 are gone, since 1 and 2 guess")
		screen.guess(true)
		check_eq(guessed, [[true]], "A guess is sent")
		# The reveal: the player's guess apart, and why.
		screen.show_reveal({"number": 6, "round": 2, "answer": 1, "why": "Vì b.", "my_turn": 0, "points": 100, "score": 100,
				"turns": [{"order": 1, "name": "Minh", "choice": 1, "correct": true, "points": 1000, "guessed_right": 1, "guessed_wrong": 0}],
				"my_guesses": [{"order": 1, "right": true, "correct": true, "points": 100}]})
		await ticks(1)
		check(_texts(screen).has("Bạn đoán đúng · +100") and _texts(screen).has("Lượt 1 · Minh: chọn B, đúng (+1000)") and _texts(screen).has("Vì sao: Vì b."),
				"The reveal tells the guess apart from the answer, and why")
		# The result offers the missed questions; reading them again has no countdown.
		var reviews := record(screen.review_requested)
		screen.show_result({"total": 10, "correct": 8, "rows": [], "next_ms": 10000, "missed": []})
		await ticks(1)
		check(_button(screen, ClassroomScreen.review_text(0)) == null and _button(screen, ClassroomScreen.review_text(2)) == null, "Nothing missed, nothing to read again")
		screen.show_result({"total": 10, "correct": 8, "rows": [], "next_ms": 10000, "missed": [
				{"number": 3, "text": "Câu ba?", "answer": "đúng", "mine": "sai", "why": "Vì thế."}, {"number": 1, "text": "Câu một?", "answer": "x", "mine": "", "why": ""}]})
		await ticks(1)
		check(_button(screen, "Xem lại 2 câu hụt") != null, "Two missed questions")
		_button(screen, "Xem lại 2 câu hụt").pressed.emit()
		check_eq(reviews.size(), 1, "can be read again")
		screen.show_review()
		await ticks(1)
		_check_texts(screen, ["Câu 3 · Câu ba?", "Bạn chọn: sai", "Đáp án: đúng", "Vì sao: Vì thế.", "Câu 1 · Câu một?", "Bạn chưa trả lời câu này.", "Đáp án: x"])
		check(screen._deadline_usec == 0 and _button(screen, ClassroomScreen.REVIEW_DONE) != null, "for as long as the player likes")
		screen.queue_free()
		await ticks(1)


func _check_texts(screen: ClassroomScreen, wanted: Array) -> void:
	var texts := _texts(screen)
	for text: String in wanted:
		check(texts.has(text), "The screen says: %s" % text)


func _views(screen: ClassroomScreen) -> Array:
	return screen.find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n is ProjectorView and not n.is_queued_for_deletion())


## The projector question (C8) in the HUD: beat 1 over the four answers, which it does not restart; beat 2 with the answer,
## then the usual reveal beside the board; still pictures when the player asked for less motion.
func _test_projector_screen() -> void:
	var clip := {"kind": "binary_search", "numbers": [3, 8, 12, 19, 25, 31, 40], "target": 31}
	var stored := LocalSettings.new("user://test_classroom_events_settings.cfg")
	for reduced: bool in [false, true]:
		stored.set_value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, reduced)
		var screen := SCREEN.instantiate() as ClassroomScreen
		screen.settings = stored
		root.add_child(screen)
		await ticks(1)
		screen.show_question({"number": 5, "total": 10, "round": 1, "text": "Thầy tìm số 31 bằng tìm kiếm nhị phân. Lượt sau tìm về bên nào?", "read_ms": 3000, "clip": clip})
		await ticks(1)
		var views := _views(screen)
		check(views.size() == 1 and (views[0] as ProjectorView).visible, "The projector shows in the question panel")
		check((views[0] as ProjectorView).current_frame().mid == (3 if reduced else -1), "moving, or still with less motion (%s)" % reduced)
		screen._clip_ms -= 5000
		screen.show_choices({"number": 5, "choices": ["Bên trái", "Bên phải", "c", "d"], "answer_ms": 10000})
		await ticks(1)
		views = _views(screen)
		check(views.size() == 1 and (views[0] as ProjectorView).current_frame().mid == 3, "The answers do not restart the clip")
		var panel: Control = views[0]
		while not panel is PanelContainer:
			panel = panel.get_parent() as Control
		check(panel.get_global_rect().end.y <= screen._tiles[0].get_global_rect().position.y, "and lie under it (%s)" % panel.get_global_rect())
		screen.show_reveal({"number": 5, "round": 1, "answer": 1, "why": "Vì lớn hơn.", "counts": [2, 8, 1, 0], "choice": 1, "correct": true, "points": 900, "ms": 1200, "score": 900, "streak": 1})
		await ticks(1)
		views = _views(screen)
		check(views.size() == 1 and (views[0] as ProjectorView).current_frame().found == reduced, "Beat 2 plays the rest")
		_check_texts(screen, ["Đáp án: Bên phải", "Vì sao: Vì lớn hơn.", "+900 điểm"])
		screen.show_board({"number": 5, "total": 10, "top": [], "rank": 1, "count": 12, "score": 900})
		await ticks(1)
		check(_views(screen).is_empty() and _texts(screen).has("+900 điểm") and _texts(screen).has("Bảng tạm · sau câu 5/10"), "Then the usual reveal beside the board")
		screen.show_question({"number": 6, "total": 10, "round": 2, "text": "Câu hỏi?", "read_ms": 3000})
		await ticks(1)
		check(_views(screen).is_empty(), "The next question has none")
		screen.queue_free()
		await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_classroom_events_settings.cfg"))
