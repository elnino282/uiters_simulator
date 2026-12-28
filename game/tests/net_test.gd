extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/net_test.gd
## G1 network spike (PD-047): NetConfig, NetMovementRules, RemotePlayer interpolation, then a real WebSocket server
## and two clients in this one process, each on its own MultiplayerAPI branch (SceneTree.set_multiplayer): spawn,
## position sync, the server's speed limit and a disconnect; the connection timeouts and the positions and levels the
## server does not take (NET-14, NET-16); the buffers and the hidden-tab drop (NET-01); the keepalive and a silent
## connection closed (NET-13); positions sent only on change and drawn without running on (NET-11). Then a deploy's
## notice (OPS-03, ServerMaintenance).

const SERVER_SCENE := "res://scenes/net/server_main.tscn"
## Network waits are in real time: --fixed-fps runs frames faster than the clock.
const TIMEOUT := 5.0


func run_tests() -> void:
	_test_config()
	_test_rules()
	await _test_interpolation()
	_test_smooth_walk()
	_test_send_rate()
	_test_position_sends()
	_test_sparse_level_change()
	await _test_hidden_tab()
	await _test_keepalive()
	await _test_silent_opening()
	await _test_ping()
	await _test_second_address()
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
	# PD-126: only the public server has a second address.
	var public_url := str(ProjectSettings.get_setting(NetConfig.SETTING + ".android_hosted"))
	check_eq(NetConfig.resolve_same_origin(NetConfig.SAME_ORIGIN, "https:", "uiters.vinci-048.tech"), public_url, "The site and the app name the public server alike")
	check_eq(NetConfig.fast_url(public_url), "wss://play.vinci-048.tech/ws", "The public server has a second address")
	for url: String in ["ws://127.0.0.1:9080", "ws://localhost:8060/ws", "wss://lan.test/ws", ""]:
		check_eq(NetConfig.fast_url(url), "", "'%s' has none" % url)


func _test_rules() -> void:
	# The distance budget (SEC-M2): more cases in net_anti_cheat_test.gd.
	var from := Vector2(10, 10)
	check_eq(NetMovementRules.reach(from, from + Vector2(0, 8), NetMovementRules.refill(0.0, 0.05)), from + Vector2(0, 8), "A walking step is accepted")
	var cut := NetMovementRules.reach(from, from + Vector2(500, 0), NetMovementRules.refill(0.0, 0.05))
	check(is_equal_approx(cut.x - from.x, 120.0 * 0.05 * 1.5) and is_equal_approx(cut.y, from.y), "A teleport is cut along its direction (%s)" % cut)
	var idle := NetMovementRules.reach(from, from + Vector2(500, 0), NetMovementRules.refill(0.0, 10.0))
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
	check(SpawnSpread.OFFSETS.all(func(offset: Vector2) -> bool: return NetMovementRules.is_at_gate(NetServer.SPAWN + offset)),
			"and so is every place a member steps aside to")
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
	# NET-11: only changes are sent, so no newer snapshot may mean the player stopped: it does not run on past the last.
	check_eq(node.sample(1.12), Vector2(10, 20), "After the last snapshot: the player stands there")
	check_eq(node.sample(2.0), Vector2(10, 20), "and stays there")
	node.push_snapshot(1.15, Vector2(10, 20))
	check_eq(node._snapshots.size(), 3, "A repeated position is not stored")
	for i in RemotePlayer.MAX_SNAPSHOTS + 5:
		node.push_snapshot(3.0 + i * 0.1, Vector2(i, 0))
	check_eq(node.sample(0.0), Vector2(5, 0), "Old snapshots are dropped")
	check(is_equal_approx(RemotePlayer.Playout.START_DELAY, 0.15), "Clients start drawing 150 ms behind (NET-03); remote_sync_test has the rest")
	node.free()
	# A start after standing: the standing position is put back 50 ms before the new one, not where the stop began.
	var start := (load("res://scenes/net/remote_player.tscn") as PackedScene).instantiate() as RemotePlayer
	start.push_snapshot(1.0, Vector2(0, 0))
	start.push_snapshot(1.05, Vector2(0, 0))
	start.push_snapshot(2.0, Vector2(10, 0))
	check_eq(start.sample(1.9), Vector2(0, 0), "Standing until just before the new position")
	check(start.sample(1.975).is_equal_approx(Vector2(5, 0)), "Then walking to it over one send interval")
	start.free()
	var hold := RemotePlayer.WalkHold.new()
	check_eq(hold.step(Vector2(2, 0), 1.0 / 60.0), Vector2(2, 0), "WalkHold passes a move through")
	for i in 6:
		hold.step(Vector2.ZERO, 1.0 / 60.0)
	check_eq(hold.step(Vector2.ZERO, 1.0 / 60.0), Vector2(2, 0), "A pause shorter than STAND_SECONDS keeps the last step")
	for i in 6:
		hold.step(Vector2.ZERO, 1.0 / 60.0)
	check_eq(hold.step(Vector2.ZERO, 1.0 / 60.0), Vector2.ZERO, "A longer pause stands")


