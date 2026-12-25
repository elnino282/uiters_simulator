class_name NetRoom
extends Node2D
## One room of the network (PD-047, G2b): a child of the NetLobby named room_<CODE> on the server and on the clients
## that joined it. It holds the `Players` container that its MultiplayerSpawner replicates (to the room's members only:
## the server makes each RemotePlayer visible to them), the position RPC and the chat RPCs (G2c). No rules here:
## NetServer, ServerChat and NetClient listen to it.

## Server side: a client reported where its player stands.
signal position_submitted(peer_id: int, where: Vector2, sent_at: float)
## Server side: a member sent a chat message; `id` is the sender's own number for it (PD-097).
signal chat_submitted(peer_id: int, text: String, id: int)
## Server side: a member went into another level ("" is the campus; G5, PD-050).
signal level_submitted(peer_id: int, level_id: StringName)
## An empty seat ID releases the corresponding claim, including an in-flight request.
signal bench_submitted(peer_id: int, id: String, request: int)
signal bench_answered(request: int, error: String)
## Server side: a member's piano play started or continues (`playing`) at song time `at_ms`, or stopped (G7).
signal piano_session_submitted(peer_id: int, playing: bool, at_ms: int, song_key: String)
## Server side: a member sounded piano notes: [t_ms, midi, t_ms, midi, …].
signal piano_notes_submitted(peer_id: int, notes: PackedInt32Array)
## Client side: a member nearby plays the piano, or stopped.
signal piano_session_received(peer_id: int, playing: bool, at_ms: int, song_key: String)
signal piano_notes_received(peer_id: int, notes: PackedInt32Array)
## Server side: a member claps for the pianist who just finished (PD-094).
signal piano_clap_submitted(peer_id: int, pianist_id: int)
## Client side: a member nearby finished a song, and a member claps for it.
signal piano_finished_received(pianist_id: int)
signal piano_clap_received(pianist_id: int, clapper_id: int)
## Song tấu (PD-095): a member asks (PianoDuet.Ask; server side), and the server tells (PianoDuet.Tell; client side).
signal piano_duet_asked(peer_id: int, what: int, song_key: String)
signal piano_duet_received(what: int, other_id: int, other_name: String, song_key: String)
## Client side: a message of the room (the player's own included), or a system line.
## On the sender's own line `id` is the number it sent the message with; 0 on everybody else's.
signal chat_received(sender_id: int, display_name: String, text: String, id: int)
## Client side: the server did not take message `id`; `reason` says why ("" for an empty one).
signal chat_refused(id: int, reason: String)
signal system_received(text: String)

const REMOTE_PLAYER := preload("res://scenes/net/remote_player.tscn")
## Piano note batches a second (client), and the most notes one batch may carry (server).
const PIANO_SEND_RATE := 10.0
const PIANO_BATCH_NOTES := 16

@onready var players: Node2D = $Players
## The online versus match's RPCs (G9).
@onready var match: NetMatch = $Match
## Online badminton's RPCs: a second NetMatch, so the two games never hear each other (PD-101).
@onready var badminton: NetMatch = $Badminton
## Online pool's RPCs: a third NetMatch (PD-103).
@onready var pool: NetMatch = $Pool
@onready var football: NetMatch = $Football
## The classroom's RPCs (PD-067).
@onready var classroom: NetClassroom = $Classroom


## Client side: sends the local player's position to the server (unreliable: a newer one follows soon), with the time it
## was there on this machine's clock.
func send_position(where: Vector2, sent_at: float) -> void:
	_submit_position.rpc_id(1, where, sent_at)


## Client side: the local player is now in level `level_id` ("" is the campus).
func send_level(level_id: StringName) -> void:
	_submit_level.rpc_id(1, String(level_id))


@rpc("any_peer", "call_remote", "reliable")
func _submit_level(level_id: String) -> void:
	if multiplayer.is_server():
		level_submitted.emit(multiplayer.get_remote_sender_id(), StringName(level_id))


func send_bench(id: String, request: int) -> void:
	_submit_bench.rpc_id(1, id, request)


func answer_bench(peer_id: int, request: int, error: String) -> void:
	_bench_answer.rpc_id(peer_id, request, error)


@rpc("any_peer", "call_remote", "reliable")
func _submit_bench(id: String, request: int) -> void:
	if multiplayer.is_server():
		bench_submitted.emit(multiplayer.get_remote_sender_id(), id, request)


@rpc("authority", "call_remote", "reliable")
func _bench_answer(request: int, error: String) -> void:
	bench_answered.emit(request, error)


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
func _submit_position(where: Vector2, sent_at: float) -> void:
	if multiplayer.is_server():
		position_submitted.emit(multiplayer.get_remote_sender_id(), where, sent_at)


## Client side: sends a chat message to the server, which checks it and sends it back to the room.
func send_chat(text: String, id: int) -> void:
	_submit_chat.rpc_id(1, text, id)


