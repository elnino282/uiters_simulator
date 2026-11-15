class_name NetLobby
extends Node2D
## Root of the network branch on the server and on every client (G2b, PD-047): each room is a NetRoom child named
## room_<CODE> ("room_UIT" for the shared room). The server holds every room; a client holds only the room it joined,
## added before the server spawns anyone in it, so replicated paths match. The lobby RPCs below are the join protocol;
## NetServer decides (RoomRules) and NetClient relays the answers. No rules or state of its own.

## Server side.
signal rooms_requested(peer_id: int)
signal join_requested(peer_id: int, display_name: String, code: String, create: bool, listed: bool)
signal room_ready(peer_id: int, code: String)
## Client side.
signal room_info_received(count: int, names: PackedStringArray)
signal joined(code: String, room: NetRoom)
signal refused(reason: RoomRules.Refusal)
signal member_count_changed(count: int)

const ROOM_SCENE := preload("res://scenes/net/net_room.tscn")
const PREFIX := "room_"


static func room_name(code: String) -> String:
	return PREFIX + code


func room(code: String) -> NetRoom:
	return get_node_or_null(room_name(code)) as NetRoom


## Adds the room node for `code` if it is not there yet.
func ensure_room(code: String) -> NetRoom:
	var existing := room(code)
	if existing != null:
		return existing
	var node := ROOM_SCENE.instantiate() as NetRoom
	node.name = room_name(code)
	add_child(node, true)
	return node


func remove_room(code: String) -> void:
	var node := room(code)
	if node != null:
		remove_child(node)
		node.queue_free()


# --- client → server ---

func request_rooms() -> void:
	_request_rooms.rpc_id(1)


func request_join(display_name: String, code: String) -> void:
	_join.rpc_id(1, display_name, code, false, false)


func request_create(display_name: String, listed: bool) -> void:
	_join.rpc_id(1, display_name, "", true, listed)


@rpc("any_peer", "call_remote", "reliable")
func _request_rooms() -> void:
	if multiplayer.is_server():
		rooms_requested.emit(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _join(display_name: String, code: String, create: bool, listed: bool) -> void:
	if multiplayer.is_server():
		join_requested.emit(multiplayer.get_remote_sender_id(), display_name, code, create, listed)


@rpc("any_peer", "call_remote", "reliable")
func _room_ready(code: String) -> void:
	if multiplayer.is_server():
		room_ready.emit(multiplayer.get_remote_sender_id(), code)


# --- server → client ---

func send_room_info(peer_id: int, count: int, names: PackedStringArray) -> void:
	_room_info.rpc_id(peer_id, count, names)


func send_joined(peer_id: int, code: String, count: int) -> void:
	_joined.rpc_id(peer_id, code, count)


func send_refused(peer_id: int, reason: RoomRules.Refusal) -> void:
	_refused.rpc_id(peer_id, reason)


func send_member_count(peer_id: int, count: int) -> void:
	_member_count.rpc_id(peer_id, count)


@rpc("authority", "call_remote", "reliable")
func _room_info(count: int, names: PackedStringArray) -> void:
	room_info_received.emit(count, names)


## The client adds the room first, then tells the server it is ready for spawns.
@rpc("authority", "call_remote", "reliable")
func _joined(code: String, count: int) -> void:
	for child in get_children():
		if child is NetRoom and child.name != room_name(code):
			remove_child(child)
			child.queue_free()
	var node := ensure_room(code)
	_room_ready.rpc_id(1, code)
	joined.emit(code, node)
	member_count_changed.emit(count)


@rpc("authority", "call_remote", "reliable")
func _refused(reason: int) -> void:
	refused.emit(reason as RoomRules.Refusal)


@rpc("authority", "call_remote", "reliable")
func _member_count(count: int) -> void:
	member_count_changed.emit(count)