## NET-03: the server sends the position every 50 ms while it changes only every 67 ms (a player walking at 120 px/s
## whose sends drift against the server's): drawn Playout.START_DELAY behind at 60 fps, the player never stops for a frame
## after the first 0.2 s and the Paperdoll keeps walking.
func _test_smooth_walk() -> void:
	var node := (load("res://scenes/net/remote_player.tscn") as PackedScene).instantiate() as RemotePlayer
	root.add_child(node)
	var change := 0.067
	var syncs := 0
	var still := 0
	var not_walking := 0
	for frame in 121:
		var t := frame / 60.0
		while syncs * 0.05 <= t + 0.000001:
			var at := syncs * 0.05
			node.push_snapshot(at, Vector2(120.0 * change * floorf(at / change + 0.000001), 0))
			syncs += 1
		var before := node.position
		node.present(t - RemotePlayer.Playout.START_DELAY, 1.0 / 60.0)
		if t > 0.2:
			still += 1 if node.position.is_equal_approx(before) else 0
			not_walking += 0 if node.paperdoll().walking else 1
	check_eq(still, 0, "No frame stands still while walking (NET-03)")
	check_eq(not_walking, 0, "The Paperdoll walks on every frame (NET-03)")
	node.free()


## NET-03: the client keeps the time past each send interval, so it sends 20 positions a second.
func _test_send_rate() -> void:
	for fps: int in [60, 45]:
		var net := NetClient.new()
		var sends := 0
		for frame in fps:
			sends += 1 if net._send_due(1.0 / fps) else 0
		check_eq(sends, int(NetClient.SEND_RATE), "%d positions in one second at %d fps" % [int(NetClient.SEND_RATE), fps])
		net.free()


## NET-11: a player standing still sends its position at most twice a second (the first one and the keepalive after
## POSITION_KEEPALIVE); one walking sends about SEND_RATE a second; a step under SEND_THRESHOLD is not sent.
func _test_position_sends() -> void:
	var net := NetClient.new()
	var sends := 0
	for frame in 60:
		sends += 1 if net._position_due(1.0 / 60.0, Vector2(10, 10)) else 0
	check(sends >= 1 and sends <= 2, "Standing still for 1 s: %d position(s) sent" % sends)
	sends = 0
	for frame in 60:
		sends += 1 if net._position_due(1.0 / 60.0, Vector2(10, 10) + Vector2(2.0 * frame, 0)) else 0
	check(sends >= 19 and sends <= 21, "Walking for 1 s: %d positions sent" % sends)
	var at := Vector2(500, 10)
	net._position_due(1.0, at)
	sends = 0
	for frame in 30:
		sends += 1 if net._position_due(1.0 / 60.0, at + Vector2(0.4, 0)) else 0
	check_eq(sends, 0, "A step of 0.4 px within half a second is not sent")
	net.set_level(&"loc_toa_c_floor_2")
	check(net._position_due(1.0 / 20.0, at), "In another level the next position is sent at once")
	net.free()


