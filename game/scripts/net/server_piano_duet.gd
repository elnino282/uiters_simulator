class_name ServerPianoDuet
extends RefCounted
## Song tấu on the server (PD-095). A member at the piano opens a duet of a song and waits (one waiting per room); the
## others in the level are told, and one of them at the piano joins: both are told to start, and from then on each
## client plays the song by its own clock, so nobody ever waits for the other. The notes of both go through ServerPiano
## to each other and to the people nearby. When one leaves, disconnects or changes level, the other is told and its
## client plays the missing phrases. Nothing is scored or stored.

## Opening and joining: a short burst, then one every few seconds (each opening is told to the whole level).
const RATE := 0.25
const BURST := 3.0

var lobby: NetLobby
var scores: ServerScores
var piano: ServerPiano
var room_of: Callable
var members: Callable
var name_of: Callable
## Whether two peers have a block between them (PD-084).
var blocked: Callable = func(_a: int, _b: int) -> bool: return false
## Seconds now (tests replace it).
var clock: Callable = RemotePlayer.now
## Room code → {host, key}: someone waits for a partner.
var _waiting: Dictionary[String, Dictionary] = {}
## Peer → its partner while a duet plays (0: the partner's play is over).
var _partners: Dictionary[int, int] = {}
var _limit := RateLimit.new(RATE, BURST)


func _init(duet_lobby: NetLobby, server_scores: ServerScores, server_piano: ServerPiano, peer_room: Callable,
		room_members: Callable, peer_name: Callable) -> void:
	lobby = duet_lobby
	scores = server_scores
	piano = server_piano
	room_of = peer_room
	members = room_members
	name_of = peer_name


func is_waiting(peer_id: int) -> bool:
	var code := str(room_of.call(peer_id))
	return _waiting.has(code) and int(_waiting[code].host) == peer_id


func partner_of(peer_id: int) -> int:
	return _partners.get(peer_id, 0)


func ask(peer_id: int, what: int, song_key: String, code: String) -> void:
	if room_of.call(peer_id) != code:
		return
	match what:
		PianoDuet.Ask.OPEN:
			_open(peer_id, song_key, code)
		PianoDuet.Ask.JOIN:
			_join(peer_id, code)
		PianoDuet.Ask.LEAVE:
			peer_left(peer_id)
		PianoDuet.Ask.DONE:
			_part_over(peer_id)


## A member came into a level: it hears about the duet waiting there.
func member_arrived(peer_id: int) -> void:
	var code := str(room_of.call(peer_id))
	if _waiting.has(code):
		var host := int(_waiting[code].host)
		if peer_id in _others(host):
			_tell(peer_id, PianoDuet.Tell.OFFER, host, str(_waiting[code].key))


## The peer left the duet, the level, the room or the server.
func peer_left(peer_id: int) -> void:
	var code := _code_waiting(peer_id)
	if not code.is_empty():
		_waiting.erase(code)
		# Everyone in the room: the host may be out of the level already.
		for member: int in members.call(code):
			if member != peer_id:
				_tell(member, PianoDuet.Tell.CLOSED, peer_id, "")
	var partner := partner_of(peer_id)
	_part_over(peer_id)
	if partner != 0:
		_tell(partner, PianoDuet.Tell.LEFT, peer_id, "")


func forget(peer_id: int) -> void:
	peer_left(peer_id)
	_limit.forget(peer_id)


func _open(peer_id: int, song_key: String, code: String) -> void:
	if is_waiting(peer_id):
		return
	# The limit comes before chart_of, which reads and parses the song's file.
	if _waiting.has(code) or _partners.has(peer_id) or not _at_piano(peer_id) or not _limit.allow(peer_id, float(clock.call())) \
			or PianoDuet.chart_of(song_key) == null:
		_tell(peer_id, PianoDuet.Tell.REFUSED, 0, song_key)
		return
	_waiting[code] = {"host": peer_id, "key": song_key}
	_tell(peer_id, PianoDuet.Tell.WAITING, peer_id, song_key)
	for member in _others(peer_id):
		_tell(member, PianoDuet.Tell.OFFER, peer_id, song_key)


func _join(peer_id: int, code: String) -> void:
	var host := int(_waiting.get(code, {}).get("host", 0))
	if host == 0 or host == peer_id or _partners.has(peer_id) or not _at_piano(peer_id) or bool(blocked.call(peer_id, host)):
		_tell(peer_id, PianoDuet.Tell.REFUSED, 0, "")
		return
	var key := str(_waiting[code].key)
	_waiting.erase(code)
	for member: int in members.call(code):
		if member != host and member != peer_id:
			_tell(member, PianoDuet.Tell.CLOSED, host, "")
	_partners[host] = peer_id
	_partners[peer_id] = host
	var run := PianoRun.duet(PianoDuet.chart_of(key), StringName(key.get_slice(":", 1)), 0)
	piano.begin_duet(host, peer_id, key, run.start_ms())
	_tell(host, PianoDuet.Tell.FIRST, peer_id, key)
	_tell(peer_id, PianoDuet.Tell.SECOND, host, key)


## The peer's play is over (it ended or it left): the other, if still there, plays on alone.
func _part_over(peer_id: int) -> void:
	var partner := partner_of(peer_id)
	_partners.erase(peer_id)
	if partner != 0:
		_partners[partner] = 0
	piano.end_duet(peer_id)


func _code_waiting(peer_id: int) -> String:
	for code: String in _waiting:
		if int(_waiting[code].host) == peer_id:
			return code
	return ""


func _at_piano(peer_id: int) -> bool:
	var node := scores._node(peer_id)
	var game := scores.games[PianoRules.GAME_ID] as PianoScoreGame
	return node != null and game.places.areas.keys().any(func(place: StringName) -> bool: return game.is_at(node, String(place)))


## The members in the peer's level, without it and without those with a block between them.
func _others(peer_id: int) -> Array[int]:
	var result: Array[int] = []
	for member in piano._listeners(peer_id):
		if not bool(blocked.call(peer_id, member)):
			result.append(member)
	return result


func _tell(peer_id: int, what: PianoDuet.Tell, other: int, song_key: String) -> void:
	var room := lobby.room(str(room_of.call(peer_id)))
	if room != null:
		room.deliver_piano_duet(peer_id, what, other, str(name_of.call(other)) if other != 0 else "", song_key)
