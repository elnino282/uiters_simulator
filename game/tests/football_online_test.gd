extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/football_online_test.gd
## Two actual game shells on the same pitch over loopback. Only the server sets the end-of-match fixture.
const COURT := &"loc_football_pitch"
const PITCH := Vector2(118, -2268)
const SETTINGS := "user://test_football_online_%s.cfg"
var server: NetServer
var host: GameShell
var guest: GameShell


func run_tests() -> void:
	server = NetTestSupport.start_server(self)
	host = await _join("Nam", false)
	guest = await _join("Lan", true)
	await _play()
	for game: GameShell in [host, guest]:
		game.net.disconnect_from_server()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.settings_path))
		game.queue_free()
	server.stop()
	server.queue_free()
	await ticks(3)


func _join(who: String, touch: bool) -> GameShell:
	var game := (load("res://scenes/main/game.tscn") as PackedScene).instantiate() as GameShell
	game.settings_path = SETTINGS % who
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.settings_path))
	TouchSettings.set_mode(LocalSettings.new(game.settings_path), TouchSettings.Mode.ON if touch else TouchSettings.Mode.OFF)
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	check(await NetTestSupport.login_shell(self, game, who), "Login " + who)
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await _wait(func() -> bool: return game.chat_panel.visible or game.minigames.football.is_online_match()), "Enter UIT " + who)
	return game


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition, 10.0)


