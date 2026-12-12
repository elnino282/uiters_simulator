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
	# Let the OS pick a free port. Another worker can still bind it between
	# releasing the probe and starting the WebSocket listener.
	var probe := TCPServer.new()
	for attempt in 5:
		var error := probe.listen(0)
		if error != OK:
			push_error("Cannot allocate a test port: %s" % error_string(error))
			break
		server.port = probe.get_local_port()
		probe.stop()
		error = server.start()
		if error == OK:
			return server
		if error != ERR_ALREADY_IN_USE:
			break
	server.free()
	tree.quit(1)
	return null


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


## Waits up to `timeout` real seconds for `condition`.
static func wait_until(tree: SceneTree, condition: Callable, timeout: float = TIMEOUT) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > deadline:
			return false
		await tree.process_frame
	return true


static func cleanup(server: NetServer, clients: Array) -> void:
	for client: Dictionary in clients:
		(client.net as NetClient).disconnect_from_server()
		(client.holder as Node).free()
	server.stop()
	server.free()
