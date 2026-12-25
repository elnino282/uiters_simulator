extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/football_fives_online_test.gd
const COURT := &"loc_football_pitch"
const PITCH := Vector2(118, -2268)
const NAMES := ["Minh", "Lan", "Huy", "An"]
var server: NetServer
var shells: Array[GameShell] = []


func run_tests() -> void:
	server = NetTestSupport.start_server(self)
	# The test runs faster than the clock: its presses would run into the limit on requests (_refusals checks it).
	server.match_hub.lobbies._limit = RateLimit.new(100.0, 100.0)
	for name in NAMES:
		var game := await _join(name)
		shells.append(game)
		game.gameplay.player.global_position = PITCH
		check(await NetTestSupport.walk_on_server(self, server, game.net.api.get_unique_id(), PITCH), "At pitch")
	await _queue()
	await _refusals()
	# Leaving the queue frees the seat and invalidates consent to the previous pairing.
	_flow(0).screen.get_node("%Ready").pressed.emit()
	check(await _wait(func() -> bool: return _flow(0).screen.state.ready[0]), "First ready vote")
	_flow(3).screen.get_node("%Back").pressed.emit()
	check(await _wait(func() -> bool: return _flow(0).screen.state.names.size() == 3), "Guest left")
	check_eq(_flow(0).screen.state.ready.count(true), 0, "No carried consent")
	check(_flow(3).screen.get_node("%Fives").is_visible_in_tree(), "Lobby back returns to five-a-side")
	_flow(3).screen.get_node("%Fives").pressed.emit()
	check(await _wait(func() -> bool: return not _flow(3).screen.state.is_empty()), "Fourth seat refilled")
	await _start()
	if _flow(0).screen is FivesScreen:
		await _play()
		await _silence()
		await _reconnect()
		await _finish()
		await _coop(0, &"hard")
		# A reconnect resumes the match while the new campus avatar starts back at spawn.
		var guest := shells[2]
		var wire := guest.net.room.football
		var refusals := record(wire.refused)
		wire.open(COURT, &"coop_easy")
		check(await _wait(func() -> bool: return not refusals.is_empty()), "Co-op checks position after reconnect")
		check_eq(refusals, [[ServerMatches.Refusal.NOT_AT_COURT]], "Outside the pitch")
		guest.gameplay.player.global_position = PITCH
		check(await NetTestSupport.walk_on_server(self, server, guest.net.api.get_unique_id(), PITCH), "Back at the pitch")
		await _coop(2, &"easy")
		await _coop(0, &"normal")
		await _private_pitch()
	for game in shells:
		game.net.disconnect_from_server()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.settings_path))
		game.queue_free()
	server.stop()
	server.queue_free()
	await ticks(3)


func _join(who: String) -> GameShell:
	var game := (load("res://scenes/main/game.tscn") as PackedScene).instantiate() as GameShell
	game.settings_path = "user://test_fives_%s.cfg" % who
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.settings_path))
	TouchSettings.set_mode(LocalSettings.new(game.settings_path), TouchSettings.Mode.ON if who == "Lan" else TouchSettings.Mode.OFF)
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	check(await NetTestSupport.login_shell(self, game, who), "Login " + who)
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await _wait(func() -> bool: return game.chat_panel.visible or game.minigames.football.is_online_match()), "Joined " + who)
	return game


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition, 12.0)


func _flow(i: int) -> FootballWiring:
	return shells[i].minigames.football


func _queue() -> void:
	for i in 4:
		var flow := _flow(i)
		check(flow.open(COURT), "Football at the pitch")
		flow.screen.get_node("%Team").pressed.emit()
		check(flow.screen.get_node("%Fives").is_visible_in_tree(), "2v2 on the team form")
		flow.screen.get_node("%Fives").pressed.emit()
		var lobby := flow.screen as FivesLobby
		check(lobby != null, "Team lobby")
		if lobby == null:
			return
		check(await _wait(func() -> bool: return not lobby.state.is_empty()), "Server accepted seat")
		if lobby.state.is_empty():
			return
		check_eq(int(lobby.state.seat), i, "Seat order")
	check(await _wait(func() -> bool: return _flow(0).screen.state.names.size() == 4), "Host sees all four names")


