class_name NetMatch
extends Node
## The online versus match on the wire (G9, PD-055): a child named "Match" of every NetRoom, so its RPC paths are the
## same on the server and on the clients of that room. Client → server: the lobby (open, team, ready, start, leave,
## watch, invite), the player's Intents during a match and a request for its rating. Server → client: the lobby's
## state, the start (or the return to a seat) with a first snapshot, snapshots, events, the result, refusals and
## invitations. No rules here: ServerMatches listens on the server, VersusWiring on the client. Structured payloads
## are JSON text.

## Server side.
signal open_requested(peer_id: int, court: String, mode: String)
signal team_requested(peer_id: int, team: int)
signal ready_requested(peer_id: int, on: bool)
signal start_requested(peer_id: int)
signal leave_requested(peer_id: int)
signal spectate_requested(peer_id: int, court: String, on: bool)
signal invite_requested(peer_id: int, target: int)
signal rating_requested(peer_id: int)
signal input_received(peer_id: int, first_seq: int, view_tick: int, packed: PackedInt32Array)
## Client side.
signal lobby_received(state: Dictionary)
signal started(info: Dictionary, snapshot: PackedByteArray)
signal snapshot_received(ack_seq: int, tick: int, bytes: PackedByteArray)
signal event_received(tick: int, kind: StringName, a: int, b: int)
signal ended(result: Dictionary)
signal refused(reason: int)
signal invited(from: int, from_name: String, court: String, mode: String)
signal rating_received(rating: Dictionary)


# --- client → server ---

func open(court: StringName, mode: StringName) -> void:
	_open.rpc_id(1, String(court), String(mode))


func choose_team(team: int) -> void:
	_team.rpc_id(1, team)


func set_ready(on: bool) -> void:
	_ready_state.rpc_id(1, on)


func start() -> void:
	_start.rpc_id(1)


func leave() -> void:
	_leave.rpc_id(1)


func spectate(court: StringName, on: bool) -> void:
	_spectate.rpc_id(1, String(court), on)


func invite(target: int) -> void:
	_invite.rpc_id(1, target)


func request_rating() -> void:
	_request_rating.rpc_id(1)


func send_input(first_seq: int, view_tick: int, packed: PackedInt32Array) -> void:
	_input_rpc.rpc_id(1, first_seq, view_tick, packed)


@rpc("any_peer", "call_remote", "reliable")
func _open(court: String, mode: String) -> void:
	if multiplayer.is_server():
		open_requested.emit(multiplayer.get_remote_sender_id(), court, mode)


@rpc("any_peer", "call_remote", "reliable")
func _team(team: int) -> void:
	if multiplayer.is_server():
		team_requested.emit(multiplayer.get_remote_sender_id(), team)


@rpc("any_peer", "call_remote", "reliable")
func _ready_state(on: bool) -> void:
	if multiplayer.is_server():
		ready_requested.emit(multiplayer.get_remote_sender_id(), on)


@rpc("any_peer", "call_remote", "reliable")
func _start() -> void:
	if multiplayer.is_server():
		start_requested.emit(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _leave() -> void:
	if multiplayer.is_server():
		leave_requested.emit(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _spectate(court: String, on: bool) -> void:
	if multiplayer.is_server():
		spectate_requested.emit(multiplayer.get_remote_sender_id(), court, on)


@rpc("any_peer", "call_remote", "reliable")
func _invite(target: int) -> void:
	if multiplayer.is_server():
		invite_requested.emit(multiplayer.get_remote_sender_id(), target)


@rpc("any_peer", "call_remote", "reliable")
func _request_rating() -> void:
	if multiplayer.is_server():
		rating_requested.emit(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _input_rpc(first_seq: int, view_tick: int, packed: PackedInt32Array) -> void:
	if multiplayer.is_server():
		input_received.emit(multiplayer.get_remote_sender_id(), first_seq, view_tick, packed)


# --- server → client ---

## Server side: sends what a ServerMatch (or ServerMatches) has for `peer_id`.
func deliver(peer_id: int, kind: StringName, payload: Array) -> void:
	match kind:
		&"lobby":
			_lobby.rpc_id(peer_id, JSON.stringify(payload[0]))
		&"started":
			_started.rpc_id(peer_id, JSON.stringify(payload[0]), payload[1])
		&"snapshot":
			_snapshot.rpc_id(peer_id, payload[0], payload[1], payload[2])
		&"event":
			_event.rpc_id(peer_id, payload[0], String(payload[1]), payload[2], payload[3])
		&"ended":
			_ended.rpc_id(peer_id, JSON.stringify(payload[0]))
		&"refused":
			_refused.rpc_id(peer_id, payload[0])
		&"invited":
			_invited.rpc_id(peer_id, payload[0], payload[1], payload[2], payload[3])
		&"rating":
			_rating.rpc_id(peer_id, JSON.stringify(payload[0]))


@rpc("authority", "call_remote", "reliable")
func _lobby(state_json: String) -> void:
	var state: Variant = JSON.parse_string(state_json)
	if state is Dictionary:
		lobby_received.emit(state)


@rpc("authority", "call_remote", "reliable")
func _started(info_json: String, snapshot: PackedByteArray) -> void:
	var info: Variant = JSON.parse_string(info_json)
	if info is Dictionary:
		started.emit(info, snapshot)


@rpc("authority", "call_remote", "unreliable_ordered")
func _snapshot(ack_seq: int, tick: int, bytes: PackedByteArray) -> void:
	snapshot_received.emit(ack_seq, tick, bytes)


@rpc("authority", "call_remote", "reliable")
func _event(tick: int, kind: String, a: int, b: int) -> void:
	event_received.emit(tick, StringName(kind), a, b)


@rpc("authority", "call_remote", "reliable")
func _ended(result_json: String) -> void:
	var result: Variant = JSON.parse_string(result_json)
	if result is Dictionary:
		ended.emit(result)


@rpc("authority", "call_remote", "reliable")
func _refused(reason: int) -> void:
	refused.emit(reason)


@rpc("authority", "call_remote", "reliable")
func _invited(from: int, from_name: String, court: String, mode: String) -> void:
	invited.emit(from, from_name, court, mode)


@rpc("authority", "call_remote", "reliable")
func _rating(rating_json: String) -> void:
	var rating: Variant = JSON.parse_string(rating_json)
	if rating is Dictionary:
		rating_received.emit(rating)
