extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/classroom_online_test.gd
const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_classroom_settings.cfg"
const LEVEL := &"level_toa_c_classroom"
const PLACES: ClassroomPlaces = preload("res://data/minigames/classroom/classroom_places.tres")
const SEAT_A := 9
const SEAT_B := 10
## A Monday 00:00 Vietnam time (as daily_test).
const MONDAY := 1794762000


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var server := NetTestSupport.start_server(self)
	var fast := ClassParams.new()
	fast.intro_ms = 100
	fast.lock_ms = 100
	fast.help_ms = 1600
	fast.reveal_ms = 100
	server.classroom.params = fast
	# The lesson's ĐRL is checked below, so the day is one whose daily challenges ask nothing of the classroom: on a
	# day that picks one of the classroom's, finishing the lesson also pays that challenge.
	var now := _day_without_class_challenge(server)
	var clock := func() -> int: return now
	server.scores.clock = clock
	server.daily.clock = clock
	server.drl.clock = clock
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
	check_eq(game._match_audio(), CampusAudio.Situation.MINIGAME, "In the lobby the campus music plays on, lowered")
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

	var session := server.classroom.session(RoomRules.PUBLIC_CODE)
	var first := server.login.account_of(a_id)
	var second := server.login.account_of(b_id)
	check(server.accounts.add_friend_request(first, second, 1) and server.accounts.accept_friend(first, second), "Classmates become friends")
	await tap_action(&"cl_lock")
	check(await NetTestSupport.wait_until(self, func() -> bool: return wiring.screen.number == 1 and wiring.screen.state.phase == "question"), "Starts")
	check(game._match_audio() == CampusAudio.Situation.SCORED_MATCH and wiring.screen.music.bed == &"bed_1", "The turn's own music replaces the campus music")
	check_eq(facade.classroom_crowd.bot_count(), 10, "Audience")
	check_eq(_last(b_got, &"teacher").speaker, "Thầy Đông", "Teacher on the wire")
	server.classroom.peer_left(b_id, true)
	server.classroom.sit(b_id, SEAT_A, RoomRules.PUBLIC_CODE)
	check(session.seat_of(b_id) == SEAT_B and not server.classroom._held.has(second), "Reconnect restores held seat before processing a new sit")
	wiring.screen._act(ClassRules.Action.FRIEND, b_id)
	check(await NetTestSupport.wait_until(self, func() -> bool: return _last(b_got, &"state").get("hint", false)), "B receives request")
	net_b.room.classroom.act(session.run_id, 1, ClassRules.Action.HINT, session.current_question().answer)
	check(await NetTestSupport.wait_until(self, func() -> bool: return not wiring.screen.state.get("advice", "").is_empty()), "A receives hint")
	check(not _last(b_got, &"state").has("advice"), "Audience cannot read the private hint")
	wiring.screen._act(ClassRules.Action.POLL)
	check(await NetTestSupport.wait_until(self, func() -> bool: return _last(b_got, &"state").get("poll", false)), "B can vote")
	net_b.room.classroom.act(session.run_id, 1, ClassRules.Action.VOTE, session.current_question().answer)
	check(await NetTestSupport.wait_until(self, func() -> bool: return wiring.screen.state.get("advice", "").begins_with("1 SV")), "A sees one real vote")
	wiring.screen._act(ClassRules.Action.HALF)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return wiring.screen._tiles.filter(func(tile: Button) -> bool: return tile.text == "—").size() == 2), "50:50 empties two answers on the client's screen")
	check(wiring.screen._buttons["cl_half"].disabled and wiring.screen._buttons["cl_half"].text.ends_with("Hết"), "and all three lifelines read as used")
	for i in 15:
		if not await NetTestSupport.wait_until(self, func() -> bool:
			return wiring.screen.number == i + 1 and wiring.screen.state.phase == "question"):
			check(false, "Missing question %d" % (i + 1))
			break
		await tap_action(StringName("cl_answer_%d" % (session.current_question().answer + 1)))
		await tap_action(&"cl_lock")
	check(await NetTestSupport.wait_until(self, func() -> bool: return wiring.screen.state.phase == "result"), "Finished")
	check_eq(wiring.screen.music.played.back(), &"win", "to the fanfare")
	var result: Dictionary = wiring.screen.state.get("result", {})
	check(result.get("saved", false) and result.get("score") == 1000000 and result.get("drl") == 10, "Saved winner")
	var held: GameFeel = wiring.screen.feel
	await tap_action(&"pause")
	check(wiring.screen != null and not held.holds_result(), "Esc skips the end of the run")
	await ticks(ceili(ResultSlide.SHIELD_SECONDS * GameFeel.FPS) + 2)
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


func _kinds(got: Array) -> Array:
	return got.map(func(call: Array) -> StringName: return call[0])


func _last(got: Array, kind: StringName) -> Dictionary:
	var found := got.filter(func(call: Array) -> bool: return call[0] == kind)
	return found[-1][1] if not found.is_empty() else {}


## Noon of the first day from MONDAY whose daily challenges have none of the classroom's.
func _day_without_class_challenge(server: NetServer) -> int:
	for offset in 60:
		var now := MONDAY + offset * 86400 + 12 * 3600
		var asks_class := false
		for challenge: DailyChallenge in server.daily.picked(DailyRules.day_of(now), server.daily.active_event(now)):
			asks_class = asks_class or challenge.game == ClassRules.GAME_ID
		if not asks_class:
			return now
	check(false, "A day without a classroom challenge exists")
	return MONDAY
