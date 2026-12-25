class_name ClassSession
extends RefCounted
## PD-111. Monotonic milliseconds and injected callbacks for practice and server play.

enum Phase { LOBBY, INTRO, QUESTION, HELP, LOCKED, REVEAL, RESULT }
enum Refusal { NONE, BAD_SEAT, TAKEN, ALREADY_SEATED, NOT_THERE, UNAVAILABLE }
const A := ClassRules.Action
const MC: TeacherLines = preload("res://data/minigames/classroom/teacher_lines.tres")

## Server only. The classroom's own run and queue continue independently.
var race: ClassRace
var phase := Phase.LOBBY
var host: int = 0
var number: int = 0
var run_id: int = 0
var deadline: int = 0
var paused: bool = false
var on_result: Callable
var avatar_of: Callable = func(_peer: int) -> String: return ""
var friends: Callable = func(_a: int, _b: int) -> bool: return false
var identity: Callable = func(peer: int) -> int: return peer
var fixed_lesson: Array[ClassQuestion] = []
var _params: ClassParams
var _bank: QuestionBank
var _send: Callable
var _members: Callable
var _rng := RandomNumberGenerator.new()
var _seats: Dictionary = {}
var _queue: Array[int] = []
var _held: Dictionary = {}
var _seen: Dictionary = {}
var _race_seen: Dictionary = {}
var _questions: Array[ClassQuestion] = []
var _used: Array[int] = []
var _hidden: Array[int] = []
var _votes: Dictionary = {}
var _eligible: Dictionary = {}
var _friend: int = 0
var _remaining: int = 0
var _advice: String = ""
var _distribution: Array[int] = []
## How the poll's advice starts ("3 SV"), and the answer a friend or the NPC named (-1: none): what 50:50 keeps.
var _poll_label: String = ""
var _hint: int = -1
var _helper: int = 0
var _choice: int = -1
var _result: Dictionary = {}
var _history: Array[String] = []
var _line: String = ""
var _now: int = 0
var _look: String = ""


func _init(params: ClassParams, bank: QuestionBank, sender: Callable, room: Callable, rng_seed: int) -> void:
	_params = params
	_bank = bank
	_send = sender
	_members = room
	_rng.seed = rng_seed
	run_id = _rng.randi_range(1, 1000000000)


## The bank of the next draw (act, Action.JOIN); the questions of a lesson under way stay.
func set_bank(bank: QuestionBank) -> void:
	_bank = bank


func members() -> Array:
	return _members.call()


func seat_of(peer: int) -> int:
	return int(_seats[peer][0]) if _seats.has(peer) else -1


func _racing(peer: int) -> bool:
	return race != null and race.players.has(seat_of(peer))


func sit(peer: int, who: String, seat: int, now: int) -> Refusal:
	if seat < 0 or seat >= 36:
		return Refusal.BAD_SEAT
	if _seats.has(peer):
		return Refusal.ALREADY_SEATED
	for row: Array in _seats.values():
		if row[0] == seat:
			return Refusal.TAKEN
	_seats[peer] = [seat, peer, who, false, 0]
	_now = now
	_publish()
	return Refusal.NONE


func stand(peer: int, now: int) -> void:
	var seat := seat_of(peer)
	if not _seats.erase(peer):
		return
	if race != null:
		race.leave(seat, now)
	_now = now
	_held.erase(peer)
	var was_first: bool = not _queue.is_empty() and _queue.front() == peer
	_queue.erase(peer)
	if was_first and phase == Phase.LOBBY:
		deadline = now + _params.offer_ms
	if peer == host:
		_reset()
	elif peer == _friend:
		_finish_help(-1)
	_publish()


func hold(peer: int) -> bool:
	var playing := _racing(peer) and race.phase != ClassRace.Phase.WAITING
	if not _seats.has(peer) or (phase == Phase.LOBBY and not playing):
		return false
	_held[peer] = true
	return true


func take_back(old: int, peer: int, now: int) -> bool:
	if not _seats.has(old) or (old != peer and _seats.has(peer)) or not _held.erase(old):
		return false
	var row: Array = _seats[old]
	_seats.erase(old)
	row[1] = peer
	_seats[peer] = row
	if _queue.has(old):
		_queue[_queue.find(old)] = peer
	if host == old:
		host = peer
	if _friend == old:
		_friend = peer
	if _helper == old:
		_helper = peer
	_now = now
	_publish()
	return true


