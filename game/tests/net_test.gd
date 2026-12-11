extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/net_test.gd
## G1 network spike (PD-047): NetConfig, NetMovementRules, RemotePlayer interpolation, then a real WebSocket server
## and two clients in this one process, each on its own MultiplayerAPI branch (SceneTree.set_multiplayer): spawn,
## position sync, the server's speed limit and a disconnect; the connection timeouts and the positions and levels the
## server does not take (NET-14, NET-16).

const SERVER_SCENE := "res://scenes/net/server_main.tscn"
## Network waits are in real time: --fixed-fps runs frames faster than the clock.
const TIMEOUT := 5.0


func run_tests() -> void:
	_test_config()
	_test_rules()
	await _test_interpolation()
	await _test_main_wiring()
	await _test_network()


func _test_config() -> void:
	var setting := NetConfig.DEFAULT_URL
	check_eq(NetConfig.pick_url(PackedStringArray(), "", setting), setting, "No argument, no query: the project setting")
	check_eq(NetConfig.pick_url(PackedStringArray(["--server", "ws://a:1"]), "wss://q", setting), "ws://a:1", "--server <url> wins")
	check_eq(NetConfig.pick_url(PackedStringArray(["--server=ws://b:2"]), "", setting), "ws://b:2", "--server=<url> works")
	check_eq(NetConfig.pick_url(PackedStringArray(), " wss://x.trycloudflare.com ", setting), "wss://x.trycloudflare.com", "The page query comes next")
	check_eq(NetConfig.pick_url(PackedStringArray(["--server"]), "", setting), setting, "A --server without a value is ignored")
	check_eq(NetConfig.pick_port(PackedStringArray(["--port", "9100"])), 9100, "--port <n>")
	check_eq(NetConfig.pick_port(PackedStringArray(["--port=9101"])), 9101, "--port=<n>")
	check(NetConfig.class_demo(PackedStringArray(["--class-demo"])) and not NetConfig.class_demo(PackedStringArray()), "--class-demo")
	check_eq(NetConfig.pick_port(PackedStringArray(["--port", "70000"])), NetConfig.DEFAULT_PORT, "An out-of-range port falls back")
	check_eq(NetConfig.pick_port(PackedStringArray()), 9080, "The default port is 9080")
	check_eq(str(ProjectSettings.get_setting(NetConfig.SETTING)), "ws://127.0.0.1:9080", "The dev server URL is a project setting")
	# G11: the "Web Hosted" export (feature `hosted`) reaches the server behind its own page.
	check_eq(NetConfig.resolve_same_origin("ws://a:1", "https:", "game.example"), "ws://a:1", "A real URL is kept")
	check_eq(NetConfig.resolve_same_origin(NetConfig.SAME_ORIGIN, "https:", "game.example"), "wss://game.example/ws", "same-origin on https is wss")
	check_eq(NetConfig.resolve_same_origin(NetConfig.SAME_ORIGIN, "http:", "localhost:8060"), "ws://localhost:8060/ws", "same-origin on http keeps the port")
	check_eq(NetConfig.resolve_same_origin(NetConfig.SAME_ORIGIN, "", ""), NetConfig.DEFAULT_URL, "same-origin without a page falls back")
	check_eq(NetConfig.pick_url(PackedStringArray(), "ws://127.0.0.1:9081", NetConfig.SAME_ORIGIN), NetConfig.SAME_ORIGIN, "same-origin ignores the page query")
	check_eq(NetConfig.pick_url(PackedStringArray(), "ws://127.0.0.1:9081", NetConfig.DEFAULT_URL), "ws://127.0.0.1:9081", "Another setting still takes the page query")
	check_eq(NetConfig.pick_url(PackedStringArray(["--server", "ws://a:1"]), "ws://127.0.0.1:9081", NetConfig.SAME_ORIGIN), "ws://a:1", "--server still beats same-origin")
	check_eq(str(ProjectSettings.get_setting(NetConfig.SETTING + ".hosted")), NetConfig.SAME_ORIGIN, "The hosted export asks for same-origin")
	check_eq(NetConfig.setting_url(), "ws://127.0.0.1:9080", "Without the hosted feature the dev URL stays")


