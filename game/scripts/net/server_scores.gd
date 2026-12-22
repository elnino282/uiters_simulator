class_name ServerScores
extends RefCounted
## Minigame scores on the server (G6b, PD-047/048: the server decides, only it writes). One ScoreGame per game ID
## (PD-056) says where a round is played, how long it lasts, whether a summary fits and what it earns: Ném bóng
## (ShootoutScoreGame), the piano (PianoScoreGame, one leaderboard per song and difficulty: the `variant`) and the
## matches against the computer (NpcMatchScoreGame, kept for balancing and the daily challenges; no leaderboard).
## The classroom (ClassroomScoreGame) is played and scored by the server, which saves its lessons itself
## (record_server_round); its week's leaderboard adds up.
## A client opens a round when it starts; the server checks the player is logged in, in a room and standing at that
## place, and notes the time. When the round ends the client sends its summary; the server takes it only for an open
## round of at least the round's length (minus a little), not older than MAX_ROUND_SECONDS, that the game accepts.
## An accepted round is saved (AccountStore.add_score), compared with the player's best, and may give an item
## (ServerProgress.grant). The answer also carries the details of the player's round before it (`previous`, {} for a
## first round): the Ném bóng result shows "Lượt trước 5/12". The leaderboard is each player's best score this week
## (from Monday 00:00, Vietnam time) and of all time, top BOARD_SIZE plus the player's own row, with the room members near the place ("Đang xem").
## A round the database could not write is answered like a refused one (NOT_SAVED): no item, no signal.
## The summary is the client's word: the server can only check that it fits, not that it was played. It fits a game's
## limits (ScoreGame.is_possible) and what the server saw of the round (fits_play: its measured length, and for the
## piano the notes the client sent during it, in time with the round, notes_heard). A game that can count the round
## from what the client sent saves its own count instead (ScoreGame.recount: Ném bóng replays every throw, SEC-H2).
## An open round belongs to the account, not the connection (audit NET-06): when the connection ends it waits
## RESUME_SECONDS for the same account to log in again (resume), and the new connection plays it on and sends its result.

## An accepted round of the peer was saved (the daily challenges count it, PD-070).
signal round_saved(peer_id: int)
## A round the client played was saved (G12a, the ĐRL ledger): {row_id, new_record, won} (`won` for matches against
## the computer).
signal round_recorded(peer_id: int, game: String, info: Dictionary)
## The peer started a round of `game` (ServerMeasure).
signal round_opened(peer_id: int, game: String)

enum Refusal { NONE, NOT_LOGGED_IN, NOT_AT_COURT, UNKNOWN_GAME, NO_ROUND, TOO_EARLY, TOO_LATE, IMPOSSIBLE, NOT_SAVED }

## Characters of a round summary the server parses at most (Ném bóng's throws need about 4 KB).
const SUMMARY_MAX := 16384
## Refusals that only answer open_round: the round's result gets an answer of its own.
const OPENING_REFUSALS: Array[Refusal] = [Refusal.NOT_AT_COURT, Refusal.UNKNOWN_GAME]

const BOARD_SIZE := 5
const WEEK_SECONDS := 7 * 86400
## Vietnam time (UTC+7) for the week's start.
const TIME_ZONE := 7 * 3600
## An open round older than this is stale (the clock waits for the first throw, and the player may pause).
const MAX_ROUND_SECONDS := 1800
## Leaderboard requests a peer may make: BOARD_BURST at once, then BOARD_PER_SECOND a second (PD-058; audit
## 2026-12-11, PERF-01: _request_board is any_peer and each answer runs several queries). One over the limit is
## answered with the last board sent for the same game, variant and place, or an empty board, without a query.
const BOARD_PER_SECOND := 1.0
const BOARD_BURST := 3.0
## Boards kept per peer for those answers; the oldest goes first.
const BOARD_CACHE := 8
## The most notes a round keeps (notes_heard); the longest chart has far fewer.
const MAX_ROUND_NOTES := 4096
## Seconds an open round outlives the connection it was opened on (NET-06): ConnectionWiring connects and logs in again
## well within it.
const RESUME_SECONDS := 60

var lobby: NetLobby
var accounts: AccountStore
var login: ServerLogin
var progress: ServerProgress
## peer → room code, and room code → its members (NetServer.room_of / members).
var room_of: Callable
var members: Callable
## Game ID → its rules.
var games: Dictionary[String, ScoreGame] = {}
## Unix seconds now (tests replace it).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Seconds for the leaderboard's rate limit (tests replace it).
var uptime: Callable = RemotePlayer.now
## account → {game, court, variant, started, peer, notes}: `peer` is the connection playing it, 0 once that ended (at
## the Unix time `dropped`).
var _rounds: Dictionary[int, Dictionary] = {}
## account → {summary (its hash), answer, at (Unix time)} of the round saved last, for one sent again; kept
## RESUME_SECONDS.
var _saved: Dictionary[int, Dictionary] = {}
var _board_limit := RateLimit.new(BOARD_PER_SECOND, BOARD_BURST)
## peer → {"game|variant|court": the board JSON last sent}.
var _boards_sent: Dictionary[int, Dictionary] = {}


