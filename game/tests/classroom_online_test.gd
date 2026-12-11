extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/classroom_online_test.gd
## C3 (PD-067): the classroom over a real server, with a short clock. In the game shell, E on a seat of the classroom
## sits the player there (MINIGAME, the HUD's lobby, the body seated), a second member is refused that seat and sits
## next to it (its proxy sits), the lobby fills the class with NPCs drawn on the seats, round 1 plays out with keys
## 1–4 on the HUD to the result, and Esc gets up. Seats need the classroom level and a player near them; leaving the
## level gets a member up. C7: the result says the lesson was saved and lists the leaderboard; the lobby has Sổ điểm,
## also when it is asked for over the leaderboard's rate limit (PERF-01).
## Audit MG-classroom-02: in a lesson, Esc and the touch Rời lớp open a card that asks again (Ở lại has the focus); in the
## lobby Esc leaves at once.
## Audit AUD-01: the lesson's sounds. The projector at its start, ting or bụp at each reveal by the player's own answer,
## the countdown ticking in its last seconds; on a screen of its own, exactly three ticks in the last 3 seconds of a time
## to answer and of a time to raise a hand, all on the SFX bus.

const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_classroom_settings.cfg"
const LEVEL := &"level_toa_c_classroom"
const PLACES: ClassroomPlaces = preload("res://data/minigames/classroom/classroom_places.tres")
const SEAT_A := 9
const SEAT_B := 10
const SCREEN := "res://scenes/minigames/classroom/classroom_screen.tscn"
const SUBJECTS: Array[StringName] = [&"ai", &"db", &"dsa", &"net", &"os", &"prog", &"uit"]
## The label of a desktop answer tile ("A  " and the answer, Bold 10), ClassroomScreen._tile.
const TILE_TEXT_WIDTH := 220.0


