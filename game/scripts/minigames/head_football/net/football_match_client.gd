class_name FootballMatchClient
extends RefCounted
## Predict only this seat. Replay unacknowledged keys after the server corrects it. The ball and the other
## player move between server samples, so neither device can award a speculative goal.
## A correction does not make this seat's player jump: `own_offset` keeps it where it was drawn and fades each tick, for
## the pitch to add when it draws (as in badminton); `sim` has the corrected position at once. `delay_ms()` and
## `is_stalled()` are what the chip shows, measured as basketball's MatchClient does.

## At most this many unanswered masks are played ahead: a connection that stalls does not run the player far away.
const MAX_REPLAY := 30
## Unanswered masks kept.
const PENDING_LIMIT := 64
const SNAP_DISTANCE := 64.0
## No snapshot for this many ticks: the connection stalls.
const STALL_TICKS := 30
## How much each new answer moves the measured delay.
const DELAY_SMOOTHING := 0.1
## A correction of this seat's player larger than this (px) is smoothed, and the share of the offset left after each
## tick.
const SMOOTH_MIN := 4.0
const SMOOTH_KEEP := 0.75

var sim := FootballMatch.new(FootballMatch.VariantMode.WOW, FootballMatch.Scenario.MATCH, false, true,
		FootballMatch.PARAMS, true)
var seat: int
var send_input: Callable
var away_left := 0
var resume_left := 0
## Draw-only: where this seat's player is drawn, from where `sim` has it.
var own_offset := Vector2.ZERO
var _round: int
var _tick := -1
var _seq := 0
## Masks the server has not played yet: Vector2i(number, keys), oldest first.
var _pending: Array[Vector2i] = []
## How many of them the newest snapshot has played already on held keys.
var _covered := 0
## The newest number answered, the smoothed ticks from sending one to its answer (-1: none yet), this client's ticks and
## the one the newest snapshot came in.
var _acked := 0
## The keys of the last mask the server played.
var _acked_keys := 0
var _delay := -1.0
var _frame := 0
var _heard_at := 0
var _ball: Vector2
var _other: Vector2
var _frames := 0


func _init(info: Dictionary, snapshot: PackedByteArray) -> void:
	seat = int(info.seat)
	_round = int(info.round_id)
	on_snapshot(0, int(info.tick), snapshot)


func waiting() -> bool:
	return away_left > 0 or resume_left > 0


func pending_count() -> int:
	return _pending.size()


## The time (ms) from a key to the server's answer, or -1 before the first one.
func delay_ms() -> int:
	return roundi(_delay * 1000.0 / 60.0) if _delay >= 0.0 else -1


## Nothing has come from the server for a while.
func is_stalled() -> bool:
	return _frame - _heard_at > STALL_TICKS


func on_snapshot(ack: int, tick: int, bytes: PackedByteArray) -> void:
	if tick <= _tick:
		return
	_heard_at = _frame
	if ack > _acked:
		_acked = ack
		var ticks := float(maxi(_seq - ack, 0))
		_delay = ticks if _delay < 0.0 else lerpf(_delay, ticks, DELAY_SMOOTHING)
	var before := sim.ball
	var own := sim.players[seat].feet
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
	while not _pending.is_empty() and _pending[0].x <= ack:
		_acked_keys = _pending.pop_front().y
	if waiting():
		_pending.clear()  # the server forgets them too
	var live := sim.phase == FootballMatch.Phase.LIVE and not waiting()
	if live:
		# The server has held the last keys for some ticks already: it will not play masks with the same keys again.
		_covered = 0
		while _covered < mini(int(state[3][seat]), _pending.size()) and _pending[_covered].y == _acked_keys:
			_covered += 1
		for index in range(_covered, mini(_pending.size(), _covered + MAX_REPLAY)):
			_predict(_pending[index].y)
	if smooth:
		# Also when the snapshot ends the play: a goal stops this player a moment late.
		_smooth_own(own - sim.players[seat].feet)
	else:
		own_offset = Vector2.ZERO  # a cut: kick-off, or play goes on after a wait
	if not live:
		return
	if smooth:
		_frames = FootballServerMatch.SNAPSHOT_EVERY
		_ball = sim.ball
		_other = sim.players[1 - seat].feet
		if before.distance_to(_ball) < SNAP_DISTANCE:
			sim.ball = before
		if rival.distance_to(_other) < SNAP_DISTANCE:
			sim.players[1 - seat].feet = rival


## Keeps the player drawn where it was when a snapshot moved it by `-moved`.
func _smooth_own(moved: Vector2) -> void:
	if moved.length() >= SNAP_DISTANCE:
		own_offset = Vector2.ZERO
	elif moved.length() > SMOOTH_MIN:
		own_offset += moved


func step(mask: int) -> void:
	_frame += 1
	own_offset *= SMOOTH_KEEP
	if own_offset.length() < 0.5:
		own_offset = Vector2.ZERO
	if not send_input.is_valid() or waiting() or sim.phase == FootballMatch.Phase.FINISHED:
		return
	_seq += 1
	_pending.append(Vector2i(_seq, mask))
	if _pending.size() > PENDING_LIMIT:
		_pending.pop_front()
	send_input.call(_seq, _tick, PackedInt32Array([_round, mask]))
	if sim.phase != FootballMatch.Phase.LIVE:
		return
	if _frames > 0:
		var rival := sim.players[1 - seat]
		rival.feet = rival.feet.lerp(_other, 1.0 / _frames)
		sim.ball = sim.ball.lerp(_ball, 1.0 / _frames)
		_frames -= 1
	if _pending.size() - _covered <= MAX_REPLAY:
		_predict(mask)


func _predict(mask: int) -> void:
	sim.players[seat].step(mask, true, sim.params, sim.ball)
