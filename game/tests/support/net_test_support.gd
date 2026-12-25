class_name NetTestSupport
extends RefCounted
## Shared helpers for the network suites: a real server and client branches in one process, each branch on its own
## MultiplayerAPI (SceneTree.set_multiplayer), and real-time waits (--fixed-fps runs frames faster than the clock).
## Test servers allow dev login and keep their accounts in memory (G3); clients log in with login() before joining.

const SERVER_SCENE := "res://scenes/net/server_main.tscn"
const LOBBY_SCENE := "res://scenes/net/net_lobby.tscn"
const TIMEOUT := 5.0


static func start_server(tree: SceneTree, max_players: int = RoomRules.MAX_PLAYERS) -> NetServer:
	var server := (load(SERVER_SCENE) as PackedScene).instantiate() as NetServer
	server.name = "Server"
	server.start_on_ready = false
	server.max_players = max_players
	server.dev_login = true
	tree.root.add_child(server)
	if start_on_free_port(server) == OK:
		return server
	server.free()
	tree.quit(1)
	return null


## Starts `server` (in the tree, set up by the suite) on a free port. Another worker can still bind the port between
## releasing the probe and starting the WebSocket listener, so it tries a few.
static func start_on_free_port(server: NetServer) -> Error:
	allow_late_packets(server.get_tree())
	var error := FAILED
	for attempt in 5:
		server.port = free_port()
		error = server.start()
		if error != ERR_ALREADY_IN_USE:
			break
		if server.get_tree() is SceneTreeTest:
			(server.get_tree() as SceneTreeTest).allow_error("NetServer: cannot listen on port %d (" % server.port, "another process took the port first: the next one is tried")
	return error


## What the engine prints, now and then, when a connection or a room ends while packets are still on their way. Nothing of
## the game is wrong then, and whether the moment is hit depends on the machine's speed.
static func allow_late_packets(tree: SceneTree) -> void:
	var suite := tree as SceneTreeTest
	if suite == null:
		return
	suite.allow_error("Condition \"ready_state != STATE_OPEN\" is true", "a send to a peer whose socket is closing, before the API reports the peer gone")
	suite.allow_error("(scene_cache_interface.cpp:200, from net_room.gd:", "the same for a room's first position, whose path goes with it: the engine reports that send as well")
	for untracked: String in ["Attempt to disconnect a nonexistent connection from 'Synchronizer:", "Condition \"!tracked_nodes.has(oid)\" is true"]:
		suite.allow_error(untracked, "a client that connects again in the frame it disconnected: the old players are freed under the new API")
	# A packet to any other node that is missing still fails the suite: its "Node not found" names no room.
	for lost: String in ["Node not found: \"room_", "Parameter \"node\" is null", "Failed to get path from RPC: room_",
			"Invalid packet received. Requested node was not found"]:
		suite.allow_error(lost, "a position sent to a private room that the server removed when its last player left")


## A port that is free on 127.0.0.1, where the clients connect, picked by the OS: macOS also gives out, for every address,
## a port that another program holds on 127.0.0.1 alone, and that program would answer the clients.
static func free_port() -> int:
	var probe := TCPServer.new()
	var error := probe.listen(0, "127.0.0.1")
	if error != OK:
		push_error("Cannot allocate a test port: %s" % error_string(error))
		return 0
	var port := probe.get_local_port()
	probe.stop()
	return port


static func url(server: NetServer) -> String:
	return "ws://127.0.0.1:%d" % server.port


## A client branch: its own lobby, a stand-in for the local Player at the spawn, and a NetClient.
static func make_client(tree: SceneTree, branch: String) -> Dictionary:
	var holder := Node2D.new()
	holder.name = branch
	var lobby := (load(LOBBY_SCENE) as PackedScene).instantiate() as NetLobby
	var player := Node2D.new()
	player.name = "Player"
	player.position = NetServer.SPAWN  # where the level puts the local Player
	var net := NetClient.new()
	net.name = "Net"
	net.lobby = lobby
	net.player = player
	holder.add_child(lobby)
	holder.add_child(player)
	holder.add_child(net)
	tree.root.add_child(holder)
	return {"holder": holder, "lobby": lobby, "player": player, "net": net}