func _init(score_lobby: NetLobby, store: AccountStore, server_login: ServerLogin, server_progress: ServerProgress,
		peer_room: Callable, room_members: Callable) -> void:
	lobby = score_lobby
	accounts = store
	login = server_login
	progress = server_progress
	room_of = peer_room
	members = room_members
	for game: ScoreGame in [ShootoutScoreGame.new(), PianoScoreGame.new(), NpcMatchScoreGame.basketball(),
			NpcMatchScoreGame.football(), BadmintonScoreGame.new(), PoolScoreGame.new(), PingpongScoreGame.new(), ClassroomScoreGame.new()]:
		games[game.game_id()] = game


## Unix time of Monday 00:00 (Vietnam time) of the week holding `now`.
static func week_start(now: int) -> int:
	var day := floori(float(now + TIME_ZONE) / 86400.0)
	var monday := day - posmod(day + 3, 7)
	return monday * 86400 - TIME_ZONE


## The peer's player node, or null when it is not in a room.
func _node(peer_id: int) -> RemotePlayer:
	var code: String = room_of.call(peer_id)
	var room := lobby.room(code) if not code.is_empty() else null
	return room.player_node(peer_id) if room != null else null


func open_round(peer_id: int, game: String, court_id: String, variant: String = "") -> void:
	var refusal := Refusal.NONE
	var node := _node(peer_id)
	var rules: ScoreGame = games.get(game)
	if not login.is_logged_in(peer_id):
		refusal = Refusal.NOT_LOGGED_IN
	elif rules == null or not rules.has_variant(variant):
		refusal = Refusal.UNKNOWN_GAME
	elif node == null or not rules.is_at(node, court_id):
		refusal = Refusal.NOT_AT_COURT
	if refusal != Refusal.NONE:
		_rounds.erase(login.account_of(peer_id))
		lobby.send_round_result(peer_id, JSON.stringify({"game": game, "saved": false, "reason": refusal}))
		return
	_rounds[login.account_of(peer_id)] = {"game": game, "court": court_id, "variant": variant, "started": int(clock.call()),
			"peer": peer_id}
	round_opened.emit(peer_id, game)


## Checks and saves the summary of the peer's open round; answers round_result.
func finish_round(peer_id: int, game: String, summary_json: String) -> void:
	var json := JSON.new()
	# A longer summary is refused unread: the largest real one, Ném bóng with its throws, is about 4 KB.
	var summary: Variant = json.data if summary_json.length() <= SUMMARY_MAX and json.parse(summary_json) == OK else null
	var refusal := _check(peer_id, game, summary)
	var player_id := login.account_of(peer_id)
	if refusal == Refusal.NONE:
		# The game's own count of the round, when it can make one (Ném bóng's replay, SEC-H2): what is saved.
		summary = games[game].recount(summary, str(_rounds[player_id].variant), _played(_rounds[player_id]))
		if (summary as Dictionary).is_empty():
			refusal = Refusal.IMPOSSIBLE
	if refusal == Refusal.NO_ROUND and _saved.has(player_id) and _saved[player_id].summary == summary_json.hash():
		lobby.send_round_result(peer_id, _saved[player_id].answer)  # sent again (PX-21): its answer was lost
		return
	if refusal != Refusal.NONE:
		_rounds.erase(player_id)
		lobby.send_round_result(peer_id, JSON.stringify({"game": game, "saved": false, "reason": refusal}))
		return
	var variant := str(_rounds[player_id].variant)
	var rules := games[game]
	var now := int(clock.call())
	var score := rules.score(summary)
	var best_before := accounts.best_score(player_id, game, 0, variant)
	var previous := accounts.last_detail(player_id, game, variant)
	var row_id := accounts.add_score(player_id, game, score, rules.accuracy(summary), JSON.stringify(rules.detail(summary)), now, variant)
	if row_id == 0:
		lobby.send_round_result(peer_id, JSON.stringify({"game": game, "saved": false, "reason": Refusal.NOT_SAVED}))
		return  # the round stays open: the player may send it again
	_rounds.erase(player_id)
	var items: Array[String] = []
	for item_id in rules.rewards(summary):
		if progress.grant(peer_id, item_id):
			items.append(String(item_id))
	var answer := JSON.stringify({"game": game, "variant": variant, "saved": true, "score": score,
			"best": maxi(best_before, score), "new_record": score > best_before,
			"rank_week": accounts.rank_of(player_id, game, week_start(now), variant), "items": items,
			"previous": previous})
	_saved[player_id] = {"summary": summary_json.hash(), "answer": answer, "at": now}
	lobby.send_round_result(peer_id, answer)
	var won: bool = summary.has("winner") and summary.has("my_team") and int(summary.winner) == int(summary.my_team)
	round_recorded.emit(peer_id, game, {"row_id": row_id, "new_record": score > best_before, "won": won})
	round_saved.emit(peer_id)


