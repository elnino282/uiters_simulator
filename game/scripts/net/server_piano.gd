class_name ServerPiano
extends RefCounted
## The piano for the people nearby (G7, PD-051): the server passes a pianist's session (which song, where in it,
## playing or stopped) and the notes it sounds to the other room members in the same level, so they hear the play and
## see who plays. Only a player with an open piano round of that song, standing at the piano, is relayed
## (ServerScores), and only a few batches a second (RateLimit); the notes reach the pianist's open round only through
## notes(), whose own limit lets the batches of a stalled link in when they arrive together. A member who walks in
## during a play gets the session with the song time it has reached. Nothing is stored.
## The audience (PD-094): when the server saves a song a pianist finished, the others in the level are told and each
## may clap once in the next PianoRules.CLAP_SECONDS (plus CLAP_GRACE), unless the pianist plays again first. A clap
## goes to everyone in the level, the pianist included, but not across a block (PD-084), as the news of the song; a
## player whose chat is locked cannot clap.

## Note batches a pianist may send: a short burst, then twice the client's send rate.
const BURST := 6.0
## Batches the open round takes at once: all that a link can hold back before the client gives it up (NetClient sends
## PIANO_SEND_RATE a second and drops a silent connection after SILENCE_SECONDS).
const ROUND_BURST := NetRoom.PIANO_SEND_RATE * NetClient.SILENCE_SECONDS
## Seconds a clap may still travel after the listener's card is gone.
const CLAP_GRACE := 2.0

var lobby: NetLobby
var scores: ServerScores
## peer → room code, and room code → its members (NetServer.room_of / members).
var room_of: Callable
var members: Callable
## Seconds now (tests replace it).
var clock: Callable = RemotePlayer.now
## pianist peer → {code, key, at_ms, since, playing}.
var _sessions: Dictionary[int, Dictionary] = {}
## Whether two peers have a block between them (PD-084; NetServer sets it).
var blocked: Callable = func(_a: int, _b: int) -> bool: return false
## Until when a peer's chat is locked, in Unix seconds (PD-084; NetServer sets it).
var muted_until: Callable = func(_peer: int) -> int: return 0
## pianist peer → {until: seconds, clapped: {peer: true}}: a song just finished.
var _applause: Dictionary[int, Dictionary] = {}
## Song tấu (PD-095): the guest's peer → the host's, whose session carries the notes of both to the people nearby.
var _guests: Dictionary[int, int] = {}
var _limit := RateLimit.new(NetRoom.PIANO_SEND_RATE * 2.0, BURST)
var _round_limit := RateLimit.new(NetRoom.PIANO_SEND_RATE * 2.0, ROUND_BURST)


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
	if playing:
		_applause.erase(peer_id)
	for listener in _listeners(peer_id):
		lobby.room(code).deliver_piano_session(listener, peer_id, playing, at_ms, song_key)
	if not playing:
		_sessions.erase(peer_id)


## A member sounded notes: [t_ms, midi, …]. Dropped unless it is in that room, the batch is small and not too soon.
## Its open round of the piano keeps them (ServerScores.notes_heard, the only way there: SEC-H2), also the last batch
## of a play, which comes after the session ended; only while a session plays are they relayed to the people nearby,
## no more at once than BURST and none from before the song time the session went on at.
func notes(peer_id: int, batch: PackedInt32Array, code: String) -> void:
	if room_of.call(peer_id) != code or batch.is_empty() or batch.size() % 2 != 0 \
			or batch.size() > NetRoom.PIANO_BATCH_NOTES * 2 or not _round_limit.allow(peer_id, float(clock.call())):
		return
	scores.notes_heard(peer_id, batch)
	if not _limit.allow(peer_id, float(clock.call())):
		return
	var pianist: int = _guests.get(peer_id, peer_id)
	if not is_playing(pianist) or str(_sessions[pianist].code) != code:
		return
	if batch[batch.size() - 2] < int(_sessions[pianist].at_ms):
		return  # sent again after a lost connection: the people nearby would hear them all at once
	for listener in _listeners(pianist):
		if listener != peer_id:
			lobby.room(code).deliver_piano_notes(listener, pianist, batch)
	if pianist != peer_id:
		lobby.room(code).deliver_piano_notes(pianist, peer_id, batch)


## A Song tấu starts (ServerPianoDuet): the people nearby hear it as the host's play, with the notes of both.
func begin_duet(host: int, guest: int, song_key: String, at_ms: int) -> void:
	var code := str(room_of.call(host))
	_sessions[host] = {"code": code, "key": song_key, "at_ms": at_ms, "since": float(clock.call()), "playing": true, "guest": guest}
	_guests[guest] = host
	for listener in _listeners(host):
		if listener != guest:
			lobby.room(code).deliver_piano_session(listener, host, true, at_ms, song_key)


## One of a Song tấu stopped: the host's ends it for the people nearby.
func end_duet(peer_id: int) -> void:
	_guests.erase(peer_id)
	if _sessions.has(peer_id) and _sessions[peer_id].has("guest"):
		_guests.erase(int(_sessions[peer_id].guest))
		session(peer_id, false, 0, str(_sessions[peer_id].key), str(_sessions[peer_id].code))


## The server saved a round (ServerScores.round_recorded): a piano song finished, the people nearby may clap.
func round_recorded(peer_id: int, game: String, _info: Dictionary) -> void:
	if game != PianoRules.GAME_ID:
		return
	_applause[peer_id] = {"until": float(clock.call()) + PianoRules.CLAP_SECONDS + CLAP_GRACE, "clapped": {}}
	for listener in _listeners(peer_id):
		if bool(blocked.call(peer_id, listener)):
			continue
		lobby.room(str(room_of.call(peer_id))).deliver_piano_finished(listener, peer_id)


## A member claps for `pianist_id`. Dropped unless that pianist finished a song in the member's level a moment ago and
## the member has not clapped for it yet.
func clap(peer_id: int, pianist_id: int, code: String) -> void:
	var applause: Dictionary = _applause.get(pianist_id, {})
	if applause.is_empty() or float(clock.call()) > float(applause.until) or applause.clapped.has(peer_id) \
			or room_of.call(peer_id) != code or not peer_id in _listeners(pianist_id) or bool(blocked.call(peer_id, pianist_id)) \
			or int(muted_until.call(peer_id)) > int(Time.get_unix_time_from_system()):
		return
	applause.clapped[peer_id] = true
	for member: int in _listeners(pianist_id) + [pianist_id]:
		if member == peer_id or not bool(blocked.call(peer_id, member)):
			lobby.room(code).deliver_piano_clap(member, pianist_id, peer_id)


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
	_applause.erase(peer_id)
	_limit.forget(peer_id)
	_round_limit.forget(peer_id)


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
