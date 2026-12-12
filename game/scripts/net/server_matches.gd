class_name ServerMatches
extends RefCounted
## Online versus matches on the server (G9, PD-055/056): one ServerMatch per court of a room, lobby first, then the
## simulation, ticked 60 times a second from NetServer. A logged-in room member standing at a court opens or joins
## that court's lobby; while a match runs there, others can only watch. A finished match is saved (AccountStore,
## one transaction) and, when it was rated (people on every seat), changes its players' Elo (EloRules); everyone gets
## the result with their own rating before and after and the rating leaderboard. One that could not be saved changes no
## rating and says so ("saved": false), and one both players dropped out of is cancelled. A seat belongs to the account: when
## a member joins a room again within 30 seconds of dropping out, it gets its seat back (member_ready).
## Invitations go to room members and are rate-limited per inviter.

enum Refusal { NONE, NOT_LOGGED_IN, NOT_AT_COURT, BUSY, FULL, UNKNOWN_MODE }

## A match was saved (G12a, the ĐRL ledger): [{peer_id, account_id, won}] for its human players.
signal match_saved(match_id: int, players: Array)

const MODES: Array[String] = ["friend_1v1"]
const GAME := EloRules.GAME_ID
const BOARD_SIZE := 5

var lobby: NetLobby
var login: ServerLogin
var accounts: AccountStore
var scores: ServerScores
## peer → room code; room code → members; peer → display name (NetServer).
var room_of: Callable
var members: Callable
var name_of: Callable
var params: MatchParams = preload("res://data/minigames/basketball/match.tres")
## Unix seconds now, and seconds for the invitation limit (tests replace them).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
var uptime: Callable = RemotePlayer.now
## Whether two peers have a block between them (PD-084): no invitation goes across one.
var blocked: Callable = func(_a: int, _b: int) -> bool: return false
## Whether a peer's account is banned (OPS-02; NetServer sets it): it invites nobody.
var banned: Callable = func(_peer: int) -> bool: return false
## "<room>|<court>" → its match.
var _matches: Dictionary[String, ServerMatch] = {}
var _started_at: Dictionary[String, int] = {}
## peer → the key of the match it sits in or watches.
var _of_peer: Dictionary[int, String] = {}
## One invitation every five seconds per inviter, two at once.
var _invites := RateLimit.new(0.2, 2.0)
## How long an invitation lets its target open the lobby without standing at the court (PD-083).
const GUEST_SECONDS := 600.0
## Invited peer → [the lobby's key, the uptime the invitation ends at, the inviter].
var _guests: Dictionary[int, Array] = {}


func _init(net_lobby: NetLobby, server_login: ServerLogin, store: AccountStore, server_scores: ServerScores,
		peer_room: Callable, room_members: Callable, peer_name: Callable) -> void:
	lobby = net_lobby
	login = server_login
	accounts = store
	scores = server_scores
	room_of = peer_room
	members = room_members
	name_of = peer_name


func match_of(peer_id: int) -> ServerMatch:
	return _matches.get(_of_peer.get(peer_id, ""))


## How many matches are being played (the deploy's status, OPS-03).
func playing() -> int:
	return _matches.values().filter(func(found: ServerMatch) -> bool:
		return found.phase == ServerMatch.Phase.PLAYING).size()


func match_at(code: String, court: String) -> ServerMatch:
	return _matches.get(_key(code, court))


## Opens the lobby of `court` in the peer's room, or joins the one that is open there.
func open(peer_id: int, court: String, mode: String, code: String) -> void:
	var refusal := Refusal.NONE
	var node := scores._node(peer_id)
	var key := _key(code, court)
	var existing: ServerMatch = _matches.get(key)
	if not login.is_logged_in(peer_id) or room_of.call(peer_id) != code:
		refusal = Refusal.NOT_LOGGED_IN
	elif not MODES.has(mode):
		refusal = Refusal.UNKNOWN_MODE
	elif (node == null or not scores.games[ShootoutRules.GAME_ID].is_at(node, court)) and not _is_guest(peer_id, key):
		refusal = Refusal.NOT_AT_COURT
	elif existing != null and existing.phase != ServerMatch.Phase.LOBBY:
		refusal = Refusal.BUSY
	if refusal == Refusal.NONE:
		leave(peer_id)
		if existing == null:
			existing = ServerMatch.new(params, StringName(mode), code, court, _sender(code))
			existing.rng_seed = int(clock.call()) % 1_000_000 + 1
			existing.decorate = _decorate.bind(code)
			existing.ended.connect(_on_ended.bind(key))
			_matches[key] = existing
		if existing.join(peer_id, login.account_of(peer_id), str(name_of.call(peer_id)), login.avatar_of(peer_id)):
			_of_peer[peer_id] = key
			return
		refusal = Refusal.FULL
	_send(code, peer_id, &"refused", [refusal])


