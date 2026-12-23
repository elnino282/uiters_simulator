class_name NetMatchLobby
extends Node
## PD-115. Both seats have this path even when they belong to different campus rooms.
signal requested(peer: int, action: int, value: String, target: int, game: String)
signal moved(peer: int, round_id: int, seq: int, tick: int, paddle: int)
signal received(kind: StringName, data: Dictionary)

## AWAY (target 1 or 0): the player's tab is hidden, or shown again, while it has a seat at a waiting table (PX-26).
enum Action { CREATE, JOIN, INVITE, ROTATE, KICK, READY, START, LEAVE, REMATCH, ACCEPT, DECLINE, CANCEL, BUSY, RANKED, LOCAL, BOARD, AWAY }

const PP := "pingpong"
const POOL := "pool"
const FOOTBALL := "football"
const BADMINTON := "badminton"
const BASKETBALL := EloRules.GAME_ID
const NAMES := {FOOTBALL: "Bóng đá", PP: "Bóng bàn", POOL: "Bida", BADMINTON: "Cầu lông", BASKETBALL: "Bóng rổ"}


func request(action: Action, value: String = "", target: int = 0, game: String = PP) -> void:
	_request.rpc_id(1, action, value, target, game)


func move(round_id: int, seq: int, tick: int, paddle: int) -> void:
	_move.rpc_id(1, round_id, seq, tick, paddle)


func deliver(peer: int, kind: StringName, data: Dictionary) -> void:
	if peer == 0:
		return  # a seat held for a player whose connection dropped
	# A socket can already be closing one physics frame before peer_disconnected.
	var transport := multiplayer.multiplayer_peer as WebSocketMultiplayerPeer
	if transport != null:
		var socket := transport.get_peer(peer)
		if socket == null or socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
			return
	_message.rpc_id(peer, kind, data)


@rpc("any_peer", "call_remote", "reliable")
func _request(action: int, value: String, target: int, game: String) -> void:
	if multiplayer.is_server() and value.length() <= 32 and NAMES.has(game):
		requested.emit(multiplayer.get_remote_sender_id(), action, value, target, game)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _move(round_id: int, seq: int, tick: int, paddle: int) -> void:
	if multiplayer.is_server():
		moved.emit(multiplayer.get_remote_sender_id(), round_id, seq, tick, paddle)


@rpc("authority", "call_remote", "reliable")
func _message(kind: StringName, data: Dictionary) -> void:
	received.emit(kind, data)
