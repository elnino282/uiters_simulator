class_name ClassSession
extends RefCounted
## The classroom of one network room (PD-067), run by the server: a RefCounted without nodes, like ServerMatch, that
## sends everything through `send` (peer, kind, payload Dictionary) and is ticked with the server's clock in
## milliseconds. It keeps the seats (first come, first served), the lobby countdown that starts when the first real
## player sits, the NPC classmates that fill the class up to `min_class`, the questions and the scores.
## A lesson is two rounds of five questions (ClassParams). Round 1: READ → ANSWER (everyone taps one of four) → REVEAL
## → BOARD. Round 2 (C4): READ → HAND (hands go up, the server orders them as they arrive) → TURN (the first hand
## answers while the others guess Right or Wrong; a wrong or missing answer passes to the second hand after PASS) →
## REVEAL → BOARD. Then the PODIUM (the top three), the RESULT and a new lobby. Players who sit during a lesson watch
## it and play the next one. Events (C6): at most one golden question a lesson (its points tripled, a wrong answer
## costs) and at most one surprise roll call, carried by a board (the called must answer in time or lose points);
## the lecturer says a line at the lesson's moments ("teacher", to the whole room).
## Messages: "state" and "hands" to the whole room (seats, phase, countdown; whose hands are up); "question",
## "choices", "progress", "turn", "pass", "reveal", "board", "roll_call", "podium" and "result" to the real players of
## the lesson; "guesses" to the one answering; "refused" to one player; "teacher" to the whole room; "heard" to the one
## who answered, raised a hand, guessed or said "Có!" (whether it counts).
## One rule for every deadline: the session first settles what its clock has closed (tick), then hears the player. So an
## answer, a hand, a guess or a "Có!" counts up to the last millisecond before its time is up and never at or after it.
## A player of the lesson whose connection ends keeps its seat, score and hand (hold, MG-classroom-01): the lesson goes
## on, with the NPCs, and take_back gives them to its account's next connection with the question on.

enum Phase { LOBBY, READ, ANSWER, REVEAL, BOARD, RESULT, HAND, TURN, PASS, PODIUM }
enum Refusal { NONE, BAD_SEAT, TAKEN, ALREADY_SEATED, NOT_THERE }

## Why something a player did does not count ("heard"): its time was up; a hand raised too early is locked out.
const LATE := "late"
const EARLY := "early"
const PHASE_NAMES := {
	Phase.LOBBY: "lobby", Phase.READ: "read", Phase.ANSWER: "answer", Phase.REVEAL: "reveal", Phase.BOARD: "board",
	Phase.RESULT: "result", Phase.HAND: "hand", Phase.TURN: "turn", Phase.PASS: "pass",
	Phase.PODIUM: "podium",
}
## Rows of the podium.
const PODIUM_TOP := 3
## Rows of the top of a board.
const BOARD_TOP := 5
## Questions a player may read again after the lesson ("missed" in the result).
const MISSED_SHOWN := 2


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
	## Round 2: a hand raised before hands may go up locks this player out until then (server ms).
	var locked_until_ms: int = 0
	## Round 2: whether this member's hand is up for the current question, and when an NPC raises its own (-1: never).
	var hand_up: bool = false
	var bot_hand_at_ms: int = -1
	## Round 2, the current turn: the guess on the one answering (-1 none, 0 Wrong, 1 Right), and an NPC's plan.
	var guess: int = -1
	var bot_guess: int = -1
	var bot_guess_at_ms: int = 0
	## Round 2: this question counted as right for the grade book (answered right, or guessed right).
	var counted: bool = false
	## Round 2: the guesses on this question's turns, {order, right (what was guessed), correct, points}.
	var guesses: Array[Dictionary] = []
	## The lesson's questions this member got wrong, and those it let pass (_miss()).
	var wrong: Array[Dictionary] = []
	var skipped: Array[Dictionary] = []
	## The roll call: this member answered "Có!" (an NPC: whether it will).
	var present: bool = false