## NET-11: a level change clears the snapshots; a player who then stands sends no new one, and is drawn where the server
## put it in that level, not where it stood in the old one.
func _test_sparse_level_change() -> void:
	var node := (load("res://scenes/net/remote_player.tscn") as PackedScene).instantiate() as RemotePlayer
	root.add_child(node)
	node.push_snapshot(1.0, Vector2(0, 0))
	node.push_snapshot(1.05, Vector2(10, 0))
	node.net_position = Vector2(300, 40)
	node.level_id = &"loc_toa_c_floor_2"
	node.position = Vector2(10, 0)
	node.present(2.0, 1.0 / 60.0)
	check(node._snapshots.is_empty() and node.position == Vector2(300, 40),
			"Drawn at the new level's position without a snapshot (%s)" % node.position)
	var sync := node.get_node("Synchronizer") as MultiplayerSynchronizer
	check(sync.replication_config.property_get_replication_mode(NodePath(".:net_position"))
			== SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE and is_equal_approx(sync.delta_interval, 0.05),
			"The position is replicated on change, at most every 0.05 s")
	node.free()


## NET-01: a connection's buffers hold what a full room sends while a hidden Web tab stops the loop, and a tab hidden
## for HIDDEN_DROP_SECONDS closes its connection.
func _test_hidden_tab() -> void:
	var client := _client("ClientBuffers")
	var net := client.net as NetClient
	check_eq(net.connect_to("ws://127.0.0.1:1"), OK, "A client starts connecting")
	var ws := net.api.multiplayer_peer as WebSocketMultiplayerPeer
	check(ws.inbound_buffer_size == 1 << 22 and ws.max_queued_packets == 65536,
			"The connection buffers %d bytes and %d messages" % [ws.inbound_buffer_size, ws.max_queued_packets])
	net.disconnect_from_server()
	(client.holder as Node).free()
	await process_frame
	check(not NetClient.hidden_too_long(59.0), "A tab hidden 59 s keeps its connection")
	check(NetClient.hidden_too_long(61.0), "A tab hidden 61 s closes it")
	check(not NetClient.hidden_too_long(599.0, true) and NetClient.hidden_too_long(601.0, true), "With a table waiting it has ten minutes (PX-26)")


## NET-13: the server sends a keepalive to each logged-in player every KEEPALIVE_SECONDS; a client that hears none for
## more than SILENCE_SECONDS closes its connection, which it hears as lost, also when none came since its login. Both
## clocks are fake.
func _test_keepalive() -> void:
	check(not NetServer.keepalive_due(4.9) and NetServer.keepalive_due(5.0), "A keepalive is due every 5 s")
	check(not NetClient.silent_too_long(14.0) and NetClient.silent_too_long(16.0), "14 s of silence is fine, 16 s is not")
	var server := NetTestSupport.start_server(self)
	var server_s := [0.0]
	server.uptime = func() -> float: return server_s[0]
	var a := _client("KeepA")
	var b := _client("KeepB")
	var net_a := a.net as NetClient
	var client_s := [100.0]
	net_a.clock = func() -> float: return client_s[0]
	check(net_a.connect_to(NetTestSupport.url(server)) == OK and (b.net as NetClient).connect_to(NetTestSupport.url(server)) == OK,
			"Two clients connect")
	check(await _wait(func() -> bool: return net_a.is_online() and (b.net as NetClient).is_online()), "and are online")
	check(await NetTestSupport.login(self, a, "Lan"), "One logs in, the other stays on the login screen")
	var heard_a := record(a.lobby.keepalive_received)
	var heard_b := record(b.lobby.keepalive_received)
	var left := record(server.peer_left)
	var lost := record(net_a.connection_lost)
	var closed := record(net_a.disconnected)
	server_s[0] = 5.0
	check(await _wait(func() -> bool: return heard_a.size() == 1), "5 s on, the logged-in player gets a keepalive")
	server_s[0] = 9.9
	await ticks(20)
	check(heard_a.size() == 1 and heard_b.is_empty(), "none before the next 5 s, and none for a player not logged in")
	server_s[0] = 10.0
	check(await _wait(func() -> bool: return heard_a.size() == 2), "the next one at 10 s")
	client_s[0] = 114.0
	await ticks(20)
	check(net_a.is_online() and lost.is_empty(), "14 s without a keepalive: the connection stays")
	client_s[0] = 116.0
	check(await _wait(func() -> bool: return lost.size() == 1), "16 s: the client closes it and hears it as lost")
	check(not net_a.is_online() and await _wait(func() -> bool: return left.size() == 1), "and the server sees it leave")
	check_eq(closed.size(), 1, "A lost connection notifies listeners once, including deferred cleanup")
	check((b.net as NetClient).is_online(), "The player on the login screen keeps its connection")
	# A link that dies between the login and the first keepalive.
	check(net_a.connect_to(NetTestSupport.url(server)) == OK and await _wait(net_a.is_online), "The first one connects again")
	client_s[0] = 200.0
	await ticks(20)
	check(net_a.is_online(), "and may stay on the login screen")
	check(await NetTestSupport.login(self, a, "Lan"), "It logs in")
	client_s[0] = 216.0
	check(await _wait(func() -> bool: return lost.size() == 2), "No keepalive for 16 s after the login: it closes this one too")
	NetTestSupport.cleanup(server, [a, b])
	await ticks(2)


