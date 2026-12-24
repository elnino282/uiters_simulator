extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/football_fives_online_test.gd
const COURT := &"loc_football_pitch"
const PITCH := Vector2(118, -2268)
const NAMES := ["Minh", "Lan", "Huy", "An"]
var server: NetServer
var shells: Array[GameShell] = []


func run_tests() -> void:
	server = NetTestSupport.start_server(self)
	for name in NAMES:
		var game := await _join(name)
		shells.append(game)
		game.gameplay.player.global_position = PITCH
		check(await NetTestSupport.walk_on_server(self, server, game.net.api.get_unique_id(), PITCH), "At pitch")
	await _queue()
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