func act(peer: int, run: int, question: int, action: int, value: int, now: int) -> void:
	tick(now)
	if not _seats.has(peer) or _held.has(peer):
		return
	if race != null and run == race.run:
		_race_action(peer, question, action, value)
		return
	if _racing(peer) or run != run_id or number != question:
		return
	if action == A.JOIN and not paused:
		if phase == Phase.RESULT and peer == host and _queue.is_empty():
			_reset()  # Chơi lại: nobody waits, so the next run starts from the result (PX-20)
		if phase == Phase.LOBBY and (_queue.is_empty() or _queue.front() == peer):
			_queue.erase(peer)
			host = peer
			run_id += 1
			_look = avatar_of.call(peer)
			_questions = _bank.draw(_rng, _seen) if fixed_lesson.is_empty() else fixed_lesson
			_enter(Phase.INTRO, _params.intro_ms, MC.opening)
		elif (host != peer or phase == Phase.RESULT) and not _queue.has(peer):
			_queue.append(peer)
		else:
			return
	elif action == A.UNQUEUE and _queue.has(peer):
		var first: bool = _queue.front() == peer
		_queue.erase(peer)
		if first and phase == Phase.LOBBY:
			deadline = now + _params.offer_ms
	elif phase == Phase.HELP and peer != host:
		var account: int = identity.call(peer)
		if not _eligible.has(account) or _votes.has(account):
			return
		if action == A.VOTE and _friend == 0 and _valid(value):
			_votes[account] = value
			if friends.call(host, peer):
				_helper = peer
			# Everyone asked has voted: the class does not wait out the rest of the time.
			if _votes.size() < _eligible.size():
				send_state_to(peer)
				return
			_finish_help(-1)
		elif action == A.HINT and peer == _friend and (value == -1 or _valid(value)):
			_finish_help(value if friends.call(host, peer) else -1)
		else:
			return
	elif phase == Phase.QUESTION and peer == host:
		if action == A.LOCK and _valid(value):
			_choice = value
			_enter(Phase.LOCKED, _params.lock_ms, MC.suspense)
		elif action == A.STOP and number > 1:
			_finish(number - 1, "Dừng cuộc chơi")
		elif action in [A.HALF, A.POLL, A.FRIEND] and not _used.has(action):
			if action == A.FRIEND and not _friend_ids().has(value) and not (value == 0 and _friend_ids().is_empty()):
				return
			_used.append(action)
			if action == A.HALF:
				var wrong := [0, 1, 2, 3]
				wrong.erase(current_question().answer)
				wrong.remove_at(_rng.randi_range(0, 2))
				_hidden.assign(wrong)
				_keep_advice()
			else:
				_remaining = deadline - now
				_friend = value if action == A.FRIEND else 0
				_votes.clear()
				_eligible.clear()
				for other: int in _seats:
					if other != host and not _held.has(other) and not _racing(other) \
							and (action == A.POLL or other == value):
						_eligible[identity.call(other)] = true
				_enter(Phase.HELP, _params.help_ms, "Bạn nào có thể giúp em ấy?")
				if _eligible.is_empty():
					deadline = now + 1200
		else:
			return
	else:
		return
	_publish()


func _race_action(peer: int, question: int, action: int, value: int) -> void:
	var seat := seat_of(peer)
	if action == A.RACE_LEAVE:
		# Withdrawal is for the whole run, even if the question changed in transit.
		if race.leave(seat, _now):
			_publish_race(true)
		return
	if question != race.number:
		return
	if action == A.RACE_ANSWER:
		if race.answer(seat, value, _now):
			if race.phase == ClassRace.Phase.REVEAL:
				_publish_race(false)
			else:
				send_state_to(peer)
		return
	if paused:
		return
	if action == A.RACE_JOIN and peer != host and not _queue.has(peer) and phase != Phase.HELP:
		if race.join(seat, _seats[peer][2], avatar_of.call(peer)):
			_publish_race(true)
	elif action == A.RACE_START and race.can_start(seat):
		var deck := _bank.draw(_rng, _race_seen) if fixed_lesson.is_empty() else fixed_lesson.duplicate()
		deck.append_array(_bank.playoffs(_rng, deck.back()))
		if race.start(seat, deck, _now):
			_publish_race(true)


