class_name ServerClassroom
extends RefCounted
## PD-111. One classroom per room, with seats held by account on a network drop.
signal lesson_saved(peer_id: int, row_id: int, step: int, classmates: Array)

const PARAMS: ClassParams = preload("res://data/minigames/classroom/classroom.tres")
const PLACES: ClassroomPlaces = preload("res://data/minigames/classroom/classroom_places.tres")
## How long a seat whose connection ended waits for its account (30 s, as the online matches').
const HOLD_MS := 30000

var lobby: NetLobby
var room_of: Callable
var members: Callable
var name_of: Callable
## A peer's avatar_json (NetServer: ServerLogin.avatar_of), so the HUD dresses each person in their look; unset: "".
var avatar_of: Callable = func(_peer_id: int) -> String: return ""
## A peer's account (NetServer: ServerLogin.account_of); unset: none, so no seat is held.
var account_of: Callable = func(_peer_id: int) -> int: return 0
## The server clock in milliseconds; tests give their own.
var clock: Callable = Time.get_ticks_msec
## Tests set their own (shorter lobby, no NPC delay…).
var params: ClassParams = PARAMS
var rng := RandomNumberGenerator.new()
## Where finished lessons are saved (NetServer sets it); without it nothing is saved.
var scores: ServerScores
## Every lesson asks the demo set (--class-demo, NetServer sets it).
var demo: bool = false
var _bank: QuestionBank
## Room code → its classroom.
var _sessions: Dictionary[String, ClassSession] = {}
## Account → {code, peer: its connection that ended, until: server ms}: a seat held for it.
var _held: Dictionary[int, Dictionary] = {}
## While a deploy's notice runs (ServerMaintenance, OPS-03) no lesson starts: a lobby's countdown waits, a lesson under
## way goes on.
var paused: bool = false
var _limit := RateLimit.new(6.0, 12.0)


func _init(net_lobby: NetLobby, peer_room: Callable, room_members: Callable, peer_name: Callable) -> void:
	lobby = net_lobby
	room_of = peer_room
	members = room_members
	name_of = peer_name
	_bank = QuestionBank.load_bank(QuestionBank.SUBJECTS)
	if _bank == null:
		push_error("ServerClassroom: the classroom questions do not load; the classroom stays closed")
	rng.randomize()


## The questions the next lessons draw from (ServerContent, PD-125): a lesson under way keeps those it drew. The demo
## (--class-demo) keeps the packaged bank.
func set_bank(bank: QuestionBank) -> void:
	if demo or bank == null:
		return
	_bank = bank
	for classroom: ClassSession in _sessions.values():
		classroom.set_bank(bank)


## The classroom of room `code`, or null when nobody used it yet.
func session(code: String) -> ClassSession:
	return _sessions.get(code)


func sit(peer_id: int, seat: int, code: String) -> void:
	if not _allowed(peer_id, code):
		return
	var node := _member_node(peer_id, code)
	var classroom := _open(code)
	if classroom == null:
		_send(peer_id, &"refused", {"reason": ClassSession.Refusal.UNAVAILABLE}, code)
		return
	# A reconnect can send sit before the state request. Restore at most one seat per account.
	if _give_back(peer_id, code):
		return
	if _held.has(int(account_of.call(peer_id))):
		_send(peer_id, &"refused", {"reason": ClassSession.Refusal.ALREADY_SEATED}, code)
		return
	var reason := ClassSession.Refusal.NOT_THERE
	if node != null and node.level_id == PLACES.level_id and seat >= 0 and seat < PLACES.seats.size() \
			and node.net_position.distance_to(PLACES.seats[seat]) <= PLACES.reach:
		reason = classroom.sit(peer_id, name_of.call(peer_id), seat, clock.call())
	elif seat < 0 or seat >= PLACES.seats.size():
		reason = ClassSession.Refusal.BAD_SEAT
	if reason != ClassSession.Refusal.NONE:
		_send(peer_id, &"refused", {"reason": reason}, code)


func stand(peer_id: int, code: String) -> void:
	var classroom := session(code)
	if classroom != null and room_of.call(peer_id) == code:
		classroom.stand(peer_id, clock.call())


func _allowed(peer: int, code: String) -> bool:
	return room_of.call(peer) == code and _limit.allow(peer, Time.get_ticks_msec() / 1000.0)


func act(peer: int, run: int, number: int, action: int, value: int, code: String) -> void:
	if not _allowed(peer, code):
		return
	var node := _member_node(peer, code)
	var game := session(code)
	if node != null and node.level_id == PLACES.level_id and game != null:
		game.paused = paused
		game.act(peer, run, number, action, value, clock.call())


func _friends(a: int, b: int) -> bool:
	if scores == null:
		return false
	var left: int = account_of.call(a)
	var right: int = account_of.call(b)
	return left > 0 and right > 0 and left != right and scores.accounts.friendship(left, right).get("status") == 1 \
			and not scores.accounts.blocks(left, right) and not scores.accounts.blocks(right, left)


## A member walked into the classroom: tell it who sits where. A seat held for its account is its again.
func request_state(peer_id: int, code: String) -> void:
	var classroom := _open(code) if _allowed(peer_id, code) else null
	if classroom != null and not _give_back(peer_id, code):
		classroom.send_state_to(peer_id)