## Saves a round the server itself played and scored (the classroom's lesson, PD-067 point 7): no client summary
## is involved. Returns what the player is told: {saved, best, new_record, week_total, week_rank, row_id}; `saved` is false
## for a peer that is not logged in, a game or variant the server does not know, or a row the database could not write.
func record_server_round(peer_id: int, game: String, variant: String, score: int, accuracy: float, detail: Dictionary, held_account: int = 0) -> Dictionary:
	var rules: ScoreGame = games.get(game)
	var player_id := login.account_of(peer_id) if login.is_logged_in(peer_id) else held_account
	if player_id <= 0 or rules == null or not rules.has_variant(variant):
		return {"saved": false}
	var now := int(clock.call())
	var best_before := accounts.best_score(player_id, game, 0, variant)
	var row_id := accounts.add_score(player_id, game, score, accuracy, JSON.stringify(detail), now, variant)
	if row_id == 0:
		return {"saved": false}
	var week := _rows(player_id, game, week_start(now), variant).own as Dictionary
	if login.is_logged_in(peer_id):
		round_saved.emit(peer_id)
	return {"saved": true, "best": maxi(best_before, score), "new_record": score > best_before,
			"week_total": int(week.score), "week_rank": int(week.rank), "row_id": row_id}


## The place of the peer's open round of `game` and `variant`, or "" when it has none.
func open_place(peer_id: int, game: String, variant: String) -> String:
	var entry := _round_of(peer_id)
	return str(entry.court) if str(entry.get("game", "")) == game and str(entry.get("variant", "")) == variant else ""


func _check(peer_id: int, game: String, summary: Variant) -> Refusal:
	if not login.is_logged_in(peer_id):
		return Refusal.NOT_LOGGED_IN
	var entry := _round_of(peer_id)
	if entry.is_empty() or str(entry.game) != game:
		return Refusal.NO_ROUND
	var rules := games[game]
	var variant := str(entry.variant)
	var elapsed := int(clock.call()) - int(entry.started)
	if elapsed < rules.min_seconds(variant):
		return Refusal.TOO_EARLY
	if elapsed > MAX_ROUND_SECONDS:
		return Refusal.TOO_LATE
	if not rules.is_possible(summary, variant) or not rules.fits_play(summary, variant, _played(entry)):
		return Refusal.IMPOSSIBLE
	return Refusal.NONE


## What the server saw of the open round `entry` (ScoreGame.fits_play): {seconds, notes}.
func _played(entry: Dictionary) -> Dictionary:
	return {"seconds": int(clock.call()) - int(entry.started), "notes": entry.get("notes", PackedInt32Array())}


## Sends the peer the leaderboard of `game` (and `variant`) at `court_id`: this week and all time, its own rows, its
## best (score and that round's accuracy), the friend just ahead of that best (`rival`: {name, score}, left out when
## there is none), and the room members who stand near the place.
func board(peer_id: int, game: String, court_id: String, variant: String = "") -> void:
	var rules: ScoreGame = games.get(game)
	if not login.is_logged_in(peer_id) or rules == null or not rules.has_variant(variant):
		return
	var key := "%s|%s|%s" % [game, variant, court_id]
	var sent: Dictionary = _boards_sent.get(peer_id, {})
	if not _board_limit.allow(peer_id, float(uptime.call())):
		lobby.send_board(peer_id, sent.get(key, JSON.stringify(empty_board(game, variant))))
		return
	var player_id := login.account_of(peer_id)
	var week := week_start(int(clock.call()))
	var names := watching_names(peer_id, game, court_id)
	var payload := {"game": game, "variant": variant,
			"week": _rows(player_id, game, week, variant), "all": _rows(player_id, game, 0, variant),
			"best": accounts.best_score(player_id, game, 0, variant),
			"best_accuracy": accounts.best_accuracy(player_id, game, variant),
			"watching": names.size(), "watching_names": names}
	payload.merge(rules.board_extra(accounts, player_id, variant, week))
	var rival := accounts.friend_ahead(player_id, game, int(payload.best), variant)
	if not rival.is_empty():
		payload["rival"] = rival
	var board_json := JSON.stringify(payload)
	sent.erase(key)
	if sent.size() >= BOARD_CACHE:
		sent.erase(sent.keys()[0])
	sent[key] = board_json
	_boards_sent[peer_id] = sent
	lobby.send_board(peer_id, board_json)


