extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/return_test.gd
## Coming back (PX-46). ReturnWiring's text: the last game, the challenges left, the event by name, never a word on the
## time away; every game the server saves has a way back. ReturnCard: six seconds, any key after the first one. With a
## real server: a player with a card passes gate A without a key, the guard greets by name and the day's check-in
## counts once, also at a gate that is open already: with the letter on the first day, or in a tab kept since the day
## before; the card shows once a day and Chơi tiếp opens the last game's menu, or points at its court on the campus;
## what is known already (the map) is not announced again.

const TEST_SETTINGS := "user://test_return_settings.cfg"
const GAME_SCENE := "res://scenes/main/game.tscn"
const QUEST := &"quest_orientation_day"
## Monday 2026-12-21 08:00 in Vietnam (UTC+7), inside the Christmas event.
const MONDAY := 1797814800

var server: NetServer
var now: Array[int] = [MONDAY]


func run_tests() -> void:
	_test_text()
	await _test_card()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	server = NetTestSupport.start_server(self)
	var clock := func() -> int: return now[0]
	server.scores.clock = clock
	server.daily.clock = clock
	server.drl.clock = clock
	_test_games()
	_test_last_played()
	await _test_new_player()
	await _test_first_day()
	await _test_same_day()
	await _test_next_day()
	await _test_open_gate()
	await _test_last_spawn_place()
	server.stop()
	server.queue_free()
	await ticks(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _test_text() -> void:
	var rows := [{"done": true}, {"done": false}, {"done": false}]
	check_eq(ReturnWiring.text_of({"game": "basketball_shootout", "score": 21}, rows, "Giáng sinh", "31/12"),
			"Lần trước: Ném bóng · 21 điểm\nHôm nay: 2 thử thách\nGiáng sinh ở UIT, tới 31/12", "The last game, what the day has left and the event")
	check_eq(ReturnWiring.text_of({"game": "pool"}, [{"done": true}], "", ""), "Lần trước: Bida\nĐã xong thử thách hôm nay", "A match with a friend, a finished day, no event")
	check_eq(ReturnWiring.text_of({}, [], "", ""), "", "Nothing known, nothing said")
	check_eq(ReturnWiring.text_of({"game": "chess", "score": 3}, rows, "", ""), "Hôm nay: 2 thử thách", "An unknown game is left out")
	check_eq([SeasonRules.short_date("2026-12-31"), SeasonRules.short_date("2027-01-05"), SeasonRules.short_date("soon")], ["31/12", "5/1", ""], "Short dates")


## Every game the server saves is known, with a place Chơi tiếp can lead to.
func _test_games() -> void:
	for game: String in server.scores.games.keys() + [NetMatchLobby.BASKETBALL, "badminton", "pool", NetMatchLobby.PP]:
		var entry: Array = ReturnWiring.GAMES.get(game, [])
		check(entry.size() == 2 and QuickTravel.has(entry[1]), "%s leads somewhere" % game)


func _test_card() -> void:
	var card := (load("res://scenes/ui/return_card.tscn") as PackedScene).instantiate() as ReturnCard
	root.add_child(card)
	var closed := record(card.arrival_closed)
	card.show_arrived("Lần trước: Bida", ReturnWiring.CONTINUE)
	check(card.visible and (card.get_node("%Accept") as Button).text == "Chơi tiếp", "The card shows with Chơi tiếp")
	await _key()
	check(card.visible, "A key pressed at once does not close it")
	await ticks(int(ReturnCard.KEY_SECONDS * 60.0) + 2)
	await _key()
	check(not card.visible and closed.is_empty(), "Any key does a second later")
	card.show_arrived("Lần trước: Bida", ReturnWiring.CONTINUE)
	await ticks(int(ReturnCard.SHOW_SECONDS * 60.0) - 10)
	check(card.visible, "It stays six seconds")
	await ticks(20)
	check(not card.visible and closed == [[false]], "and goes by itself")
	card.queue_free()
	await ticks(1)


func _test_last_played() -> void:
	var store := server.accounts
	var id: int = store.find_or_create("dev:last", "Last").id
	check_eq(store.last_played(id), {}, "A new account has played nothing")
	store.add_score(id, "piano", 900, 1.0, "{}", now[0] - 500, "ode")
	store.add_score(id, "football_npc", 3, 1.0, "{}", now[0] - 400, "easy")
	check_eq(store.last_played(id), {"game": "football_npc", "score": 3}, "The newest round")
	var other: int = store.find_or_create("dev:other", "Other").id
	var seats: Array[Dictionary] = []
	for player_id: int in [id, other]:
		seats.append({"player_id": player_id, "team": seats.size(), "seat": 0, "left": false, "rating_before": 1000, "rating_after": 1000, "won": player_id == id})
	store.record_match({"game": "pool", "mode": "1v1", "room": "", "court": "", "score_a": 8, "score_b": 3, "winner": 0, "rated": false,
			"started_at": now[0] - 300, "ended_at": now[0] - 200}, seats)
	check_eq(store.last_played(id), {"game": "pool"}, "A newer match with another player")
	store.add_score(id, "piano", 900, 1.0, "{}", now[0] - 100, "ode")
	check_eq(str(store.last_played(id).game), "piano", "and a round after it")


## A new player keeps the gate check as it was, and finds no card.
func _test_new_player() -> void:
	var game := await _enter("Thanh An", false)
	await ticks(20)
	check(not game.return_card.visible, "The first day has no card")
	var facade := game.level_host.facade()
	await _stand_at_gate(game)
	check(not facade.gate.barrier.is_open() and game.gameplay.prompt.visible, "Without a student card the gate waits for E")
	await _leave(game)


func _test_first_day() -> void:
	var account: int = server.accounts.find_or_create("dev:Thanh An", "Thanh An").id
	var game := await _enter("Thanh An", true, func(peer: int) -> void:
		server.accounts.add_score(server.login.account_of(peer), "pool_npc", 8, 1.0, "{}", now[0] - 3 * 86400, "easy"))
	account = server.login.account_of(game.net.api.get_unique_id())
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.return_card.visible), "A returning player finds the card")
	check_eq(game.return_card.text(), "Lần trước: Bida\nHôm nay: 3 thử thách\nGiáng sinh ở UIT, tới 31/12", "with the last game, the day and the event")
	check(not _said(game, Toast.MAP_UNLOCKED), "The map they have is not announced again (%s)" % game.toast.current())
	var rect := game.return_card.get_global_rect()
	check(Rect2(0, 0, 640, 360).encloses(rect) and not rect.intersects(game.clock_panel.get_global_rect()), "It stands under the clock (%s)" % rect)
	var facade := game.level_host.facade()
	var shown := record(facade.gate.card_shown)
	check(not facade.gate.barrier.is_open() and server.drl.week_checkins(account, now[0]).is_empty(), "The gate is closed and the day not counted yet")
	(game.return_card.get_node("%Accept") as Button).pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.minigames.pool.is_open()), "Chơi tiếp goes to the pool table")
	check(game.minigames.pool.screen is PoolModeMenu, "with its menu open: one more press starts a game")
	check(shown.size() == 1 and await NetTestSupport.wait_until(self, func() -> bool: return server.drl.week_checkins(account, now[0]).size() == 1),
			"The card was swiped on the way, and the check-in counts")
	game.minigames.pool.close()
	await _leave(game)


