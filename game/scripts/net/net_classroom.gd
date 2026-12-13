class_name NetClassroom
extends Node
## PD-111. The sender is supplied by MultiplayerAPI.
signal sit_requested(peer_id: int, seat: int)
signal stand_requested(peer_id: int)
signal action_requested(peer_id: int, run: int, number: int, action: int, value: int)
signal state_requested(peer_id: int)
signal received(kind: StringName, payload: Dictionary)

const KINDS := [&"state", &"teacher", &"refused"]


func sit(seat: int) -> void:
	_sit.rpc_id(1, seat)


func stand() -> void:
	_stand.rpc_id(1)


func request_state() -> void:
	_request_state.rpc_id(1)


func act(run: int, number: int, action: int, value: int) -> void:
	_act.rpc_id(1, run, number, action, value)


@rpc("any_peer", "call_remote", "reliable")
func _act(run: int, number: int, action: int, value: int) -> void:
	if multiplayer.is_server():
		action_requested.emit(multiplayer.get_remote_sender_id(), run, number, action, value)


@rpc("any_peer", "call_remote", "reliable")
func _sit(seat: int) -> void:
	if multiplayer.is_server():
		sit_requested.emit(multiplayer.get_remote_sender_id(), seat)


@rpc("any_peer", "call_remote", "reliable")
func _stand() -> void:
	if multiplayer.is_server():
		stand_requested.emit(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if multiplayer.is_server():
		state_requested.emit(multiplayer.get_remote_sender_id())


# --- server → client ---

## Server side: sends a ClassSession message to `peer_id`.
func deliver(peer_id: int, kind: StringName, payload: Dictionary) -> void:
	if KINDS.has(kind):
		_receive.rpc_id(peer_id, String(kind), JSON.stringify(payload))


@rpc("authority", "call_remote", "reliable")
func _receive(kind: String, payload_json: String) -> void:
	var payload: Variant = JSON.parse_string(payload_json)
	if KINDS.has(StringName(kind)) and payload is Dictionary:
		received.emit(StringName(kind), payload)