var phase: Phase = Phase.LOBBY
## (peer_id: int, kind: StringName, payload: Dictionary) → void.
var send: Callable
## () → the room's members (Array[int]), told about the seats.
var audience: Callable
## The Unix time in seconds (the subject of the day); tests give their own.
var now_unix: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## A person's avatar_json (ServerClassroom passes ServerLogin.avatar_of): the board rows carry it as "look" (an NPC's
## row carries its look_seed instead), so the podium shows everyone as they look in the room.
var avatar_of: Callable = func(_peer_id: int) -> String: return ""
## Question IDs the room has seen (kept across lessons: ID → true).
var seen: Dictionary = {}
var subject: StringName = &""
## What the server does with a real player's finished lesson (C7: it saves it): (peer, {subject, score, correct,
## total, rank, count, passed}) → more fields for that player's "result" message. Not set: nothing is added.
var on_result: Callable
## The lecturer's lines (the server sets them); without them the lecturer says nothing.
var teacher_lines: TeacherLines
## The questions of every lesson, in order (the demo set, --class-demo); empty: drawn from the bank.
var fixed_lesson: Array[ClassQuestion] = []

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
## Round 2: the hands up for the current question, in the order the server got them; whose turn it is (0 or 1); the
## one answering; what each turn came to (and who took it); and the points each member took on this question.
var _hands: Array[Member] = []
var _turn: int = 0
var _answerer: Member = null
var _turns: Array[Dictionary] = []
var _turn_members: Array[Member] = []
var _gained: Dictionary = {}
## The index of the lesson's golden question and of the question whose board carries the roll call (-1: none);
## who is called while a roll call runs.
var _golden_index: int = -1
var _roll_call_index: int = -1
var _called: Array[Member] = []
## When the beat on the projector began (server ms): a projector question's reading, or its reveal.
var _beat_ms: int = 0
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


## `peer` gets up (or left). A lesson with no real player of it left ends at once (those who only watch do not keep it).
func stand(peer: int, now_ms: int) -> void:
	_now_ms = now_ms
	var seat := seat_of(peer)
	if seat < 0:
		return
	var leaving := _seats[seat]
	_seats.erase(seat)
	# The order of the turns is settled once the hands closed; a hand that left is skipped when its turn comes.
	if phase == Phase.HAND and _hands.has(leaving):
		_hands.erase(leaving)
		_send_hands()
	if leaving == _answerer and phase == Phase.TURN and _has_students():
		_end_turn(now_ms)
	if phase != Phase.LOBBY and not _has_students():
		_back_to_lobby(now_ms)
		return
	if not has_players():
		_phase_end_ms = -1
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


## `peer` taps `choice` for question `number` (1-based) of the lesson; the first tap counts. In round 2 only the one whose
## turn it is may answer.
func answer(peer: int, number: int, choice: int, now_ms: int) -> void:
	tick(now_ms)
	var member := _student(peer)
	if member == null or choice < 0 or choice >= ClassQuestion.CHOICES or (number == _index + 1 and member.choice >= 0):
		return
	var open := number == _index + 1 and (phase == Phase.ANSWER or (phase == Phase.TURN and member == _answerer))
	_hear(peer, &"answer", number, "" if open else LATE)
	if not open:
		return
	member.choice = choice
	member.answered_ms = now_ms - _answer_start_ms
	if phase == Phase.TURN:
		_end_turn(now_ms)
	else:
		_send_progress()


## The roll call: `peer` answers "Có!" while its name is called.
func present(peer: int, now_ms: int) -> void:
	tick(now_ms)
	var member := _student(peer)
	if member == null or member.present and _called.has(member):
		return
	var open := phase == Phase.BOARD and _called.has(member)
	_hear(peer, &"present", _index + 1, "" if open else LATE)
	if open:
		member.present = true


