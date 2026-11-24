class_name ClassSession
extends RefCounted
## The classroom of one network room (PD-067), run by the server: a RefCounted without nodes, like ServerMatch, that
## sends everything through `send` (peer, kind, payload Dictionary) and is ticked with the server's clock in
## milliseconds. It keeps the seats (first come, first served), the lobby countdown that starts when the first real
## player sits, the NPC classmates that fill the class up to `min_class`, the questions and the scores.
## C3 plays round 1 only (ClassParams.rounds_played): five questions, each READ → ANSWER → REVEAL → BOARD, then the
## RESULT, then a new lobby. Players who sit during a lesson watch it and play the next one.
## Messages: "state" to the whole room (seats, phase, countdown); "question", "choices", "progress", "reveal",
## "board" and "result" to the real players of the lesson; "refused" to one player.

enum Phase { LOBBY, READ, ANSWER, REVEAL, BOARD, RESULT }
enum Refusal { NONE, BAD_SEAT, TAKEN, ALREADY_SEATED, NOT_THERE }

const PHASE_NAMES := {
	Phase.LOBBY: "lobby", Phase.READ: "read", Phase.ANSWER: "answer", Phase.REVEAL: "reveal", Phase.BOARD: "board",
	Phase.RESULT: "result",
}
## Rows of the top of a board.
const BOARD_TOP := 5


## Someone in a seat: a real player (peer > 0) or an NPC classmate (bot).
class Member:
	var peer: int = 0
	var name: String = ""
	var bot: ClassBot = null
	## Seeds the NPC's look on every client (AvatarLook.random).
	var look_seed: int = 0
	## Plays the current lesson (false: sat down during it and watches).
	var in_lesson: bool = false
	## Asked to start the lesson now (Vào học ngay); cleared with every new lobby.
	var ready: bool = false
	var score: int = 0
	var correct: int = 0
	var streak: int = 0
	## The current question: the choice (-1 none yet) and when it came, from the start of the answer time.
	var choice: int = -1
	var answered_ms: int = 0
	## An NPC's planned choice and the server time it taps it.
	var bot_choice: int = -1
	var bot_at_ms: int = 0


var phase: Phase = Phase.LOBBY
## (peer_id: int, kind: StringName, payload: Dictionary) → void.
var send: Callable
## () → the room's members (Array[int]), told about the seats.
var audience: Callable
## The Unix time in seconds (the subject of the day); tests give their own.
var now_unix: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Question IDs the room has seen (kept across lessons: ID → true).
var seen: Dictionary = {}
var subject: StringName = &""
## What the server does with a real player's finished lesson (C7: it saves it): (peer, {subject, score, correct,
## total, rank, count, passed}) → more fields for that player's "result" message. Not set: nothing is added.
var on_result: Callable

var _params: ClassParams
var _bank: QuestionBank
var _schedule: ClassSchedule
var _places: ClassroomPlaces
var _rng := RandomNumberGenerator.new()
## seat index → Member.
var _seats: Dictionary[int, Member] = {}
## When the current phase ends (server ms); -1 in a lobby nobody sits in.
var _phase_end_ms: int = -1
var _questions: Array[ClassQuestion] = []
var _index: int = -1
var _answer_start_ms: int = 0
## The last clock reading (the state's time left is counted from it).
var _now_ms: int = 0


func _init(params: ClassParams, bank: QuestionBank, schedule: ClassSchedule, places: ClassroomPlaces, sender: Callable,
		room_audience: Callable, rng_seed: int) -> void:
	_params = params
	_bank = bank
	_schedule = schedule
	_places = places
	send = sender
	audience = room_audience
	_rng.seed = rng_seed


# --- what players do ---

## `peer` (named `display_name`) sits on seat `seat`. In a lobby the first real player starts the countdown.
func sit(peer: int, display_name: String, seat: int, now_ms: int) -> Refusal:
	_now_ms = now_ms
	if seat < 0 or seat >= _places.seats.size():
		return Refusal.BAD_SEAT
	if seat_of(peer) >= 0:
		return Refusal.ALREADY_SEATED
	if _seats.has(seat):
		return Refusal.TAKEN
	var member := Member.new()
	member.peer = peer
	member.name = display_name
	_seats[seat] = member
	if phase == Phase.LOBBY and _phase_end_ms < 0:
		_phase_end_ms = now_ms + _params.lobby_ms
	_send_state()
	return Refusal.NONE