func _test_rules() -> void:
	var from := Vector2(10, 10)
	check_eq(NetMovementRules.accept(from, from + Vector2(3, 0), 0.0), from + Vector2(3, 0), "A step within the slack is accepted")
	check_eq(NetMovementRules.accept(from, from + Vector2(0, 8), 0.05), from + Vector2(0, 8), "A walking step is accepted")
	var cut := NetMovementRules.accept(from, from + Vector2(500, 0), 0.05)
	check(is_equal_approx(cut.x - from.x, 120.0 * 0.05 * 1.5 + 4.0) and is_equal_approx(cut.y, from.y), "A teleport is cut along its direction (%s)" % cut)
	var idle := NetMovementRules.accept(from, from + Vector2(500, 0), 10.0)
	check(idle.distance_to(from) <= 120.0 * 0.25 * 1.5 + 4.0 + 0.01, "A long silence does not allow a long jump (%s)" % idle)
	# NET-16: what the server never takes, and where a campus position and a check-in must be.
	for bad: Vector2 in [Vector2(NAN, 0), Vector2(0, NAN), Vector2(INF, 0), Vector2(0, -INF)]:
		check(not NetMovementRules.is_valid(bad), "%s is not a position" % bad)
	check(NetMovementRules.is_valid(Vector2(1e9, -1e9)), "A huge but finite position is one (it is clamped)")
	var area := NetMovementRules.CAMPUS_AREA
	check_eq(NetMovementRules.clamp_to_campus(Vector2(1e9, 1e9)), area.end, "A position far outside is kept in the campus frame")
	check_eq(NetMovementRules.clamp_to_campus(Vector2(-1e9, 0)), Vector2(area.position.x, 0), "on the side it left by")
	check_eq(NetMovementRules.clamp_to_campus(NetServer.SPAWN), NetServer.SPAWN, "A campus position is kept as it is")
	check(NetMovementRules.is_at_gate(NetServer.SPAWN) and NetMovementRules.is_at_gate(NetMovementRules.GATE), "The spawn point is at the gate")
	check(not NetMovementRules.is_at_gate(NetMovementRules.GATE + Vector2(0, -NetMovementRules.GATE_REACH - 1.0)), "A step past its reach is not")


func _test_interpolation() -> void:
	var node := (load("res://scenes/net/remote_player.tscn") as PackedScene).instantiate() as RemotePlayer
	check_eq(node.sample(1.0), Vector2.ZERO, "No snapshot: the replicated position")
	node.push_snapshot(1.0, Vector2(0, 0))
	node.push_snapshot(1.05, Vector2(10, 0))
	node.push_snapshot(1.10, Vector2(10, 20))
	check_eq(node.sample(0.5), Vector2(0, 0), "Before the first snapshot: the first")
	check(node.sample(1.025).is_equal_approx(Vector2(5, 0)), "Halfway between two snapshots")
	check(node.sample(1.075).is_equal_approx(Vector2(10, 10)), "Halfway between the next two")
	check_eq(node.sample(2.0), Vector2(10, 20), "After the last snapshot: the last")
	for i in RemotePlayer.MAX_SNAPSHOTS + 5:
		node.push_snapshot(2.0 + i, Vector2(i, 0))
	check_eq(node.sample(0.0), Vector2(5, 0), "Old snapshots are dropped")
	check(is_equal_approx(RemotePlayer.INTERP_DELAY, 0.1), "Clients draw about 100 ms behind")
	node.free()


## game.tscn: the NetClient in the shell gets the campus player and room from the level facade (PD-018), and stays
## offline without a URL (tests, the shell run directly).
func _test_main_wiring() -> void:
	var game := (load("res://scenes/main/game.tscn") as PackedScene).instantiate()
	var net := game.get_node("Net") as NetClient
	check(net.server_url.is_empty(), "game.tscn has no server URL of its own")
	root.add_child(game)
	await ticks(2)
	var main := game.get_node("LevelHost/Main")
	check(net.player == main.get_node("World/Player") and net.lobby == main.get_node("World/NetLobby"), "Net is bound to the level's player and lobby")
	check(net.lobby.y_sort_enabled and (load(NetTestSupport.LOBBY_SCENE) as PackedScene) != null, "Other players Y-sort with the campus")
	check(net.api == null and not net.is_online(), "Without a URL the game stays offline")
	game.free()


