class_name ServerClassroom
extends RefCounted
## The classrooms of the server (PD-067): one ClassSession per network room, made when someone first sits or asks for
## the room's state, ticked on physics_frame like ServerMatches. It checks a request before the session sees it: the
## peer is a member of that room, is in the classroom level, and stands near the seat it asks for. A member who leaves
## the room or the classroom level gets up, except a player of a lesson whose connection ends (MG-classroom-01): its
## seat, score and hand wait HOLD_MS for its account (ClassSession.hold), and the account's next connection gets them
## back when it asks for the room's state in the classroom; then the seat is given up.

## A real player's lesson was saved (G12a, the ĐRL ledger): its scores row, its rank among the whole class (NPCs
## included) and the peers of the other real players.
signal lesson_saved(peer_id: int, row_id: int, rank: int, classmates: Array)

const PARAMS: ClassParams = preload("res://data/minigames/classroom/classroom.tres")
const SCHEDULE: ClassSchedule = preload("res://data/minigames/classroom/class_schedule.tres")
const PLACES: ClassroomPlaces = preload("res://data/minigames/classroom/classroom_places.tres")
const TEACHER: TeacherLines = preload("res://data/minigames/classroom/teacher_lines.tres")
## How long a seat whose connection ended waits for its account (30 s, as the online matches').
const HOLD_MS := 30000

var lobby: NetLobby
var room_of: Callable
var members: Callable
var name_of: Callable
## A peer's avatar_json (NetServer: ServerLogin.avatar_of), so the podium dresses each person in their look; unset: "".
var avatar_of: Callable = func(_peer_id: int) -> String: return ""
## A peer's account (NetServer: ServerLogin.account_of); unset: none, so no seat is held.
var account_of: Callable = func(_peer_id: int) -> int: return 0
## The server clock in milliseconds and the Unix time in seconds; tests give their own.
var clock: Callable = Time.get_ticks_msec
var now_unix: Callable = func() -> int: return int(Time.get_unix_time_from_system())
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


func _init(net_lobby: NetLobby, peer_room: Callable, room_members: Callable, peer_name: Callable) -> void:
	lobby = net_lobby
	room_of = peer_room
	members = room_members
	name_of = peer_name
	_bank = QuestionBank.load_bank(SCHEDULE.bank_subjects())
	if _bank == null:
		push_error("ServerClassroom: the classroom questions do not load; the classroom stays closed")
	rng.randomize()


## The classroom of room `code`, or null when nobody used it yet.
func session(code: String) -> ClassSession:
	return _sessions.get(code)


func sit(peer_id: int, seat: int, code: String) -> void:
	var node := _member_node(peer_id, code)
	var classroom := _open(code)
	if classroom == null:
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


func answer(peer_id: int, number: int, choice: int, code: String) -> void:
	var classroom := session(code)
	if classroom != null and room_of.call(peer_id) == code:
		classroom.answer(peer_id, number, choice, clock.call())


func present(peer_id: int, code: String) -> void:
	var classroom := session(code)
	if classroom != null and room_of.call(peer_id) == code:
		classroom.present(peer_id, clock.call())


func raise_hand(peer_id: int, number: int, code: String) -> void:
	var classroom := session(code)
	if classroom != null and room_of.call(peer_id) == code:
		classroom.raise_hand(peer_id, number, clock.call())


func guess(peer_id: int, number: int, order: int, right: bool, code: String) -> void:
	var classroom := session(code)
	if classroom != null and room_of.call(peer_id) == code:
		classroom.guess(peer_id, number, order, right, clock.call())


## Vào học ngay: a seated member asks to start without waiting.
func start_now(peer_id: int, code: String) -> void:
	var classroom := session(code)
	if classroom != null and room_of.call(peer_id) == code:
		classroom.ready_up(peer_id, clock.call())


## A member walked into the classroom: tell it who sits where. A seat held for its account is its again.
func request_state(peer_id: int, code: String) -> void:
	var classroom := _open(code) if room_of.call(peer_id) == code else null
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
	if session(code).take_back(int(held.peer), peer_id, clock.call()):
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
		if not (paused and classroom.phase == ClassSession.Phase.LOBBY):
			classroom.tick(now)
		if classroom.members().is_empty() and classroom.phase == ClassSession.Phase.LOBBY and lobby.room(code) == null:
			_sessions.erase(code)


## How many lessons are under way (the deploy's status, OPS-03).
func lessons() -> int:
	return _sessions.values().filter(func(classroom: ClassSession) -> bool:
		return classroom.phase != ClassSession.Phase.LOBBY).size()


func _open(code: String) -> ClassSession:
	if _bank == null or lobby.room(code) == null:
		return null
	if not _sessions.has(code):
		var classroom := ClassSession.new(params, _bank, SCHEDULE, PLACES, _send.bind(code), members.bind(code), rng.randi())
		classroom.now_unix = now_unix
		classroom.avatar_of = avatar_of
		classroom.on_result = _save_lesson
		classroom.teacher_lines = TEACHER
		if demo:
			classroom.fixed_lesson = _bank.demo_lesson()
		_sessions[code] = classroom
	return _sessions[code]


## A real player finished a lesson (C7): the server saves its score for the subject and tells the player its record,
## its week and its grade book. NPCs never get here (ClassSession only reports real players).
func _save_lesson(peer_id: int, row: Dictionary) -> Dictionary:
	if scores == null:
		return {"saved": false}
	var game := scores.games[ClassRules.GAME_ID] as ClassroomScoreGame
	var total := maxi(int(row.total), 1)
	var saved := scores.record_server_round(peer_id, ClassRules.GAME_ID, str(row.subject), int(row.score),
			float(row.correct) / total, {"correct": int(row.correct), "total": int(row.total), "rank": int(row.rank),
			"count": int(row.count), "passed": int(bool(row.passed))})
	if bool(saved.saved):
		lesson_saved.emit(peer_id, int(saved.get("row_id", 0)), int(row.rank), row.get("peers", []))
		saved["passed_lessons"] = game.passed_lessons(scores.accounts, scores.login.account_of(peer_id), str(row.subject))
		saved["lessons_to_pass"] = params.lessons_to_pass
	return saved


## The title account `player_id` holds at Unix time `now`: "Thủ khoa <môn>" for last week's first place of a subject.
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