## `peer` gets up (or left). A lesson with no real player left ends at once.
func stand(peer: int, now_ms: int) -> void:
	_now_ms = now_ms
	var seat := seat_of(peer)
	if seat < 0:
		return
	_seats.erase(seat)
	if not has_players():
		if phase == Phase.LOBBY:
			_phase_end_ms = -1
		else:
			_back_to_lobby(now_ms)
			return
	elif phase == Phase.LOBBY and _everyone_ready():
		_phase_end_ms = now_ms
	_send_state()


## `peer` asks to start now (Vào học ngay, audit Sprint 3). Once every seated real player has asked, the lobby ends at
## once and the NPC classmates fill the class; until then the countdown runs on.
func ready_up(peer: int, now_ms: int) -> void:
	_now_ms = now_ms
	var member := _member_of(peer)
	if phase != Phase.LOBBY or member == null or member.ready:
		return
	member.ready = true
	if _everyone_ready():
		_phase_end_ms = now_ms
	_send_state()


## `peer` taps `choice` for question `number` (1-based) of the lesson. Late, repeated or stray taps are ignored.
func answer(peer: int, number: int, choice: int, now_ms: int) -> void:
	var member := _member_of(peer)
	if phase != Phase.ANSWER or number != _index + 1 or member == null or not member.in_lesson or member.choice >= 0 \
			or choice < 0 or choice >= ClassQuestion.CHOICES:
		return
	member.choice = choice
	member.answered_ms = now_ms - _answer_start_ms
	_send_progress()


## Sends the room's state to `peer` alone (a member who just walked in).
func send_state_to(peer: int) -> void:
	send.call(peer, &"state", state())


# --- the clock ---

func tick(now_ms: int) -> void:
	_now_ms = now_ms
	match phase:
		Phase.LOBBY:
			if _phase_end_ms >= 0 and now_ms >= _phase_end_ms:
				_start_lesson(now_ms)
		Phase.READ:
			if now_ms >= _phase_end_ms:
				_open_answers(now_ms)
		Phase.ANSWER:
			_bots_answer(now_ms)
			if now_ms >= _phase_end_ms or _everyone_answered():
				_reveal(now_ms)
		Phase.REVEAL:
			if now_ms >= _phase_end_ms:
				_board(now_ms)
		Phase.BOARD:
			if now_ms >= _phase_end_ms:
				if _index + 1 < _questions.size():
					_next_question(now_ms)
				else:
					_result(now_ms)
		Phase.RESULT:
			if now_ms >= _phase_end_ms:
				_back_to_lobby(now_ms)


# --- reading ---

## Whether every real player seated asked to start now (false in an empty class).
func _everyone_ready() -> bool:
	var players := 0
	for member: Member in _seats.values():
		if member.bot == null:
			players += 1
			if not member.ready:
				return false
	return players > 0


## Whether a real player sits here.
func has_players() -> bool:
	for member: Member in _seats.values():
		if member.bot == null:
			return true
	return false


func seat_of(peer: int) -> int:
	for seat in _seats:
		if _seats[seat].peer == peer and peer > 0:
			return seat
	return -1


## What the whole room sees: the phase and its time left (-1: no countdown), the subject, and who sits where.
func state() -> Dictionary:
	var seats: Array = []
	var real := 0
	var ready := 0
	for seat in _seats:
		var member := _seats[seat]
		seats.append([seat, member.peer, member.name, member.bot != null, member.look_seed])
		real += 1 if member.bot == null else 0
		ready += 1 if member.ready else 0
	var today := _schedule.subject_on(now_unix.call())
	var shown := subject if phase != Phase.LOBBY else today
	var entry := _schedule.subject(shown)
	return {
		"phase": PHASE_NAMES[phase],
		"ends_in_ms": maxi(_phase_end_ms - _now_ms, 0) if _phase_end_ms >= 0 else -1,
		"subject": String(shown),
		"subject_name": entry.display_name if entry != null else "",
		"weekday": ClassSchedule.vn_weekday(now_unix.call()),
		"seats": seats,
		"real": real,
		"ready": ready,
		"bots": _seats.size() - real,
		"capacity": _places.seats.size(),
		"min_class": _params.min_class,
		"question": _index + 1,
		"questions": _questions.size(),
	}