func _start() -> void:
	var table := server.match_hub.lobbies.match_of(shells[0].net.api.get_unique_id())
	if table == null:
		check(false, "No court table")
		return
	check_eq(table.peers.size(), 4, "One four-seat table")
	check(table.local and not table.ranked and table.pair == null, "Friendly only")
	for i in 3:
		_flow(i).screen.get_node("%Ready").pressed.emit()
	check(await _wait(func() -> bool: return table.ready.count(true) == 3), "Three players ready")
	check_eq(table.round_id, 0, "Cannot start early")
	_flow(3).screen.get_node("%Ready").pressed.emit()
	var started := await _wait(func() -> bool:
		return shells.all(func(game: GameShell) -> bool: return game.minigames.football.screen is FivesScreen))
	check(started, "All four reached the team pitch")
	if not started:
		return
	check_eq(server.match_hub.playing(), 1, "One live game")
	for i in 4:
		var screen := _flow(i).screen as FivesScreen
		check_eq(screen.client.seat, i, "Controls for the right seat")
		check_eq(screen.get_node("Touch").visible, i == 1, "Per-device touch mode")
		check_eq(screen.client.game.controlled[i], [3, 4, 8, 9][i], "Each starts on a different striker")


func _play() -> void:
	var table := server.match_hub.lobbies.match_of(shells[0].net.api.get_unique_id())
	var game := table.fives.game
	check(await _wait(func() -> bool: return game.countdown == 0), "Kickoff")
	var key := InputEventAction.new()
	key.action = &"fives_pass"
	key.pressed = true
	_flow(0).screen._input(key)
	check(await _wait(func() -> bool: return game.owner == 4), "Keyboard pass")
	check(await _wait(func() -> bool:
		return shells.all(func(shell: GameShell) -> bool: return shell.minigames.football.screen.client.game.owner == 4)),
		"All four see the receiving partner")
	var touch := _flow(1).screen.get_node("Touch/Pass") as TouchActionButton
	var event := InputEventScreenTouch.new()
	event.position = touch.get_global_rect().get_center()
	event.pressed = true
	Input.parse_input_event(event)
	await ticks(2)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	check(await _wait(func() -> bool: return game.owner == 3), "Touch return")


## A dead link or a hidden tab (NET-04): the connection stays open but no keys come.
func _silence() -> void:
	var table := server.match_hub.lobbies.match_of(shells[0].net.api.get_unique_id())
	var guest := shells[2]
	guest.process_mode = Node.PROCESS_MODE_DISABLED
	await ticks(ServerMatchHub.SILENT_TICKS - 60)
	check(not table.peers.has(0), "A stall of four seconds costs nobody the seat")
	await ticks(90)
	check(table.peers[2] == 0 and table.peers.count(0) == 1, "After five seconds of silence only that seat is held")
	check(await _wait(func() -> bool: return _flow(0).screen.client.away > 0), "and the others are told")
	var left := table.fives.game.ticks_left
	var others: Array[int] = [table.peers[0], table.peers[1], table.peers[3]]
	await ticks(60)  # its game may have picked the session up already: then the kick-off counts down
	check_eq(table.fives.game.ticks_left, left, "The clock stands still")
	check_eq([table.peers[0], table.peers[1], table.peers[3]], others, "Nobody else is held for it")
	guest.process_mode = Node.PROCESS_MODE_INHERIT
	check(await _wait(func() -> bool: return table.peers[2] != 0 and _flow(2).screen is FivesScreen and table.fives.game.ticks_left < left),
			"The game picks its session up and the match goes on")
	await ticks(310)  # past the guest's look, 5 s after it is back in the room, at whether its match still runs


func _reconnect() -> void:
	var table := server.match_hub.lobbies.match_of(shells[0].net.api.get_unique_id())
	table.fives.game.score[1] = 1
	shells[2].net.disconnect_from_server()
	shells[2].queue_free()
	check(await _wait(func() -> bool: return table.peers[2] == 0 and _flow(0).screen.client.away > 0), "Dropped seat held")
	var left := table.fives.game.ticks_left
	shells[2] = await _join(NAMES[2])
	check(await _wait(func() -> bool: return _flow(2).screen is FivesScreen), "Rejoined the pitch")
	check_eq(_flow(2).screen.client.seat, 2, "Same team seat")
	check_eq(_flow(2).screen.client.game.score, [0, 1], "Score preserved")
	check_eq(table.fives.game.ticks_left, left, "Clock held")
	check(await _wait(func() -> bool: return table.fives.game.ticks_left < left), "Play resumed")


func _finish() -> void:
	var peer := shells[0].net.api.get_unique_id()
	var table := server.match_hub.lobbies.match_of(peer)
	var game := table.fives.game
	var before := server.accounts.match_count()
	game.ticks_left = 1
	game.owner = -1
	game.ball = Vector2(1, 122)
	game.velocity = Vector2(-400, 0)
	check(await _wait(func() -> bool:
		return shells.all(func(shell: GameShell) -> bool: return shell.minigames.football.screen.finished)), "Four results")
	for i in 4:
		var screen := _flow(i).screen as FivesScreen
		check_eq(screen.client.game.score, [0, 2], "Final score")
		check_eq(screen.menu.get_node("Center/Card/Rows/Title").text, "Thua" if i < 2 else "Thắng!", "Correct outcome")
		screen.menu.get_node("%Leave").pressed.emit()
		check(shells[i].gameplay.modes.is_exploring(), "Campus unlocked")
	check_eq(server.accounts.match_count(), before, "No 1v1 history or Elo")
	check(server.match_hub.lobbies.match_of(peer) == null and server.match_hub.playing() == 0, "Released")