## Round 2: `peer` raises a hand for question `number`. While the question is still being read it locks the player out
## for `r2_early_lock_ms` once hands may go up; a second raise, or one from outside the lesson, is ignored.
func raise_hand(peer: int, number: int, now_ms: int) -> void:
	tick(now_ms)
	var member := _student(peer)
	if member == null or (number == _index + 1 and (member.hand_up or round_number() != 2)):
		return
	if number != _index + 1 or not phase in [Phase.READ, Phase.HAND]:
		_hear(peer, &"hand", number, LATE)
	elif phase == Phase.READ:
		member.locked_until_ms = _phase_end_ms + _params.r2_early_lock_ms
		_hear(peer, &"hand", number, EARLY)
	elif now_ms < member.locked_until_ms:
		_hear(peer, &"hand", number, EARLY)
	else:
		_hear(peer, &"hand", number, "")
		_raise(member, now_ms)


## Round 2: `peer` guesses whether the one answering on turn `order` (1 or 2) of question `number` gets it right. The
## first guess of a turn counts; the one answering cannot guess.
func guess(peer: int, number: int, order: int, right: bool, now_ms: int) -> void:
	tick(now_ms)
	var member := _student(peer)
	if member == null:
		return
	if phase != Phase.TURN or number != _index + 1 or order != _turn + 1:
		_hear(peer, &"guess", number, LATE)
		return
	if member == _answerer or member.guess >= 0:
		return
	_hear(peer, &"guess", number, "")
	member.guess = 1 if right else 0
	_send_guesses()


## `peer`'s connection ended. In a lesson it plays its seat stays as it is (score, hand, its turn's time runs on), for
## take_back; true then. False when it sits nowhere or is not in the lesson: the caller gets it up.
func hold(peer: int) -> bool:
	return phase != Phase.LOBBY and _student(peer) != null


## The seat held for `old_peer` (hold) is `peer`'s now, its account's next connection: the room gets the state, and the
## player what it needs to go on with the question on. False when `old_peer` holds no seat or `peer` already sits.
func take_back(old_peer: int, peer: int, now_ms: int) -> bool:
	tick(now_ms)
	var seat := seat_of(old_peer)
	if seat < 0 or seat_of(peer) >= 0:
		return false
	var member := _seats[seat]
	member.peer = peer
	_send_state()
	if member.in_lesson and phase in [Phase.READ, Phase.ANSWER, Phase.HAND, Phase.TURN, Phase.PASS]:
		var left := maxi(_phase_end_ms - now_ms, 0)
		send.call(peer, &"question", _question_payload(left if phase == Phase.READ else 0))
		var choices := {"number": _index + 1, "choices": Array(current_question().choices)}
		if phase == Phase.ANSWER:
			send.call(peer, &"choices", choices.merged({"answer_ms": left}))
		elif phase != Phase.READ:
			send.call(peer, &"choices", choices.merged({"hand_ms": left if phase == Phase.HAND else 0}))
		if phase == Phase.TURN:
			send.call(peer, &"turn", {"number": _index + 1, "order": _turn + 1, "name": _answerer.name,
					"bot": _answerer.bot != null, "me": member == _answerer, "answer_ms": left})
	return true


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
				if round_number() == 2:
					_open_hands(now_ms)
				else:
					_open_answers(now_ms)
		Phase.HAND:
			for member: Member in _seats.values():
				if phase == Phase.HAND and member.bot != null and member.in_lesson and not member.hand_up \
						and member.bot_hand_at_ms >= 0 and now_ms >= member.bot_hand_at_ms:
					_raise(member, now_ms)
			if phase == Phase.HAND and now_ms >= _phase_end_ms:
				_close_hands(now_ms)
		Phase.TURN:
			_bots_turn(now_ms)
			if phase == Phase.TURN and now_ms >= _phase_end_ms:
				_end_turn(now_ms)
		Phase.PASS:
			if now_ms >= _phase_end_ms:
				_start_turn(1, now_ms)
		Phase.ANSWER:
			_bots_answer(now_ms)
			if now_ms >= _phase_end_ms or _everyone_answered():
				_reveal(now_ms)
		Phase.REVEAL:
			if now_ms >= _phase_end_ms:
				_board(now_ms)
		Phase.BOARD:
			if now_ms >= _phase_end_ms:
				_close_roll_call()
				if _index + 1 < _questions.size():
					_next_question(now_ms)
				elif _params.podium_ms > 0:
					_podium(now_ms)
				else:
					_result(now_ms)
		Phase.PODIUM:
			if now_ms >= _phase_end_ms:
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


