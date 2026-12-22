class_name ServerBadmintonMatches
extends RefCounted
## Online badminton matches on the server (PD-101): one BadmintonServerMatch per court of a room, lobby first, then
## the match, ticked 60 times a second from NetServer. Its messages go over the room's `Badminton` node (a second
## NetMatch), so basketball's matches (ServerMatches) and clients never see them. A logged-in room member standing at a
## badminton court opens or joins that court's lobby. A finished match is saved as game "badminton" (AccountStore,
## unrated: no rating changes) and both players get the result; one that could not be saved says so ("saved": false).
## No computer seat, rating, invitation or spectator: a player who leaves has lost. One whose connection ends keeps its
## seat for a while (BadmintonServerMatch, NET-04) and member_ready gives it back; a match that ended meanwhile (the
## hold ran out, or the other one left) is told when it is back in that room within MISSED_SECONDS.

## A match was saved (the ĐRL ledger): [{peer_id, account_id, won}] for its players.
signal match_saved(match_id: int, players: Array)

const MODES: Array[String] = ["friend_1v1"]
const GAME := "badminton"
const Refusal = ServerMatches.Refusal
## How long the result of a match waits for the player whose connection ended during it.
const MISSED_SECONDS := 120

var lobby: NetLobby
var login: ServerLogin
var accounts: AccountStore
var scores: ServerScores
## peer → room code; peer → display name (NetServer).
var room_of: Callable
var name_of: Callable
var params: BadmintonParams = preload("res://data/minigames/badminton/match.tres")
## Unix seconds now (tests replace it).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## (peer_id): takes the peer out of the other game's lobby or match before it sits here (NetServer).
var leave_other: Callable
## "<room>|<court>" → its match.
var _matches: Dictionary[String, BadmintonServerMatch] = {}
var _started_at: Dictionary[String, int] = {}
## peer → the key of the match it sits in.
var _of_peer: Dictionary[int, String] = {}
## account → {room, until, result}: the result its connection missed.
var _missed: Dictionary[int, Dictionary] = {}


func _init(net_lobby: NetLobby, server_login: ServerLogin, store: AccountStore, server_scores: ServerScores,
		peer_room: Callable, peer_name: Callable) -> void:
	lobby = net_lobby
	login = server_login
	accounts = store
	scores = server_scores
	room_of = peer_room
	name_of = peer_name


func match_of(peer_id: int) -> BadmintonServerMatch:
	return _matches.get(_of_peer.get(peer_id, ""))


## How many matches are being played (the deploy's status, OPS-03).
func playing() -> int:
	return _matches.values().filter(func(found: BadmintonServerMatch) -> bool:
		return found.phase == BadmintonServerMatch.Phase.PLAYING).size()


func playing_account(account: int) -> bool:
	for active: BadmintonServerMatch in _matches.values():
		if active.phase == BadmintonServerMatch.Phase.PLAYING:
			for slot: Variant in active.slots:
				if slot != null and int(slot.account_id) == account:
					return true
	return false


func match_at(code: String, court: String) -> BadmintonServerMatch:
	return _matches.get(_key(code, court))


## Opens the lobby of `court` in the peer's room, or joins the one that is open there.
func open(peer_id: int, court: String, mode: String, code: String) -> void:
	var refusal := Refusal.NONE
	var node := scores._node(peer_id)
	var key := _key(code, court)
	var existing: BadmintonServerMatch = _matches.get(key)
	if not login.is_logged_in(peer_id) or room_of.call(peer_id) != code:
		refusal = Refusal.NOT_LOGGED_IN
	elif not MODES.has(mode):
		refusal = Refusal.UNKNOWN_MODE
	elif node == null or not scores.games[BadmintonScoreGame.GAME].is_at(node, court):
		refusal = Refusal.NOT_AT_COURT
	elif existing != null and existing.phase != BadmintonServerMatch.Phase.LOBBY:
		refusal = Refusal.BUSY
	if refusal == Refusal.NONE:
		leave(peer_id)
		if leave_other.is_valid():
			leave_other.call(peer_id)
		if existing == null or not _matches.has(key):
			existing = BadmintonServerMatch.new(params, StringName(mode), code, court, _sender(code))
			existing.rng_seed = int(clock.call()) % 1_000_000 + 1
			existing.ended.connect(_on_ended.bind(key))
			existing.cancelled.connect(_drop.bind(key))
			_matches[key] = existing
		if existing.join(peer_id, login.account_of(peer_id), str(name_of.call(peer_id)), login.avatar_of(peer_id)):
			_of_peer[peer_id] = key
			_missed.erase(login.account_of(peer_id))  # an older match's result is not this one's
			return
		refusal = Refusal.FULL
	_send(code, peer_id, &"refused", [refusal])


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
		found.input(peer_id, first_seq, packed, view_tick)


