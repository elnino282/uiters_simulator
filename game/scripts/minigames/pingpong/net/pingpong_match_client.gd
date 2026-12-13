class_name PingpongMatchClient
extends RefCounted
## PD-114. Replay pending pointer samples against the latest confirmed state.
## Only a new server frame can produce points, sounds or sparks.
signal confirmed(hits: PackedFloat32Array)
signal point(seat: int, reason: StringName)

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
var ball_offset := Vector3.ZERO
var other_offset := Vector3.ZERO
var _pending: Array[Vector2i] = []
var _confirmed_score: Array[int] = [0, 0]
var _last_frame := 0
var _ack := 0
var _other := 0
var _first := true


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
	var ball := game.sim.position + ball_offset
	var paddle := game.paddles[1 - seat].position + other_offset
	var phase := game.phase
	game.restore(data.state)
	var opponent := game.paddles[1 - seat].position
	_other = PingpongInput.pack(opponent.dot(PingpongParams.right(1 - seat)), absf(opponent.z))
	var scored := _confirmed_score != game.score
	var awarded := 0 if game.score[0] > _confirmed_score[0] else 1
	_confirmed_score.assign(game.score)
	if not initial:
		confirmed.emit(data.hits)
		if scored:
			point.emit(awarded, data.reason)
	if frozen():
		_pending.clear()
		_first = true
	else:
		for sample in _pending:
			_predict(sample.y)
	var smooth := not initial and not frozen() and not scored and phase == game.phase
	ball_offset = _offset(ball - game.sim.position) if smooth else Vector3.ZERO
	other_offset = _offset(paddle - game.paddles[1 - seat].position) if smooth else Vector3.ZERO


static func _offset(diff: Vector3) -> Vector3:
	return diff if diff.length_squared() < 0.04 else Vector3.ZERO


func slow_connection() -> bool:
	return stalled or _last_frame > 12 or delay_ms >= 150


func frozen() -> bool:
	return countdown > 0 or away > 0 or stalled


func advance(paddle: int) -> void:
	_last_frame += 1
	stalled = _last_frame > 30 or not send_input.is_valid()
	if frozen():
		return
	seq += 1
	if _first:
		paddle |= PingpongInput.FRESH
		_first = false
	send_input.call(id, seq, game.tick, paddle)
	if _pending.size() >= 30:
		_pending.pop_front()
	_pending.append(Vector2i(seq, paddle))
	ball_offset *= 0.65
	other_offset *= 0.65
	_predict(paddle)


func _predict(paddle: int) -> void:
	# Never advance beyond the point being judged or publish a predicted score.
	if game.phase >= PingpongMatch.Phase.POINT:
		return
	game.step(paddle if seat == 0 else _other, _other if seat == 0 else paddle)
	if game.phase == PingpongMatch.Phase.POINT:
		game.score.assign(_confirmed_score)