func run_tests() -> void:
	await _test_long_answers()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var server := NetTestSupport.start_server(self)
	var fast := (load("res://data/minigames/classroom/classroom.tres") as ClassParams).duplicate() as ClassParams
	fast.lobby_ms = 1500
	fast.read_ms = 200
	fast.r1_answer_ms = 1200
	fast.reveal_ms = 150
	fast.clip_reveal_ms = 150
	fast.board_ms = 150
	fast.result_ms = 600
	fast.rounds_played = 1
	fast.golden_chance = 0.0
	fast.roll_call_chance = 0.0
	fast.podium_ms = 0
	server.classroom.params = fast
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	current_scene = game
	await ticks(3)
	check(await NetTestSupport.login_shell(self, game, "Lan"), "A logs in")
	(game.room_screen.get_node("%NameInput") as LineEdit).text = "Lan"
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.net.room != null and game.gameplay.modes.is_exploring()), "and joins the public room")
	var b: Dictionary = NetTestSupport.make_client(self, "B")
	var net_b := b.net as NetClient
	net_b.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_b.is_online()), "B connects")
	check(await NetTestSupport.login(self, b, "Bao Ngoc"), "B logs in")
	net_b.join("Bao Ngoc", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_b.room != null), "B joins")
	var b_got := record(net_b.room.classroom.received)
	var a_id := game.net.api.get_unique_id()
	var b_id := net_b.api.get_unique_id()
	var on_server := func(peer: int) -> RemotePlayer: return server.lobby.room(RoomRules.PUBLIC_CODE).player_node(peer)

	# B asks for a seat from the campus: refused.
	net_b.room.classroom.sit(SEAT_B)
	check(await NetTestSupport.wait_until(self, func() -> bool: return _kinds(b_got).has(&"refused")), "A seat asked for from outside the classroom is refused")
	check_eq(int(_last(b_got, &"refused").get("reason", -1)), ClassSession.Refusal.NOT_THERE, "(not there)")

	var facade := game.level_host.enter(LEVEL, &"front_door")
	await ticks(3)
	check(facade != null and facade.classroom_crowd != null and facade.minigame_entries.size() == 36, "A walks into the classroom: 36 seats and the crowd")
	var player := game.gameplay.player
	player.global_position = PLACES.seats[SEAT_A] + PLACES.stand_offset
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.call(a_id).net_position.distance_to(player.global_position) < 2.0), "and walks to seat 9")
	facade.minigame_entries[SEAT_A].interact(player)
	var wiring := game.minigames.classroom
	check(await NetTestSupport.wait_until(self, func() -> bool: return wiring.seat == SEAT_A), "E on the seat: the server seats A there")
	check(player.is_sitting() and player.global_position == PLACES.seats[SEAT_A] and player.paperdoll().facing == &"up", "A sits facing the board")
	check(game.gameplay.modes.current() == ModeController.Mode.MINIGAME and wiring.screen != null and wiring.screen.visible, "with the controls held and the HUD up")
	check(await NetTestSupport.wait_until(self, func() -> bool: return str(wiring.screen.state.get("phase", "")) == "lobby" and int(wiring.screen.state.get("ends_in_ms", -1)) > 0),
			"The HUD shows the lobby counting down")

	(b.player as Node2D).position = PLACES.seats[SEAT_A] + PLACES.stand_offset
	net_b.set_level(LEVEL)
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.call(b_id).level_id == LEVEL), "B walks into the classroom too")
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.call(b_id).net_position.distance_to((b.player as Node2D).position) < 2.0), "and up to seat 9")
	b_got.clear()
	net_b.room.classroom.sit(SEAT_A)
	check(await NetTestSupport.wait_until(self, func() -> bool: return _kinds(b_got).has(&"refused")), "B cannot take A's seat")
	check_eq(int(_last(b_got, &"refused").get("reason", -1)), ClassSession.Refusal.TAKEN, "(taken)")
	(b.player as Node2D).position = PLACES.seats[SEAT_B] + PLACES.stand_offset
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.call(b_id).net_position.distance_to((b.player as Node2D).position) < 2.0), "B steps to seat 10")
	net_b.room.classroom.sit(SEAT_B)
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.classroom.session(RoomRules.PUBLIC_CODE).seat_of(b_id) == SEAT_B), "B sits next to A")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		var proxy := facade.presence.proxy_of(b_id)
		return proxy != null and proxy.paperdoll().sitting), "A sees B's proxy sitting")

	check(await NetTestSupport.wait_until(self, func() -> bool: return wiring.screen.number == 1), "The lobby ends and question 1 shows")
	check_eq(facade.classroom_crowd.bot_count(), 10, "Ten NPCs sit in the room")
	check(await NetTestSupport.wait_until(self, func() -> bool: return wiring.screen.get_tree() != null and _tiles(wiring.screen) == 4), "The four answers come after the reading time")
	var leaves := record(wiring.screen.leave_requested)
	await tap_action(&"pause")
	check(wiring.screen != null and wiring.screen.is_leave_card_open() and leaves.is_empty(), "Esc during a question asks first: the leave card shows, nothing leaves")
	check_eq(wiring.screen.audio.played.count(&"projector"), 1, "The projector sounds as the lesson starts")
	check(_texts(wiring.screen).has(ClassroomScreen.LEAVE_NOTE) and wiring.screen._deadline_usec > 0 and wiring.screen.number == 1,
			"it says the score will not be saved, and the countdown runs on")
	await tap_action(&"ui_accept")
	check(not wiring.screen.is_leave_card_open() and leaves.is_empty() and wiring.seat == SEAT_A, "Enter (Ở lại) closes it and A stays seated")
	await tap_action(&"cl_answer_2")
	check_eq(wiring.screen.picked, 1, "Key 2 picks B")
	var session := server.classroom.session(RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return session.members().any(func(m: ClassSession.Member) -> bool: return m.peer == a_id and m.choice == 1)), "and the server has A's answer")
	var first_right := session.current_question().answer == 1
	await tap_action(&"cl_answer_3")
	check_eq(wiring.screen.picked, 1, "A second key changes nothing")
	var audio := wiring.screen.audio
	check(await NetTestSupport.wait_until(self, func() -> bool: return audio.played.has(&"ting") or audio.played.has(&"bup")), "Question 1 is revealed")
	check_eq(_reveal_cues(audio)[0], &"ting" if first_right else &"bup", "with ting if A's B was right, else bụp")
	check(audio.played.has(&"tick"), "and the countdown ticked in its last second first")
	for number in range(2, 6):
		check(await NetTestSupport.wait_until(self, func() -> bool: return wiring.screen.number == number and _tiles(wiring.screen) == 4), "Question %d shows its answers" % number)
		await tap_action(&"cl_answer_1")
	check(await NetTestSupport.wait_until(self, func() -> bool: return wiring._showing_result), "After question 5 the result shows")
	check(_reveal_cues(audio).size() == 5 and audio.played.count(&"projector") == 1, "Five reveals, five ting or bụp; the projector once")
	# C7: the server saved the lesson; the result says so and shows the subject's leaderboard.
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return _texts(wiring.screen).any(func(text: String) -> bool: return text.begins_with("Đã lưu"))), "The result says the lesson was saved")
	check(_texts(wiring.screen).any(func(text: String) -> bool: return text.begins_with("Tuần này:")), "with the week's total and rank")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		var boards := wiring.screen.find_children("*", "PianoBoard", true, false)
		return boards.size() == 1 and (boards[0] as PianoBoard).row_count() >= 1), "and the leaderboard lists A")
	check(await NetTestSupport.wait_until(self, func() -> bool: return str(wiring.screen.state.get("phase", "")) == "lobby" and not wiring._showing_result), "then a new lobby")
	check(await NetTestSupport.wait_until(self, func() -> bool: return facade.classroom_crowd.bot_count() == 0), "and the NPCs leave")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return _texts(wiring.screen).has(ClassroomScreen.GRADES_TITLE) and _texts(wiring.screen).any(func(text: String) -> bool:
			return text.begins_with("Buổi đạt") or text.begins_with("Đã qua môn"))), "The lobby's Sổ điểm shows the grade book of the subject")
	check(_texts(wiring.screen).any(func(text: String) -> bool: return text.begins_with("Tuần này:") and text.contains("hạng 1")),
			"and A's week: first of the subject")
	# PERF-01: a grade book asked for over the leaderboard's rate limit still shows (the last board sent comes again).
	var frozen := RemotePlayer.now()
	server.scores.uptime = func() -> float: return frozen
	var a_boards := record(game.net.board_received)
	for repeat in int(ServerScores.BOARD_BURST) + 1:
		game.net.request_board(ClassRules.GAME_ID, &"", wiring._grades_subject)
	check(await NetTestSupport.wait_until(self, func() -> bool: return a_boards.size() == int(ServerScores.BOARD_BURST) + 1),
			"Grade book requests over the rate limit are still answered")
	wiring.screen.show_grades({})
	check(_texts(wiring.screen).has(ClassroomScreen.GRADES_LOADING), "Sổ điểm waits for its board")
	wiring._request_grades(wiring._grades_subject)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return _texts(wiring.screen).any(func(text: String) -> bool: return text.begins_with("Tuần này:") and text.contains("hạng 1"))),
			"and asked for again over the limit, it shows the grade book")
	server.scores.uptime = RemotePlayer.now
	# Vào học ngay (audit Sprint 3): A's press reaches the server; B has not asked, so the countdown runs on.
	var start_now: Button = null
	for node in wiring.screen.find_children("*", "Button", true, false):
		if (node as Button).text == ClassroomScreen.START_NOW and not node.is_queued_for_deletion():
			start_now = node
	check(start_now != null and not start_now.disabled, "The new lobby offers Vào học ngay")
	if start_now != null:
		start_now.pressed.emit()
		check(start_now.disabled and start_now.text == ClassroomScreen.START_WAITING, "Pressed, it waits for the others")
	check(await NetTestSupport.wait_until(self, func() -> bool: return int(session.state()["ready"]) == 1), "and the server counts A as ready")
	check(await NetTestSupport.wait_until(self, func() -> bool: return int(wiring.screen.state.get("ready", 0)) == 1), "The HUD hears it back")

	await tap_action(&"pause")
	check(wiring.screen == null and game.gameplay.modes.is_exploring(), "Esc gets up and gives the controls back")
	check(not player.is_sitting() and player.global_position == PLACES.seats[SEAT_A] + PLACES.stand_offset, "A stands in front of the chair")
	check(await NetTestSupport.wait_until(self, func() -> bool: return session.seat_of(a_id) == -1), "and the server frees seat 9")
	net_b.set_level(&"")
	check(await NetTestSupport.wait_until(self, func() -> bool: return session.seat_of(b_id) == -1), "B leaves the classroom: the server gets it up")
	check(await NetTestSupport.wait_until(self, func() -> bool: return facade.presence.proxy_of(b_id) == null), "and its proxy goes")
	game.queue_free()
	NetTestSupport.cleanup(server, [b])
	await ticks(2)
	await _test_leave_card()
	await _test_sounds()


