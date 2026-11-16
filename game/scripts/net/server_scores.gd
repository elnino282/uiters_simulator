class_name ServerScores
extends RefCounted
## Minigame scores on the server (G6b, PD-047/048: the server decides, only it writes). A client opens a round when an
## Arcade round of Ném bóng starts; the server checks the player is logged in, in a room, on the campus (not away)
## and standing at that court (CourtAreas), and notes the time. When the round ends the client sends its summary; the
## server takes it only for an open round of at least the round's length (minus a little), not older than
## MAX_ROUND_SECONDS, that ShootoutRules.is_possible() accepts. An accepted round is saved (AccountStore.add_score),
## compared with the player's best, and 20 makes give the headband (ServerProgress.grant). The leaderboard is each
## player's best score this week (from Monday 00:00, Vietnam time) and of all time, top BOARD_SIZE plus the player's
## own row, with the number of room members near the court ("Đang xem"). The summary is the client's word: the
## server can only check that it fits, not that it was played.

enum Refusal { NONE, NOT_LOGGED_IN, NOT_AT_COURT, UNKNOWN_GAME, NO_ROUND, TOO_EARLY, TOO_LATE, IMPOSSIBLE }

const SHOOTOUT := ShootoutRules.GAME_ID
const HEADBAND := ShootoutRules.HEADBAND_ITEM
const HEADBAND_MAKES := ShootoutRules.HEADBAND_MAKES
const BOARD_SIZE := 5
## Vietnam time (UTC+7) for the week's start.
const TIME_ZONE := 7 * 3600
## A round may end this much sooner than its length (network and frame timing).
const EARLY_SECONDS := 2
## An open round older than this is stale (the clock waits for the first throw, and the player may pause).
const MAX_ROUND_SECONDS := 1800

var lobby: NetLobby
var accounts: AccountStore
var login: ServerLogin
var progress: ServerProgress
## peer → room code, and room code → its members (NetServer.room_of / members).
var room_of: Callable
var members: Callable
var params: ShootoutParams = preload("res://data/minigames/basketball/shootout.tres")
var courts: CourtAreas = preload("res://data/minigames/basketball/courts.tres")
## Unix seconds now (tests replace it).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## peer → {game, court, started}.
var _rounds: Dictionary[int, Dictionary] = {}


func _init(score_lobby: NetLobby, store: AccountStore, server_login: ServerLogin, server_progress: ServerProgress,
		peer_room: Callable, room_members: Callable) -> void:
	lobby = score_lobby
	accounts = store
	login = server_login
	progress = server_progress
	room_of = peer_room
	members = room_members


## Unix time of Monday 00:00 (Vietnam time) of the week holding `now`.
static func week_start(now: int) -> int:
	var day := floori(float(now + TIME_ZONE) / 86400.0)
	var monday := day - posmod(day + 3, 7)
	return monday * 86400 - TIME_ZONE


## The peer's player node, or null when it is not in a room or is away (inside an interior).
func _node(peer_id: int) -> RemotePlayer:
	var code: String = room_of.call(peer_id)
	var room := lobby.room(code) if not code.is_empty() else null
	var node := room.player_node(peer_id) if room != null else null
	return node if node != null and not node.away else null


func open_round(peer_id: int, game: String, court_id: String) -> void:
	var refusal := Refusal.NONE
	var node := _node(peer_id)
	if not login.is_logged_in(peer_id):
		refusal = Refusal.NOT_LOGGED_IN
	elif game != SHOOTOUT:
		refusal = Refusal.UNKNOWN_GAME
	elif node == null or not courts.is_at(StringName(court_id), node.net_position):
		refusal = Refusal.NOT_AT_COURT
	if refusal != Refusal.NONE:
		_rounds.erase(peer_id)
		lobby.send_round_result(peer_id, JSON.stringify({"saved": false, "reason": refusal}))
		return
	_rounds[peer_id] = {"game": game, "court": court_id, "started": int(clock.call())}


## Checks and saves the summary of the peer's open round; answers round_result.
func finish_round(peer_id: int, game: String, summary_json: String) -> void:
	var summary: Variant = JSON.parse_string(summary_json)
	var refusal := _check(peer_id, game, summary)
	if refusal != Refusal.NONE:
		_rounds.erase(peer_id)
		lobby.send_round_result(peer_id, JSON.stringify({"saved": false, "reason": refusal}))
		return
	_rounds.erase(peer_id)
	var player_id := login.account_of(peer_id)
	var now := int(clock.call())
	var score := int(summary.points)
	var best_before := accounts.best_score(player_id, game)
	var detail := {"makes": int(summary.makes), "attempts": int(summary.attempts), "best_streak": int(summary.best_streak),
			"clean": int(summary.clean_makes), "perfect": int(summary.perfect_makes)}
	accounts.add_score(player_id, game, score, float(summary.accuracy), JSON.stringify(detail), now)
	var items: Array[String] = []
	if int(summary.makes) >= HEADBAND_MAKES and progress.grant(peer_id, HEADBAND):
		items.append(String(HEADBAND))
	lobby.send_round_result(peer_id, JSON.stringify({"saved": true, "score": score, "best": maxi(best_before, score),
			"new_record": score > best_before, "rank_week": accounts.rank_of(player_id, game, week_start(now)),
			"items": items}))


func _check(peer_id: int, game: String, summary: Variant) -> Refusal:
	if not login.is_logged_in(peer_id):
		return Refusal.NOT_LOGGED_IN
	if not _rounds.has(peer_id) or str(_rounds[peer_id].game) != game:
		return Refusal.NO_ROUND
	var elapsed := int(clock.call()) - int(_rounds[peer_id].started)
	if elapsed < int(params.duration) - EARLY_SECONDS:
		return Refusal.TOO_EARLY
	if elapsed > MAX_ROUND_SECONDS:
		return Refusal.TOO_LATE
	if not summary is Dictionary or not ShootoutRules.is_possible(summary, params):
		return Refusal.IMPOSSIBLE
	return Refusal.NONE


## Sends the peer the leaderboard of `game` at `court_id`: this week and all time, its own rows, its best, and how
## many room members stand near the court.
func board(peer_id: int, game: String, court_id: String) -> void:
	if not login.is_logged_in(peer_id) or game != SHOOTOUT:
		return
	var player_id := login.account_of(peer_id)
	var week := week_start(int(clock.call()))
	lobby.send_board(peer_id, JSON.stringify({"week": _rows(player_id, game, week), "all": _rows(player_id, game, 0),
			"best": accounts.best_score(player_id, game), "watching": watching(peer_id, court_id)}))


## {top: [{rank, name, score, mine}], own: {rank, score}} since `since`.
func _rows(player_id: int, game: String, since: int) -> Dictionary:
	var top: Array[Dictionary] = []
	for row in accounts.board(game, since, BOARD_SIZE):
		top.append({"rank": top.size() + 1, "name": row.name, "score": row.score, "mine": row.player_id == player_id})
	return {"top": top, "own": {"rank": accounts.rank_of(player_id, game, since),
			"score": accounts.best_score(player_id, game, since)}}


## Room members other than the peer standing at the court (not away).
func watching(peer_id: int, court_id: String) -> int:
	var code: String = room_of.call(peer_id)
	if code.is_empty():
		return 0
	var count := 0
	for member: int in members.call(code):
		var node := _node(member)
		if member != peer_id and node != null and courts.is_at(StringName(court_id), node.net_position):
			count += 1
	return count


func forget(peer_id: int) -> void:
	_rounds.erase(peer_id)