## The question being asked, or null outside a lesson.
func current_question() -> ClassQuestion:
	return _questions[_index] if _index >= 0 and _index < _questions.size() else null


## Everyone seated (Member), NPCs included.
func members() -> Array:
	return _seats.values()


# --- the lesson ---

func _start_lesson(now_ms: int) -> void:
	for member: Member in _seats.values():
		member.in_lesson = true
		member.score = 0
		member.correct = 0
		member.streak = 0
	_fill_with_bots()
	subject = _schedule.subject_on(now_unix.call())
	var size := _params.rounds * _params.questions_per_round
	var lesson := _bank.lesson(_schedule, subject, size, _rng, seen)
	_questions = lesson.slice(0, _params.rounds_played * _params.questions_per_round)
	for question in _questions:
		seen[question.id] = true
	_index = -1
	_next_question(now_ms)
	_send_state()


func _fill_with_bots() -> void:
	var free: Array[int] = []
	for seat in _places.seats.size():
		if not _seats.has(seat):
			free.append(seat)
	var missing := mini(_params.min_class - _seats.size(), free.size())
	if missing <= 0:
		return
	var personas := ClassBot.personas(missing, _rng)
	var used := {}
	for persona in personas:
		var seat: int = free.pop_at(_rng.randi_range(0, free.size() - 1))
		var member := Member.new()
		member.bot = ClassBot.new(persona, _params, _rng.randi())
		member.look_seed = _rng.randi()
		member.in_lesson = true
		var label := "Bot " + _params.bot_names[persona]
		used[label] = int(used.get(label, 0)) + 1
		member.name = label if used[label] == 1 else "%s %d" % [label, used[label]]
		_seats[seat] = member


func _next_question(now_ms: int) -> void:
	_index += 1
	for member: Member in _seats.values():
		member.choice = -1
		member.answered_ms = 0
	phase = Phase.READ
	_phase_end_ms = now_ms + _params.read_ms
	var question := _questions[_index]
	_to_players(&"question", {
		"number": _index + 1, "total": _questions.size(), "round": 1, "rounds": _params.rounds,
		"text": question.text, "subject": String(subject), "read_ms": _params.read_ms,
	})


func _open_answers(now_ms: int) -> void:
	phase = Phase.ANSWER
	_answer_start_ms = now_ms
	_phase_end_ms = now_ms + _params.r1_answer_ms
	var question := _questions[_index]
	for member: Member in _seats.values():
		if member.bot != null and member.in_lesson:
			member.bot_choice = member.bot.choose(question)
			member.bot_at_ms = now_ms + member.bot.answer_delay_ms()
	_to_players(&"choices", {"number": _index + 1, "choices": Array(question.choices), "answer_ms": _params.r1_answer_ms})
	_send_progress()


func _bots_answer(now_ms: int) -> void:
	var any := false
	for member: Member in _seats.values():
		if member.bot != null and member.in_lesson and member.choice < 0 and now_ms >= member.bot_at_ms:
			member.choice = member.bot_choice
			member.answered_ms = now_ms - _answer_start_ms
			any = true
	if any:
		_send_progress()


func _everyone_answered() -> bool:
	for member: Member in _seats.values():
		if member.in_lesson and member.choice < 0:
			return false
	return true


