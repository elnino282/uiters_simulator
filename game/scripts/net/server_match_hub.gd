class_name ServerMatchHub
extends RefCounted
## PD-115. The court registries keep the local flows. Shared lobbies reserve
## courts across both paths and use each member's own room to deliver gameplay.
var basketball: ServerMatches
var badminton: ServerBadmintonMatches
var pool: ServerPoolMatches
var lobbies: ServerMatchLobbies
## While a deploy's notice runs (ServerMaintenance, OPS-03) no match starts; lobbies stay open and matches being
## played go on.
var paused: bool = false:
	set(value):
		paused = value
		lobbies.paused = value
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
	lobbies = ServerMatchLobbies.new(lobby.get_node("Matches") as NetMatchLobby, login, accounts, scores, room_of, name_of)
	lobbies.send_team = func(peer: int, kind: StringName, payload: Array) -> void:
		var room := lobby.room(room_of.call(peer))
		if room != null:
			room.football.deliver(peer, kind, payload)
	lobbies.occupied = _occupied
	lobbies.court_busy = _court_busy
	lobbies.may_query = func(peer: int) -> bool: return may_query.call(peer)


func _court_busy(game: String, room: String, court: String) -> bool:
	match game:
		ServerMatches.GAME:
			return basketball.match_at(room, court) != null
		ServerBadmintonMatches.GAME:
			return badminton.match_at(room, court) != null
		ServerPoolMatches.GAME:
			return pool.match_at(room, court) != null
	return false


func _occupied(peer: int) -> bool:
	return basketball.match_of(peer) != null or badminton.match_of(peer) != null or pool.match_of(peer) != null or _playing(peer)


## An account can still hold a seat after returning to a different campus room.
func _playing(peer: int) -> bool:
	var account := lobbies.login.account_of(peer)
	if account == 0:
		return false
	return basketball.playing_account(account) or pool.playing_account(account) or badminton.playing_account(account)


## One server tick.
func tick() -> void:
	basketball.tick()
	badminton.tick()
	pool.tick()
	lobbies.tick()


## How many matches are being played, in all games.
func playing() -> int:
	return basketball.playing() + badminton.playing() + pool.playing() + lobbies.playing()


## The match messages of a new room reach the games.
func bind_room(room: NetRoom, code: String) -> void:
	_bind_court(room.match, code, ServerMatches.GAME, basketball.open)
	room.match.team_requested.connect(basketball.choose_team)
	room.match.ready_requested.connect(basketball.set_ready)
	room.match.start_requested.connect(_start.bind(basketball.start))
	room.match.leave_requested.connect(basketball.leave)
	room.match.spectate_requested.connect(func(peer: int, court: String, on: bool) -> void:
		if not on or (not lobbies.held(lobbies.login.account_of(peer)) and not _occupied(peer)):
			basketball.spectate(peer, court, on, code))
	room.match.invite_requested.connect(basketball.invite.bind(code))
	room.match.rating_requested.connect(func(peer_id: int) -> void:
		if may_query.call(peer_id):
			basketball.send_rating(peer_id, code))
	room.match.input_received.connect(basketball.input)
	_bind_court(room.badminton, code, ServerBadmintonMatches.GAME, badminton.open)
	room.badminton.ready_requested.connect(badminton.set_ready)
	room.badminton.start_requested.connect(_start.bind(badminton.start))
	room.badminton.leave_requested.connect(badminton.leave)
	room.badminton.input_received.connect(badminton.input)
	# Both football modes reserve the same pitch in ServerMatchLobbies.
	room.football.input_received.connect(lobbies.court_input.bind(NetMatchLobby.FOOTBALL))
	room.football.leave_requested.connect(lobbies.court_leave.bind(NetMatchLobby.FOOTBALL))
	room.football.open_requested.connect(lobbies.open_fives.bind(code, room.football))
	room.football.ready_requested.connect(lobbies.ready_fives.bind(code))
	_bind_court(room.pool, code, ServerPoolMatches.GAME, pool.open)
	room.pool.ready_requested.connect(pool.set_ready)
	room.pool.start_requested.connect(_start.bind(pool.start))
	room.pool.leave_requested.connect(pool.leave)
	room.pool.input_received.connect(pool.input)


func _bind_court(wire: NetMatch, code: String, game: String, open: Callable) -> void:
	wire.input_received.connect(lobbies.court_input.bind(game))
	wire.leave_requested.connect(lobbies.court_leave.bind(game))
	wire.open_requested.connect(func(peer: int, court: String, mode: String) -> void:
		if lobbies.room_of.call(peer) != code:
			return
		if lobbies.held(lobbies.login.account_of(peer)) or lobbies.at(game, code, court) != null or _playing(peer):
			wire.deliver(peer, &"refused", [ServerMatches.Refusal.BUSY])
			return
		open.call(peer, court, mode, code)
		if game == ServerMatches.GAME and basketball.match_of(peer) != null:
			badminton.leave(peer)
			pool.leave(peer))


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
	lobbies.member_ready(peer_id, account_id)


## A member is out of its room. `dropped`: its connection ended (it did not choose to go).
func peer_left(peer_id: int, dropped: bool) -> void:
	lobbies.peer_left(peer_id, dropped)
	basketball.peer_left(peer_id)
	badminton.peer_left(peer_id, dropped)
	if dropped:
		pool.peer_left(peer_id)
	else:
		pool.leave(peer_id)