## The leave card on a screen of its own: Esc twice opens and closes it, the touch Rời lớp opens it, Rời lớp leaves.
func _test_leave_card() -> void:
	var screen := (load(SCREEN) as PackedScene).instantiate() as ClassroomScreen
	screen.touch_override = 1
	root.add_child(screen)
	await ticks(1)
	var leaves := record(screen.leave_requested)
	screen.show_question({"number": 1, "total": 5, "round": 1, "subject_name": "Tin", "text": "1+1?"})
	await tap_action(&"pause")
	check(screen.is_leave_card_open() and leaves.is_empty(), "Card: Esc in a question opens it")
	await tap_action(&"pause")
	check(not screen.is_leave_card_open() and leaves.is_empty(), "Card: Esc again closes it")
	var corner := screen._layer.get_node_or_null("TouchLeaveBtn") as Button
	check(corner != null, "Card: touch shows the Rời lớp button")
	if corner != null:
		corner.pressed.emit()
	check(screen.is_leave_card_open() and leaves.is_empty(), "Card: touching Rời lớp opens it too")
	var leave: Button = null
	for node in screen.get_node("LeaveCard").find_children("*", "Button", true, false):
		if (node as Button).text == ClassroomScreen.LEAVE:
			leave = node
	check(leave != null, "Card: it has a Rời lớp button")
	if leave != null:
		leave.pressed.emit()
	check(leaves.size() == 1 and not screen.is_leave_card_open(), "Card: Rời lớp leaves")
	screen.free()