## A link that dies before both sides agreed on the protocol version: the attempt still ends.
func _test_silent_opening() -> void:
	var listener := TCPServer.new()
	check_eq(listener.listen(0, "127.0.0.1"), OK, "Something listens that opens a WebSocket and then says nothing")
	var a := _client("OpenA")
	var net := a.net as NetClient
	var now := [100.0]
	net.clock = func() -> float: return now[0]
	var failed := record(net.connect_failed)
	net.connect_to("ws://127.0.0.1:%d" % listener.get_local_port())
	check(await _wait(listener.is_connection_available), "The client comes")
	var mute := WebSocketPeer.new()
	mute.accept_stream(listener.take_connection())
	check(await _wait(func() -> bool:
		mute.poll()
		return mute.get_ready_state() == WebSocketPeer.STATE_OPEN), "The WebSocket opens")
	now[0] += NetClient.CONNECT_TIMEOUT
	await ticks(20)
	check(failed.is_empty() and net.api != null, "For CONNECT_TIMEOUT it waits")
	now[0] += 2.0
	check(await _wait(func() -> bool: return failed.size() == 1), "then the attempt has failed")
	await ticks(5)
	check(failed.size() == 1 and net.api == null, "once")
	(a.holder as Node).free()
	listener.stop()
	# The same after the server's first message: no hello comes, nor an answer to the goodbye.
	var server := NetTestSupport.start_server(self)
	var b := _client("OpenB")
	net = b.net as NetClient
	net.clock = func() -> float: return now[0]
	server.api.peer_authenticating.disconnect(server.api.peer_authenticating.get_connections()[0].callable)
	server.api.auth_timeout = 0.0
	var lost := record(net.connection_lost)
	net.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return net.api.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED),
			"Another one is open")
	now[0] += 2.0 * NetClient.CONNECT_TIMEOUT
	await ticks(20)
	check(not net.is_online() and lost.is_empty(), "It waits for the server's hello")
	now[0] += 2.0
	check(await _wait(func() -> bool: return lost.size() == 1), "but not for ever")
	NetTestSupport.cleanup(server, [b])
	await ticks(2)


