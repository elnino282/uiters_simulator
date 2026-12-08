extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/classroom_round2_test.gd
## C4 (PD-067): round 2 of a lesson over a real server, in the game shell, with a short clock and no NPCs. After the
## five questions of round 1 the HUD says "Hiệp 2"; Space (cl_raise_hand) raises the player's hand and the button says
## its place; on its own turn the answers can be tapped and the class's guesses show; on another's turn keys 1 and 2
## guess Đúng or Sai; a wrong first answer passes the turn; the reveal tells the turns and the points; the other
## member's raised hand shows on its proxy; the result covers ten questions and is saved.

const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_classroom_round2_settings.cfg"
const LEVEL := &"level_toa_c_classroom"
const PLACES: ClassroomPlaces = preload("res://data/minigames/classroom/classroom_places.tres")
const SEAT_A := 9
const SEAT_B := 10


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	check(InputMap.has_action(ClassroomScreen.RAISE_ACTION), "cl_raise_hand is an InputMap action")
	var server := NetTestSupport.start_server(self)
	var fast := (load("res://data/minigames/classroom/classroom.tres") as ClassParams).duplicate() as ClassParams
	fast.lobby_ms = 30000
	fast.read_ms = 250
	fast.r1_answer_ms = 500
	fast.reveal_ms = 300
	fast.clip_reveal_ms = 300
	fast.board_ms = 200
	fast.result_ms = 1500
	fast.r2_hand_ms = 1200
	fast.r2_early_lock_ms = 200
	fast.r2_answer_ms = 3000
	fast.r2_pass_ms = 400
	fast.r2_reveal_ms = 500
	fast.min_class = 2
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

	# Both walk in and sit.
	var facade := game.level_host.enter(LEVEL, &"front_door")
	await ticks(3)
	var player := game.gameplay.player
	player.global_position = PLACES.seats[SEAT_A] + PLACES.stand_offset
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.call(a_id).net_position.distance_to(player.global_position) < 2.0), "A walks to seat 9")
	facade.minigame_entries[SEAT_A].interact(player)
	var wiring := game.minigames.classroom
	check(await NetTestSupport.wait_until(self, func() -> bool: return wiring.seat == SEAT_A), "and sits")
	(b.player as Node2D).position = PLACES.seats[SEAT_B] + PLACES.stand_offset
	net_b.set_level(LEVEL)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return on_server.call(b_id).level_id == LEVEL and on_server.call(b_id).net_position.distance_to((b.player as Node2D).position) < 2.0), "B walks to seat 10")
	net_b.room.classroom.sit(SEAT_B)
	var session: ClassSession = null
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return server.classroom.session(RoomRules.PUBLIC_CODE) != null and server.classroom.session(RoomRules.PUBLIC_CODE).seat_of(b_id) == SEAT_B), "and sits")
	session = server.classroom.session(RoomRules.PUBLIC_CODE)
	wiring.screen.start_requested.emit()
	net_b.room.classroom.start_now()
	var screen := wiring.screen

	# Round 1: five questions, A taps the first answer.
	for number in range(1, 6):
		check(await NetTestSupport.wait_until(self, func() -> bool: return screen.number == number and screen._mode == &"tap"), "Round 1, question %d" % number)
		await tap_action(&"cl_answer_1")
	check(_texts(screen).any(func(text: String) -> bool: return text.begins_with("Hiệp 1")), "The chips say Hiệp 1")

	# Question 6: A raises with Space, then B; A answers right while B guesses Right.
	check(await NetTestSupport.wait_until(self, func() -> bool: return screen.number == 6 and screen._mode == &"hand"), "Question 6: hands may go up")
	check(_texts(screen).any(func(text: String) -> bool: return text.begins_with("Hiệp 2 · Giơ tay giành quyền")), "The chips say Hiệp 2")
	check(_button(screen, ClassroomScreen.RAISE) != null and screen._tiles.size() == 4 and screen._tiles[0].disabled, "A Giơ tay button; the answers show but cannot be tapped yet")
	await tap_action(&"cl_answer_1")
	check_eq(screen.picked, -1, "Keys 1–4 do nothing while hands go up")
	await tap_action(ClassroomScreen.RAISE_ACTION)
	check(await NetTestSupport.wait_until(self, func() -> bool: return _button(screen, ClassroomScreen.RAISED_FORMAT % 1) != null), "Space raises A's hand: first")
	check(_texts(screen).has("Giơ tay: 1. Bạn"), "and the list names A as Bạn")
	net_b.room.classroom.raise_hand(6)
	check(await NetTestSupport.wait_until(self, func() -> bool: return screen._mode == &"answer"), "B raises second: it is A's turn")
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.call(b_id) != null and _remote(game, b_id).hand == 1), "B's hand shows on its proxy")
	check(not screen._tiles[0].disabled and _texts(screen).any(func(text: String) -> bool: return text.begins_with("Lượt của bạn")), "A may tap an answer now")
	net_b.room.classroom.guess(6, 1, true)
	check(await NetTestSupport.wait_until(self, func() -> bool: return _texts(screen).has("Cả lớp đoán: Đúng 1 · Sai 0")), "A sees B's guess")
	await tap_action(ClassroomScreen.ACTIONS[session.current_question().answer])
	check(await NetTestSupport.wait_until(self, func() -> bool: return _texts(screen).has("+1000 điểm")), "A's right answer: the reveal says +1000")
	check(_texts(screen).any(func(text: String) -> bool: return text.begins_with("Lượt 1 · Bạn: chọn")) and _texts(screen).has("Tính vào sổ điểm"),
			"with A's turn and that the question counts")
	check_eq(int(_last(b_got, &"reveal").get("points", 0)), 100, "B's guess paid 100")

	# The NPC classmates' hands are marks drawn over the crowd.
	var crowd := facade.classroom_crowd
	crowd.show_seats([[20, 0, "Bot", true, 77], [21, 0, "Bot 2", true, 78]])
	crowd.show_hands({20: true, 3: true}, 20)
	check(crowd.bot_count() == 2 and crowd.hand_count() == 1 and crowd.get_node_or_null("HandMarks") != null,
			"A raised NPC hand is a mark over its doll; an empty seat shows none")
	check(crowd._dolls[20].raising_hand and crowd._dolls[20].position.y == 0.0 and crowd._dolls[21].position.y == -ClassroomPlaces.SIT_RAISE,
			"A student raising a hand stands up beside the chair (the raise pose stands); the others stay seated")
	crowd.show_hands({}, -1)
	crowd.show_seats([])
	check_eq(crowd.hand_count(), 0, "and it goes when the hands go down")

	# Question 7: B first, A second. A guesses Sai with key 2; B answers wrong; the turn passes to A, who answers right.
	check(await NetTestSupport.wait_until(self, func() -> bool: return screen.number == 7 and screen._mode == &"hand"), "Question 7: hands may go up")
	net_b.room.classroom.raise_hand(7)
	check(await NetTestSupport.wait_until(self, func() -> bool: return _texts(screen).has("Giơ tay: 1. Bao Ngoc")), "B raises first")
	await tap_action(ClassroomScreen.RAISE_ACTION)
	check(await NetTestSupport.wait_until(self, func() -> bool: return screen._mode == &"guess"), "A raises second: B's turn, A guesses")
	check(_button(screen, ClassroomScreen.GUESS_RIGHT) != null and _button(screen, ClassroomScreen.GUESS_WRONG) != null and screen._tiles[0].disabled,
			"Two buttons, Đúng and Sai; the answers cannot be tapped")
	check(_remote(game, b_id).hand == 2, "B's proxy shows it is answering")
	await tap_action(&"cl_answer_2")
	check(_button(screen, ClassroomScreen.GUESS_WRONG).disabled, "Key 2 guesses Sai, once")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return session.members().any(func(m: ClassSession.Member) -> bool: return m.peer == a_id and m.guess == 0)), "and the server has it")
	net_b.room.classroom.answer(7, (session.current_question().answer + 1) % 4)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return _texts(screen).any(func(text: String) -> bool: return text.contains("trả lời sai! Đến lượt bạn"))), "B is wrong: A is told it is next")
	check(await NetTestSupport.wait_until(self, func() -> bool: return screen._mode == &"answer"), "then it is A's turn")
	await tap_action(ClassroomScreen.ACTIONS[session.current_question().answer])
	check(await NetTestSupport.wait_until(self, func() -> bool: return _texts(screen).has("+800 điểm")), "A's second-hand answer and its guess: +700 +100")
	check(_texts(screen).any(func(text: String) -> bool: return text.begins_with("Lượt 1 · Bao Ngoc: chọn")) and _texts(screen).any(func(text: String) -> bool:
		return text.begins_with("Lượt 2 · Bạn: chọn")), "The reveal tells both turns")

	# Questions 8 to 10: nobody raises; then the result.
	check(await NetTestSupport.wait_until(self, func() -> bool: return screen.number == 8 and screen._mode == &"hand"), "Question 8")
	check(_remote(game, b_id).hand == 0, "A new question clears the hands")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return _texts(screen).any(func(text: String) -> bool: return text.begins_with("Không ai giơ tay"))), "Nobody raises: the reveal says so")
	check(await NetTestSupport.wait_until(self, func() -> bool: return wiring._showing_result), "After question 10 the result shows")
	check(_texts(screen).any(func(text: String) -> bool: return text.ends_with("· 10 câu")), "for ten questions")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return _texts(screen).any(func(text: String) -> bool: return text.begins_with("Đã lưu"))), "and it was saved")
	var account := server.login.account_of(a_id)
	var best := server.accounts.best_score(account, ClassRules.GAME_ID, 0, String(session.subject))
	check(best >= 1800, "The saved score holds round 2's points (%d)" % best)
	game.queue_free()
	NetTestSupport.cleanup(server, [b])
	await ticks(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _remote(game: GameShell, peer: int) -> RemotePlayer:
	return game.net.room.players.get_node_or_null(str(peer)) as RemotePlayer


func _last(got: Array, kind: StringName) -> Dictionary:
	var found := got.filter(func(call: Array) -> bool: return call[0] == kind)
	return found[-1][1] if not found.is_empty() else {}


## The texts of the labels on the screen now.
func _texts(screen: ClassroomScreen) -> Array:
	return screen.find_children("*", "Label", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()) \
			.map(func(n: Node) -> String: return (n as Label).text)


func _button(screen: ClassroomScreen, text: String) -> Button:
	for node in screen.find_children("*", "Button", true, false):
		if not node.is_queued_for_deletion() and (node as Button).text == text:
			return node
	return null