func choose_team(peer_id: int, team: int) -> void:
	var found := match_of(peer_id)
	if found != null:
		found.choose_team(peer_id, team)


func set_ready(peer_id: int, on: bool) -> void:
	var found := match_of(peer_id)
	if found != null:
		found.set_ready(peer_id, on)


func start(peer_id: int) -> void:
	var found := match_of(peer_id)
	if found != null and found.start(peer_id):
		_started_at[_of_peer[peer_id]] = int(clock.call())


func input(peer_id: int, first_seq: int, view_tick: int, packed: PackedInt32Array) -> void:
	var found := match_of(peer_id)
	if found != null:
		found.input(peer_id, first_seq, view_tick, packed)


## Rời phòng chờ / Rời trận / stop watching.
func leave(peer_id: int) -> void:
	var found := match_of(peer_id)
	_of_peer.erase(peer_id)
	if found != null:
		found.leave(peer_id)


## Starts or stops watching the match at `court`.
func spectate(peer_id: int, court: String, on: bool, code: String) -> void:
	var found := match_at(code, court)
	if not on:
		if match_of(peer_id) == found and found != null and found.seat_of(peer_id) < 0:
			leave(peer_id)
		return
	if found == null or room_of.call(peer_id) != code or not login.is_logged_in(peer_id) or match_of(peer_id) != null:
		return
	if found.spectate(peer_id, true):
		_of_peer[peer_id] = _key(code, court)


## A lobby member asks a room member to come and play.
func invite(peer_id: int, target: int, code: String) -> void:
	var found := match_of(peer_id)
	if found == null or found.phase != ServerMatch.Phase.LOBBY or found.seat_of(peer_id) < 0 or room_of.call(target) != code \
			or target == peer_id or match_of(target) != null or bool(blocked.call(peer_id, target)) \
			or bool(banned.call(peer_id)) or not _invites.allow(peer_id, float(uptime.call())):
		return
	_guests[target] = [_of_peer[peer_id], float(uptime.call()) + GUEST_SECONDS, peer_id]
	_send(code, target, &"invited", [peer_id, str(name_of.call(peer_id)), found.court, String(found.mode)])


## Takes back the invitation `peer_id` had from `inviter`, if that is its latest one (a block, PD-084).
func uninvite(peer_id: int, inviter: int) -> void:
	if _guests.has(peer_id) and int(_guests[peer_id][2]) == inviter:
		_guests.erase(peer_id)


## Whether the peer was invited into the lobby `key` not long ago (PD-083): it may then open that lobby from anywhere
## in the room. Each use keeps the invitation alive (a rematch, a lobby left and joined again).
func _is_guest(peer_id: int, key: String) -> bool:
	var entry: Array = _guests.get(peer_id, [])
	var now := float(uptime.call())
	if entry.is_empty() or str(entry[0]) != key or now > float(entry[1]):
		return false
	entry[1] = now + GUEST_SECONDS
	return true


## The peer's rating, rank and the rating leaderboard.
func send_rating(peer_id: int, code: String) -> void:
	if login.is_logged_in(peer_id) and room_of.call(peer_id) == code:
		_send(code, peer_id, &"rating", [_rating_of(login.account_of(peer_id))])


## The peer's connection ended, or it left its room.
func peer_left(peer_id: int) -> void:
	var found := match_of(peer_id)
	_of_peer.erase(peer_id)
	_invites.forget(peer_id)
	_guests.erase(peer_id)
	if found != null:
		found.peer_left(peer_id)


## A member's room is ready on its client (it just joined): if its account dropped out of a match of this room that
## is still running, it gets its seat back.
func member_ready(peer_id: int, account_id: int, code: String) -> void:
	for key: String in _matches:
		if key.begins_with(code + "|") and _matches[key].rejoin(peer_id, account_id):
			_of_peer[peer_id] = key
			return


## One server tick: every match moves on; finished and deserted ones are dropped.
func tick() -> void:
	for key: String in _matches.keys():
		var found := _matches[key]
		found.tick()
		if found.phase == ServerMatch.Phase.ENDED or found.is_empty():
			_drop(key)


func _drop(key: String) -> void:
	_matches.erase(key)
	_started_at.erase(key)
	for peer_id: int in _of_peer.keys():
		if _of_peer[peer_id] == key:
			_of_peer.erase(peer_id)


func _key(code: String, court: String) -> String:
	return "%s|%s" % [code, court]


func _sender(code: String) -> Callable:
	return func(peer_id: int, kind: StringName, payload: Array) -> void: _send(code, peer_id, kind, payload)


func _send(code: String, peer_id: int, kind: StringName, payload: Array) -> void:
	var room := lobby.room(code)
	if room != null and room_of.call(peer_id) == code:
		room.match.deliver(peer_id, kind, payload)