func _test_network() -> void:
	var port := 20000 + randi() % 20000
	var server := (load(SERVER_SCENE) as PackedScene).instantiate() as NetServer
	server.name = "Server"
	server.start_on_ready = false
	server.port = port
	server.dev_login = true
	root.add_child(server)
	var joined := record(server.peer_joined)
	var left := record(server.peer_left)
	check_eq(server.start(), OK, "The server listens on port %d" % port)
	var a: Dictionary = _client("ClientA")
	var b: Dictionary = _client("ClientB")
	var url := "ws://127.0.0.1:%d" % port
	check(a.net.connect_to(url) == OK and b.net.connect_to(url) == OK, "Both clients start connecting")
	check(await _wait(func() -> bool: return a.net.is_online() and b.net.is_online()), "Both clients connect")
	# NET-14: a slow network gets 10 s for the WebSocket handshake and the protocol hello; the server keeps Godot's.
	var a_ws := a.net.api.multiplayer_peer as WebSocketMultiplayerPeer
	check(a_ws.handshake_timeout >= 10.0 and a.net.api.auth_timeout >= 10.0,
			"The client waits %.0f s for the handshake and %.0f s for the hello" % [a_ws.handshake_timeout, a.net.api.auth_timeout])
	check(is_equal_approx(server.api.auth_timeout, SceneMultiplayer.new().auth_timeout), "The server keeps the default hello time")
	var id_a: int = a.net.api.get_unique_id()
	var id_b: int = b.net.api.get_unique_id()
	check(await _wait(func() -> bool: return joined.size() == 2), "The server sees two peers")
	var server_ws := server.api.multiplayer_peer as WebSocketMultiplayerPeer
	check_eq(server_ws.get_peer(id_a).heartbeat_interval, NetServer.HEARTBEAT_INTERVAL, "The server pings each client (G11)")
	check(await NetTestSupport.login(self, a, "Lan") and await NetTestSupport.login(self, b, "Minh"), "Both clients log in (G3)")
	a.net.join("Lan", RoomRules.PUBLIC_CODE)
	b.net.join("Minh", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return a.net.room != null and b.net.room != null), "Both join the shared room")
	var server_room := server.lobby.room(RoomRules.PUBLIC_CODE)

	# Spawn: the server and both clients have a node per player, named by peer id.
	var spawned := func() -> bool:
		return server_room.players.get_child_count() == 2 and a.net.room.players.get_child_count() == 2 \
			and b.net.room.players.get_child_count() == 2
	check(await _wait(spawned), "Every side has two RemotePlayers")
	var a_seen_by_b: RemotePlayer = b.net.room.player_node(id_a)
	var b_seen_by_a: RemotePlayer = a.net.room.player_node(id_b)
	check(a_seen_by_b != null and b_seen_by_a != null, "Nodes are named by peer id")
	if a_seen_by_b == null or b_seen_by_a == null:
		_cleanup(server, [a, b])
		return
	check(a_seen_by_b.peer_id == id_a and a_seen_by_b.visible, "B sees A")
	check(not a.net.room.player_node(id_a).visible, "A's own node is hidden (the local Player draws A)")
	check_eq(a_seen_by_b.net_position, NetServer.SPAWN, "A spawns at the campus spawn point")

	# Sync: A walks 1 px per frame; B gets the server's position, then draws it after the interpolation delay.
	for i in 60:
		a.player.position += Vector2(1, 0)
		await ticks(1)
	var target := NetServer.SPAWN + Vector2(60, 0)
	check(await _wait(func() -> bool: return a_seen_by_b.net_position.distance_to(target) < 0.5), "B receives A's position (%s)" % a_seen_by_b.net_position)
	check(await _wait(func() -> bool: return a_seen_by_b.position.distance_to(target) < 0.5), "B draws A there after interpolating (%s)" % a_seen_by_b.position)
	check(b_seen_by_a.net_position.distance_to(NetServer.SPAWN) < 0.5, "B, standing still, stays at the spawn for A")

	# Speed limit: a teleport is cut by the server, and B never sees it.
	var on_server := server_room.player_node(id_a)
	var before := on_server.net_position
	a.player.position = before + Vector2(0, -2000)
	await _wait(func() -> bool: return not on_server.net_position.is_equal_approx(before))
	var jump := on_server.net_position.distance_to(before)
	check(jump > 0.0 and jump <= 120.0 * NetMovementRules.MAX_ELAPSED * NetMovementRules.TOLERANCE + NetMovementRules.SLACK + 0.01,
		"The server cuts a teleport to a walking step (%.1f px)" % jump)
	check(a_seen_by_b.net_position.distance_to(before) < 100.0, "B never sees the teleport")

	# Disconnect: A leaves; the server and B drop A's node.
	a.net.disconnect_from_server()
	check(await _wait(func() -> bool: return left.size() == 1), "The server sees A leave")
	check_eq(left[0] if not left.is_empty() else [], [id_a], "with A's id")
	check(await _wait(func() -> bool: return b.net.room.player_node(id_a) == null and server_room.player_node(id_a) == null),
		"A's node is gone on the server and on B")
	check(b.net.room.player_node(id_b) != null and b.net.is_online(), "B stays connected")

	# A player who joins away from the gate (a lost connection picked up) is placed by its first report, once.
	var c: Dictionary = _client("ClientC")
	var standing := NetServer.SPAWN + Vector2(300, -400)
	c.player.position = standing
	check(c.net.connect_to(url) == OK and await _wait(func() -> bool: return c.net.is_online()), "A third client connects")
	var id_c: int = c.net.api.get_unique_id()
	check(await NetTestSupport.login(self, c, "Chi"), "and logs in")
	c.net.join("Chi", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return server_room.player_node(id_c) != null), "and joins")
	var c_on_server := server_room.player_node(id_c)
	check(await _wait(func() -> bool: return c_on_server.net_position.is_equal_approx(standing)),
			"The server puts it where it stands, not at the gate (%s)" % c_on_server.net_position)
	c.player.position = standing + Vector2(0, 2000)
	await _wait(func() -> bool: return not c_on_server.net_position.is_equal_approx(standing))
	check(c_on_server.net_position.distance_to(standing) < 100.0, "Its next teleport is cut like any other")

	# NET-16: reports that are not numbers are ignored, even the first one that places a player, and a first report
	# far off the map is kept in the campus frame; an unknown level is not taken as sent.
	var d: Dictionary = _client("ClientD")
	d.player.position = Vector2(NAN, INF)
	check(d.net.connect_to(url) == OK and await _wait(func() -> bool: return d.net.is_online()), "A fourth client connects")
	var id_d: int = d.net.api.get_unique_id()
	check(await NetTestSupport.login(self, d, "Dung"), "and logs in")
	d.net.join("Dung", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return server_room.player_node(id_d) != null), "and joins")
	var d_on_server := server_room.player_node(id_d)
	await ticks(20)
	check(d_on_server.net_position == NetServer.SPAWN and server._unplaced.has(id_d),
			"Reports that are not numbers are ignored: it waits at the spawn point (%s)" % d_on_server.net_position)
	d.player.position = Vector2(1e9, 1e9)
	var corner := NetMovementRules.CAMPUS_AREA.end
	check(await _wait(func() -> bool: return d_on_server.net_position.is_equal_approx(corner)),
			"A first report of (1e9, 1e9) puts it at the campus corner (%s)" % d_on_server.net_position)
	d.net.room.send_level(&"level_made_up")
	check(await _wait(func() -> bool: return d_on_server.level_id == NetClient.PRIVATE_LEVEL), "An unknown level counts as a private interior")
	d.net.room.send_level(&"")
	check(await _wait(func() -> bool: return d_on_server.level_id == &"" and d_on_server.net_position.is_equal_approx(corner)),
			"and coming back puts it where it left the campus")
	_cleanup(server, [a, b, c, d])


func _client(branch: String) -> Dictionary:
	return NetTestSupport.make_client(self, branch)


## Waits up to TIMEOUT real seconds for `condition`.
func _wait(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + int(TIMEOUT * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > deadline:
			return false
		await process_frame
	return true


func _cleanup(server: NetServer, clients: Array) -> void:
	for client: Dictionary in clients:
		(client.net as NetClient).disconnect_from_server()
		(client.holder as Node).free()
	server.stop()
	server.free()