## Whether a real player of the running lesson still sits here.
func _has_students() -> bool:
	return _seats.values().any(func(member: Member) -> bool: return member.bot == null and member.in_lesson)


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
		"round": round_number(),
		"screen": _screen(),
	}


## What the room's projector shows: the clip of the question on (C8), its beat (1 until the reveal, then 2) and how long
## ago the beat began. {}: nothing.
func _screen() -> Dictionary:
	var question := current_question()
	if question == null or question.clip.is_empty() or not phase in [Phase.READ, Phase.ANSWER, Phase.REVEAL, Phase.BOARD]:
		return {}
	return {"beat": 1 if phase in [Phase.READ, Phase.ANSWER] else 2, "clip": question.clip, "age_ms": maxi(_now_ms - _beat_ms, 0)}


## The round (1 or 2) of the question being asked; 0 outside a lesson.
func round_number() -> int:
	return _index / _params.questions_per_round + 1 if _index >= 0 and _index < _questions.size() else 0


## Whether the question being asked is the lesson's golden question.
func is_golden() -> bool:
	return _index >= 0 and _index == _golden_index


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
		member.wrong.clear()
		member.skipped.clear()
	_fill_with_bots()
	subject = _schedule.subject_on(now_unix.call())
	var size := _params.rounds * _params.questions_per_round
	var lesson: Array[ClassQuestion] = []
	if fixed_lesson.is_empty():
		lesson = _bank.lesson(_schedule, subject, size, _rng, seen)
	else:
		for question in fixed_lesson:
			lesson.append(question.shuffled(_rng))
	# The projector question (C8) is one for everyone to answer: in round 2 it trades places with round 1's last question.
	var clip_index := -1
	for index in lesson.size():
		if not lesson[index].clip.is_empty():
			clip_index = mini(index, _params.questions_per_round - 1)
			var other := lesson[clip_index]
			lesson[clip_index] = lesson[index]
			lesson[index] = other
			break
	_questions = lesson.slice(0, _params.rounds_played * _params.questions_per_round)
	for question in _questions:
		seen[question.id] = true
	_index = -1
	# At most one golden question (never the first, never the projector's) and one roll call a lesson.
	_golden_index = _rng.randi_range(1, _questions.size() - 1) if _questions.size() > 1 and _rng.randf() < _params.golden_chance else -1
	if _golden_index >= 0 and _golden_index == clip_index:
		_golden_index = _golden_index + 1 if _golden_index + 1 < _questions.size() else -1
	_roll_call_index = _rng.randi_range(0, _questions.size() - 1) if not _questions.is_empty() and _rng.randf() < _params.roll_call_chance else -1
	_say(TeacherLines.OPEN)
	_next_question(now_ms)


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
		member.locked_until_ms = 0
		member.hand_up = false
		member.bot_hand_at_ms = -1
		member.guess = -1
		member.counted = false
		member.guesses.clear()
	_hands.clear()
	_turns.clear()
	_turn_members.clear()
	_gained.clear()
	_answerer = null
	phase = Phase.READ
	_phase_end_ms = now_ms + _params.read_ms
	_beat_ms = now_ms
	var question := _questions[_index]
	if round_number() == 2:
		_send_hands()
	if is_golden():
		_say(TeacherLines.GOLDEN)
	elif not question.clip.is_empty():
		_say(TeacherLines.CLIP)
	_to_players(&"question", _question_payload(_params.read_ms))
	# After the question, so a player of the lesson already shows it: whoever watches sees which question is on.
	_send_state()