## The seat held for the peer's account in room `code`, when the peer is in the classroom: true when it got it back.
func _give_back(peer_id: int, code: String) -> bool:
	var account: int = account_of.call(peer_id)
	var held: Dictionary = _held.get(account, {})
	var node := _member_node(peer_id, code)
	if held.is_empty() or str(held.code) != code or node == null or node.level_id != PLACES.level_id:
		return false
	_held.erase(account)
	if session(code) == null:
		return false
	if int(clock.call()) < int(held.until) and session(code).take_back(int(held.peer), peer_id, clock.call()):
		return true
	session(code).stand(int(held.peer), clock.call())  # it sat down somewhere else meanwhile
	return false


## A member changed level: away from the classroom it gets up.
func level_changed(peer_id: int, level_id: StringName) -> void:
	if level_id != PLACES.level_id:
		peer_left(peer_id)


## A member left its room (or the server): it gets up wherever it sat. `dropped`: its connection ended, so a seat in a
## lesson is held for its account.
func peer_left(peer_id: int, dropped: bool = false) -> void:
	var account: int = account_of.call(peer_id) if dropped else 0
	for code in _sessions:
		if account != 0 and _sessions[code].hold(peer_id):
			_held[account] = {"code": code, "peer": peer_id, "until": int(clock.call()) + HOLD_MS}
		else:
			_sessions[code].stand(peer_id, clock.call())


func tick() -> void:
	var now: int = clock.call()
	for account: int in _held.keys():
		var held := _held[account]
		if now >= int(held.until):
			_held.erase(account)
			if _sessions.has(str(held.code)):
				_sessions[str(held.code)].stand(int(held.peer), now)
	for code: String in _sessions.keys():
		var classroom := _sessions[code]
		classroom.paused = paused
		classroom.tick(now)  # Each mode guards new starts. Existing contests still need their clocks.
		if classroom.members().is_empty() and classroom.phase == ClassSession.Phase.LOBBY and lobby.room(code) == null:
			_sessions.erase(code)


## How many lessons are under way (the deploy's status, OPS-03).
func lessons() -> int:
	return _sessions.values().filter(func(classroom: ClassSession) -> bool:
		return classroom.phase != ClassSession.Phase.LOBBY \
				or (classroom.race != null and classroom.race.phase != ClassRace.Phase.WAITING)).size()


func _open(code: String) -> ClassSession:
	if _bank == null or lobby.room(code) == null:
		return null
	if not _sessions.has(code):
		var classroom := ClassSession.new(params, _bank, _send.bind(code), members.bind(code), rng.randi())
		classroom.race = ClassRace.new(params, classroom.run_id)
		classroom.avatar_of = avatar_of
		classroom.on_result = _save_lesson
		classroom.friends = _friends
		classroom.identity = account_of
		if demo:
			classroom.fixed_lesson = _bank.demo_lesson()
			if classroom.fixed_lesson.size() != 15:
				return null
		_sessions[code] = classroom
	return _sessions[code]


func _save_lesson(peer_id: int, row: Dictionary) -> Dictionary:
	if scores == null or demo:
		return {"saved": false}
	var account: int = account_of.call(peer_id)
	if account == 0:
		for id: int in _held:
			if _held[id].peer == peer_id:
				account = id
				break
	if account <= 0:
		return {"saved": false}
	var step := int(row.step)
	var details := {"correct": row.correct, "total": 15, "step": step, "helps": row.helps,
			"completed": int(row.correct >= 3)}
	var before := scores.accounts.drl_total(account)
	var saved := scores.record_server_round(peer_id, ClassRules.GAME_ID, ClassRules.VARIANT,
			int(row.score), float(row.correct) / 15.0, details, account)
	if saved.saved:
		if scores.login.is_logged_in(peer_id):
			lesson_saved.emit(peer_id, saved.row_id, step, row.peers)
		else:
			var now := int(scores.clock.call())
			var day := DailyRules.day_of(now)
			if step >= 5 and scores.accounts.drl_count(account, DrlRules.CLASS, day, day) < DrlRules.CLASS_PER_DAY:
				scores.accounts.add_drl_event(account, DrlRules.CLASS, "lesson:%d" % saved.row_id,
						DrlRules.class_points(step, not row.peers.is_empty()), day, now)
		saved.drl = scores.accounts.drl_total(account) - before
	return saved


## The title account `player_id` holds at Unix time `now`: last week's champion.
func champion_title(player_id: int, now: int) -> String:
	if scores == null:
		return ""
	return (scores.games[ClassRules.GAME_ID] as ClassroomScoreGame).champion_title(scores.accounts, player_id, ServerScores.week_start(now))


func _member_node(peer_id: int, code: String) -> RemotePlayer:
	if room_of.call(peer_id) != code or lobby.room(code) == null:
		return null
	return lobby.room(code).player_node(peer_id)


## Sends to a member of the room only (a peer that left in the meantime gets nothing).
func _send(peer_id: int, kind: StringName, payload: Dictionary, code: String) -> void:
	if room_of.call(peer_id) == code and lobby.room(code) != null:
		lobby.room(code).classroom.deliver(peer_id, kind, payload)