## Adds to a lobby's state what only the server's other parts know: each person's Elo, and the room members who
## could be invited.
func _decorate(state: Dictionary, found: ServerMatch, code: String) -> Dictionary:
	for seat: Dictionary in state.seats:
		if not bool(seat.npc):
			seat["elo"] = accounts.rating(int(found.slots[int(seat.seat)].account_id), GAME, params.elo_start)
	var candidates: Array[Dictionary] = []
	for member: int in members.call(code):
		if found.seat_of(member) < 0 and match_of(member) == null:
			candidates.append({"peer_id": member, "name": str(name_of.call(member))})
	state["candidates"] = candidates
	return state


func _rating_of(account_id: int) -> Dictionary:
	var top: Array[Dictionary] = []
	for row in accounts.rating_board(GAME, BOARD_SIZE):
		top.append({"rank": top.size() + 1, "name": row.name, "score": row.score, "mine": row.player_id == account_id})
	var own := accounts.rating_row(account_id, GAME, params.elo_start)
	var rank := accounts.rating_rank(account_id, GAME)
	return {"rating": own.rating, "wins": own.wins, "losses": own.losses, "rank": rank,
			"board": {"top": top, "own": {"rank": rank, "score": own.rating if rank > 0 else -1}}}


## Saves the match, changes the ratings of a rated one, and tells everyone.
func _on_ended(result: Dictionary, key: String) -> void:
	var found := _matches[key]
	var players: Array = result.players
	if bool(result.cancelled):
		for peer_id in found.spectators:
			_send(str(result.room), peer_id, &"ended", [{"cancelled": true, "winner": -1, "score": result.score,
					"mode": result.mode, "rated": false, "my_team": -1}])
		_drop(key)
		return
	var before: Dictionary[int, int] = {}
	for entry: Dictionary in players:
		before[int(entry.account_id)] = accounts.rating(int(entry.account_id), GAME, params.elo_start)
	var after := before.duplicate()
	if bool(result.rated):
		var teams: Array = [[] as Array[int], [] as Array[int]]
		var left: Array = [[] as Array[bool], [] as Array[bool]]
		var ids: Array = [[] as Array[int], [] as Array[int]]
		for entry: Dictionary in players:
			(teams[int(entry.team)] as Array[int]).append(before[int(entry.account_id)])
			(left[int(entry.team)] as Array[bool]).append(bool(entry.left))
			(ids[int(entry.team)] as Array[int]).append(int(entry.account_id))
		# SEC-L5: each player's K halves for every rated match it played against one of these opponents in the last day.
		var since := int(clock.call()) - EloRules.REPEAT_SECONDS
		for team in 2:
			for index in (ids[team] as Array).size():
				var earlier := accounts.rated_meetings(int(ids[team][index]), ids[1 - team], GAME, since)
				var deltas := EloRules.team_deltas(teams[0], teams[1], int(result.winner), left[0], left[1],
						EloRules.repeat_k(params.elo_k, earlier))
				after[int(ids[team][index])] += int(deltas[team][index])
	var rows: Array[Dictionary] = []
	for entry: Dictionary in players:
		var account := int(entry.account_id)
		rows.append({"player_id": account, "team": int(entry.team), "seat": int(entry.seat), "left": bool(entry.left),
				"rating_before": before[account], "rating_after": after[account],
				"won": int(entry.team) == int(result.winner) and not bool(entry.left)})
	var now := int(clock.call())
	var match_id := accounts.record_match({"game": GAME, "mode": result.mode, "room": result.room, "court": result.court,
			"score_a": int(result.score[0]), "score_b": int(result.score[1]), "winner": int(result.winner),
			"rated": bool(result.rated), "started_at": _started_at.get(key, now), "ended_at": now}, rows)
	var common := {"winner": int(result.winner), "score": result.score, "mode": result.mode, "rated": bool(result.rated),
			"seconds": int(result.ticks) / 60, "saved": match_id > 0, "stats": result.stats}
	if match_id <= 0:
		push_warning("A match at %s could not be saved: no rating changes." % result.court)
	for entry: Dictionary in players:
		if int(entry.peer_id) == 0:
			continue
		var account := int(entry.account_id)
		var own := {"my_team": int(entry.team), "left": bool(entry.left)}
		if match_id > 0:
			own.merge({"elo_before": before[account], "elo_after": after[account], "board": _rating_of(account).board})
		_send(str(result.room), int(entry.peer_id), &"ended", [common.merged(own)])
	for peer_id in found.spectators:
		_send(str(result.room), peer_id, &"ended", [common.merged({"my_team": -1})])
	if match_id > 0:
		var saved: Array = []
		for entry: Dictionary in players:
			saved.append({"peer_id": int(entry.peer_id), "account_id": int(entry.account_id),
					"won": int(entry.team) == int(result.winner) and not bool(entry.left)})
		match_saved.emit(match_id, saved)
	_drop(key)  # the court is free at once
