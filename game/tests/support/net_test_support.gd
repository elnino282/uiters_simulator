class_name NetTestSupport
extends RefCounted
## Shared helpers for the network suites: a real server and client branches in one process, each branch on its own
## MultiplayerAPI (SceneTree.set_multiplayer), and real-time waits (--fixed-fps runs frames faster than the clock).

const SERVER_SCENE := "res://scenes/net/server_main.tscn"
const LOBBY_SCENE := "res://scenes/net/net_lobby.tscn"
const TIMEOUT := 5.0


static func start_server(tree: SceneTree, max_players: int = RoomRules.MAX_PLAYERS) -> NetServer:
	var server := (load(SERVER_SCENE) as PackedScene).instantiate() as NetServer
	server.name = "Server"
	server.start_on_ready = false
	server.port = 20000 + randi() % 20000
	server.max_players = max_players
	tree.root.add_child(server)
	server.start()
	return server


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


## Waits up to TIMEOUT real seconds for `condition`.
static func wait_until(tree: SceneTree, condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + int(TIMEOUT * 1000.0)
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