func _friend_ids() -> Array[int]:
	var ids: Array[int] = []
	for peer: int in _seats:
		if peer != host and not _held.has(peer) and not _racing(peer) and friends.call(host, peer):
			ids.append(peer)
	return ids


func current_question() -> ClassQuestion:
	return _questions[number - 1] if number > 0 else null


func _valid(value: int) -> bool:
	return value >= 0 and value < 4 and not _hidden.has(value)


## 50:50 removed two answers: the advice already given stays, over the answers that are left. A friend's answer that
## was removed is gone; the class's shares of the removed answers are dealt again between the two left.
func _keep_advice() -> void:
	if _hint >= 0:
		if _hidden.has(_hint):
			_advice = ""
			_hint = -1
		return
	if _distribution.is_empty():
		return
	var left: Array[int] = []
	for i in 4:
		if not _hidden.has(i):
			left.append(i)
	var total := _distribution[left[0]] + _distribution[left[1]]
	var first := roundi(100.0 * _distribution[left[0]] / total) if total > 0 else 50
	_distribution.assign([0, 0, 0, 0])
	_distribution[left[0]] = first
	_distribution[left[1]] = 100 - first
	_advice = _poll_advice()


func _poll_advice() -> String:
	var parts: Array[String] = []
	for i in 4:
		if not _hidden.has(i):
			parts.append("%s %d%%" % ["ABCD"[i], _distribution[i]])
	return _poll_label + " · " + "   ".join(parts)


func _finish_help(hint: int) -> void:
	_distribution.clear()
	_hint = -1
	if _used.back() == A.FRIEND:
		var asked := _friend != 0
		if hint >= 0:
			_helper = _friend
		else:
			hint = ClassBot.suggest(current_question(), _hidden, 0, _rng)
			_friend = 0
		_hint = hint
		_advice = "%s chọn %s" % [_seats[_friend][2] if _friend else "NPC", "ABCD"[hint]]
		if asked and _friend == 0:
			_advice = "Bạn chưa trả lời · " + _advice
	else:
		var votes := _votes.values()
		if votes.is_empty():
			for i in maxi(1, _params.min_class - _seats.size()):
				votes.append(ClassBot.suggest(current_question(), _hidden, i, _rng))
		var cumulative := 0
		for i in 4:
			var previous := roundi(100.0 * cumulative / votes.size())
			cumulative += votes.count(i)
			_distribution.append(roundi(100.0 * cumulative / votes.size()) - previous)
		_poll_label = "%d %s" % [votes.size(), "NPC" if _votes.is_empty() else "SV"]
		_advice = _poll_advice()
	_friend = 0
	# A lifeline used in the last moments still leaves the time to act on what it said.
	_enter(Phase.QUESTION, maxi(_remaining, _params.after_help_ms), "Em chọn đáp án nào?")


func _enter(next: Phase, duration: int, line: String) -> void:
	phase = next
	deadline = _now + duration
	_line = line
	for peer: int in members():
		_send.call(peer, &"teacher", {"speaker": MC.speaker, "text": line})


func _ask() -> void:
	number += 1
	_hidden.clear()
	_choice = -1
	_advice = ""
	_hint = -1
	_distribution.clear()
	_enter(Phase.QUESTION, _params.times_ms[(number - 1) / 5], MC.final_question if number == 15 else "Câu %d · Em chọn đáp án nào?" % number)


func _publish_race(include_lobby: bool) -> void:
	for peer: int in _seats:
		if not _held.has(peer) and (include_lobby or _racing(peer)):
			send_state_to(peer)


func tick(now: int) -> void:
	_now = now
	if race != null and race.tick(now, _rng):
		_publish_race(race.phase == ClassRace.Phase.WAITING)
	if now < deadline:
		return
	match phase:
		Phase.LOBBY:
			if paused or _queue.is_empty():
				return
			_queue.pop_front()
			deadline = now + _params.offer_ms
		Phase.INTRO:
			_ask()
		Phase.HELP:
			_finish_help(-1)
		Phase.QUESTION, Phase.LOCKED:
			var q := current_question()
			var correct := q.answer == _choice
			var mine := "Hết giờ" if _choice < 0 else "Em chọn: %s · %s" % [q.choices[_choice], "Đúng" if correct else "Sai"]
			_history.append("%d. %s\n%s\n%s" % [number, q.text, mine,
					q.why if correct else "Đáp án: %s · %s" % [q.choices[q.answer], q.why]])
			var line := MC.wrong if not correct else (MC.safe if number == 10 else MC.right)
			if correct and number == 5:
				line = "Em đã vượt mốc an toàn đầu tiên!"
			_enter(Phase.REVEAL, _params.reveal_ms, line)
		Phase.REVEAL:
			if current_question().answer != _choice:
				_finish(ClassRules.floor_step(number - 1), "Hết giờ" if _choice < 0 else "Chưa chính xác")
			elif number == 15:
				_finish(15, "Nhà vô địch")
			else:
				_ask()
		Phase.RESULT:
			_reset()
	_publish()