## The question on, as its players get it, with `read_ms` left to read it.
func _question_payload(read_ms: int) -> Dictionary:
	var question := current_question()
	return {
		"number": _index + 1, "total": _questions.size(), "round": round_number(), "rounds": _params.rounds_played,
		"golden": is_golden(),
		"text": question.text, "subject": String(subject), "read_ms": read_ms,
		"clip": question.clip,
	}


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


# --- round 2: hands, turns, guesses ---

## The reading time is over: the answers show and hands may go up.
func _open_hands(now_ms: int) -> void:
	phase = Phase.HAND
	_answer_start_ms = now_ms
	_phase_end_ms = now_ms + _params.r2_hand_ms
	var question := _questions[_index]
	for member: Member in _seats.values():
		if member.bot != null and member.in_lesson:
			var delay := member.bot.hand_delay_ms()
			member.bot_hand_at_ms = now_ms + delay if delay >= 0 and delay < _params.r2_hand_ms else -1
	_to_players(&"choices", {"number": _index + 1, "choices": Array(question.choices), "hand_ms": _params.r2_hand_ms})


## A hand goes up; the second one closes the window, since only two get a turn.
func _raise(member: Member, now_ms: int) -> void:
	member.hand_up = true
	_hands.append(member)
	_send_hands()
	if _hands.size() >= 2:
		_close_hands(now_ms)


func _close_hands(now_ms: int) -> void:
	if _hands.is_empty():
		# Nobody dared: the lecturer gives the answer and nobody scores.
		_say(TeacherLines.NO_HANDS)
		_reveal(now_ms)
	else:
		_start_turn(0, now_ms)


## The `order`-th hand (0 or 1) answers; everyone else in the lesson may guess Right or Wrong.
func _start_turn(order: int, now_ms: int) -> void:
	if order >= _hands.size() or not _seats.values().has(_hands[order]):
		_reveal(now_ms)
		return
	_turn = order
	_answerer = _hands[order]
	phase = Phase.TURN
	_answer_start_ms = now_ms
	_phase_end_ms = now_ms + _params.r2_answer_ms
	var question := _questions[_index]
	for member: Member in _seats.values():
		member.guess = -1
		member.bot_guess = -1
		if member.bot == null or not member.in_lesson:
			continue
		if member == _answerer:
			member.bot_choice = member.bot.choose(question)
			member.bot_at_ms = now_ms + mini(member.bot.answer_delay_ms(), _params.r2_answer_ms - 300)
		else:
			member.bot_guess = 1 if member.bot.guess() else 0
			member.bot_guess_at_ms = now_ms + _rng.randi_range(_params.bot_guess_min_ms, _params.bot_guess_max_ms)
	_send_hands()
	for member: Member in _seats.values():
		if member.bot == null and member.in_lesson:
			send.call(member.peer, &"turn", {"number": _index + 1, "order": order + 1, "name": _answerer.name,
					"bot": _answerer.bot != null, "me": member == _answerer, "answer_ms": _params.r2_answer_ms})
	_send_guesses()


func _bots_turn(now_ms: int) -> void:
	var guessed := false
	for member: Member in _seats.values():
		if member.bot != null and member.in_lesson and member != _answerer and member.guess < 0 and member.bot_guess >= 0 \
				and now_ms >= member.bot_guess_at_ms:
			member.guess = member.bot_guess
			guessed = true
	if guessed:
		_send_guesses()
	if _answerer != null and _answerer.bot != null and _answerer.choice < 0 and now_ms >= _answerer.bot_at_ms:
		_answerer.choice = _answerer.bot_choice
		_answerer.answered_ms = now_ms - _answer_start_ms
		_end_turn(now_ms)