## PD-126: the second address is tried first; when it does not open, or an open connection by it drops at once, the client
## goes by the server's own address.
func _test_second_address() -> void:
	var kept := [ProjectSettings.get_setting(NetConfig.FAST_SETTING), ProjectSettings.get_setting(NetConfig.FAST_OF_SETTING)]
	var server := NetTestSupport.start_server(self)
	var own := NetTestSupport.url(server)
	var fast := own.replace("127.0.0.1", "localhost")
	ProjectSettings.set_setting(NetConfig.FAST_OF_SETTING, own)
	ProjectSettings.set_setting(NetConfig.FAST_SETTING, fast)
	var a := _client("FastA")
	var net := a.net as NetClient
	var now := [100.0]
	net.clock = func() -> float: return now[0]
	var failed := record(net.connect_failed)
	var lost := record(net.connection_lost)
	var online := func() -> bool: return net.is_online()
	net.connect_to(own)
	check(await _wait(online) and net._on_fast, "The second address is tried first")
	check_eq(net.server_url, own, "The server keeps its own address (links are made from it)")
	now[0] += NetClient.FAST_TRIAL_SECONDS + 1.0
	net._close_now()
	check(await _wait(func() -> bool: return lost.size() == 1), "A connection that held is lost")
	await ticks(2)
	net.connect_to(own)
	check(await _wait(online) and net._on_fast, "and picked up by the same way")
	net._close_now()
	check(await _wait(func() -> bool: return lost.size() == 2), "One that drops at once")
	await ticks(2)
	net.connect_to(own)
	check(await _wait(online) and not net._on_fast, "sends the client to the server's own address")
	ProjectSettings.set_setting(NetConfig.FAST_SETTING, "ws://127.0.0.1:1")
	var b := _client("FastB")
	var net_b := b.net as NetClient
	var failed_b := record(net_b.connect_failed)
	net_b.connect_to(own)
	check(net_b._on_fast and await _wait(func() -> bool: return net_b.is_online(), NetClient.FAST_CONNECT_TIMEOUT + TIMEOUT)
			and not net_b._on_fast, "A second address that does not open gives way to the server's own")
	check(failed.is_empty() and failed_b.is_empty(), "and the player is told of no failure")
	net_b.disconnect_from_server()
	net_b.connect_to(own)
	net_b.go_offline()
	check(not await _wait(func() -> bool: return net_b.api != null, 1.0), "Going offline during the first try starts no second one")
	NetTestSupport.cleanup(server, [a, b])
	await ticks(2)
	var c := _client("FastC")
	var failed_c := record((c.net as NetClient).connect_failed)
	(c.net as NetClient).connect_to(own)
	check(await _wait(func() -> bool: return failed_c.size() == 1, 2.0 * TIMEOUT + NetClient.FAST_CONNECT_TIMEOUT), "Neither opens: one failure is told")
	await ticks(5)
	check(failed_c.size() == 1 and (c.net as NetClient).api == null, "and only one")
	(c.holder as Node).free()
	ProjectSettings.set_setting(NetConfig.FAST_SETTING, kept[0])
	ProjectSettings.set_setting(NetConfig.FAST_OF_SETTING, kept[1])
	await process_frame