func _reveal(now_ms: int) -> void:
	phase = Phase.REVEAL
	_phase_end_ms = now_ms + _params.reveal_ms
	var question := _questions[_index]
	var counts := [0, 0, 0, 0]
	var points := {}
	for member: Member in _seats.values():
		if not member.in_lesson:
			continue
		var gained := 0
		if member.choice == question.answer:
			member.streak += 1
			member.correct += 1
			gained = ClassRules.round1_points(true, member.answered_ms, false, _params) + ClassRules.streak_bonus(member.streak, _params)
		else:
			member.streak = 0
			gained = ClassRules.round1_points(false, member.answered_ms, false, _params) if member.choice >= 0 else 0
		if member.choice >= 0:
			counts[member.choice] += 1
		member.score += gained
		points[member] = gained
	for member: Member in _seats.values():
		if member.bot == null and member.in_lesson:
			send.call(member.peer, &"reveal", {
				"number": _index + 1, "answer": question.answer, "counts": counts, "choice": member.choice,
				"correct": member.choice == question.answer, "points": points[member], "ms": member.answered_ms,
				"streak": member.streak, "score": member.score,
			})


func _ranking() -> Array:
	var ranked: Array = []
	for seat in _seats:
		if _seats[seat].in_lesson:
			ranked.append([_seats[seat], seat])
	ranked.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0].score > b[0].score or (a[0].score == b[0].score and a[1] < b[1]))
	var result: Array = []
	for entry: Array in ranked:
		result.append(entry[0])
	return result


## The board as `member` sees it: the top rows, its rank and score, and the gap to the rank above.
func _board_for(member: Member, ranked: Array, rows: int) -> Dictionary:
	var top: Array = []
	for index in mini(rows, ranked.size()):
		var other: Member = ranked[index]
		top.append({"name": other.name, "score": other.score, "bot": other.bot != null, "me": other == member})
	var rank := ranked.find(member)
	return {
		"number": _index + 1, "total": _questions.size(), "top": top, "rank": rank + 1, "count": ranked.size(),
		"score": member.score, "correct": member.correct,
		"gap": ranked[rank - 1].score - member.score if rank > 0 else 0,
	}


func _board(now_ms: int) -> void:
	phase = Phase.BOARD
	_phase_end_ms = now_ms + _params.board_ms
	var ranked := _ranking()
	for member: Member in ranked:
		if member.bot == null:
			send.call(member.peer, &"board", _board_for(member, ranked, BOARD_TOP))


func _result(now_ms: int) -> void:
	phase = Phase.RESULT
	_phase_end_ms = now_ms + _params.result_ms
	var ranked := _ranking()
	for member: Member in ranked:
		if member.bot == null:
			var board := _board_for(member, ranked, BOARD_TOP)
			board["passed"] = ClassRules.lesson_passed(member.correct, _questions.size(), _params)
			board["next_ms"] = _params.result_ms
			if on_result.is_valid():
				board.merge(on_result.call(member.peer, {"subject": String(subject), "score": member.score,
						"correct": member.correct, "total": _questions.size(), "rank": board.rank, "count": board.count,
						"passed": board.passed}))
			send.call(member.peer, &"result", board)
	_send_state()


## The lesson is over (or nobody real is left): the NPCs leave, the real players keep their seats, and the next
## lobby counts down if anyone sits.
func _back_to_lobby(now_ms: int) -> void:
	for seat: int in _seats.keys():
		if _seats[seat].bot != null:
			_seats.erase(seat)
		else:
			_seats[seat].in_lesson = false
			_seats[seat].ready = false
	phase = Phase.LOBBY
	_questions.clear()
	_index = -1
	_phase_end_ms = now_ms + _params.lobby_ms if has_players() else -1
	_send_state()


# --- sending ---

func _member_of(peer: int) -> Member:
	var seat := seat_of(peer)
	return _seats[seat] if seat >= 0 else null


func _to_players(kind: StringName, payload: Dictionary) -> void:
	for member: Member in _seats.values():
		if member.bot == null and member.in_lesson:
			send.call(member.peer, kind, payload)


func _send_progress() -> void:
	var answered := 0
	var total := 0
	for member: Member in _seats.values():
		if member.in_lesson:
			total += 1
			answered += 1 if member.choice >= 0 else 0
	_to_players(&"progress", {"number": _index + 1, "answered": answered, "total": total})


func _send_state() -> void:
	var payload := state()
	for peer: int in audience.call():
		send.call(peer, &"state", payload)