## Rời phòng chờ / Rời trận, or the peer left its room: a match is lost by it.
func leave(peer_id: int) -> void:
	var key: String = _of_peer.get(peer_id, "")
	var found: BadmintonServerMatch = _matches.get(key)
	_of_peer.erase(peer_id)
	if found != null:
		found.leave(peer_id)
		if _matches.get(key) == found and found.is_empty():
			_drop(key)


## The peer is out of its room. `dropped`: its connection ended, so a seat in a match is held for its account
## (member_ready); otherwise as leave.
func peer_left(peer_id: int, dropped: bool) -> void:
	if not dropped:
		leave(peer_id)
		return
	var key: String = _of_peer.get(peer_id, "")
	var found: BadmintonServerMatch = _matches.get(key)
	_of_peer.erase(peer_id)
	if found != null:
		found.peer_left(peer_id)
		if _matches.get(key) == found and found.phase == BadmintonServerMatch.Phase.LOBBY and found.is_empty():
			_drop(key)


## The account's client is in room `code` (again): the seat it dropped out of in a match still running there, or else
## the result of the match its connection ended in, if it is still waiting. "missed" marks it: the client shows it on
## the card of the match that is gone.
func member_ready(peer_id: int, account_id: int, code: String) -> void:
	for key: String in _matches:
		if key.begins_with(code + "|") and _matches[key].rejoin(peer_id, account_id):
			_of_peer[peer_id] = key
			return
	var waiting: Dictionary = _missed.get(account_id, {})
	if waiting.is_empty():
		return
	_missed.erase(account_id)
	if str(waiting.room) == code and int(clock.call()) <= int(waiting.until):
		_send(code, peer_id, &"ended", [waiting.result])


## One server tick: every match moves on.
func tick() -> void:
	for key: String in _matches.keys():
		if _matches.has(key):
			_matches[key].tick()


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
		room.badminton.deliver(peer_id, kind, payload)


## Saves the match and tells both players (the one who left is told nothing: it is gone; the one whose connection ended
## gets the result once it is back, member_ready).
func _on_ended(result: Dictionary, key: String) -> void:
	var players: Array = result.players
	var winner := int(result.winner)
	var rows: Array[Dictionary] = []
	for entry: Dictionary in players:
		rows.append({"player_id": int(entry.account_id), "team": int(entry.seat), "seat": int(entry.seat),
				"left": bool(entry.left), "rating_before": 0, "rating_after": 0, "won": int(entry.seat) == winner})
	var now := int(clock.call())
	var match_id := accounts.record_match({"game": GAME, "mode": result.mode, "room": result.room, "court": result.court,
			"score_a": int(result.score[0]), "score_b": int(result.score[1]), "winner": winner, "rated": false,
			"started_at": _started_at.get(key, now), "ended_at": now}, rows)
	if match_id <= 0:
		push_warning("A badminton match at %s could not be saved." % result.court)
	var common := {"winner": winner, "score": result.score, "mode": result.mode, "rated": false,
			"seconds": int(result.ticks) / 60, "saved": match_id > 0, "stats": result.stats, "forfeit": bool(result.forfeit),
			"longest_rally": int(result.longest_rally)}
	var saved: Array = []
	for account: int in _missed.keys():
		if int(_missed[account].until) < now:
			_missed.erase(account)
	for entry: Dictionary in players:
		saved.append({"peer_id": int(entry.peer_id), "account_id": int(entry.account_id), "won": int(entry.seat) == winner})
		if int(entry.peer_id) != 0:
			_send(str(result.room), int(entry.peer_id), &"ended", [common.merged({"my_team": int(entry.seat)})])
		elif bool(entry.get("away", false)):
			_missed[int(entry.account_id)] = {"room": str(result.room), "until": now + MISSED_SECONDS,
					"result": common.merged({"my_team": int(entry.seat), "missed": true})}
	_drop(key)  # the court is free at once
	if match_id > 0:
		match_saved.emit(match_id, saved)