## Logs a connected client in by name (dev login); true once the server accepted it.
static func login(tree: SceneTree, client: Dictionary, display_name: String) -> bool:
	var net := client.net as NetClient
	var done := [false]
	var on_logged_in := func(_name: String, _major: String, _is_new: bool, _avatar_json: String) -> void: done[0] = true
	net.logged_in.connect(on_logged_in)
	net.login_dev(display_name)
	var ok: bool = await wait_until(tree, func() -> bool: return done[0])
	net.logged_in.disconnect(on_logged_in)
	return ok


## In a game shell connected to a dev-login server: logs in from the login screen and, for a new account, keeps the
## character creator's defaults (G4); true once the room screen shows. It turns the shell's quick join off (ONB-02), so
## the suites choose their rooms on the room screen.
static func login_shell(tree: SceneTree, game: GameShell, display_name: String) -> bool:
	game.online.quick_join = false
	if not await wait_until(tree, func() -> bool: return game.login_screen.visible):
		return false
	(game.login_screen.get_node("%DevName") as LineEdit).text = display_name
	(game.login_screen.get_node("%DevLogin") as Button).pressed.emit()
	if not await wait_until(tree, func() -> bool: return game.room_screen.visible or game.character_screen.visible):
		return false
	if game.character_screen.visible:
		(game.character_screen.get_node("%Continue") as Button).pressed.emit()
	return await wait_until(tree, func() -> bool: return game.room_screen.visible)


## Puts the server's figure of `peer_id` (in room `code`) at `at` once it is in `level`, as if the player had walked
## there, for a suite whose client player is set down far from the gate or a level's doors: the server places a first
## position only near those and walks every later one (SEC-M2). True once the server holds it there.
static func walk_on_server(tree: SceneTree, server: NetServer, peer_id: int, at: Vector2, level: StringName = &"",
		code: String = RoomRules.PUBLIC_CODE) -> bool:
	var node_of := func() -> RemotePlayer:
		var room := server.lobby.room(code)
		return room.player_node(peer_id) if room != null else null
	if not await wait_until(tree, func() -> bool: return node_of.call() != null and (node_of.call() as RemotePlayer).level_id == level):
		return false
	(node_of.call() as RemotePlayer).net_position = at
	return await wait_until(tree, func() -> bool: return (node_of.call() as RemotePlayer).net_position.distance_to(at) < 2.0)


## Waits up to `timeout` real seconds for `condition`; false if it did not come. A caller that ignores the answer fails
## its suite then (SceneTreeTest.wait_timed_out).
static func wait_until(tree: SceneTree, condition: Callable, timeout: float = TIMEOUT) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout * 1000.0)
	var stack := get_stack()
	while not condition.call():
		if Time.get_ticks_msec() > deadline:
			if tree is SceneTreeTest:
				(tree as SceneTreeTest).wait_timed_out(stack)
			return false
		await tree.process_frame
	return true


## Sends a whole HTTP request to the server at `port` of this machine; read the answer with http_read().
static func http_send(tree: SceneTree, port: int, request: String) -> StreamPeerTCP:
	var peer := StreamPeerTCP.new()
	peer.connect_to_host("127.0.0.1", port)
	await wait_until(tree, func() -> bool:
		peer.poll()
		return peer.get_status() != StreamPeerTCP.STATUS_CONNECTING)
	peer.put_data(request.to_utf8_buffer())
	return peer


## The whole answer, head and body, read until the server closes.
static func http_read(tree: SceneTree, peer: StreamPeerTCP) -> String:
	var data := PackedByteArray()
	await wait_until(tree, func() -> bool:
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			return true
		var available := peer.get_available_bytes()
		if available > 0:
			data.append_array(peer.get_partial_data(available)[1])
		return false)
	return data.get_string_from_utf8()


## The query of a URL (or of "?" + a form body), decoded.
static func query_of(url: String) -> Dictionary:
	var out := {}
	var at := url.find("?")
	if at < 0:
		return out
	for pair in url.substr(at + 1).split("&"):
		var eq := pair.find("=")
		if eq > 0:
			out[pair.substr(0, eq).uri_decode()] = pair.substr(eq + 1).replace("+", " ").uri_decode()
	return out


static func cleanup(server: NetServer, clients: Array) -> void:
	for client: Dictionary in clients:
		(client.net as NetClient).disconnect_from_server()
		(client.holder as Node).free()
	server.stop()
	server.free()