## Server side: one room member receives a message.
func deliver_chat(peer_id: int, sender_id: int, display_name: String, text: String, id: int) -> void:
	_chat.rpc_id(peer_id, sender_id, display_name, text, id)


## Server side: the sender reads why its message `id` was not taken.
func deliver_refusal(peer_id: int, id: int, reason: String) -> void:
	_chat_refused.rpc_id(peer_id, id, reason)


## Server side: one room member receives a system line.
func deliver_system(peer_id: int, text: String) -> void:
	_system.rpc_id(peer_id, text)


@rpc("any_peer", "call_remote", "reliable")
func _submit_chat(text: String, id: int) -> void:
	if multiplayer.is_server():
		chat_submitted.emit(multiplayer.get_remote_sender_id(), text, id)


@rpc("authority", "call_remote", "reliable")
func _chat(sender_id: int, display_name: String, text: String, id: int) -> void:
	chat_received.emit(sender_id, display_name, text, id)


@rpc("authority", "call_remote", "reliable")
func _chat_refused(id: int, reason: String) -> void:
	chat_refused.emit(id, reason)


@rpc("authority", "call_remote", "reliable")
func _system(text: String) -> void:
	system_received.emit(text)


# --- piano (G7): the pianist's client → server → the members near the piano ---

func send_piano_session(playing: bool, at_ms: int, song_key: String) -> void:
	_submit_piano_session.rpc_id(1, playing, at_ms, song_key)


func send_piano_notes(notes: PackedInt32Array) -> void:
	_submit_piano_notes.rpc_id(1, notes)


func send_piano_duet(what: int, song_key: String) -> void:
	_submit_piano_duet.rpc_id(1, what, song_key)


func deliver_piano_duet(peer_id: int, what: int, other_id: int, other_name: String, song_key: String) -> void:
	_piano_duet.rpc_id(peer_id, what, other_id, other_name, song_key)


func send_piano_clap(pianist_id: int) -> void:
	_submit_piano_clap.rpc_id(1, pianist_id)


## Server side: one member hears about a pianist.
func deliver_piano_session(peer_id: int, pianist_id: int, playing: bool, at_ms: int, song_key: String) -> void:
	_piano_session.rpc_id(peer_id, pianist_id, playing, at_ms, song_key)


func deliver_piano_notes(peer_id: int, pianist_id: int, notes: PackedInt32Array) -> void:
	_piano_notes.rpc_id(peer_id, pianist_id, notes)


func deliver_piano_finished(peer_id: int, pianist_id: int) -> void:
	_piano_finished.rpc_id(peer_id, pianist_id)


func deliver_piano_clap(peer_id: int, pianist_id: int, clapper_id: int) -> void:
	_piano_clap.rpc_id(peer_id, pianist_id, clapper_id)


@rpc("any_peer", "call_remote", "reliable")
func _submit_piano_session(playing: bool, at_ms: int, song_key: String) -> void:
	if multiplayer.is_server():
		piano_session_submitted.emit(multiplayer.get_remote_sender_id(), playing, at_ms, song_key)


@rpc("any_peer", "call_remote", "reliable")
func _submit_piano_notes(notes: PackedInt32Array) -> void:
	if multiplayer.is_server():
		piano_notes_submitted.emit(multiplayer.get_remote_sender_id(), notes)


@rpc("authority", "call_remote", "reliable")
func _piano_session(pianist_id: int, playing: bool, at_ms: int, song_key: String) -> void:
	piano_session_received.emit(pianist_id, playing, at_ms, song_key)


@rpc("authority", "call_remote", "reliable")
func _piano_notes(pianist_id: int, notes: PackedInt32Array) -> void:
	piano_notes_received.emit(pianist_id, notes)


@rpc("any_peer", "call_remote", "reliable")
func _submit_piano_clap(pianist_id: int) -> void:
	if multiplayer.is_server():
		piano_clap_submitted.emit(multiplayer.get_remote_sender_id(), pianist_id)


@rpc("authority", "call_remote", "reliable")
func _piano_finished(pianist_id: int) -> void:
	piano_finished_received.emit(pianist_id)


@rpc("authority", "call_remote", "reliable")
func _piano_clap(pianist_id: int, clapper_id: int) -> void:
	piano_clap_received.emit(pianist_id, clapper_id)


@rpc("any_peer", "call_remote", "reliable")
func _submit_piano_duet(what: int, song_key: String) -> void:
	if multiplayer.is_server():
		piano_duet_asked.emit(multiplayer.get_remote_sender_id(), what, song_key)


@rpc("authority", "call_remote", "reliable")
func _piano_duet(what: int, other_id: int, other_name: String, song_key: String) -> void:
	piano_duet_received.emit(what, other_id, other_name, song_key)
