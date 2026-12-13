class_name ServerPoolMatches
extends RefCounted
## Online pool matches on the server (PD-103): one PoolServerMatch per table of a room, lobby first, then the match,
## ticked 60 times a second (ServerMatchHub). Its messages go over the room's `Pool` node (a third NetMatch), so the
## other games' matches and clients never see them. A logged-in room member standing at a pool table opens or joins
## that table's lobby. A finished match is saved as game "pool" (AccountStore, unrated: no rating changes) and both
## players get the result; one that could not be saved says so ("saved": false). No computer seat, rating, invitation
## or spectator. A player whose connection ends keeps its seat for a while (PoolServerMatch); member_ready gives it
## back. Two accounts that play again at the same table take turns to break.
## A sibling of ServerBadmintonMatches, not a shared base: the two differ in what a dropped player keeps, and PD-101
## named a rejoin as the reason to look at a common registry again (PD-103 records the choice).

## A match was saved (the ĐRL ledger): [{peer_id, account_id, won}] for its players.
signal match_saved(match_id: int, players: Array)

const MODES: Array[String] = ["friend_1v1"]
const GAME := "pool"
const Refusal = ServerMatches.Refusal

var lobby: NetLobby
var login: ServerLogin
var accounts: AccountStore
var scores: ServerScores
## peer → room code; peer → display name (NetServer).
var room_of: Callable
var name_of: Callable
var params: PoolParams = preload("res://data/minigames/pool/match.tres")
## Unix seconds now (tests replace it).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## (peer_id): takes the peer out of the other games' lobbies and matches before it sits here (ServerMatchHub).
var leave_other: Callable
## "<room>|<court>" → its match.
var _matches: Dictionary[String, PoolServerMatch] = {}
var _started_at: Dictionary[String, int] = {}
## peer → the key of the match it sits in.
var _of_peer: Dictionary[int, String] = {}
## "<room>|<court>" → [the two accounts of its last match (the lower first), the account that broke].
var _breaks: Dictionary[String, Array] = {}


func _init(net_lobby: NetLobby, server_login: ServerLogin, store: AccountStore, server_scores: ServerScores,
		peer_room: Callable, peer_name: Callable) -> void:
	lobby = net_lobby
	login = server_login
	accounts = store
	scores = server_scores
	room_of = peer_room
	name_of = peer_name


func match_of(peer_id: int) -> PoolServerMatch:
	return _matches.get(_of_peer.get(peer_id, ""))


## How many matches are being played (the deploy's status, OPS-03).
func playing() -> int:
	return _matches.values().filter(func(found: PoolServerMatch) -> bool:
		return found.phase == PoolServerMatch.Phase.PLAYING).size()


func playing_account(account: int) -> bool:
	for active: PoolServerMatch in _matches.values():
		if active.phase == PoolServerMatch.Phase.PLAYING:
			for slot: Variant in active.slots:
				if slot != null and int(slot.account_id) == account:
					return true
	return false


func match_at(code: String, court: String) -> PoolServerMatch:
	return _matches.get(_key(code, court))


## Opens the lobby of `court` in the peer's room, or joins the one that is open there.
func open(peer_id: int, court: String, mode: String, code: String) -> void:
	var refusal := Refusal.NONE
	var node := scores._node(peer_id)
	var key := _key(code, court)
	var existing: PoolServerMatch = _matches.get(key)
	if not login.is_logged_in(peer_id) or room_of.call(peer_id) != code:
		refusal = Refusal.NOT_LOGGED_IN
	elif not MODES.has(mode):
		refusal = Refusal.UNKNOWN_MODE
	elif node == null or not scores.games[PoolScoreGame.GAME].is_at(node, court):
		refusal = Refusal.NOT_AT_COURT
	elif existing != null and existing.phase != PoolServerMatch.Phase.LOBBY:
		refusal = Refusal.BUSY
	if refusal == Refusal.NONE:
		leave(peer_id)
		if leave_other.is_valid():
			leave_other.call(peer_id)
		if existing == null or not _matches.has(key):
			existing = PoolServerMatch.new(params, StringName(mode), code, court, _sender(code))
			existing.rack_seed = int(clock.call()) % 1_000_000 + 1
			existing.ended.connect(_on_ended.bind(key))
			existing.cancelled.connect(_drop.bind(key))
			_matches[key] = existing
		if existing.join(peer_id, login.account_of(peer_id), str(name_of.call(peer_id)), login.avatar_of(peer_id)):
			_of_peer[peer_id] = key
			return
		refusal = Refusal.FULL
	_send(code, peer_id, &"refused", [refusal])


