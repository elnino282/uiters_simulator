class_name ClassRace
extends RefCounted
## A room's optional knowledge contest. Seats are stable across peer changes.
enum Phase { WAITING, INTRO, QUESTION, REVEAL, RESULT }
const MIN_PLAYERS := 2
const MAX_PLAYERS := 4
const QUESTIONS := 15

var phase := Phase.WAITING
var run: int
var players: Array[int] = []
var number: int = 0
var deadline: int = 0
var winner: int = -1
var drawn: bool = false
var scorer: int = -1
var contenders: Array[int] = []
var _picks: Dictionary[int, int] = {}
var _deck: Array[ClassQuestion] = []
var _params: ClassParams
var _rows: Dictionary[int, Dictionary] = {}


func _init(params: ClassParams, session_id: int) -> void:
	_params = params
	run = -session_id  # Separate from the positive hot-seat runs.


func join(seat: int, who: String, look: String) -> bool:
	if phase != Phase.WAITING or players.size() >= MAX_PLAYERS or players.has(seat) or seat < 0:
		return false
	players.append(seat)
	_rows[seat] = {"name": who, "look": look, "score": 0}
	return true


func can_start(seat: int) -> bool:
	return phase == Phase.WAITING and players.size() >= MIN_PLAYERS and players[0] == seat


func start(seat: int, deck: Array[ClassQuestion], now: int) -> bool:
	if not can_start(seat) or deck.size() != QUESTIONS + ClassRules.PLAYOFF_LIMIT:
		return false
	_deck = deck
	contenders.assign(players)
	phase = Phase.INTRO
	deadline = now + _params.intro_ms
	return true


func current_question() -> ClassQuestion:
	return _deck[number - 1] if number > 0 else null


func _duration() -> int:
	return _params.times_ms[(mini(number, QUESTIONS) - 1) / 5]


func _ask(now: int) -> void:
	number += 1
	scorer = -1
	_picks.clear()
	phase = Phase.QUESTION
	deadline = now + _duration()


func can_answer(seat: int) -> bool:
	return phase == Phase.QUESTION and contenders.has(seat) and not _picks.has(seat)


func answer(seat: int, choice: int, now: int) -> bool:
	if not can_answer(seat) or now >= deadline or choice < 0 or choice >= ClassQuestion.CHOICES:
		return false
	_picks[seat] = choice
	if choice == current_question().answer:
		scorer = seat
		_rows[seat].score += 1
	if scorer >= 0 or _picks.size() == contenders.size():
		_reveal(now)
	return true


func _reveal(now: int) -> void:
	phase = Phase.REVEAL
	deadline = now + _params.reveal_ms


func _leaders() -> Array[int]:
	var best := -1
	var leaders: Array[int] = []
	for seat in contenders:
		var points := int(_rows[seat].score)
		if points > best:
			best = points
			leaders.clear()
		if points == best:
			leaders.append(seat)
	return leaders


func _advance(now: int, rng: RandomNumberGenerator) -> void:
	if number >= QUESTIONS:
		contenders = _leaders()
		if contenders.size() == 1:
			_finish(contenders[0], now)
			return
		if number == _deck.size():
			drawn = true
			_finish(contenders[rng.randi_range(0, contenders.size() - 1)], now)
			return
	_ask(now)


func _finish(seat: int, now: int) -> void:
	winner = seat
	phase = Phase.RESULT
	deadline = now + _params.result_ms


func _reset() -> void:
	run -= 1
	phase = Phase.WAITING
	players.clear()
	contenders.clear()
	_rows.clear()
	_picks.clear()
	_deck = []
	number = 0
	deadline = 0
	scorer = -1
	winner = -1
	drawn = false


func tick(now: int, rng: RandomNumberGenerator) -> bool:
	if phase == Phase.WAITING or now < deadline:
		return false
	match phase:
		Phase.INTRO:
			_ask(now)
		Phase.QUESTION:
			_reveal(now)
		Phase.REVEAL:
			_advance(now, rng)
		Phase.RESULT:
			_reset()
	return true


func leave(seat: int, now: int) -> bool:
	if not players.has(seat):
		return false
	players.erase(seat)
	if players.is_empty():
		_reset()
	elif phase == Phase.WAITING:
		_rows.erase(seat)
	elif phase != Phase.RESULT and contenders.has(seat):
		contenders.erase(seat)
		_picks.erase(seat)
		if contenders.size() == 1:
			_finish(contenders[0], now)
		elif phase == Phase.QUESTION and _picks.size() == contenders.size():
			_reveal(now)
	return true


func snapshot(seat: int, now: int) -> Dictionary:
	if not players.has(seat):
		return {}
	var rows: Array[Dictionary] = []
	for id in _rows:
		if not players.has(id) and id != winner:
			continue
		rows.append(_rows[id].merged({"mine": id == seat, "active": contenders.has(id), "won": id == winner}))
	var state := {"phase": Phase.find_key(phase).to_lower(), "run": run, "number": number,
			"ms": maxi(0, deadline - now), "rows": rows, "captain": seat == players[0],
			"can_answer": can_answer(seat), "choice": _picks.get(seat, -1)}
	if phase in [Phase.QUESTION, Phase.REVEAL]:
		var q := current_question()
		state.merge({"total_ms": _duration(), "text": q.text, "choices": Array(q.choices), "screen": {}})
		if not q.clip.is_empty():
			state.screen = {"clip": q.clip, "beat": 2 if phase == Phase.REVEAL else 1}
		if phase == Phase.REVEAL:
			state.merge({"answer": q.answer, "why": q.why, "scorer": _rows[scorer].name if scorer >= 0 else ""})
	if phase == Phase.RESULT:
		state.merge({"winner": _rows[winner].name, "drawn": drawn})
	return state
