class_name NetRoom
extends Node2D
## One room of the network (PD-047, G2b): a child of the NetLobby named room_<CODE> on the server and on the clients
## that joined it. It holds the `Players` container that its MultiplayerSpawner replicates (to the room's members only:
## the server makes each RemotePlayer visible to them), the position RPC and the chat RPCs (G2c). No rules here:
## NetServer, ServerChat and NetClient listen to it.

## Server side: a client reported where its player stands.
signal position_submitted(peer_id: int, where: Vector2)
## Server side: a member sent a chat message.
signal chat_submitted(peer_id: int, text: String)
## Server side: a member went into another level ("" is the campus; G5, PD-050).
signal level_submitted(peer_id: int, level_id: StringName)
## Client side: a message of the room (the player's own included), or a system line.
signal chat_received(sender_id: int, display_name: String, text: String)
signal system_received(text: String)

const REMOTE_PLAYER := preload("res://scenes/net/remote_player.tscn")

@onready var players: Node2D = $Players


## Client side: sends the local player's position to the server (unreliable: a newer one follows soon).
func send_position(where: Vector2) -> void:
	_submit_position.rpc_id(1, where)


## Client side: the local player is now in level `level_id` ("" is the campus).
func send_level(level_id: StringName) -> void:
	_submit_level.rpc_id(1, String(level_id))


@rpc("any_peer", "call_remote", "reliable")
func _submit_level(level_id: String) -> void:
	if multiplayer.is_server():
		level_submitted.emit(multiplayer.get_remote_sender_id(), StringName(level_id))


## Server side: the replicated node of `peer_id`, or null.
func player_node(peer_id: int) -> RemotePlayer:
	return players.get_node_or_null(str(peer_id)) as RemotePlayer


## Server side: adds the node for a new peer; the spawner sends it to every client.
func spawn_player(peer_id: int, at: Vector2, display_name: String = "", avatar_json: String = "") -> RemotePlayer:
	var node := REMOTE_PLAYER.instantiate() as RemotePlayer
	node.name = str(peer_id)
	node.peer_id = peer_id
	node.display_name = display_name
	node.avatar_json = avatar_json
	node.net_position = at
	players.add_child(node, true)
	return node


## Server side: removes a peer's node; the spawner removes it on every client.
func despawn_player(peer_id: int) -> void:
	var node := player_node(peer_id)
	if node != null:
		players.remove_child(node)
		node.queue_free()


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _submit_position(where: Vector2) -> void:
	if multiplayer.is_server():
		position_submitted.emit(multiplayer.get_remote_sender_id(), where)


## Client side: sends a chat message to the server, which checks it and sends it back to the room.
func send_chat(text: String) -> void:
	_submit_chat.rpc_id(1, text)


## Server side: one room member receives a message.
func deliver_chat(peer_id: int, sender_id: int, display_name: String, text: String) -> void:
	_chat.rpc_id(peer_id, sender_id, display_name, text)


## Server side: one room member receives a system line.
func deliver_system(peer_id: int, text: String) -> void:
	_system.rpc_id(peer_id, text)


@rpc("any_peer", "call_remote", "reliable")
func _submit_chat(text: String) -> void:
	if multiplayer.is_server():
		chat_submitted.emit(multiplayer.get_remote_sender_id(), text)


@rpc("authority", "call_remote", "reliable")
func _chat(sender_id: int, display_name: String, text: String) -> void:
	chat_received.emit(sender_id, display_name, text)


@rpc("authority", "call_remote", "reliable")
func _system(text: String) -> void:
	system_received.emit(text)
