class_name PingpongMatchClient
extends RefCounted
## PD-114. The match as one seat plays and sees it. `game` runs ahead of the server: the inputs it has not answered
## yet are replayed on its last state, so the seat's own swing meets the ball when the player sees it. The other
## seat's swing is only known some ticks later (`_lag`), so what is shown slides between two times: a ball coming to
## this seat and this seat's stroke are shown as played ahead; on its way to the other seat the ball falls back (it
## flies a little slower) until it is at the last state the server confirmed, where the other paddle always is, and on
## its way back it catches up again. The ball then never jumps when the answer to a stroke arrives.
## Points come from the server's states only. A contact is told (`met`) as the ball on show passes it, once.

signal met(hits: PackedFloat32Array)
signal point(seat: int, reason: StringName)

## Ticks the shown ball takes to fall back by the whole lag, and to catch up again.
const FALL_BACK := 26.0
const CATCH_UP := 16.0
## Ticks of what was played that are kept to be shown.
const KEEP := 90
## The shown ball's correction after a state that differs from what was played ahead: none beyond FIX_LIMIT metres (it
## was put somewhere), and what is left of it each tick.
const FIX_LIMIT := 1.0
const FIX_LEFT := 0.8
## A shown time further than this from where it should be starts there (ticks).
const LOST := 45.0
## Two bounces on one half (or touches of the net) closer than this are one, told twice (ticks).
const SAME_BOUNCE := 5

var game := PingpongMatch.new(PingpongServerMatch.PARAMS)
var seat: int
var id: int
var frame := -1
var seq := 0
var countdown := 0
var remaining := 0
var away := 0
var delay_ms := 0
var stalled := false
var send_input: Callable
## How fast the other paddle moved at the last confirmed state.
var other_swing := Vector3.ZERO
var _pending: Array[Vector2i] = []
var _confirmed_score: Array[int] = [0, 0]
var _last_frame := 0
var _ack := 0
var _other := 0
var _first := true
## By match tick: the ball, the contacts of that tick, and the other paddle.
var _balls: Dictionary[int, Vector3] = {}
var _hits: Dictionary[int, PackedFloat32Array] = {}
var _others: Dictionary[int, Vector3] = {}
## The tick of the last confirmed state, and how far `game` gets ahead of it at most (eased down).
var _sure := 0
var _lag := 0.0
## How far the shown ball is behind `game`, and the match time shown now and a tick ago: the ball's, the other paddle's.
var _behind := 0.0
var _at := Vector2.ZERO
var _other_at := Vector2.ZERO
var _fix := Vector3.ZERO
var _fix_before := Vector3.ZERO
## The half (the sign of z) of the last stroke told and the points played before it; that of the last bounce told and
## its tick; the tick of the last touch of the net told.
var _told_stroke := Vector2.ZERO
var _told_bounce := Vector2.ZERO
var _told_net := -KEEP


func _init(my_seat: int, state: Dictionary) -> void:
	seat = my_seat
	id = state.id
	snapshot(state)


func snapshot(data: Dictionary) -> void:
	if data.id != id or data.frame <= frame:
		return
	var initial := frame < 0
	frame = data.frame
	_last_frame = 0
	stalled = false
	away = maxi(data.away[0], data.away[1])
	countdown = data.countdown
	remaining = data.remaining
	var ack := int(data.ack)
	while not _pending.is_empty() and _pending.front().x <= ack:
		_pending.pop_front()
	if ack > _ack:
		var elapsed := maxi(0, seq - ack) * 1000.0 / 60.0
		delay_ms = roundi(elapsed if _ack == 0 else lerpf(delay_ms, elapsed, 0.2))
		_ack = ack
	var before := ball_at(0.0)
	var shown := ball_at(1.0)
	game.restore(data.state)
	_sure = game.tick
	var opponent := game.paddles[1 - seat]
	other_swing = opponent.velocity
	_other = PingpongInput.pack(opponent.position.dot(PingpongParams.right(1 - seat)), absf(opponent.position.z))
	_learn(data.hits)
	var scored := _confirmed_score != game.score
	var awarded := 0 if game.score[0] > _confirmed_score[0] else 1
	_confirmed_score.assign(game.score)
	if initial or frozen():
		_pending.clear()
		_first = true
		_settle()
	else:
		for sample in _pending:
			_predict(sample.y)
		_fix_before = _correction(before, _at.x)
		_fix = _correction(shown, _at.y)
	if not initial:
		if _sure <= floori(_at.y):
			_tell(data.hits, _sure)
		if scored:
			point.emit(awarded, data.reason)


func slow_connection() -> bool:
	return stalled or _last_frame > 12 or delay_ms >= 150


func frozen() -> bool:
	return stalled or PingpongServerMatch.holds(game, countdown, away)


func advance(paddle: int) -> void:
	_last_frame += 1
	stalled = _last_frame > 30 or not send_input.is_valid()
	# Where the paddle is after a stall is no swing.
	_first = _first or stalled
	if frozen():
		_at.x = _at.y
		_other_at.x = _other_at.y
		_fix_before = _fix
		return
	seq += 1
	if _first:
		paddle |= PingpongInput.FRESH
		_first = false
	send_input.call(id, seq, game.tick, paddle)
	if _pending.size() >= 60:
		_pending.pop_front()
	_pending.append(Vector2i(seq, paddle))
	_predict(paddle)
	_slide()


