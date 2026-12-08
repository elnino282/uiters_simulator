class_name NetClassroom
extends Node
## The classroom on the wire (PD-067): a child named "Classroom" of every NetRoom, so its RPC paths are the same on
## the server and on the clients of that room (like NetMatch). Client → server: sit on a seat, stand up, answer a
## question, ask for the room's state, ask to start now, raise a hand and guess (round 2). Server → client: the state
## (seats and phase), the question, its answers, the answered count, the hands up, the turn, the pass, the guesses,
## the reveal, the board, the result, refusals and whether what the player did counts, each a Dictionary sent as JSON text. No rules
## here: ServerClassroom listens on the server, ClassroomWiring on the client.

## Server side.
signal sit_requested(peer_id: int, seat: int)
signal stand_requested(peer_id: int)
signal answer_received(peer_id: int, number: int, choice: int)
signal state_requested(peer_id: int)
signal start_requested(peer_id: int)
## Round 2 (C4): a hand goes up for question `number`; a Right/Wrong guess on its turn `order` (1 or 2).
signal hand_raised(peer_id: int, number: int)
signal guess_received(peer_id: int, number: int, order: int, right: bool)
## The roll call (C6): a called player answers "Có!".
signal present_received(peer_id: int)
## Client side: `kind` is one of KINDS.
signal received(kind: StringName, payload: Dictionary)

const KINDS: Array[StringName] = [&"state", &"question", &"choices", &"progress", &"reveal", &"board", &"result", &"refused",
		&"hands", &"turn", &"pass", &"guesses", &"teacher", &"roll_call", &"podium", &"heard"]


# --- client → server ---

func sit(seat: int) -> void:
	_sit.rpc_id(1, seat)


func stand() -> void:
	_stand.rpc_id(1)


func answer(number: int, choice: int) -> void:
	_answer.rpc_id(1, number, choice)


func request_state() -> void:
	_request_state.rpc_id(1)


## Vào học ngay: asks to start the lesson without waiting for the lobby's countdown.
func start_now() -> void:
	_start_now.rpc_id(1)


## Round 2: raises a hand for the question being asked.
func raise_hand(number: int) -> void:
	_raise_hand.rpc_id(1, number)


## Round 2: guesses whether the one answering question `number` gets it right.
func guess(number: int, order: int, right: bool) -> void:
	_guess.rpc_id(1, number, order, right)


## The roll call: answers "Có!".
func present() -> void:
	_present.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _present() -> void:
	if multiplayer.is_server():
		present_received.emit(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _raise_hand(number: int) -> void:
	if multiplayer.is_server():
		hand_raised.emit(multiplayer.get_remote_sender_id(), number)


@rpc("any_peer", "call_remote", "reliable")
func _guess(number: int, order: int, right: bool) -> void:
	if multiplayer.is_server():
		guess_received.emit(multiplayer.get_remote_sender_id(), number, order, right)


@rpc("any_peer", "call_remote", "reliable")
func _sit(seat: int) -> void:
	if multiplayer.is_server():
		sit_requested.emit(multiplayer.get_remote_sender_id(), seat)


@rpc("any_peer", "call_remote", "reliable")
func _stand() -> void:
	if multiplayer.is_server():
		stand_requested.emit(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _answer(number: int, choice: int) -> void:
	if multiplayer.is_server():
		answer_received.emit(multiplayer.get_remote_sender_id(), number, choice)


@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if multiplayer.is_server():
		state_requested.emit(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _start_now() -> void:
	if multiplayer.is_server():
		start_requested.emit(multiplayer.get_remote_sender_id())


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
