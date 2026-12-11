extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/classroom_regression_test.gd
## A whole day in the classroom over a real server, with the golden question, the roll call and the podium on: someone on
## the campus is not disturbed by a lesson; two ask for one seat; everyone is ready; one comes late and watches; a press
## is Đang gửi, then Đã nhận; a hidden tab finds the server's time again; hands and guesses; the one answering gets up and
## the turn passes; the podium; each player who finished is saved once (score and ĐRL), whoever watched or left is not;
## then a second lesson whose database write fails never says "Đã lưu"; A reads what it missed while a third lesson runs,
## comes back late and goes out by Ra sảnh. That lesson opens with the projector question (C8): the room's screen plays it,
## and the hallway only says that a lesson runs. Then a lost connection in a lesson (MG-classroom-01): the seat, the
## score and the lesson wait for the account, which sits there again when the game reconnects; a seat whose account does
## not come back in time is given up.

const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_classroom_regression_settings.cfg"
const PARAMS: ClassParams = preload("res://data/minigames/classroom/classroom.tres")
const PLACES: ClassroomPlaces = preload("res://data/minigames/classroom/classroom_places.tres")
const CODE := RoomRules.PUBLIC_CODE
const SEAT_A := 9
const SEAT_B := 10
const SEAT_D := 11
const FOREVER := 1 << 40

var _server: NetServer
var _session: ClassSession


func run_tests() -> void:
	await _test_day()
	await _test_dropped_seat()


## Shorter phases, the golden question and the roll call always on, NPCs that never raise a hand.
static func _fast() -> ClassParams:
	var fast := PARAMS.duplicate() as ClassParams
	fast.lobby_ms = 30000
	fast.read_ms = 250
	fast.r1_answer_ms = 1500
	fast.reveal_ms = 300
	fast.clip_reveal_ms = 300
	fast.board_ms = 200
	fast.roll_call_ms = 300
	fast.r2_hand_ms = 1000
	fast.r2_answer_ms = 3000
	fast.r2_pass_ms = 400
	fast.r2_reveal_ms = 400
	fast.podium_ms = 500
	fast.result_ms = 1500
	fast.min_class = 5
	fast.golden_chance = 1.0
	fast.roll_call_chance = 1.0
	fast.bot_answer_min_ms = PackedInt32Array([50, 50, 50, 50])
	fast.bot_answer_max_ms = PackedInt32Array([120, 120, 120, 120])
	fast.bot_hand_chance = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	return fast