## A leaderboard with no rows and no best: the answer to a request over the limit when none was sent before.
static func empty_board(game: String, variant: String) -> Dictionary:
	var period := {"top": [], "own": {"rank": 0, "score": -1}}
	return {"game": game, "variant": variant, "week": period, "all": period.duplicate(true), "best": -1,
			"best_accuracy": -1.0, "watching": 0, "watching_names": []}


## {top: [{rank, name, score, mine}], own: {rank, score}} since `since`.
## The hot seat uses personal bests for both periods, with its own tie breakers.
func _rows(player_id: int, game: String, since: int, variant: String) -> Dictionary:
	if game == ClassRules.GAME_ID and variant == ClassRules.VARIANT:
		return accounts.hotseat_board(player_id, since, since + WEEK_SECONDS if since else 0, BOARD_SIZE)
	var adds := since > 0 and games[game].week_adds_up()
	var top: Array[Dictionary] = []
	var rows := accounts.sum_board(game, since, since + WEEK_SECONDS, BOARD_SIZE, variant) if adds \
			else accounts.board(game, since, BOARD_SIZE, variant)
	for row in rows:
		top.append({"rank": top.size() + 1, "name": row.name, "score": row.score, "mine": row.player_id == player_id})
	if adds:
		return {"top": top, "own": accounts.sum_place(player_id, game, since, since + WEEK_SECONDS, variant)}
	return {"top": top, "own": {"rank": accounts.rank_of(player_id, game, since, variant),
			"score": accounts.best_score(player_id, game, since, variant)}}


## How many room members other than the peer stand at the place.
func watching(peer_id: int, court_id: String, game: String = ShootoutRules.GAME_ID) -> int:
	return watching_names(peer_id, game, court_id).size()


## The display names of the room members other than the peer who stand at the place of `game`.
func watching_names(peer_id: int, game: String, court_id: String) -> Array[String]:
	var names: Array[String] = []
	var rules: ScoreGame = games.get(game)
	var code: String = room_of.call(peer_id)
	if code.is_empty() or rules == null:
		return names
	for member: int in members.call(code):
		var node := _node(member)
		if member != peer_id and node != null and rules.is_at(node, court_id):
			names.append(node.display_name)
	return names


## The peer's client sent piano notes ([t_ms, midi, …], NetRoom._submit_piano_notes), through ServerPiano.notes and
## its limits (SEC-H2): kept with its open round of the piano, at most MAX_ROUND_NOTES, for the game's fits_play()
## (SEC-02: a play's hits must be notes the client sent). A note whose song time is ahead of the time the round has
## been open is dropped (PianoScoreGame.notes_on_time): a whole chart cannot be sent at once.
func notes_heard(peer_id: int, batch: PackedInt32Array) -> void:
	var entry := _round_of(peer_id)
	if entry.is_empty() or str(entry.game) != PianoRules.GAME_ID or batch.size() % 2 != 0:
		return
	var on_time := PianoScoreGame.notes_on_time(batch, int(clock.call()) - int(entry.started))
	var heard: PackedInt32Array = entry.get("notes", PackedInt32Array())
	if heard.size() + on_time.size() > MAX_ROUND_NOTES * 2:
		return
	heard.append_array(on_time)
	entry["notes"] = heard


## The open round the peer plays, or {} (none, or one whose connection ended and was not resumed by this peer).
func _round_of(peer_id: int) -> Dictionary:
	var entry: Dictionary = _rounds.get(login.account_of(peer_id), {})
	return entry if int(entry.get("peer", 0)) == peer_id else {}


## The peer logged in (NET-06): a round its account left open when its connection ended, at most RESUME_SECONDS ago,
## is this peer's now.
func resume(peer_id: int) -> void:
	_forget_dropped()
	var entry: Dictionary = _rounds.get(login.account_of(peer_id), {})
	if entry.has("dropped"):
		entry.erase("dropped")
		entry["peer"] = peer_id


## Forgets the rounds whose connection ended more than RESUME_SECONDS ago.
func _forget_dropped() -> void:
	var now := int(clock.call())
	for account: int in _rounds.keys():
		if now - int(_rounds[account].get("dropped", now)) > RESUME_SECONDS:
			_rounds.erase(account)
	for account: int in _saved.keys():
		if now - int(_saved[account].at) > RESUME_SECONDS:
			_saved.erase(account)


## The peer's connection ended: its open round waits RESUME_SECONDS for the account (resume).
func forget(peer_id: int) -> void:
	_forget_dropped()
	for entry: Dictionary in _rounds.values():
		if int(entry.peer) == peer_id:
			entry["peer"] = 0
			entry["dropped"] = int(clock.call())
	_board_limit.forget(peer_id)
	_boards_sent.erase(peer_id)