## The sounds on a screen of its own, with the countdown's time left set by hand.
func _test_sounds() -> void:
	var screen := (load(SCREEN) as PackedScene).instantiate() as ClassroomScreen
	root.add_child(screen)
	await ticks(1)
	var audio := screen.audio
	check(audio != null and audio.get_child_count() == ClassroomAudio.VOICES, "Sound: the screen has its players")
	check(audio.get_children().all(func(p: Node) -> bool: return (p as AudioStreamPlayer).bus == &"SFX"), "Sound: on the SFX bus (the Hiệu ứng slider)")
	screen.show_question({"number": 1, "total": 10, "round": 1, "text": "1+1?", "read_ms": 3000})
	check_eq(audio.played, [&"projector"] as Array[StringName], "Sound: question 1 switches the projector on")
	_run_countdown(screen, 3000)
	check_eq(audio.played.count(&"tick"), 0, "Sound: reading the question does not tick")
	screen.show_choices({"number": 1, "choices": ["1", "2", "3", "4"], "answer_ms": 10000})
	_run_countdown(screen, 10000)
	check_eq(audio.played.count(&"tick"), 3, "Sound: 10 s to answer tick exactly three times, at 3, 2 and 1 s left")
	screen.show_reveal({"number": 1, "round": 1, "choice": 1, "correct": true, "answer": 1})
	check_eq(audio.played[-1], &"ting", "Sound: a right answer is revealed with ting")
	screen.show_question({"number": 2, "total": 10, "round": 1, "text": "2+2?", "read_ms": 3000})
	screen.show_choices({"number": 2, "choices": ["1", "2", "3", "4"], "answer_ms": 10000})
	screen.sync_clock({"ends_in_ms": 2500})
	_run_countdown(screen, 2500)
	check_eq(audio.played.count(&"tick"), 6, "Sound: a countdown the server sets to 2.5 s left still ticks three times (the passed 3 s at once)")
	screen.show_reveal({"number": 2, "round": 1, "choice": 0, "correct": false, "answer": 1})
	check_eq(audio.played[-1], &"bup", "Sound: a wrong answer with bụp")
	var before := audio.played.size()
	screen.show_reveal({"number": 2, "round": 1, "choice": -1, "correct": false, "answer": 1})
	check_eq(audio.played.size(), before, "Sound: no answer, no sound")
	screen.show_question({"number": 6, "total": 10, "round": 2, "text": "3+3?", "read_ms": 3000})
	check_eq(audio.played.count(&"projector"), 1, "Sound: the projector only at the lesson's start")
	screen.show_choices({"number": 6, "choices": ["1", "2", "3", "4"], "hand_ms": 5000})
	_run_countdown(screen, 5000)
	check_eq(audio.played.count(&"tick"), 9, "Sound: 5 s to raise a hand tick three times too")
	check_eq(ClassroomScreen.reveal_cue({"round": 2, "my_turn": 2, "turns": [{"order": 1, "choice": 0, "correct": false}, {"order": 2, "choice": 1, "correct": true}]}),
			&"ting", "Sound: round 2, the player's own turn right: ting")
	check_eq(ClassroomScreen.reveal_cue({"round": 2, "my_turn": 1, "turns": [{"order": 1, "choice": 2, "correct": false}], "my_guesses": []}),
			&"bup", "Sound: its own turn wrong: bụp")
	check_eq(ClassroomScreen.reveal_cue({"round": 2, "my_turn": 1, "turns": [{"order": 1, "choice": -1, "correct": false}]}),
			&"", "Sound: its own turn unanswered: nothing")
	check_eq(ClassroomScreen.reveal_cue({"round": 2, "my_turn": 0, "turns": [{"order": 1}], "my_guesses": [{"order": 1, "correct": false}]}),
			&"bup", "Sound: someone else's turn, a wrong guess: bụp")
	check_eq(ClassroomScreen.reveal_cue({"round": 2, "my_turn": 0, "turns": [], "my_guesses": []}), &"", "Sound: nobody's hand, no guess: nothing")
	screen.free()