func set_ready(peer_id: int, on: bool) -> void:
	var found := match_of(peer_id)
	if found != null:
		found.set_ready(peer_id, on)


## The host starts the match. Two accounts that played the last match at this table swap who breaks; otherwise the
## host does.
func start(peer_id: int) -> void:
	var found := match_of(peer_id)
	if found == null:
		return
	var key: String = _of_peer[peer_id]
	var seated := found.accounts()
	var pair := seated.duplicate()
	pair.sort()
	var last: Array = _breaks.get(key, [])
	found.breaker = 0
	if last.size() == 2 and last[0] == pair and seated.has(int(last[1])):
		found.breaker = 1 - seated.find(int(last[1]))
	if found.start(peer_id):
		_started_at[key] = int(clock.call())
		_breaks[key] = [pair, seated[found.breaker]]


func input(peer_id: int, _first_seq: int, _view_tick: int, packed: PackedInt32Array) -> void:
	var found := match_of(peer_id)
	if found != null:
		found.input(peer_id, packed)


## Rời phòng chờ / Rời trận, or the peer left its room: a match is lost by it.
func leave(peer_id: int) -> void:
	var key: String = _of_peer.get(peer_id, "")
	var found: PoolServerMatch = _matches.get(key)
	_of_peer.erase(peer_id)
	if found != null:
		found.leave(peer_id)
		_drop_if_deserted(key, found)


## The peer's connection ended: a lobby seat is free again, a seat in a match is held for its account.
func peer_left(peer_id: int) -> void:
	var key: String = _of_peer.get(peer_id, "")
	var found: PoolServerMatch = _matches.get(key)
	_of_peer.erase(peer_id)
	if found != null:
		found.peer_left(peer_id)
		_drop_if_deserted(key, found)


## A member's room is ready on its client (it just joined): if its account dropped out of a match of this room that
## is still running, it gets its seat back.
func member_ready(peer_id: int, account_id: int, code: String) -> void:
	for key: String in _matches:
		if key.begins_with(code + "|") and _matches[key].rejoin(peer_id, account_id):
			_of_peer[peer_id] = key
			return


## One server tick: every match moves on.
func tick() -> void:
	for key: String in _matches.keys():
		if _matches.has(key):
			_matches[key].tick()


## A lobby nobody sits in any more is gone (a match with both players away waits for them).
func _drop_if_deserted(key: String, found: PoolServerMatch) -> void:
	if _matches.get(key) == found and found.phase == PoolServerMatch.Phase.LOBBY and found.is_empty():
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
		room.pool.deliver(peer_id, kind, payload)


## Saves the match and tells both players (one who is gone is told nothing).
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
		push_warning("A pool match at %s could not be saved." % result.court)
	var common := {"winner": winner, "score": result.score, "mode": result.mode, "rated": false,
			"seconds": int(result.ticks) / 60, "saved": match_id > 0, "stats": result.stats, "forfeit": bool(result.forfeit),
			"ending": int(result.ending), "groups": result.groups}
	var saved: Array = []
	for entry: Dictionary in players:
		saved.append({"peer_id": int(entry.peer_id), "account_id": int(entry.account_id), "won": int(entry.seat) == winner})
		if int(entry.peer_id) != 0:
			_send(str(result.room), int(entry.peer_id), &"ended", [common.merged({"my_team": int(entry.seat)})])
	_drop(key)  # the table is free at once
	if match_id > 0:
		match_saved.emit(match_id, saved)