## The turn is over (an answer, or time ran out, or the one answering left): score it and the guesses on it, then
## pass to the second hand after a wrong or missing first answer, else reveal. A question counts as right for the
## grade book for whoever answered it right or guessed right on a turn of it.
func _end_turn(now_ms: int) -> void:
	var question := _questions[_index]
	var answerer := _answerer
	var answered := answerer.choice >= 0
	var correct := answered and answerer.choice == question.answer
	var points := ClassRules.round2_points(_turn + 1, correct, is_golden(), _params) if answered else 0
	_gain(answerer, points)
	if correct and not answerer.counted:
		answerer.counted = true
		answerer.correct += 1
	var right_guesses := 0
	var wrong_guesses := 0
	for member: Member in _seats.values():
		if not member.in_lesson or member == answerer or member.guess < 0:
			continue
		right_guesses += member.guess
		wrong_guesses += 1 - member.guess
		var hit := (member.guess == 1) == correct
		var paid := ClassRules.guess_points(hit, _params)
		member.guesses.append({"order": _turn + 1, "right": member.guess == 1, "correct": hit, "points": paid})
		if hit:
			_gain(member, paid)
			if not member.counted:
				member.counted = true
				member.correct += 1
	_turns.append({"order": _turn + 1, "name": answerer.name, "bot": answerer.bot != null, "choice": answerer.choice,
			"correct": correct, "points": points, "guessed_right": right_guesses, "guessed_wrong": wrong_guesses})
	_turn_members.append(answerer)
	if not correct and _turn == 0 and _hands.size() >= 2 and _seats.values().has(_hands[1]):
		phase = Phase.PASS
		_phase_end_ms = now_ms + _params.r2_pass_ms
		for member: Member in _seats.values():
			if member.bot == null and member.in_lesson:
				send.call(member.peer, &"pass", {"number": _index + 1, "name": answerer.name, "answered": answered,
						"choice": answerer.choice, "next": _hands[1].name, "me_next": member == _hands[1],
						"my_guesses": member.guesses, "ms": _params.r2_pass_ms})
		_answerer = null
		_send_hands()
	else:
		_reveal(now_ms)


func _gain(member: Member, points: int) -> void:
	member.score += points
	_gained[member] = int(_gained.get(member, 0)) + points


## Round 2's reveal: the right answer, what each turn came to, and what this question gave each player.
func _reveal_round2() -> void:
	var question := _questions[_index]
	_answerer = null
	_send_hands()
	for member: Member in _seats.values():
		if member.bot == null and member.in_lesson:
			if not member.counted:
				_miss(member)
			send.call(member.peer, &"reveal", {
				"number": _index + 1, "round": 2, "answer": question.answer, "turns": _turns.duplicate(true),
				"my_turn": _turn_members.find(member) + 1, "my_guesses": member.guesses.duplicate(true),
				"counted": member.counted, "golden": is_golden(), "why": question.why,
				"points": int(_gained.get(member, 0)), "score": member.score, "streak": 0,
			})


func _reveal(now_ms: int) -> void:
	phase = Phase.REVEAL
	_phase_end_ms = now_ms + _params.reveal_ms
	_beat_ms = now_ms
	if round_number() == 2:
		_phase_end_ms = now_ms + _params.r2_reveal_ms
		_reveal_round2()
		return
	var question := _questions[_index]
	if not question.clip.is_empty():
		_phase_end_ms = now_ms + _params.clip_reveal_ms
	var counts := [0, 0, 0, 0]
	var points := {}
	for member: Member in _seats.values():
		if not member.in_lesson:
			continue
		var gained := 0
		if member.choice == question.answer:
			member.streak += 1
			member.correct += 1
			gained = ClassRules.round1_points(true, member.answered_ms, is_golden(), _params) + ClassRules.streak_bonus(member.streak, _params)
		else:
			member.streak = 0
			gained = ClassRules.round1_points(false, member.answered_ms, is_golden(), _params) if member.choice >= 0 else 0
		if member.choice >= 0:
			counts[member.choice] += 1
		member.score += gained
		points[member] = gained
	for member: Member in _seats.values():
		if member.bot == null and member.in_lesson:
			if member.choice != question.answer:
				_miss(member)
			send.call(member.peer, &"reveal", {
				"number": _index + 1, "round": 1, "why": question.why, "answer": question.answer, "counts": counts, "choice": member.choice,
				"correct": member.choice == question.answer, "points": points[member], "ms": member.answered_ms,
				"streak": member.streak, "score": member.score, "golden": is_golden(),
			})
	_say_after_round1(question)
	if not question.clip.is_empty():
		_send_state()