func _play() -> void:
	var a := host.minigames.football
	var b := guest.minigames.football
	var lobbies := server.match_hub.lobbies
	var peer := host.net.api.get_unique_id()
	var count := server.accounts.match_count()
	for game: GameShell in [host, guest]:
		game.gameplay.player.global_position = PITCH
		check(await NetTestSupport.walk_on_server(self, server, game.net.api.get_unique_id(), PITCH), "At the pitch")
		var flow := game.minigames.football
		check(flow.open(COURT), "Enter football")
		flow.screen.get_node("%Duel").pressed.emit()
		var local := flow.screen.get_node("%Friend1v1") as Button
		check(local.is_visible_in_tree() and not local.disabled, "Đấu tại chỗ is available")
		local.pressed.emit()
		var lobby := game.minigames.lobbies.screen
		check(await _wait(func() -> bool: return not lobby.state.is_empty()), "Local seat")
		check(lobby.state.local and not lobby.state.rated, "Friendly at the pitch")
		var view := lobby._local_lobby
		check(view != null and not lobby._center.visible, "The friendly lobby uses the shared two-seat layout")
		if view == null:
			return
		check(view.get_node("CourtBack") is FootballPitchView and view.get_node("CourtBack").standalone,
				"The lobby uses the football pitch backdrop")
		check(view.get_node("%Rules").text.contains("60 giây") and not view.get_node("%Switch").visible,
				"The lobby shows football rules and uses the server's assigned sides")
		if game == host:
			await _test_waiting(view, lobbies.match_of(peer))
			view = game.minigames.lobbies.screen._local_lobby
		else:
			await ticks(2)
			check(view.get_node("%Ready").size.y >= 44, "The touch guest has a full-size ready button")
			check(view.get_node("%Start").disabled, "Only the host can start")
		(view.get_node("%Ready") as Button).button_pressed = true
	var table := lobbies.match_of(peer)
	check(await _wait(func() -> bool: return table.ready == [true, true]), "Both ready")
	var start := host.minigames.lobbies.screen._local_lobby.get_node("%Start") as Button
	check(await _wait(func() -> bool: return not start.disabled), "The host can start when both seats are ready")
	start.pressed.emit()
	check(await _wait(func() -> bool: return a.is_online_match() and b.is_online_match()), "Two live games")
	var left := a.screen as FootballVersusScreen
	var right := b.screen as FootballVersusScreen
	check(left.my_seat == 0 and right.my_seat == 1 and left.ai == null and right.ai == null, "Two people, no AI")
	check(left.opponent == "Lan" and right.opponent == "Nam", "Other player's name on each device")
	check(right.get_node("%TouchHud").visible and not left.get_node("%TouchHud").visible, "One touch and one keyboard")
	var match_server := table.pair.simulation as FootballServerMatch
	check(await _wait(func() -> bool: return right.sim.phase == FootballMatch.Phase.LIVE), "Kickoff")
	var chip := left.hud.get_node("%OnlineChip") as Label
	check(await _wait(func() -> bool: return left.client.delay_ms() >= 0), "The delay is measured")
	await ticks(1)
	check(chip.visible and chip.text == VersusHud.DELAY_FORMAT % left.client.delay_ms(), "The chip says the delay (%s)" % chip.text)
	left.pause()
	check((left._pause.get_node("%OnlineNote") as Control).visible, "Pause explains play continues")
	var remaining := match_server.sim.ticks_left
	var button := right.get_node("%TouchHud").get_node("%SuperBtn") as TouchActionButton
	_touch(button, true)
	await ticks(3)
	_touch(button, false)
	check(await _wait(func() -> bool: return not match_server.sim.players[1].super_available), "Touch super reaches server")
	check(await _wait(func() -> bool: return not button.accent and not left.sim.players[1].super_available),
			"Both see the guest use its super")
	check(match_server.sim.players[0].super_available and match_server.sim.ticks_left < remaining, "Host still has its super and clock ran")
	left.resume()
	var key := InputEventAction.new()
	key.action = &"hf_p1_jump"
	key.pressed = true
	left._input(key)
	check(await _wait(func() -> bool: return match_server.sim.players[0].feet.y < FootballMatch.FLOOR), "Keyboard host jumps")
	# Stage a last-tick goal for the right side. The server decides who crossed the goal line.
	var sim := match_server.sim
	sim.ticks_left = 1
	sim.ball = Vector2(FootballMatch.LINE - FootballMatch.BALL + 1, 254)
	sim.velocity = Vector2(-500, 0)
	check(await _wait(func() -> bool: return a.screen is VersusResult and b.screen is VersusResult), "Both results")
	check_eq((a.screen.get_node("%Heading") as Label).text, VersusResult.LOST, "Left player lost")
	check_eq((b.screen.get_node("%Heading") as Label).text, VersusResult.WON, "Guest won")
	check_eq((b.screen.get_node("%PointsValue") as Label).text, "1", "The guest's own statistics come first")
	check_eq(server.accounts.match_count(), count + 1, "One shared match written")
	for flow: FootballWiring in [a, b]:
		await ticks(2)
		check((flow.screen.get_node("Center/Card") as Control).size.y <= 360, "Result within screen")
		(flow.screen.get_node("%Rematch") as Button).pressed.emit()
	check(await _wait(func() -> bool: return a.is_online_match() and b.is_online_match()), "Two votes bring back both players")
	check((b.screen as FootballVersusScreen).sim.players[1].super_available, "Rematch restores the super")
	# A game that stops running, as in a hidden tab, or a dead link: the connection stays open but no keys come.
	var live := table.pair.simulation as FootballServerMatch
	check(await _wait(func() -> bool: return live.sim.phase == FootballMatch.Phase.LIVE), "The rematch runs")
	guest.process_mode = Node.PROCESS_MODE_DISABLED
	await ticks(ServerMatchHub.SILENT_TICKS - 60)
	check(table.peers[1] != 0, "A stall of four seconds costs nobody the seat")
	guest.process_mode = Node.PROCESS_MODE_INHERIT
	await ticks(60)
	guest.process_mode = Node.PROCESS_MODE_DISABLED
	await ticks(ServerMatchHub.SILENT_TICKS + 30)
	check(table.peers[1] == 0 and a._client.away_left > 0, "After five seconds of silence the seat is held and the host is told")
	remaining = live.sim.ticks_left
	var score := live.sim.score.duplicate()
	await ticks(60)
	check_eq(live.sim.ticks_left, remaining, "The clock stands still")
	guest.process_mode = Node.PROCESS_MODE_INHERIT
	check(await _wait(func() -> bool: return table.peers[1] != 0 and b.is_online_match() and live.sim.ticks_left < remaining), "The guest's game picks the session up and the match goes on")
	check(live.sim.score == score and not live.finished, "with its score")
	await ticks(310)  # past the guest's look, 5 s after it is back in the room, at whether its match still runs
	# A transport drop does not count as leaving. Re-enter from a fresh game shell as the same account.
	guest.net.disconnect_from_server()
	guest.queue_free()
	check(await _wait(func() -> bool: return table.peers[1] == 0 and a._client.away_left > 0), "Guest seat held")
	await ticks(2)
	var hud := (a.screen as FootballVersusScreen).hud
	check(hud.countdown().is_empty() and hud.banner().begins_with("Chờ đối thủ"), "Reconnection notice takes priority over kickoff")
	remaining = a._client.sim.ticks_left
	guest = await _join("Lan", true)
	var back := guest.minigames.football
	check(await _wait(func() -> bool: return back.is_online_match() and a._client.resume_left > 0), "Resume countdown on rejoin")
	check_eq(back._client.seat, 1, "Guest gets the same side")
	check_eq(back._client.sim.ticks_left, remaining, "No time lost during reconnection")
	check(await _wait(func() -> bool: return back._client.sim.ticks_left < remaining), "Clock resumes")
	check_eq(guest.gameplay.player.global_position, guest._spawn, "The stopped campus stays still under a resumed match")
	back.close()
	check(await _wait(func() -> bool: return a.screen is VersusResult), "Host gets a result on leave")
	check((a.screen.get_node("%Rematch") as Button).disabled, "No vote after forfeit")
	a.close()
	check(host.gameplay.modes.is_exploring() and guest.gameplay.modes.is_exploring(), "Both released to campus")
	check(lobbies.match_of(peer) == null, "Pitch released")


