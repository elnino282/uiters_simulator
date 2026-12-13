class_name ServerMatchHub
extends RefCounted
## The server's online matches (PD-103): basketball's (ServerMatches), badminton's (ServerBadmintonMatches) and
## pool's (ServerPoolMatches) use a NetMatch per room. Table tennis uses NetLobby (PD-114). NetServer makes one hub, ticks it with the
## physics frame and tells it of rooms and of members coming and going; the hub keeps the games apart: sitting down in
## one game's lobby leaves the others'.

var basketball: ServerMatches
var badminton: ServerBadmintonMatches
var pool: ServerPoolMatches
var pingpong: ServerPingpongMatches
## While a deploy's notice runs (ServerMaintenance, OPS-03) no match starts; lobbies stay open and matches being
## played go on.
var paused: bool = false:
	set(value):
		paused = value
		pingpong.paused = value
## Whether the peer may make one more database request now (NetServer's shared limit, SEC-M6): a rating request reads
## the database. NetServer sets it.
var may_query: Callable = func(_peer: int) -> bool: return true


## `room_of`: peer → room code; `members`: room code → its peers; `name_of`: peer → display name (NetServer).
func _init(lobby: NetLobby, login: ServerLogin, accounts: AccountStore, scores: ServerScores, room_of: Callable,
		members: Callable, name_of: Callable) -> void:
	basketball = ServerMatches.new(lobby, login, accounts, scores, room_of, members, name_of)
	badminton = ServerBadmintonMatches.new(lobby, login, accounts, scores, room_of, name_of)
	badminton.leave_other = func(peer_id: int) -> void:
		basketball.leave(peer_id)
		pool.leave(peer_id)
	pool = ServerPoolMatches.new(lobby, login, accounts, scores, room_of, name_of)
	pool.leave_other = func(peer_id: int) -> void:
		basketball.leave(peer_id)
		badminton.leave(peer_id)
	pingpong = ServerPingpongMatches.new(lobby.get_node("Pingpong") as NetPingpong, login, accounts, scores, room_of, name_of)
	pingpong.occupied = _occupied


func _occupied(peer: int) -> bool:
	return basketball.match_of(peer) != null or badminton.match_of(peer) != null or pool.match_of(peer) != null


## One server tick.
func tick() -> void:
	basketball.tick()
	badminton.tick()
	pool.tick()
	pingpong.tick()


## How many matches are being played, in all games.
func playing() -> int:
	return basketball.playing() + badminton.playing() + pool.playing() + pingpong.playing()


## The match messages of a new room reach the games.
func bind_room(room: NetRoom, code: String) -> void:
	room.match.open_requested.connect(_open.bind(code, basketball.open))
	room.match.team_requested.connect(basketball.choose_team)
	room.match.ready_requested.connect(basketball.set_ready)
	room.match.start_requested.connect(_start.bind(basketball.start))
	room.match.leave_requested.connect(basketball.leave)
	room.match.spectate_requested.connect(basketball.spectate.bind(code))
	room.match.invite_requested.connect(basketball.invite.bind(code))
	room.match.rating_requested.connect(func(peer_id: int) -> void:
		if may_query.call(peer_id):
			basketball.send_rating(peer_id, code))
	room.match.input_received.connect(basketball.input)
	# Opening a lobby of one game leaves the others' (PD-101, PD-103).
	room.match.open_requested.connect(func(peer_id: int, _court: String, _mode: String) -> void:
		badminton.leave(peer_id)
		pool.leave(peer_id))
	room.badminton.open_requested.connect(_open.bind(code, badminton.open))
	room.badminton.ready_requested.connect(badminton.set_ready)
	room.badminton.start_requested.connect(_start.bind(badminton.start))
	room.badminton.leave_requested.connect(badminton.leave)
	room.badminton.input_received.connect(badminton.input)
	room.pool.open_requested.connect(_open.bind(code, pool.open))
	room.pool.ready_requested.connect(pool.set_ready)
	room.pool.start_requested.connect(_start.bind(pool.start))
	room.pool.leave_requested.connect(pool.leave)
	room.pool.input_received.connect(pool.input)


func _open(peer: int, court: String, mode: String, code: String, open: Callable) -> void:
	if pingpong.match_of(peer) == null:
		open.call(peer, court, mode, code)


## A host starts its match, unless a deploy is on its way.
func _start(peer_id: int, start: Callable) -> void:
	if not paused:
		start.call(peer_id)


## A member's room is ready on its client: a seat its account dropped out of is given back, or (badminton) the result
## of the match that ended while it was away is told.
func member_ready(peer_id: int, account_id: int, code: String) -> void:
	basketball.member_ready(peer_id, account_id, code)
	badminton.member_ready(peer_id, account_id, code)
	pool.member_ready(peer_id, account_id, code)
	pingpong.member_ready(peer_id, account_id)


## A member is out of its room. `dropped`: its connection ended (it did not choose to go).
func peer_left(peer_id: int, dropped: bool) -> void:
	pingpong.peer_left(peer_id, dropped)
	basketball.peer_left(peer_id)
	badminton.peer_left(peer_id, dropped)
	if dropped:
		pool.peer_left(peer_id)
	else:
		pool.leave(peer_id)
