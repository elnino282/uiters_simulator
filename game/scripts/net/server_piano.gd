class_name ServerPiano
extends RefCounted
## The piano for the people nearby (G7, PD-051): the server passes a pianist's session (which song, where in it,
## playing or stopped) and the notes it sounds to the other room members in the same level, so they hear the play and
## see who plays. Only a player with an open piano round of that song, standing at the piano, is relayed
## (ServerScores), and only a few batches a second (RateLimit). A member who walks in during a play gets the session
## with the song time it has reached. Nothing is stored.

## Note batches a pianist may send: a short burst, then twice the client's send rate.
const BURST := 6.0

var lobby: NetLobby
var scores: ServerScores
## peer → room code, and room code → its members (NetServer.room_of / members).
var room_of: Callable
var members: Callable
## Seconds now (tests replace it).
var clock: Callable = RemotePlayer.now
## pianist peer → {code, key, at_ms, since, playing}.
var _sessions: Dictionary[int, Dictionary] = {}
var _limit := RateLimit.new(NetRoom.PIANO_SEND_RATE * 2.0, BURST)


func _init(piano_lobby: NetLobby, server_scores: ServerScores, peer_room: Callable, room_members: Callable) -> void:
	lobby = piano_lobby
	scores = server_scores
	room_of = peer_room
	members = room_members


func is_playing(peer_id: int) -> bool:
	return _sessions.has(peer_id) and bool(_sessions[peer_id].playing)


## A member's play started or continues at song time `at_ms` (`playing`), or paused or ended.
func session(peer_id: int, playing: bool, at_ms: int, song_key: String, code: String) -> void:
	if room_of.call(peer_id) != code:
		return
	if playing and not _may_play(peer_id, song_key):
		return
	if not playing and not _sessions.has(peer_id):
		return
	_sessions[peer_id] = {"code": code, "key": song_key, "at_ms": at_ms, "since": float(clock.call()), "playing": playing}
	for listener in _listeners(peer_id):
		lobby.room(code).deliver_piano_session(listener, peer_id, playing, at_ms, song_key)
	if not playing:
		_sessions.erase(peer_id)


## A pianist sounded notes: [t_ms, midi, …]. Dropped unless a session is playing, the batch is small and not too soon.
func notes(peer_id: int, batch: PackedInt32Array, code: String) -> void:
	if not is_playing(peer_id) or str(_sessions[peer_id].code) != code or batch.is_empty() or batch.size() % 2 != 0 \
			or batch.size() > NetRoom.PIANO_BATCH_NOTES * 2 or not _limit.allow(peer_id, float(clock.call())):
		return
	for listener in _listeners(peer_id):
		lobby.room(code).deliver_piano_notes(listener, peer_id, batch)


## A member came into a level: it hears the plays already running there.
func member_arrived(peer_id: int) -> void:
	var node := scores._node(peer_id)
	if node == null:
		return
	for pianist: int in _sessions:
		var entry := _sessions[pianist]
		var other := scores._node(pianist)
		if pianist == peer_id or not bool(entry.playing) or other == null or str(entry.code) != room_of.call(peer_id) \
				or other.level_id != node.level_id:
			continue
		var at_ms := int(entry.at_ms) + int((float(clock.call()) - float(entry.since)) * 1000.0)
		lobby.room(str(entry.code)).deliver_piano_session(peer_id, pianist, true, at_ms, str(entry.key))


## The peer left its room or the server: its play ends for the listeners.
func forget(peer_id: int) -> void:
	if _sessions.has(peer_id):
		var entry := _sessions[peer_id]
		_sessions.erase(peer_id)
		var room := lobby.room(str(entry.code))
		if room != null:
			for listener: int in members.call(str(entry.code)):
				if listener != peer_id:
					room.deliver_piano_session(listener, peer_id, false, 0, str(entry.key))
	_limit.forget(peer_id)


func _may_play(peer_id: int, song_key: String) -> bool:
	var place := scores.open_place(peer_id, PianoRules.GAME_ID, song_key)
	var node := scores._node(peer_id)
	return not place.is_empty() and node != null and scores.games[PianoRules.GAME_ID].is_at(node, place)


## The other members of the pianist's room who are in the pianist's level.
func _listeners(peer_id: int) -> Array[int]:
	var result: Array[int] = []
	var node := scores._node(peer_id)
	if node == null:
		return result
	for member: int in members.call(str(room_of.call(peer_id))):
		var other := scores._node(member)
		if member != peer_id and other != null and other.level_id == node.level_id:
			result.append(member)
	return result