func _test_day() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	_server = NetTestSupport.start_server(self)
	var fast := _fast()
	_server.classroom.params = fast

	# A plays in the game shell; B, C and D are clients.
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(_server)
	root.add_child(game)
	current_scene = game
	await ticks(3)
	check(await NetTestSupport.login_shell(self, game, "Lan"), "A logs in")
	(game.room_screen.get_node("%NameInput") as LineEdit).text = "Lan"
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.net.room != null and game.gameplay.modes.is_exploring()), "and joins the public room")
	var b := await _client("B", "Bao Ngoc")
	var c := await _client("C", "Gia Huy")
	var d := await _client("D", "Minh Khoa")
	var a_id := game.net.api.get_unique_id()
	var b_id := (b.net as NetClient).api.get_unique_id()
	var c_id := (c.net as NetClient).api.get_unique_id()
	var d_id := (d.net as NetClient).api.get_unique_id()
	var wiring := game.minigames.classroom

	# A is on the campus while B starts a lesson alone.
	var a_got := record(game.net.room.classroom.received)
	var notices := record(wiring.notice)
	var b_got := record((b.net as NetClient).room.classroom.received)
	await _walk(b, SEAT_B)
	(b.net as NetClient).room.classroom.sit(SEAT_B)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return _server.classroom.session(CODE) != null and _server.classroom.session(CODE).seat_of(b_id) == SEAT_B), "B sits alone")
	_session = _server.classroom.session(CODE)
	(b.net as NetClient).room.classroom.start_now()
	check(await NetTestSupport.wait_until(self, func() -> bool: return _kinds(a_got).has(&"teacher") and _kinds(b_got).has(&"teacher")),
			"The lecturer opens the lesson")
	await ticks(3)
	var line := str(_last(b_got, &"teacher").get("text", ""))
	check(not line.is_empty() and str(_last(b_got, &"teacher").get("speaker", "")) == "Thầy Toàn", "Thầy Toàn says a line to B")
	check(notices.is_empty() and wiring.screen == null and game.gameplay.modes.is_exploring()
			and not _shown(game).any(func(text: String) -> bool: return text.contains(line)), "A, on the campus, sees no toast and no line")
	(b.net as NetClient).room.classroom.stand()
	check(await NetTestSupport.wait_until(self, func() -> bool: return _session.phase == ClassSession.Phase.LOBBY), "B leaves: the lesson ends")
	check_eq(_rows(b_id), 0, "and is not saved")

	# Two ask for seat 9; everyone gets ready; C comes late.
	var facade := game.level_host.enter(PLACES.level_id, &"front_door")
	await ticks(3)
	var player := game.gameplay.player
	player.global_position = PLACES.seats[SEAT_A] + PLACES.stand_offset
	check(await NetTestSupport.wait_until(self, func() -> bool: return _node(a_id).net_position.distance_to(player.global_position) < 2.0), "A walks to seat 9")
	facade.minigame_entries[SEAT_A].interact(player)
	check(await NetTestSupport.wait_until(self, func() -> bool: return wiring.seat == SEAT_A), "and sits")
	await _walk(b, SEAT_A)
	(b.net as NetClient).room.classroom.sit(SEAT_A)
	check(await NetTestSupport.wait_until(self, func() -> bool: return _kinds(b_got).has(&"refused")), "B asks for the same seat")
	check(int(_last(b_got, &"refused").reason) == ClassSession.Refusal.TAKEN and _session.seat_of(a_id) == SEAT_A, "It is taken, and A keeps it")
	for entry: Array in [[b, SEAT_B, b_id], [d, SEAT_D, d_id]]:
		await _walk(entry[0], entry[1])
		(entry[0].net as NetClient).room.classroom.sit(entry[1])
		check(await NetTestSupport.wait_until(self, func() -> bool: return _session.seat_of(entry[2]) == entry[1]), "Seat %d" % entry[1])
	b_got.clear()
	a_got.clear()
	wiring.screen.start_requested.emit()
	(b.net as NetClient).room.classroom.start_now()
	await ticks(10)
	check_eq(_session.phase, ClassSession.Phase.LOBBY, "Two of three are ready: the class waits")
	(d.net as NetClient).room.classroom.start_now()
	var screen := wiring.screen
	check(await NetTestSupport.wait_until(self, func() -> bool: return screen.number == 1), "All ready: question 1")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return _texts(screen).any(func(text: String) -> bool: return text.begins_with("Thầy Toàn: "))), "A reads the lecturer's opening line")
	check(_kinds(b_got).has(&"teacher"), "and so does B")
	var c_got := record((c.net as NetClient).room.classroom.received)
	var taken := _session._seats.keys()
	var c_seat: int = range(PLACES.seats.size()).filter(func(seat: int) -> bool: return not taken.has(seat))[0]
	await _walk(c, c_seat)
	(c.net as NetClient).room.classroom.sit(c_seat)
	check(await NetTestSupport.wait_until(self, func() -> bool: return _session.seat_of(c_id) == c_seat), "C comes late and sits")

	# Round 1: A answers; on question 3 its tab was hidden.
	for number in range(1, 6):
		check(await NetTestSupport.wait_until(self, func() -> bool: return screen.number == number and screen._mode == &"tap"), "Question %d" % number)
		if number == 3:
			screen._deadline_usec = Time.get_ticks_usec() + 60 * 1000000
			screen._last_frame_ms = maxi(Time.get_ticks_msec() - 5000, 1)
			check(await NetTestSupport.wait_until(self, func() -> bool:
				return screen._deadline_usec - Time.get_ticks_usec() <= fast.r1_answer_ms * 1000), "Back from a hidden tab, the countdown is the server's again")
		await tap_action(&"cl_answer_1")
		if number == 4:
			continue
		check(_texts(screen).has(ClassroomScreen.SENDING) or _texts(screen).has(ClassroomScreen.HEARD), "A's answer is on its way")
		check(await NetTestSupport.wait_until(self, func() -> bool: return _texts(screen).has(ClassroomScreen.HEARD)), "and the server has it")
	check(not _kinds(c_got).has(&"question"), "C only watches")

	# Question 6: D, then B; A guesses Sai on D; D gets up in its turn; B answers and A guesses Đúng.
	check(await _until_mode(screen, 6, &"hand"), "Question 6: hands may go up")
	var all_right := _session.current_question().answer
	var score_before := _score(a_id)
	(d.net as NetClient).room.classroom.raise_hand(6)
	check(await NetTestSupport.wait_until(self, func() -> bool: return _texts(screen).has("Giơ tay: 1. Minh Khoa")), "D raises first")
	(b.net as NetClient).room.classroom.raise_hand(6)
	check(await _until_mode(screen, 6, &"guess"), "B second: D's turn, A guesses")
	await tap_action(&"cl_answer_2")
	check(await NetTestSupport.wait_until(self, func() -> bool: return _texts(screen).has(ClassroomScreen.HEARD)), "A's guess is heard")
	(d.net as NetClient).room.classroom.stand()
	check(await NetTestSupport.wait_until(self, func() -> bool: return screen.turn_order == 2 and screen._mode == &"guess"), "D gets up: the turn passes to B")
	await tap_action(&"cl_answer_1")
	check(await NetTestSupport.wait_until(self, func() -> bool: return _texts(screen).has(ClassroomScreen.HEARD)), "A guesses on B too")
	(b.net as NetClient).room.classroom.answer(6, all_right)
	check(await NetTestSupport.wait_until(self, func() -> bool: return _session.phase == ClassSession.Phase.REVEAL), "B answers right")
	check_eq(_score(a_id) - score_before, 2 * PARAMS.r2_guess, "Both of A's guesses paid")

	# Question 7: A's own turn.
	check(await _until_mode(screen, 7, &"hand"), "Question 7")
	await tap_action(ClassroomScreen.RAISE_ACTION)
	check(await _until_mode(screen, 7, &"answer"), "A raised alone: its turn")
	await tap_action(ClassroomScreen.ACTIONS[_session.current_question().answer])
	for number in range(8, 11):
		check(await _until_mode(screen, number, &"hand"), "Question %d" % number)
	check(await NetTestSupport.wait_until(self, func() -> bool: return _texts(screen).has(ClassroomScreen.PODIUM_TITLE)), "The podium")
	check(await NetTestSupport.wait_until(self, func() -> bool: return wiring._showing_result), "The result")
	check(_texts(screen).any(func(text: String) -> bool: return text.begins_with("Đã lưu")), "A's lesson is saved")
	var said := a_got.filter(func(m: Array) -> bool: return m[0] == &"teacher").map(func(m: Array) -> String: return m[1].event)
	check(said.has("open") and said.has("golden") and said.has("roll_call") and said.has("close"), "The lecturer spoke at the opening, the golden question, the roll call and the end (%s)" % [said])
	check_eq([_rows(a_id), _rows(b_id), _rows(c_id), _rows(d_id)], [1, 1, 0, 0], "Saved once for A and B; never for C, who watched, or D, who left")
	check_eq([_lessons(a_id), _lessons(b_id), _lessons(c_id), _lessons(d_id)], [1, 1, 0, 0], "and so is the ĐRL")
	check(not _kinds(c_got).has(&"result"), "C gets no result")

	# A new lesson, whose write to the database fails.
	check(await NetTestSupport.wait_until(self, func() -> bool: return _session.phase == ClassSession.Phase.LOBBY), "A new lobby")
	check_eq([_rows(a_id), _rows(b_id)], [1, 1], "Nothing is saved twice")
	fast.rounds_played = 1
	fast.r1_answer_ms = 500
	check(_server.accounts._exec("CREATE TRIGGER no_scores BEFORE INSERT ON scores BEGIN SELECT RAISE(ABORT, 'test'); END"), "The database refuses new scores")
	check(await NetTestSupport.wait_until(self, func() -> bool: return not wiring._showing_result), "A sees the lobby")
	wiring.screen.start_requested.emit()
	(b.net as NetClient).room.classroom.start_now()
	(c.net as NetClient).room.classroom.start_now()
	check(await NetTestSupport.wait_until(self, func() -> bool: return screen.number == 1 and screen._mode == &"tap"), "The second lesson")
	check(_texts(screen).has("Điểm 0"), "starts from 0 points, without last lesson's rank")
	for number in range(2, 6):
		check(await _until_mode(screen, number, &"tap"), "Question %d" % number)
	check(await NetTestSupport.wait_until(self, func() -> bool: return wiring._showing_result), "Its result")
	var texts := _texts(screen)
	check(texts.has("Điểm buổi này không lưu được.") and not texts.any(func(text: String) -> bool: return text.begins_with("Đã lưu")),
			"says it was not saved")
	check_eq([_rows(a_id), _rows(b_id), _rows(c_id)], [1, 1, 0], "No row was written")
	check_eq([_lessons(a_id), _lessons(b_id), _lessons(c_id)], [1, 1, 0], "and no ĐRL")

	# A reads the questions it missed: it leaves its seat, and the next lesson runs without it.
	fast.r1_answer_ms = 4000
	screen.review_requested.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return _session.seat_of(a_id) == -1), "Reading again, A leaves its seat")
	check(wiring.screen == screen and wiring.seat == -1 and not player.is_sitting() and _texts(screen).has(ClassroomScreen.review_text(2)), "and the questions stay on screen")
	check(await NetTestSupport.wait_until(self, func() -> bool: return _session.phase == ClassSession.Phase.LOBBY), "A third lobby")
	check(not facade.projector.visible, "The projector is off")
	var demo := _server.classroom._bank.demo_lesson()
	_session.fixed_lesson = [demo[4], demo[0], demo[1], demo[2], demo[3]]
	(b.net as NetClient).room.classroom.start_now()
	(c.net as NetClient).room.classroom.start_now()
	check(await NetTestSupport.wait_until(self, func() -> bool: return _session.phase == ClassSession.Phase.ANSWER), "B and C start without A")
	await ticks(5)
	check(wiring.screen == screen and _texts(screen).has(ClassroomScreen.review_text(2)), "A still reads")
	check(facade.projector.visible and facade.projector.current_frame().get("found") == false, "and the room's projector asks its question")
	await tap_action(&"pause")
	check(wiring.screen == null and game.gameplay.modes.is_exploring(), "until it closes the page")

	# Late for that lesson, A goes out by Ra sảnh.
	var seats_taken := _session._seats.keys()
	var a_seat: int = range(PLACES.seats.size()).filter(func(seat: int) -> bool: return not seats_taken.has(seat))[0]
	player.global_position = PLACES.seats[a_seat] + PLACES.stand_offset
	check(await NetTestSupport.wait_until(self, func() -> bool: return _node(a_id).net_position.distance_to(player.global_position) < 2.0), "A walks to a free seat")
	facade.minigame_entries[a_seat].interact(player)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return wiring.seat == a_seat and _texts(wiring.screen).any(func(text: String) -> bool: return text.begins_with("Đang học câu "))), "and reads which question is on")
	wiring.screen.exit_requested.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return game.level_host.facade().classroom_crowd == null and _session.seat_of(a_id) == -1), "Ra sảnh: A is out of the classroom and its seat is free")
	check(wiring.screen == null and not game.gameplay.player.is_sitting(), "with the controls back")
	var hall := game.level_host.facade()
	check(hall.level_id == &"level_toa_c_f1" and await NetTestSupport.wait_until(self, func() -> bool: return hall.lesson_sign.visible), "In the hallway: Lớp đang học")
	var question := _session.current_question()
	check(game.gameplay.modes.is_exploring() and not _shown(game).any(func(text: String) -> bool:
		return text.contains(question.text) or Array(question.choices).has(text)), "and nothing of the question or its answers")
	(b.net as NetClient).room.classroom.stand()
	(c.net as NetClient).room.classroom.stand()
	check(await NetTestSupport.wait_until(self, func() -> bool: return _session.phase == ClassSession.Phase.LOBBY and not hall.lesson_sign.visible),
			"The lesson is over: the sign goes")
	game.queue_free()
	NetTestSupport.cleanup(_server, [b, c, d])
	await ticks(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


## MG-classroom-01: A (the shell) is the only real player of a lesson. Its connection drops: its seat and score stay
## and the lesson goes on with the NPCs; once the game has reconnected A sits on the same seat again with the question
## on. It drops again and its account does not come back in time: the seat is given up and the lesson ends.
func _test_dropped_seat() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	_server = NetTestSupport.start_server(self)
	_server.classroom.params = _fast()
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(_server)
	root.add_child(game)
	current_scene = game
	await ticks(3)
	check(await NetTestSupport.login_shell(self, game, "Lan"), "A logs in again")
	(game.room_screen.get_node("%NameInput") as LineEdit).text = "Lan"
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.net.room != null and game.gameplay.modes.is_exploring()), "and joins the public room")
	var wiring := game.minigames.classroom
	var facade := game.level_host.enter(PLACES.level_id, &"front_door")
	await ticks(3)
	var player := game.gameplay.player
	player.global_position = PLACES.seats[SEAT_A] + PLACES.stand_offset
	var a_id := game.net.api.get_unique_id()
	await NetTestSupport.wait_until(self, func() -> bool: return _node(a_id) != null and _node(a_id).net_position.distance_to(player.global_position) < 2.0)
	facade.minigame_entries[SEAT_A].interact(player)
	check(await NetTestSupport.wait_until(self, func() -> bool: return wiring.seat == SEAT_A), "A sits")
	_session = _server.classroom.session(CODE)
	wiring.screen.start_requested.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return _session.phase != ClassSession.Phase.LOBBY and wiring.screen.number >= 1),
			"The lesson starts, A and the NPCs")
	_session._seats[SEAT_A].score = 120

	_server.api.multiplayer_peer.disconnect_peer(a_id)
	check(await NetTestSupport.wait_until(self, func() -> bool: return _server.room_of(a_id).is_empty()), "A's connection drops in the lesson")
	check(_session.seat_of(a_id) == SEAT_A and _score(a_id) == 120 and _session.phase != ClassSession.Phase.LOBBY,
			"Its seat and score wait for its account; the lesson goes on with the NPCs")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return game.net.room != null and game.net.api.get_unique_id() != a_id and wiring.seat == SEAT_A and wiring.is_open()),
			"The game reconnects and A sits on the same seat again")
	var again := game.net.api.get_unique_id()
	check(_session.seat_of(again) == SEAT_A and _session.seat_of(a_id) == -1 and _score(again) == 120, "the seat and the score its own on the new connection")
	check(game.gameplay.player.is_sitting() and not game.gameplay.modes.is_exploring(), "seated, the controls held by the class")
	check(await NetTestSupport.wait_until(self, func() -> bool: return wiring.screen.number == _session._index + 1 and wiring._in_lesson),
			"with the question on")

	var account := _server.login.account_of(again)
	_server.api.multiplayer_peer.disconnect_peer(again)
	check(await NetTestSupport.wait_until(self, func() -> bool: return _server.room_of(again).is_empty()), "A's connection drops again")
	check(_session.seat_of(again) == SEAT_A and _server.classroom._held.has(account), "and its seat is held")
	_server.classroom._held[account].until = 0
	check(await NetTestSupport.wait_until(self, func() -> bool: return _session.seat_of(again) == -1 and not _server.classroom._held.has(account)),
			"Not back in time: the seat is given up")
	check(await NetTestSupport.wait_until(self, func() -> bool: return _session.phase == ClassSession.Phase.LOBBY), "and the lesson, with no real player left, ends")
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.net.room != null and not game.connection.is_resuming()), "(the game is back in the room)")
	await ticks(30)
	check(not wiring.is_open() and wiring.seat == -1, "where it is not seated again")
	game.queue_free()
	NetTestSupport.cleanup(_server, [])
	await ticks(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


## A client in the public room.
func _client(branch: String, display_name: String) -> Dictionary:
	var client: Dictionary = NetTestSupport.make_client(self, branch)
	var net := client.net as NetClient
	net.connect_to(NetTestSupport.url(_server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net.is_online()) and await NetTestSupport.login(self, client, display_name), "%s logs in" % branch)
	net.join(display_name, CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return net.room != null and _node(net.api.get_unique_id()) != null), "and joins the room")
	return client


