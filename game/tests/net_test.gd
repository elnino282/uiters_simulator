extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/net_test.gd
## G1 network spike (PD-047): NetConfig, NetMovementRules, RemotePlayer interpolation, then a real WebSocket server
## and two clients in this one process, each on its own MultiplayerAPI branch (SceneTree.set_multiplayer): spawn,
## position sync, the server's speed limit and a disconnect. Then a deploy's notice (OPS-03, ServerMaintenance).

const SERVER_SCENE := "res://scenes/net/server_main.tscn"
## Network waits are in real time: --fixed-fps runs frames faster than the clock.
const TIMEOUT := 5.0


func run_tests() -> void:
	_test_config()
	_test_rules()
	await _test_interpolation()
	await _test_main_wiring()
	await _test_network()
	_test_maintenance_rules()
	await _test_maintenance()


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
	_cleanup(server, [a, b, c])


## The notice file and the line the players read (OPS-03).
func _test_maintenance_rules() -> void:
	check(ServerMaintenance.parse("", 100).is_empty() and ServerMaintenance.parse("{", 100).is_empty()
			and ServerMaintenance.parse("{\"text\": \"x\"}", 100).is_empty(), "No file, a bad file or no time: no notice")
	check(ServerMaintenance.parse("{\"at\": 100}", 100).is_empty(), "A notice for before the server started is the last deploy's")
	check_eq(ServerMaintenance.parse("{\"at\": 160, \"text\": \" Tải lại trang. \"}", 100), {"at": 160, "text": "Tải lại trang."},
			"A notice: its time and its line")
	var notice := ServerMaintenance.new("", 100)
	notice.at = 165
	check_eq(notice.message(102), "Máy chủ cập nhật sau 60 giây.", "The seconds left, in whole steps of the check")
	notice.text = "Tải lại trang."
	check_eq(notice.message(166), "Máy chủ sắp cập nhật. Tải lại trang.", "Past the time: soon, then the notice's line")
	check(notice.to_tell([1, 2] as Array[int]) == [1, 2] and notice.to_tell([1, 2, 3] as Array[int]) == [3],
			"Each player is told once")


## A real server and two players: the deploy's notice file is read, both are told, a pool match cannot start and a
## lesson's countdown waits; without the file both start. status.json counts them all.
func _test_maintenance() -> void:
	var dir := "user://maintenance_test"
	DirAccess.make_dir_recursive_absolute(dir)
	var notice_path := dir.path_join(ServerMaintenance.NOTICE_FILE)
	DirAccess.remove_absolute(notice_path)
	var server := (load(SERVER_SCENE) as PackedScene).instantiate() as NetServer
	server.name = "MaintenanceServer"
	server.start_on_ready = false
	server.port = 20000 + randi() % 20000
	server.dev_login = true
	server.maintenance_dir = dir
	root.add_child(server)
	check_eq(server.start(), OK, "A server with a notice folder starts")
	check_eq(_status(dir), {"online": 0, "matches": 0, "lessons": 0}, "and writes its status at once")
	var a: Dictionary = _client("MaintA")
	var b: Dictionary = _client("MaintB")
	var url := "ws://127.0.0.1:%d" % server.port
	check(a.net.connect_to(url) == OK and b.net.connect_to(url) == OK, "Two players connect")
	check(await _wait(func() -> bool: return a.net.is_online() and b.net.is_online()), "and are online")
	check(await NetTestSupport.login(self, a, "Lan") and await NetTestSupport.login(self, b, "Minh"), "and log in")
	var id_a: int = a.net.api.get_unique_id()
	var id_b: int = b.net.api.get_unique_id()
	a.net.join("Lan", RoomRules.PUBLIC_CODE)
	b.net.join("Minh", RoomRules.PUBLIC_CODE)
	var room := server.lobby.room(RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return room.player_node(id_a) != null and room.player_node(id_b) != null), "and join")
	# Both sit at pool table 1 and are ready (the server's nodes are put at the table).
	var pool := server.match_hub.pool
	for id: int in [id_a, id_b]:
		var node := room.player_node(id)
		node.level_id = &"level_toa_a_f2"
		node.net_position = Vector2(272, 604)
		pool.open(id, "loc_pool_toa_a_1", "friend_1v1", RoomRules.PUBLIC_CODE)
		pool.set_ready(id, true)
	var table := pool.match_of(id_a)
	check(table != null and table == pool.match_of(id_b), "Two players sit at a pool table")
	# A sits down in the classroom: its countdown starts.
	var fake_ms := [0]
	server.classroom.clock = func() -> int: return fake_ms[0]
	var node_a := room.player_node(id_a)
	node_a.level_id = ServerClassroom.PLACES.level_id
	node_a.net_position = ServerClassroom.PLACES.seats[0]
	server.classroom.sit(id_a, 0, RoomRules.PUBLIC_CODE)
	var lesson := server.classroom.session(RoomRules.PUBLIC_CODE)
	check(lesson != null and lesson.seat_of(id_a) == 0, "A sits in the classroom")

	var news_a := record(a.net.announcement)
	var news_b := record(b.net.announcement)
	var at := int(Time.get_unix_time_from_system()) + 65
	_write(notice_path, JSON.stringify({"at": at, "text": "Trận mới tạm dừng."}))
	server.check_maintenance()
	check(server.match_hub.paused and server.classroom.paused, "The notice pauses new matches and lessons")
	check(await _wait(func() -> bool: return news_a.size() == 1 and news_b.size() == 1), "Both players are told")
	if news_a.size() == 1:
		var line := str(news_a[0][0])
		check(line.begins_with("Máy chủ cập nhật sau 6") and line.ends_with("giây. Trận mới tạm dừng.") and not bool(news_a[0][1]),
				"over the announcement channel, without confetti (%s)" % line)
	room.pool.start_requested.emit(id_a)
	check(table != null and table.phase == PoolServerMatch.Phase.LOBBY, "The host cannot start the match")
	fake_ms[0] = 600_000
	server.classroom.tick()
	check(lesson != null and lesson.phase == ClassSession.Phase.LOBBY, "The lesson's countdown waits")
	server.check_maintenance()
	for i in 30:
		await process_frame
	check(news_a.size() == 1 and news_b.size() == 1, "A player is told once")
	check_eq(_status(dir), {"online": 2, "matches": 0, "lessons": 0}, "The status counts the players online")

	# The deploy is called off: the file goes, and the match and the lesson start.
	DirAccess.remove_absolute(notice_path)
	server.check_maintenance()
	check(not server.match_hub.paused and not server.classroom.paused, "Without the notice nothing is paused")
	room.pool.start_requested.emit(id_a)
	check(table != null and table.phase == PoolServerMatch.Phase.PLAYING, "The host starts the match")
	server.classroom.tick()
	check(lesson != null and lesson.phase != ClassSession.Phase.LOBBY, "The lesson starts")
	server.check_maintenance()
	check_eq(_status(dir), {"online": 2, "matches": 1, "lessons": 1}, "The status counts the match and the lesson")
	_cleanup(server, [a, b])
	DirAccess.remove_absolute(dir.path_join(ServerMaintenance.STATUS_FILE))


## status.json without its time.
func _status(dir: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(ServerMaintenance.STATUS_FILE)))
	if not data is Dictionary or absf(float(data.get("at", 0)) - Time.get_unix_time_from_system()) > 10.0:
		return {}
	return {"online": int(data.online), "matches": int(data.matches), "lessons": int(data.lessons)}


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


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
