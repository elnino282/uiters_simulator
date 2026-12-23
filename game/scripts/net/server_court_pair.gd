class_name ServerCourtPair
extends RefCounted
## PD-115. Two seats already agreed in the shared lobby. The original court
## simulations still decide every input, disconnect deadline and result.
signal finished(result: Dictionary)

const MODE := &"friend_1v1"
var _game: String
var _rated: bool
var _lobby: NetLobby
var _room_of: Callable
var simulation: Variant  # ServerMatch, PoolServerMatch, FootballServerMatch or BadmintonServerMatch


func _init(lobby: NetLobby, room_of: Callable, game: String, rated: bool) -> void:
	_lobby = lobby
	_room_of = room_of
	_game = game
	_rated = rated


func start(room: String, court: String, peers: Array[int], ids: Array[int], names: Array[String],
		looks: Array[String], first: int, seed_value: int) -> void:
	match _game:
		NetMatchLobby.FOOTBALL:
			var football := FootballServerMatch.new(seed_value, deliver)
			simulation = football
			football.cancelled.connect(_cancel)
			football.ended.connect(finished.emit)
			football.start(court, peers, ids, names, looks)
			return
		NetMatchLobby.BASKETBALL:
			var basketball := ServerMatch.new(preload("res://data/minigames/basketball/match.tres"), MODE, room, court, deliver)
			basketball.rng_seed = seed_value
			simulation = basketball
		NetMatchLobby.BADMINTON:
			var badminton := BadmintonServerMatch.new(preload("res://data/minigames/badminton/match.tres"), MODE, room, court, deliver)
			badminton.rng_seed = seed_value
			badminton.cancelled.connect(_cancel)
			simulation = badminton
		NetMatchLobby.POOL:
			var pool := PoolServerMatch.new(preload("res://data/minigames/pool/match.tres"), MODE, room, court, deliver)
			pool.rack_seed = seed_value
			pool.breaker = first
			pool.cancelled.connect(_cancel)
			simulation = pool
	simulation.ended.connect(finished.emit)
	for seat in 2:
		simulation.join(peers[seat], ids[seat], names[seat], looks[seat])
		simulation.set_ready(peers[seat], true)
	simulation.start(peers[0])


func _cancel() -> void:
	finished.emit({"cancelled": true})


func tick() -> void:
	simulation.tick()


func input(peer: int, seq: int, tick_no: int, packed: PackedInt32Array) -> void:
	match _game:
		NetMatchLobby.BASKETBALL, NetMatchLobby.FOOTBALL:
			simulation.input(peer, seq, tick_no, packed)
		NetMatchLobby.BADMINTON:
			simulation.input(peer, seq, packed, tick_no)
		NetMatchLobby.POOL:
			simulation.input(peer, packed)


func depart(peer: int, dropped: bool) -> void:
	if dropped:
		simulation.peer_left(peer)
	else:
		simulation.leave(peer)


func rejoin(peer: int, account: int) -> bool:
	if _game == NetMatchLobby.FOOTBALL:
		return simulation.rejoin(peer, account)
	simulation.rejoin(peer, account)
	return true


func deliver(peer: int, kind: StringName, payload: Array) -> void:
	if kind == &"lobby":
		return  # the shared lobby already seated both accounts
	var room := _lobby.room(_room_of.call(peer))
	if room == null:
		return
	if kind == &"started":
		payload[0]["paired"] = true
		payload[0]["rated"] = _rated
	match _game:
		NetMatchLobby.BASKETBALL:
			room.match.deliver(peer, kind, payload)
		NetMatchLobby.BADMINTON:
			room.badminton.deliver(peer, kind, payload)
		NetMatchLobby.POOL:
			room.pool.deliver(peer, kind, payload)
		NetMatchLobby.FOOTBALL:
			room.football.deliver(peer, kind, payload)