func _refusals() -> void:
	var guest := await _join("Vy")
	var peer := guest.net.api.get_unique_id()
	var wire := guest.net.room.football
	var refusals := record(wire.refused)
	wire.open(COURT, FivesRules.MODE)
	check(await _wait(func() -> bool: return refusals.size() == 1), "Away refusal received")
	guest.gameplay.player.global_position = PITCH
	check(await NetTestSupport.walk_on_server(self, server, peer, PITCH), "Fifth person walks over")
	wire.open(COURT, FivesRules.MODE)
	check(await _wait(func() -> bool: return refusals.size() == 2), "Capacity refusal received")
	check_eq(refusals, [[ServerMatches.Refusal.NOT_AT_COURT], [ServerMatches.Refusal.FULL]], "Location before capacity")
	check(server.match_hub.lobbies.match_of(peer) == null, "No fifth seat")
	# One request per account is allowed now, the next ones are dropped without an answer.
	var lobbies := server.match_hub.lobbies
	var table := lobbies.match_of(shells[0].net.api.get_unique_id())
	var usual := lobbies._limit
	lobbies._limit = RateLimit.new(0.0001, 1.0)
	wire.open(COURT, FivesRules.MODE)
	wire.open(COURT, FivesRules.MODE)
	shells[0].net.room.football.set_ready(true)
	shells[0].net.room.football.set_ready(false)
	check(await _wait(func() -> bool: return refusals.size() == 3 and table.ready[0]), "The first of each is answered")
	await ticks(60)
	check(refusals.size() == 3 and table.ready[0], "Too many requests to open or get ready are dropped")
	lobbies._limit = usual
	shells[0].net.room.football.set_ready(false)
	check(await _wait(func() -> bool: return not table.ready[0]), "and taken again later")
	guest.net.disconnect_from_server()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(guest.settings_path))
	guest.queue_free()


func _coop(first: int, level: StringName) -> void:
	var before := server.accounts.match_count()
	for index in 2:
		var flow := _flow(first + index)
		check(flow.open(COURT), "Open co-op football")
		var menu := flow.screen as FootballModeMenu
		menu.get_node("%Team").pressed.emit()
		check(menu.get_node("%Coop").is_visible_in_tree(), "Co-op on the team form")
		# The host sets the difficulty. Both people see it before confirming.
		menu.pick_fives_level(level if index == 0 else &"easy")
		menu.get_node("%Coop").pressed.emit()
		var waiting := flow.screen as FivesLobby
		if waiting == null or not await _wait(func() -> bool: return waiting.state.has("difficulty") or waiting._waiting <= 0):
			check(false, "Missing team lobby at %s" % level)
			return
		if not waiting.state.has("difficulty"):
			check(false, "Rejected %s at %s: %s" % [first + index, level, waiting.get_node("%Status").text])
			return
		check_eq(StringName(waiting.state.difficulty), level, "Host level in team lobby")
		check(waiting.get_node("%Status").text.contains("/2 người"), "Only two people needed")
		check(waiting.get_node("%Seat2").text.contains(MatchEntry.LEVEL_NAMES[level]), "White is CPU")
		waiting.get_node("%Ready").pressed.emit()
		if index == 0:
			check(await _wait(func() -> bool: return waiting.state.ready[0]), "Host may wait ready")
			check_eq(server.match_hub.playing(), 0, "No start with only one player")
			if level == &"hard":
				var visitor := shells[3].net.room.football
				var refused := record(visitor.refused)
				visitor.open(COURT, FivesRules.MODE)
				check(await _wait(func() -> bool: return not refused.is_empty()), "2v2 cannot take a co-op seat")
				check_eq(refused, [[ServerMatches.Refusal.BUSY]], "Different formats never mix")
				check_eq(waiting.state.names.size(), 1, "Host still has an open seat for a teammate")
	var started := await _wait(func() -> bool:
		return _flow(first).screen is FivesScreen and _flow(first + 1).screen is FivesScreen)
	check(started, "Both players started %s" % level)
	if not started:
		return
	var table := server.match_hub.lobbies.match_of(shells[first].net.api.get_unique_id())
	var game := table.fives.game
	check_eq(game.humans, 2, "Only two network seats")
	if level == &"hard":
		var extra := shells[3].net.room.football
		var refused := record(extra.refused)
		extra.open(COURT, &"coop_hard")
		check(await _wait(func() -> bool: return not refused.is_empty()), "No third human")
		check_eq(refused, [[ServerMatches.Refusal.FULL]], "White belongs to the computer")
	check_eq(game.difficulty, level, "Server uses selected difficulty")
	for i in 2:
		var client := (_flow(first + i).screen as FivesScreen).client
		check_eq(client.seat, i, "Both people play on red")
		check_eq(client.game.difficulty, level, "Level survives start")
	game.countdown = 0
	check(await _wait(func() -> bool: return game.owner >= 5), "CPU takes the ball")
	game.score[0] = 3
	game.ticks_left = 1
	check(await _wait(func() -> bool:
		return _flow(first).screen.finished and _flow(first + 1).screen.finished), "Both results")
	for i in 2:
		var screen := _flow(first + i).screen as FivesScreen
		check_eq(screen.menu.get_node("Center/Card/Rows/Title").text, "Thắng!", "Same outcome")
		screen.menu.get_node("%Leave").pressed.emit()
	check_eq(server.accounts.match_count(), before, "Co-op is unranked")
	check_eq(server.match_hub.playing(), 0, "Team court released")