## `member` did not get the question on the board: kept to read again after the lesson.
func _miss(member: Member) -> void:
	var question := _questions[_index]
	(member.wrong if member.choice >= 0 else member.skipped).append({"number": _index + 1, "text": question.text,
			"answer": question.choices[question.answer], "mine": question.choices[member.choice] if member.choice >= 0 else "",
			"why": question.why})


## Round 1's reveal: one line of the lecturer on how the class did (a real player's run of three first).
func _say_after_round1(question: ClassQuestion) -> void:
	var playing := 0
	var right := 0
	var on_a_run := ""
	for member: Member in _seats.values():
		if not member.in_lesson:
			continue
		playing += 1
		right += 1 if member.choice == question.answer else 0
		if member.bot == null and member.streak == 3 and on_a_run.is_empty():
			on_a_run = member.name
	if not on_a_run.is_empty():
		_say(TeacherLines.STREAK, on_a_run)
	elif right == 0:
		_say(TeacherLines.ALL_WRONG)
	elif right == playing:
		_say(TeacherLines.ALL_RIGHT)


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
		top.append({"name": other.name, "score": other.score, "bot": other.bot != null, "me": other == member,
				"look": avatar_of.call(other.peer) if other.bot == null else "", "look_seed": other.look_seed})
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
	if _index == _roll_call_index:
		_open_roll_call(now_ms)


# --- the surprise roll call (C6) ---

## The board of this question carries the roll call: one real player of the lesson is called (and one NPC when there
## is one, so the lecturer has someone to tease). They have `roll_call_ms`; the board stays that long.
func _open_roll_call(now_ms: int) -> void:
	var players: Array[Member] = []
	var bots: Array[Member] = []
	for member: Member in _seats.values():
		if member.in_lesson:
			(bots if member.bot != null else players).append(member)
	if players.is_empty():
		return
	_called = [players[_rng.randi_range(0, players.size() - 1)]]
	if not bots.is_empty():
		_called.append(bots[_rng.randi_range(0, bots.size() - 1)])
	for member in _called:
		member.present = member.bot != null and not member.bot.misses_roll_call()
	_phase_end_ms = now_ms + maxi(_params.board_ms, _params.roll_call_ms)
	_say(TeacherLines.ROLL_CALL)
	var names := _called.map(func(member: Member) -> String: return member.name)
	for member: Member in _seats.values():
		if member.bot == null and member.in_lesson:
			send.call(member.peer, &"roll_call", {"number": _index + 1, "names": names, "me": _called.has(member),
					"ms": _params.roll_call_ms})


## The roll call's time is up: whoever was called and did not answer loses points.
func _close_roll_call() -> void:
	if _called.is_empty():
		return
	var results: Array = []
	var missed := ""
	for member in _called:
		if not _seats.values().has(member):
			continue
		member.score += ClassRules.roll_call_points(member.present, _params)
		results.append({"name": member.name, "bot": member.bot != null, "present": member.present})
		if not member.present and missed.is_empty():
			missed = member.name
	for member: Member in _seats.values():
		if member.bot == null and member.in_lesson:
			var mine := _called.has(member)
			send.call(member.peer, &"roll_call", {"number": _index + 1, "done": true, "results": results, "me": mine,
					"points": ClassRules.roll_call_points(member.present, _params) if mine else 0, "score": member.score})
	_called.clear()
	if not missed.is_empty():
		_say(TeacherLines.ROLL_CALL_MISS, missed)


# --- the end of the lesson ---

