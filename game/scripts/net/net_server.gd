class_name NetServer
extends Node
## The headless game server (PD-047), root of scenes/net/server_main.tscn:
##   godot --headless --path game res://scenes/net/server_main.tscn -- --port 9080
## Listens with WebSocketMultiplayerPeer, spawns one RemotePlayer per connected peer at the campus spawn point, and
## decides every position (NetMovementRules). One room for now (rooms are G2).

signal started(port: int)
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)

## main.tscn's SpawnPoint: the local Player starts there too.
const SPAWN := Vector2(-4, 70)

@export var room: NetRoom
## 0 reads the port from the command line (NetConfig).
@export var port: int = 0
## Off for tests, which call start() themselves.
@export var start_on_ready: bool = true

var api: SceneMultiplayer
## Server time (seconds) of each peer's last accepted position.
var _last_seen: Dictionary[int, float] = {}


func _ready() -> void:
	if start_on_ready:
		start()


func start() -> Error:
	var peer := WebSocketMultiplayerPeer.new()
	var listen_port := port if port > 0 else NetConfig.server_port()
	var error := peer.create_server(listen_port)
	if error != OK:
		push_error("NetServer: cannot listen on port %d (%s)" % [listen_port, error_string(error)])
		return error
	api = SceneMultiplayer.new()
	get_tree().set_multiplayer(api, room.get_path())
	api.multiplayer_peer = peer
	api.peer_connected.connect(_on_peer_connected)
	api.peer_disconnected.connect(_on_peer_disconnected)
	room.position_submitted.connect(_on_position_submitted)
	print("NetServer: listening on port %d" % listen_port)
	started.emit(listen_port)
	return OK


func stop() -> void:
	if api == null:
		return
	# The branch keeps this API registered (SceneTree has no unregister). An offline peer makes it inert, so freeing
	# the room's players afterwards sends nothing on the closed socket.
	api.multiplayer_peer.close()
	api.multiplayer_peer = OfflineMultiplayerPeer.new()
	api = null


func _exit_tree() -> void:
	stop()


func _on_peer_connected(peer_id: int) -> void:
	room.spawn_player(peer_id, SPAWN)
	_last_seen[peer_id] = RemotePlayer.now()
	peer_joined.emit(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	room.despawn_player(peer_id)
	_last_seen.erase(peer_id)
	peer_left.emit(peer_id)


func _on_position_submitted(peer_id: int, where: Vector2) -> void:
	var node := room.player_node(peer_id)
	if node == null:
		return
	var at := RemotePlayer.now()
	node.net_position = NetMovementRules.accept(node.net_position, where, at - _last_seen.get(peer_id, at))
	_last_seen[peer_id] = at