func _private_pitch() -> void:
	var code := ""
	var host := _flow(0).lobbies
	for i in 4:
		var flow := _flow(i)
		if i == 1:
			shells[i].net.create_room(NAMES[i], false)
			check(await _wait(func() -> bool: return RoomRules.is_private_code(shells[i].net.room_code)), "Guest in another campus room")
			var member := shells[i].net.api.get_unique_id()
			check(await _wait(func() -> bool: return server.lobby.room(shells[i].net.room_code).player_node(member) != null), "Guest spawned")
			check(not server._unplaced.has(member), "No new first placement on switch")
			check(server.lobby.room(shells[i].net.room_code).player_node(member).net_position.distance_to(PITCH) < 8, "Still at pitch")
		var campus := shells[i].net.room_code
		check(flow.open(COURT, FootballModeMenu.Page.TEAM), "Team form")
		flow.screen.get_node("%Invite").pressed.emit()
		var panel := flow.lobbies.screen
		check(panel != null and panel.team, "Same private match UI")
		if panel == null:
			return
		if i == 0:
			panel._open(NetMatchLobby.Action.CREATE)
		else:
			panel._join(WebShare.link("https://game.example/", WebShare.MATCH, code) if i == 1 else code.to_lower())
		if not await _wait(func() -> bool: return not panel.state.is_empty()):
			check(false, "No private seat " + panel._note.text)
			return
		if i == 0:
			code = panel.state.code
			check(RoomRules.is_private_code(code), "Private code")
			panel._ask(NetMatchLobby.Action.ROTATE)
			check(await _wait(func() -> bool: return panel.state.code != code), "Code rotation")
			code = panel.state.code
			panel.wait_game_requested.emit()
			check(flow.screen is FivesScreen, "Solo five-a-side while waiting")
		check_eq(shells[i].net.room_code, campus, "Stays in the same campus room")
		if i > 0:
			check_eq(panel.state.seat, i, "Team seat")
			check_eq(panel.state.ready.size(), 4, "Four seats")
	check(await _wait(func() -> bool: return host.screen != null and host.screen.state.names.size() == 4), "Return from solo")
	if host.screen == null:
		return
	var guest := _flow(3).lobbies
	guest.screen.back_requested.emit()
	check(await _wait(func() -> bool: return host.screen.state.names.size() == 3), "Vacant fourth seat")
	check(_flow(3).screen.get_node("%Invite").is_visible_in_tree(), "Return to Sân 5")
	# A browser link is consumed by the shell after login in exploration mode.
	_flow(3).close()
	guest.join_from_menu("", code)
	check(await _wait(func() -> bool: return host.screen.state.names.size() == 4), "Link rejoins the last seat")
	guest.request(NetMatchLobby.Action.READY, "", 0)
	check(await _wait(func() -> bool: return not host.screen.state.ready[3]), "Guest needs time")
	host.request(NetMatchLobby.Action.START)
	await ticks(6)
	check_eq(server.match_hub.playing(), 0, "All four required")
	guest.request(NetMatchLobby.Action.READY, "", 1)
	check(await _wait(func() -> bool: return host.screen.state.ready[3]), "Guest ready")
	host.request(NetMatchLobby.Action.START)
	check(await _wait(func() -> bool: return shells.all(func(g: GameShell) -> bool: return g.minigames.football.screen is FivesScreen)), "Cross-room 2v2")
	if _flow(0).screen is FivesScreen:
		_flow(0).close()
		check(await _wait(func() -> bool: return _flow(1).screen.finished), "End private match")