## In a room the client times a ping every PING_SECONDS, one at a time; an answer that waited for a stopped game loop does
## not count. The server answers only members of a room, and not a flood.
func _test_ping() -> void:
	var server := NetTestSupport.start_server(self)
	var server_s := [0.0]
	server.uptime = func() -> float: return server_s[0]
	var a := _client("PingA")
	var net := a.net as NetClient
	var now := [100.0]
	net.clock = func() -> float: return now[0]
	net.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return net.is_online()) and await NetTestSupport.login(self, a, "Lan"), "A client logs in")
	var asked := record(server.lobby.ping_received)
	var answered := record(a.lobby.pong_received)
	var pings := record(net.pinged)
	await ticks(10)
	check(asked.is_empty() and net.ping_ms == -1, "Outside a room there is no ping")
	net.lobby.send_ping()
	check(await _wait(func() -> bool: return asked.size() == 1), "The server hears a ping from someone in no room")
	await ticks(10)
	check(answered.is_empty(), "and does not answer")
	net.join("Lan", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return pings.size() == 1), "In a room the first ping comes at once")
	check_eq([pings[0], net.ping_ms], [[0], 0], "timed by the client's clock")
	now[0] += 0.4
	net._process(0.0)
	now[0] += 0.4
	net._process(0.0)
	await ticks(10)
	check_eq(asked.size(), 2, "No other one before PING_SECONDS")
	for i in 4:
		now[0] += 0.3
		net._process(0.0)
	check(net._ping_open, "After 2 s the next one goes out")
	now[0] += 0.12
	check(await _wait(func() -> bool: return pings.size() == 2), "and is answered")
	check_eq(net.ping_ms, 120, "after 120 ms")
	net.set_process(false)
	now[0] += 0.4
	for i in 4:
		now[0] += 0.4
		net._process(0.0)
	check(net._ping_open, "A third one goes out")
	now[0] += 30.0
	check(await _wait(func() -> bool: return answered.size() == 3), "and its answer waits for a hidden tab")
	check(pings.size() == 2 and net.ping_ms == 120, "It says nothing about the network")
	server_s[0] = 100.0
	for i in 30:
		net.lobby.send_ping()
	check(await _wait(func() -> bool: return asked.size() == 34), "The server hears a flood")
	await ticks(10)
	check_eq(answered.size(), 3 + int(NetServer.PING_BURST), "and answers PING_BURST of it")
	net.disconnect_from_server()
	check_eq(net.ping_ms, -1, "Without a connection the ping is not known")
	NetTestSupport.cleanup(server, [a])
	await ticks(2)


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
	var port := NetTestSupport.free_port()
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
	var closed := record(a.net.disconnected)
	var lost := record(a.net.connection_lost)
	var old_api := a.net.api as SceneMultiplayer
	a.net.disconnect_from_server()
	a.net.disconnect_from_server()
	old_api.server_disconnected.emit()
	check_eq(closed.size(), 1, "Leaving notifies listeners once even if the old peer reports its close later")
	check(lost.is_empty(), "Leaving deliberately does not trigger recovery")
	check(await _wait(func() -> bool: return left.size() == 1), "The server sees A leave")
	check_eq(left[0] if not left.is_empty() else [], [id_a], "with A's id")
	check(await _wait(func() -> bool: return b.net.room.player_node(id_a) == null and server_room.player_node(id_a) == null),
		"A's node is gone on the server and on B")
	check(b.net.room.player_node(id_b) != null and b.net.is_online(), "B stays connected")

	# A player who joins a little away from the gate is placed by its first report, once (a report far from the gate
	# places it at most NetMovementRules.FIRST_REACH away: net_anti_cheat_test.gd).
	var c: Dictionary = _client("ClientC")
	var standing := NetServer.SPAWN + Vector2(90, -120)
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
	# far off the map is kept near the spawn point (SEC-M2); an unknown level is not taken as sent.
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
	var corner := NetServer.SPAWN + Vector2(1, 1).normalized() * NetMovementRules.FIRST_REACH
	check(await _wait(func() -> bool: return d_on_server.net_position.is_equal_approx(corner)),
			"A first report of (1e9, 1e9) puts it no further than FIRST_REACH from the spawn point (%s)" % d_on_server.net_position)
	# Its keepalives still report (1e9, 1e9): the budget lets it walk at most MAX_BUDGET towards it per report.
	var left_at := d_on_server.net_position
	d.net.room.send_level(&"level_made_up")
	check(await _wait(func() -> bool: return d_on_server.level_id == NetClient.PRIVATE_LEVEL), "An unknown level counts as a private interior")
	d.net.room.send_level(&"")
	var reach := 2.0 * NetMovementRules.MAX_BUDGET + 1.0
	check(await _wait(func() -> bool: return d_on_server.level_id == &"" and d_on_server.net_position.distance_to(left_at) <= reach),
			"and coming back puts it where it left the campus")
	_cleanup(server, [a, b, c, d])


## The notice file and the line the players read (OPS-03).
func _test_maintenance_rules() -> void:
	expect_error("Parse JSON failed. Error at line 0: Expected '}'")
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
	server.dev_login = true
	server.maintenance_dir = dir
	root.add_child(server)
	check_eq(NetTestSupport.start_on_free_port(server), OK, "A server with a notice folder starts")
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
	room.classroom.action_requested.emit(id_a, lesson.run_id, 0, ClassRules.Action.JOIN, -1)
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
	room.classroom.action_requested.emit(id_a, lesson.run_id, 0, ClassRules.Action.JOIN, -1)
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
func _wait(condition: Callable, seconds: float = TIMEOUT) -> bool:
	return await NetTestSupport.wait_until(self, condition, seconds)


func _cleanup(server: NetServer, clients: Array) -> void:
	for client: Dictionary in clients:
		(client.net as NetClient).disconnect_from_server()
		(client.holder as Node).free()
	server.stop()
	server.free()