## The top three stand on the podium (C6) before the result. NPCs may stand there: they are ranked like anyone.
func _podium(now_ms: int) -> void:
	phase = Phase.PODIUM
	_phase_end_ms = now_ms + _params.podium_ms
	var ranked := _ranking()
	_say(TeacherLines.CLOSE)
	for member: Member in ranked:
		if member.bot == null:
			var board := _board_for(member, ranked, PODIUM_TOP)
			board["ms"] = _params.podium_ms
			send.call(member.peer, &"podium", board)
	_send_state()


func _result(now_ms: int) -> void:
	phase = Phase.RESULT
	_phase_end_ms = now_ms + _params.result_ms
	var ranked := _ranking()
	for member: Member in ranked:
		if member.bot == null:
			var board := _board_for(member, ranked, BOARD_TOP)
			board["passed"] = ClassRules.lesson_passed(member.correct, _questions.size(), _params)
			board["next_ms"] = _params.result_ms
			board["missed"] = (member.wrong + member.skipped).slice(0, MISSED_SHOWN)
			if on_result.is_valid():
				var peers: Array = []
				for other: Member in ranked:
					if other.bot == null and other.peer != member.peer:
						peers.append(other.peer)
				board.merge(on_result.call(member.peer, {"subject": String(subject), "score": member.score,
						"correct": member.correct, "total": _questions.size(), "rank": board.rank, "count": board.count,
						"passed": board.passed, "peers": peers}))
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
	_hands.clear()
	_answerer = null
	_called.clear()
	_golden_index = -1
	_roll_call_index = -1
	_send_hands()
	_phase_end_ms = now_ms + _params.lobby_ms if has_players() else -1
	_send_state()


# --- sending ---

func _member_of(peer: int) -> Member:
	var seat := seat_of(peer)
	return _seats[seat] if seat >= 0 else null


## `peer` when it plays the running lesson, else null.
func _student(peer: int) -> Member:
	var member := _member_of(peer)
	return member if member != null and member.in_lesson else null


## Tells `peer` whether its `what` (answer, hand, guess, present) for question `number` counts; `refusal`: LATE, EARLY or "".
func _hear(peer: int, what: StringName, number: int, refusal: String) -> void:
	send.call(peer, &"heard", {"what": String(what), "number": number, "ok": refusal.is_empty(), "reason": refusal})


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


## The lecturer says a line of `event` to the whole room (nothing without lines, or when the event has none).
func _say(event: StringName, who: String = "") -> void:
	if teacher_lines == null:
		return
	var text := teacher_lines.pick(event, _rng, who)
	if text.is_empty():
		return
	var payload := {"event": String(event), "speaker": teacher_lines.speaker, "text": text}
	for peer: int in audience.call():
		send.call(peer, &"teacher", payload)


## Round 2, to the whole room (the raised hands show in the room): the seats whose hand is up, in order, their names,
## and the seat of the one answering (-1: nobody).
func _send_hands() -> void:
	var seats: Array = []
	var names: Array = []
	var answering := -1
	for member in _hands:
		var seat: Variant = _seats.find_key(member)
		if seat != null:
			seats.append(int(seat))
			names.append(member.name)
			if member == _answerer:
				answering = int(seat)
	var payload := {"number": _index + 1, "seats": seats, "names": names, "answering": answering}
	for peer: int in audience.call():
		send.call(peer, &"hands", payload)


## Round 2, to the one answering (when it is a real player): how the class guesses so far.
func _send_guesses() -> void:
	if _answerer == null or _answerer.bot != null:
		return
	var right := 0
	var wrong := 0
	var guessers := 0
	for member: Member in _seats.values():
		if member.in_lesson and member != _answerer:
			guessers += 1
			right += 1 if member.guess == 1 else 0
			wrong += 1 if member.guess == 0 else 0
	send.call(_answerer.peer, &"guesses", {"number": _index + 1, "right": right, "wrong": wrong, "total": guessers})


func _send_state() -> void:
	var payload := state()
	for peer: int in audience.call():
		send.call(peer, &"state", payload)

