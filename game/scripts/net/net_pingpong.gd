class_name NetPingpong
extends Node
## PD-114. Both seats have this path even when they belong to different campus rooms.
signal requested(peer: int, action: int, value: String, target: int)
signal moved(peer: int, round_id: int, seq: int, tick: int, paddle: int)
signal received(kind: StringName, data: Dictionary)

enum Action { CREATE, JOIN, INVITE, ROTATE, KICK, READY, START, LEAVE, REMATCH, ACCEPT, DECLINE, CANCEL, BUSY }


func request(action: Action, value: String = "", target: int = 0) -> void:
	_request.rpc_id(1, action, value, target)


func move(round_id: int, seq: int, tick: int, paddle: int) -> void:
	_move.rpc_id(1, round_id, seq, tick, paddle)


func deliver(peer: int, kind: StringName, data: Dictionary) -> void:
	# A socket can already be closing one physics frame before peer_disconnected.
	var transport := multiplayer.multiplayer_peer as WebSocketMultiplayerPeer
	if transport != null:
		var socket := transport.get_peer(peer)
		if socket == null or socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
			return
	_message.rpc_id(peer, kind, data)


@rpc("any_peer", "call_remote", "reliable")
func _request(action: int, value: String, target: int) -> void:
	if multiplayer.is_server() and value.length() <= 32:
		requested.emit(multiplayer.get_remote_sender_id(), action, value, target)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _move(round_id: int, seq: int, tick: int, paddle: int) -> void:
	if multiplayer.is_server():
		moved.emit(multiplayer.get_remote_sender_id(), round_id, seq, tick, paddle)


@rpc("authority", "call_remote", "reliable")
func _message(kind: StringName, data: Dictionary) -> void:
	received.emit(kind, data)
