class_name FootballMatchClient
extends RefCounted
## Predict only this seat. Replay unacknowledged keys after the server corrects it. The ball and the other
## player move between server samples, so neither device can award a speculative goal.

const MAX_REPLAY := 12
const SNAP_DISTANCE := 64.0
var sim := FootballMatch.new(FootballMatch.VariantMode.WOW, FootballMatch.Scenario.MATCH, false, true,
		FootballMatch.PARAMS, true)
var seat: int
var send_input: Callable
var away_left := 0
var resume_left := 0
var _round: int
var _tick := -1
var _seq := 0
var _pending: Array[int] = []
var _ball: Vector2
var _other: Vector2
var _frames := 0


func _init(info: Dictionary, snapshot: PackedByteArray) -> void:
	seat = int(info.seat)
	_round = int(info.round_id)
	on_snapshot(0, int(info.tick), snapshot)


func waiting() -> bool:
	return away_left > 0 or resume_left > 0


func on_snapshot(ack: int, tick: int, bytes: PackedByteArray) -> void:
	if tick <= _tick:
		return
	var before := sim.ball
	var rival := sim.players[1 - seat].feet
	var smooth := _tick >= 0 and sim.phase == FootballMatch.Phase.LIVE and not waiting()
	_tick = tick
	var state := FootballSnapshot.apply(sim, bytes)
	away_left = state[0]
	resume_left = state[1]
	_frames = 0
	# Replay each sound and goal banner just once, after installing the authoritative score and shot style.
	for event: Array in state[2]:
		if event[2]:
			sim.touched.emit(event[0], event[1])
		else:
			sim.contact.emit(event[0], event[1])
	if waiting() or sim.phase != FootballMatch.Phase.LIVE:
		_pending.clear()
		return
	while not _pending.is_empty() and _pending.size() > _seq - ack:
		_pending.pop_front()
	for mask in _pending:
		_predict(mask)
	if smooth:
		_frames = FootballServerMatch.SNAPSHOT_EVERY
		_ball = sim.ball
		_other = sim.players[1 - seat].feet
		if before.distance_to(_ball) < SNAP_DISTANCE:
			sim.ball = before
		if rival.distance_to(_other) < SNAP_DISTANCE:
			sim.players[1 - seat].feet = rival


func step(mask: int) -> void:
	if not send_input.is_valid() or waiting() or sim.phase == FootballMatch.Phase.FINISHED:
		return
	_seq += 1
	_pending.append(mask)
	if _pending.size() > MAX_REPLAY:
		_pending.pop_front()
	send_input.call(_seq, _tick, PackedInt32Array([_round, mask]))
	if sim.phase != FootballMatch.Phase.LIVE:
		return
	if _frames > 0:
		var rival := sim.players[1 - seat]
		rival.feet = rival.feet.lerp(_other, 1.0 / _frames)
		sim.ball = sim.ball.lerp(_ball, 1.0 / _frames)
		_frames -= 1
	_predict(mask)


func _predict(mask: int) -> void:
	sim.players[seat].step(mask, true, sim.params, sim.ball)