## `client` stands in front of seat `seat` of the classroom.
func _walk(client: Dictionary, seat: int) -> void:
	var net := client.net as NetClient
	(client.player as Node2D).position = PLACES.seats[seat] + PLACES.stand_offset
	net.set_level(PLACES.level_id)
	await NetTestSupport.wait_until(self, func() -> bool:
		var node := _node(net.api.get_unique_id())
		return node.level_id == PLACES.level_id and node.net_position.distance_to((client.player as Node2D).position) < 2.0)


func _until_mode(screen: ClassroomScreen, number: int, mode: StringName) -> bool:
	return await NetTestSupport.wait_until(self, func() -> bool: return screen.number == number and screen._mode == mode)


func _node(peer: int) -> RemotePlayer:
	return _server.lobby.room(CODE).player_node(peer) if _server.lobby.room(CODE) != null else null


func _score(peer: int) -> int:
	for member: ClassSession.Member in _session.members():
		if member.peer == peer:
			return member.score
	return 0


## The saved rounds of `peer`'s account, and the lessons its ĐRL counts.
func _rows(peer: int) -> int:
	return _server.accounts.rounds_between(_server.login.account_of(peer), 0, FOREVER).size()


func _lessons(peer: int) -> int:
	return _server.accounts.drl_count(_server.login.account_of(peer), DrlRules.CLASS, 0, FOREVER)


func _kinds(got: Array) -> Array:
	return got.map(func(m: Array) -> StringName: return m[0])


func _last(got: Array, kind: StringName) -> Dictionary:
	var found := got.filter(func(m: Array) -> bool: return m[0] == kind)
	return found[-1][1] if not found.is_empty() else {}


func _texts(screen: ClassroomScreen) -> Array:
	return screen.find_children("*", "Label", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()) \
			.map(func(n: Node) -> String: return (n as Label).text)


## The texts on show anywhere in the game (toasts and bubbles included).
func _shown(game: GameShell) -> Array:
	return game.find_children("*", "Label", true, false).filter(func(n: Node) -> bool: return (n as Label).is_visible_in_tree()) \
			.map(func(n: Node) -> String: return (n as Label).text)