func _test_waiting(view: VersusLobby, table: ServerMatchLobbies.Table) -> void:
	var start := view.get_node("%Start") as Button
	var warmup := view.get_node("%Warmup") as Button
	check(start.disabled and start.text.ends_with("0/1 sẵn sàng"), "An empty second seat cannot start")
	check(view.get_node("%LocalExpiry").text.begins_with("Còn "), "The waiting room displays its time limit")
	check(warmup.is_visible_in_tree(), "The host can play the computer while waiting")
	warmup.pressed.emit()
	var flow := host.minigames.football
	check(await _wait(func() -> bool: return flow.screen is FootballVersusScreen), "Warmup opens a computer game")
	check(server.match_hub.lobbies.match_of(host.net.api.get_unique_id()) == table, "Warmup keeps the friendly seat")
	flow.close()
	var wiring := host.minigames.lobbies
	check(await _wait(func() -> bool: return wiring.screen != null and wiring.screen._local_lobby != null),
			"Leaving warmup restores the waiting room")
	(wiring.screen._local_lobby.get_node("%Back") as Button).pressed.emit()
	var left_lobby := func() -> bool:
		return flow.screen is VersusModeMenu and server.match_hub.lobbies.match_of(host.net.api.get_unique_id()) == null
	check(await _wait(left_lobby), "Back leaves the lobby and frees the pitch")
	check(flow.screen.get_node("%Friend1v1").is_visible_in_tree(), "Return directly to the head football form")
	(flow.screen.get_node("%Friend1v1") as Button).pressed.emit()
	check(await _wait(func() -> bool: return wiring.screen != null and wiring.screen._local_lobby != null),
			"The host can open the friendly lobby again")


func _touch(button: TouchActionButton, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = button.get_global_rect().get_center()
	event.pressed = down
	Input.parse_input_event(event)