func _test_same_day() -> void:
	now[0] += 3600
	var game := await _enter("Thanh An", true)
	await ticks(30)
	check(not game.return_card.visible, "The card shows once a day")
	var account := server.login.account_of(game.net.api.get_unique_id())
	var drl := server.accounts.drl_total(account)
	var facade := game.level_host.facade()
	var guard: NPC = null
	for node in facade.npcs.get_children():
		if (node as NPC).npc_id() == facade.gate.subject_id:
			guard = node
	await _stand_at_gate(game)
	check(facade.gate.barrier.is_open(), "Walking up to the gate with the card opens it, without a key")
	check_eq(guard.saying(), "Chào Thanh An!", "and the guard greets by name")
	check(game.gameplay.modes.is_exploring() and not game.gameplay.dialogue_box.visible, "in passing")
	check(facade.gate.prompt == GateCheckpoint.TALK_PROMPT and facade.gate.hint == Interactable.Hint.TALK, "The prompt goes under the feet, clear of the greeting")
	await ticks(20)
	check(server.drl.week_checkins(account, now[0]).size() == 1 and server.accounts.drl_total(account) == drl, "The second swipe of the day counts nothing")
	await _leave(game)


func _test_next_day() -> void:
	now[0] += 86400
	var game := await _enter("Thanh An", true, func(peer: int) -> void:
		server.accounts.add_score(server.login.account_of(peer), "basketball_shootout", 21, 0.5, "{}", now[0] - 7200, "arcade"))
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.return_card.visible), "The next day has its card")
	check(game.return_card.text().begins_with("Lần trước: Ném bóng · 21 điểm\n"), "with the new last game (%s)" % game.return_card.text())
	(game.return_card.get_node("%Accept") as Button).pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.minigames.basketball.is_open()), "Chơi tiếp opens the court's menu")
	var facade := game.level_host.facade()
	check(facade.level_id == QuestObjective.CAMPUS and facade.gate.barrier.is_open(), "on the campus, past the open gate")
	check_eq(game.gameplay.player.global_position, facade.spawn_point(&"court_1").global_position, "with the player at basketball court 1")
	var peer := game.net.api.get_unique_id()
	var node := server.lobby.room(server.room_of(peer)).player_node(peer)
	check(await NetTestSupport.wait_until(self, func() -> bool: return node.net_position.distance_to(NetMovementRules.CAMPUS_ARRIVALS[&"shootout"]) < 1.0),
			"and the server has them there at once (PX-17)")
	game.minigames.basketball.close()
	await _leave(game)