## Runs the screen's countdown from `from_ms` left down to 0 in 16 ms frames, as the clock would.
func _run_countdown(screen: ClassroomScreen, from_ms: int) -> void:
	var left := from_ms
	while left >= 0:
		screen._deadline_usec = Time.get_ticks_usec() + left * 1000
		screen._process(0.016)
		left -= 16
	screen._deadline_usec = Time.get_ticks_usec()
	screen._process(0.016)


## The reveal sounds played so far, oldest first.
func _reveal_cues(audio: ClassroomAudio) -> Array:
	return audio.played.filter(func(cue: StringName) -> bool: return cue == &"ting" or cue == &"bup")


func _kinds(got: Array) -> Array:
	return got.map(func(call: Array) -> StringName: return call[0])


func _last(got: Array, kind: StringName) -> Dictionary:
	var found := got.filter(func(call: Array) -> bool: return call[0] == kind)
	return found[-1][1] if not found.is_empty() else {}


## UI-07: every answer fits its tile; on the reveal, an answer too long for its row ends in "…" inside the panel.
func _test_long_answers() -> void:
	var bank := QuestionBank.load_bank(SUBJECTS)
	check(bank != null, "The question bank loads")
	var widest := ""
	var too_wide: Array[String] = []
	for subject in SUBJECTS:
		for question in bank.questions(subject):
			for choice: String in question.choices:
				if text_width(choice, true) > text_width(widest, true):
					widest = choice
				if text_width("A  " + choice, true) > TILE_TEXT_WIDTH:
					too_wide.append("%s: %s" % [question.id, choice])
	check(too_wide.is_empty(), "Every answer fits the %d px of its tile %s" % [TILE_TEXT_WIDTH, too_wide])
	var os_004: ClassQuestion = null
	for question in bank.questions(&"os"):
		if question.id == "q_os_004":
			os_004 = question
	for choices: Array in [Array(os_004.choices), [widest, os_004.choices[1], os_004.choices[2], os_004.choices[3]]]:
		var screen := (load(SCREEN) as PackedScene).instantiate() as ClassroomScreen
		root.add_child(screen)
		await ticks(1)
		screen.show_question({"number": 3, "total": 5, "round": 1, "text": os_004.text, "read_ms": 1000})
		screen.show_choices({"number": 3, "choices": choices, "answer_ms": 1000})
		screen.show_reveal({"number": 3, "round": 1, "answer": 0, "counts": [3, 1, 0, 1], "choice": 0, "correct": true, "points": 900, "ms": 1200, "score": 900})
		await ticks(2)
		var rows := screen.find_children("Choice", "Label", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
		check_eq(rows.size(), 4, "The reveal has a row for each answer")
		var panel := screen.find_children("*", "PanelContainer", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion() \
				and (n as Control).is_ancestor_of(rows[0])).back() as Control
		for node in rows:
			var label := node as Label
			var fits := text_width(label.text, true) <= label.size.x
			check(fits or label.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS,
					"Reveal: '%s' shows whole or ends in an ellipsis (%.0f of %.0f px)" % [label.text, text_width(label.text, true), label.size.x])
			check(panel.get_global_rect().encloses(label.get_global_rect()), "and stays inside its panel")
		screen.queue_free()
		await ticks(1)


## The texts of the labels on the screen now.
func _texts(screen: ClassroomScreen) -> Array:
	return screen.find_children("*", "Label", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()) \
			.map(func(n: Node) -> String: return (n as Label).text)


func _tiles(screen: ClassroomScreen) -> int:
	return screen.find_children("*", "Button", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()
