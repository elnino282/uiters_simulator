class_name NetClient
extends Node
## The client side of the network spike (PD-047). Not an autoload: it lives in the persistent shell (PD-018) and gets
## the level's player and room from the LevelFacade (bind_level), or by injection in tests. With a server URL it connects over WebSocketMultiplayerPeer and sends the local
## player's position SEND_RATE times a second; other players appear under the room through its spawner. Without a URL
## (main.tscn run directly, tests) it does nothing and the game stays single-player. The title screen sets the URL.

## A short line for the HUD notice (Toast).
signal notice(text: String)
signal connected
signal disconnected

const SEND_RATE := 20.0
const CONNECTED_TEXT := "Đã kết nối máy chủ"
const FAILED_TEXT := "Không kết nối được máy chủ"
const LOST_TEXT := "Mất kết nối máy chủ"

@export var player: Node2D
@export var room: NetRoom
## Empty: stay offline. Set it before the level is bound, or call connect_to().
@export var server_url: String = ""

var api: SceneMultiplayer
var _since_send: float = 0.0


func _ready() -> void:
	if not server_url.is_empty() and room != null:
		connect_to(server_url)


## Takes the player and room of a newly loaded level, and connects if a server URL was given. A level change while
## online keeps the old connection for now (the first second level comes with G5).
func bind_level(level: LevelFacade) -> void:
	player = level.player
	room = level.net_room
	if not server_url.is_empty() and room != null and api == null:
		connect_to(server_url)


func connect_to(url: String) -> Error:
	disconnect_from_server()
	var peer := WebSocketMultiplayerPeer.new()
	var error := peer.create_client(url)
	if error != OK:
		notice.emit(FAILED_TEXT)
		return error
	server_url = url
	api = SceneMultiplayer.new()
	get_tree().set_multiplayer(api, room.get_path())
	api.multiplayer_peer = peer
	api.connected_to_server.connect(_on_connected)
	api.connection_failed.connect(_on_failed)
	api.server_disconnected.connect(_on_lost)
	return OK


func is_online() -> bool:
	return api != null and api.multiplayer_peer != null \
		and api.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func disconnect_from_server() -> void:
	if api == null:
		return
	# The branch keeps this API registered (SceneTree has no unregister); a closed peer makes it inert, and the next
	# connect_to() replaces it.
	if api.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
		api.multiplayer_peer.close()
	api = null


func _exit_tree() -> void:
	disconnect_from_server()


func _process(delta: float) -> void:
	if not is_online():
		return
	_since_send += delta
	if _since_send >= 1.0 / SEND_RATE:
		_since_send = 0.0
		room.send_position(room.to_local(player.global_position))


func _on_connected() -> void:
	notice.emit(CONNECTED_TEXT)
	connected.emit()


func _on_failed() -> void:
	notice.emit(FAILED_TEXT)
	disconnect_from_server.call_deferred()


func _on_lost() -> void:
	notice.emit(LOST_TEXT)
	disconnect_from_server.call_deferred()
	disconnected.emit()
