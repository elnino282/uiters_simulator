class_name NetRoom
extends Node2D
## One room of the network (PD-047, G2b): a child of the NetLobby named room_<CODE> on the server and on the clients
## that joined it. It holds the `Players` container that its MultiplayerSpawner replicates (to the room's members only:
## the server makes each RemotePlayer visible to them) and the position RPC. No rules here: NetServer and NetClient
## listen to it.

## Server side: a client reported where its player stands.
signal position_submitted(peer_id: int, where: Vector2)

const REMOTE_PLAYER := preload("res://scenes/net/remote_player.tscn")

@onready var players: Node2D = $Players


## Client side: sends the local player's position to the server (unreliable: a newer one follows soon).
func send_position(where: Vector2) -> void:
	_submit_position.rpc_id(1, where)


## Server side: the replicated node of `peer_id`, or null.
func player_node(peer_id: int) -> RemotePlayer:
	return players.get_node_or_null(str(peer_id)) as RemotePlayer


## Server side: adds the node for a new peer; the spawner sends it to every client.
func spawn_player(peer_id: int, at: Vector2) -> RemotePlayer:
	var node := REMOTE_PLAYER.instantiate() as RemotePlayer
	node.name = str(peer_id)
	node.peer_id = peer_id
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
