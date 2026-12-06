class_name PianoListener
extends Node
## Hearing someone else play the piano (G7, PD-051). The server sends the pianist's session (song, difficulty, song
## time) and the notes it hits to the room members in the same level. For each pianist this keeps a PianoClock set
## DELAY_MS behind the pianist's song time, so notes that arrive in uneven batches still sound in rhythm: the notes
## the pianist hit come from the relay, the notes the game plays by itself come from this client's copy of the chart.
## Everything is quieter than one's own play. It also marks the pianist's RemotePlayer so its proxy sits at the piano.
## Going into another level stops every play heard: the server sends them again on the way back in.

## How far behind the pianist a listener hears (milliseconds): covers the batching and the network.
const DELAY_MS := 150
const VOLUME_DB := -9.0
const BACKING_DB := -15.0

## The monotonic clock (microseconds); tests give their own.
var now_usec: Callable = Time.get_ticks_usec
## Notes sounded so far (tests).
var played: int = 0
var _net: NetClient
var _voices := PianoVoices.new()
## pianist peer → {clock, backing: Array[Vector3i], cursor, notes: Array[Vector2i] waiting}.
var _plays: Dictionary[int, Dictionary] = {}


func _ready() -> void:
	add_child(_voices)


func bind(net: NetClient) -> void:
	_net = net
	net.piano_session_received.connect(_on_session)
	net.piano_notes_received.connect(_on_notes)
	net.disconnected.connect(_stop_all)
	net.level_changed.connect(func(_level: StringName) -> void: _stop_all())


func is_hearing(peer_id: int) -> bool:
	return _plays.has(peer_id)


func _on_session(peer_id: int, playing: bool, at_ms: int, song_key: String) -> void:
	if not playing:
		_stop(peer_id)
		return
	var parts := song_key.split(":")
	var chart := PianoChart.load_song(StringName(parts[0])) if parts.size() == 2 else null
	if chart == null or not chart.has_difficulty(StringName(parts[1])):
		return
	var clock := PianoClock.new()
	clock.start(now_usec.call(), at_ms - DELAY_MS)
	var backing := chart.backing(StringName(parts[1]))
	var cursor := 0
	while cursor < backing.size() and backing[cursor].x < at_ms:
		cursor += 1
	_plays[peer_id] = {"clock": clock, "backing": backing, "cursor": cursor, "notes": [] as Array[Vector2i]}
	_mark(peer_id, true)


func _on_notes(peer_id: int, batch: PackedInt32Array) -> void:
	if not _plays.has(peer_id):
		return
	var waiting: Array[Vector2i] = _plays[peer_id].notes
	for index in range(0, batch.size() - 1, 2):
		waiting.append(Vector2i(batch[index], batch[index + 1]))


func _process(_delta: float) -> void:
	var now: int = now_usec.call()
	for peer_id: int in _plays:
		var play := _plays[peer_id]
		var at := (play.clock as PianoClock).song_ms(now)
		var backing: Array[Vector3i] = play.backing
		var cursor: int = play.cursor
		while cursor < backing.size() and backing[cursor].x <= at:
			_sound(backing[cursor].y, BACKING_DB)
			cursor += 1
		play.cursor = cursor
		var waiting: Array[Vector2i] = play.notes
		while not waiting.is_empty() and waiting[0].x <= at:
			_sound(waiting[0].y, VOLUME_DB)
			waiting.pop_front()


func _sound(midi: int, volume_db: float) -> void:
	_voices.play(midi, volume_db)
	played += 1


func _stop(peer_id: int) -> void:
	_plays.erase(peer_id)
	_mark(peer_id, false)


func _stop_all() -> void:
	for peer_id: int in _plays.keys():
		_stop(peer_id)


## The pianist's node in the room shows it is playing (its proxy sits).
func _mark(peer_id: int, on: bool) -> void:
	var node := _net.room.player_node(peer_id) if _net != null and _net.room != null else null
	if node != null:
		node.playing_piano = on