## The ball and the other seat's paddle as shown, `share` of the way through this tick.
func ball_at(share: float) -> Vector3:
	return _ball(lerpf(_at.x, _at.y, share)) + _fix_before.lerp(_fix, share)


func other_at(share: float) -> Vector3:
	var time := lerpf(_other_at.x, _other_at.y, share)
	var from: Vector3 = _others.get(floori(time), game.paddles[1 - seat].position)
	return from.lerp(_others.get(floori(time) + 1, from), time - floorf(time))


func _predict(paddle: int) -> void:
	if game.phase == PingpongMatch.Phase.FINISHED:
		return
	if game.phase == PingpongMatch.Phase.POINT:
		# The ball goes where it goes; the score and the next serve are the server's to give.
		game.tick += 1
		game.sim.step([])
	else:
		game.step(paddle if seat == 0 else _other, _other if seat == 0 else paddle)
		if game.phase == PingpongMatch.Phase.POINT:
			game.score.assign(_confirmed_score)
	_note(game.sim.hits)


## What the ball is off by at the match time `time`, having been shown at `shown`.
func _correction(shown: Vector3, time: float) -> Vector3:
	var off := shown - _ball(time)
	return off if off.length() < FIX_LIMIT else Vector3.ZERO


## Keeps this tick of `game` to be shown.
func _note(hits: PackedFloat32Array) -> void:
	_balls[game.tick] = game.sim.position
	if hits.is_empty():
		_hits.erase(game.tick)
	else:
		_hits[game.tick] = hits.duplicate()
	for kept: Dictionary in [_balls, _hits, _others]:
		kept.erase(game.tick - KEEP)


## Keeps the confirmed state: its contacts, and the last places of the other paddle (a waiting ball goes with it).
func _learn(hits: PackedFloat32Array) -> void:
	var trail := game.paddles[1 - seat].trail
	for back in trail.size():
		_others[_sure - back] = trail[back]
		if game.phase == PingpongMatch.Phase.SERVE and game.server != seat:
			_balls[_sure - back] = game.serve_spot(trail[back])
	_note(hits)


## Shows the match as it stands (it does not move).
func _settle() -> void:
	_behind = 0.0
	_lag = 0.0
	_at = Vector2(_sure, _sure)
	_other_at = _at
	_fix = Vector3.ZERO
	_fix_before = _fix
	# A serve told and then held up by the server is still to come.
	_told_stroke = Vector2.ZERO


## Moves the shown times a tick on.
func _slide() -> void:
	_lag = maxf(game.tick - _sure, _lag - 0.02)
	var theirs := game.server != seat if game.phase == PingpongMatch.Phase.SERVE else game.rules.striker == seat
	var was := _behind
	_behind = move_toward(_behind, _lag if theirs else 0.0, _lag / (FALL_BACK if theirs else CATCH_UP))
	_at = _next(_at.y, 1.0 + was - _behind, game.tick - _behind, game.tick)
	_other_at = _next(_other_at.y, 1.0, game.tick - _lag, _sure)
	_fix_before = _fix
	_fix *= FIX_LEFT
	for tick in range(floori(_at.x) + 1, floori(_at.y) + 1):
		if _hits.has(tick):
			_tell(_hits[tick], tick)


## A shown time a tick after `time`: `pace` on, a little more or less when that is not `wanted` (the network moved
## it), never back or past `most`: [before, now].
func _next(time: float, pace: float, wanted: float, most: float) -> Vector2:
	if absf(wanted - time) > LOST:
		return Vector2(wanted, wanted)
	return Vector2(time, clampf(time + pace + (wanted - time - pace) * 0.15, time, maxf(most, time)))


## The ball at the match time `time`: between its places at two ticks, through what it met there.
func _ball(time: float) -> Vector3:
	var tick := floori(time)
	var from: Vector3 = _balls.get(tick, game.sim.position)
	var to: Vector3 = _balls.get(tick + 1, from)
	return game.sim.between(from, to, _hits.get(tick + 1, PackedFloat32Array()), time - tick)


## Tells the contacts of `tick`, without those told before: a state can move one by a tick or two.
func _tell(hits: PackedFloat32Array, tick: int) -> void:
	var told := PackedFloat32Array()
	for at in range(0, hits.size(), PingpongSim.HIT_SIZE):
		var half := signf(hits[at + 3])
		if int(hits[at]) == PingpongSim.Event.PADDLE:
			var stroke := Vector2(half, _confirmed_score[0] + _confirmed_score[1])
			if stroke == _told_stroke:
				continue
			_told_stroke = stroke
		elif int(hits[at]) == PingpongSim.Event.TABLE:
			if half == _told_bounce.x and absf(tick - _told_bounce.y) < SAME_BOUNCE:
				continue
			_told_bounce = Vector2(half, tick)
		elif int(hits[at]) == PingpongSim.Event.NET:
			if absi(tick - _told_net) < SAME_BOUNCE:
				continue
			_told_net = tick
		told.append_array(hits.slice(at, at + PingpongSim.HIT_SIZE))
	if not told.is_empty():
		met.emit(told)