## The gate is open already when the card should count: on the first day (the letter opened it) and in a tab kept
## overnight.
func _test_open_gate() -> void:
	var game := await _enter("Gia Han", false)
	var account := server.login.account_of(game.net.api.get_unique_id())
	var facade := game.level_host.facade()
	var checkins := func() -> int: return server.accounts.drl_count(account, DrlRules.CHECKIN, 0, DailyRules.day_of(now[0]))
	facade.gate.barrier.open()
	await _stand_at_gate(game)
	await ticks(20)
	check_eq(checkins.call(), 0, "Without the card an open gate counts nothing")
	await _leave_gate(game)
	await _give_card(game)
	var shown := record(facade.gate.card_shown)
	await _stand_at_gate(game)
	check(await NetTestSupport.wait_until(self, func() -> bool: return checkins.call() == 1), "The new card at the gate the letter opened: the first day's check-in")
	now[0] += 86400
	await _leave_gate(game)
	await _stand_at_gate(game)
	check(await NetTestSupport.wait_until(self, func() -> bool: return checkins.call() == 2), "The next day in the same tab: that day's check-in")
	await _leave_gate(game)
	await _stand_at_gate(game)
	await ticks(20)
	check(checkins.call() == 2 and shown.is_empty(), "Back again that day: nothing more, and no greeting at each pass")
	await _leave(game)


## Đi nhanh from the place furthest aside at the spawn (SpawnSpread) counts the check-in on the way.
func _test_last_spawn_place() -> void:
	var game := await _enter("Bao Chau", true)
	var peer := game.net.api.get_unique_id()
	var account := server.login.account_of(peer)
	var place := NetServer.SPAWN + SpawnSpread.OFFSETS[6]
	game.gameplay.player.global_position = place
	check(await NetTestSupport.walk_on_server(self, server, peer, place), "A player stands furthest aside at the spawn")
	check(game.travel(&"piano"), "Đi nhanh from there")
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.accounts.drl_count(account, DrlRules.CHECKIN, 0, DailyRules.day_of(now[0])) == 1),
			"swipes the card at the gate: the check-in counts")
	await _leave(game)


## A shell logged in and in the room; `back`: the account has its card and has finished the first quest.
func _enter(display_name: String, back: bool, before_join: Callable = Callable()) -> GameShell:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	check(await NetTestSupport.login_shell(self, game, display_name), "%s logs in" % display_name)
	var peer := game.net.api.get_unique_id()
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.progress.state_of(peer) != null), "with their progress")
	if back:
		await _give_card(game)
	if before_join.is_valid():
		before_join.call(peer)
	game.room_screen.join_requested.emit(display_name, RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return game._in_room and game.gameplay.modes.is_exploring() and game.daily.day > 0), "and walks in the room")
	return game


func _give_card(game: GameShell) -> void:
	var peer := game.net.api.get_unique_id()
	var state := server.progress.state_of(peer)
	state.has_student_card = true
	state.set_flag(&"map_unlocked")
	state.quest_step[QUEST] = 4
	state.quest_status[QUEST] = GameState.QuestStatus.COMPLETED
	server.progress.send_progress(peer)
	await NetTestSupport.wait_until(self, func() -> bool: return game.gameplay.state.has_student_card)


func _leave_gate(game: GameShell) -> void:
	game.gameplay.player.global_position = game.level_host.facade().gate.global_position + Vector2(0, 60)
	await ticks(6)


func _stand_at_gate(game: GameShell) -> void:
	game.gameplay.player.global_position = game.level_host.facade().gate.global_position + Vector2(0, 14)
	await ticks(6)


func _said(game: GameShell, text: String) -> bool:
	return game.toast.current() == text or game.toast._queue.has(text)


func _leave(game: GameShell) -> void:
	var peer := game.net.api.get_unique_id()
	game.net.disconnect_from_server()
	game.queue_free()
	await NetTestSupport.wait_until(self, func() -> bool: return not server.login.is_logged_in(peer))
	await ticks(2)


func _key() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_D
		event.pressed = pressed
		Input.parse_input_event(event)
		await ticks(1)