func _finish(step: int, reason: String) -> void:
	var correct := 15 if step == 15 else number - 1
	_result = {"step": step, "correct": correct, "score": ClassRules.LADDER[step], "reason": reason,
			"helps": _used.size(), "history": _history.duplicate()}
	if on_result.is_valid() and fixed_lesson.is_empty():
		_result.merge(on_result.call(host, {"score": _result.score, "step": step, "correct": correct,
				"helps": _used.size(), "peers": [_helper] if _helper else []}))
	_enter(Phase.RESULT, _params.result_ms, MC.victory if step == 15 else "Hẹn gặp lại em ở lượt sau!")


func _reset() -> void:
	phase = Phase.LOBBY
	number = 0
	host = 0
	_friend = 0
	_helper = 0
	_line = ""
	_look = ""
	_used.clear()
	_hidden.clear()
	_history.clear()
	_questions = []
	_result = {}
	deadline = _now + _params.offer_ms


func _publish() -> void:
	for peer: int in members():
		send_state_to(peer)


func send_state_to(peer: int) -> void:
	var seats := _seats.values()
	if host:
		for index in 36:
			if seats.size() >= _params.min_class:
				break
			if not _seats.values().any(func(row: Array) -> bool: return row[0] == index):
				seats.append([index, -1 - index, "NPC", true, run_id + index])
	var state := {"phase": Phase.find_key(phase).to_lower(), "seats": seats, "run": run_id,
			"number": number, "ms": maxi(0, deadline - _now), "screen": {}}
	if number and not current_question().clip.is_empty() and phase != Phase.RESULT:
		state.screen = {"clip": current_question().clip, "beat": 2 if phase == Phase.REVEAL else 1}
	if number > 0:
		state.screen.step = number
		state.screen.locked = _choice
		if phase == Phase.REVEAL:
			state.screen.answer = current_question().answer
	if _seats.has(peer):
		state.merge({"mine": peer == host, "who": _seats[host][2] if host else "", "look": _look,
				"line": _line, "queue": _queue.map(func(id: int) -> String: return _seats[id][2]),
				"position": _queue.find(peer), "used": _used.duplicate(), "hidden": _hidden.duplicate()})
		if number and phase != Phase.RESULT:
			var q := current_question()
			state.total_ms = _params.times_ms[(number - 1) / 5]
			state.merge({"text": q.text, "choices": Array(q.choices)})
			if phase in [Phase.LOCKED, Phase.REVEAL]:
				state.choice = _choice
			if phase == Phase.REVEAL:
				state.merge({"answer": q.answer, "why": q.why})
			if peer == host and phase == Phase.QUESTION:
				state.advice = _advice
				state.distribution = _distribution.duplicate()
				state.friends = _friend_ids().map(func(id: int) -> Array: return [id, _seats[id][2]])
			if phase == Phase.HELP and peer != host:
				var account: int = identity.call(peer)
				state.poll = _friend == 0 and _eligible.has(account) and not _votes.has(account)
				state.hint = peer == _friend and friends.call(host, peer)
		if phase == Phase.RESULT:
			state.result = _result.duplicate()
			if peer != host:
				for key in ["saved", "best", "week_rank", "week_total", "new_record", "drl", "row_id"]:
					state.result.erase(key)
		if _racing(peer):
			state.race = race.snapshot(seat_of(peer), _now)
		elif race != null and not paused and peer != host and not _queue.has(peer) and phase != Phase.HELP:
			state.race_run = race.run
			state.race_count = race.players.size() if race.phase == ClassRace.Phase.WAITING else -1
	_send.call(peer, &"state", state)
