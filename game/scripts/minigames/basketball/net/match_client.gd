class_name MatchClient
extends RefCounted
## The client side of an online versus match (G9, PD-055). The server runs the match; this keeps a MatchSim (`sim`)
## that only shows it:
## - Everyone else and the ball are drawn INTERP_TICKS (100 ms) behind the newest snapshot, moved smoothly between
##   the two snapshots around that moment. The ball always follows the server.
## - The player's own athlete is predicted: it takes the newest snapshot's state for the seat, drops the Intents the
##   server has applied (the snapshot says up to which) and replays the rest with MatchSim.step_movement, so the
##   keys feel immediate. Running, jumps and the meter of a shot are predicted (MatchSim.predict); the ball, steals and
##   blocks show when the server says so.
## Each tick advance() takes the player's Intent, numbers it, tells the server the tick the screen shows (for lag
## compensation) and sends it with the two before it, so a lost message loses nothing. Events come from the server
## and are passed on like MatchSim.event once the screen shows their tick. No nodes and no sockets: `send_input` carries the Intents away, and
## on_snapshot / on_event bring the server's messages in, so tests run it over a simulated link.
## For playtests `lag_ticks` holds every message back that many ticks in each direction (the development option
## `--net-lag-ms`), to feel a slow connection on one machine.

## Like MatchSim.event.
signal event(tick: int, kind: StringName, a: int, b: int)

const INTERP_TICKS := 6
## Intents sent each time: the new one and the ones before it.
const REDUNDANCY := 3
const SNAPSHOTS_KEPT := 12
const PENDING_LIMIT := 64
## The estimated server tick is corrected at once beyond this difference.
const RESYNC_TICKS := 12
## An event waits at most this long for the screen to reach its tick.
const EVENT_WAIT := 18
## At most this many unanswered Intents are predicted: a connection that stalls does not run the athlete far away.
const PREDICT_LIMIT := 30
## No snapshot for this many ticks: the connection stalls.
const STALL_TICKS := 30
## How much each new answer moves the measured delay.
const DELAY_SMOOTHING := 0.1

var params: MatchParams
## What the screen draws.
var sim: MatchSim
## The player's seat, or -1 for someone who only watches.
var my_seat: int = -1
## (first_seq: int, view_tick: int, packed: PackedInt32Array).
var send_input: Callable
## [tick, bytes, ack_seq], oldest first.
var _snapshots: Array = []
var _pending: Array[Intent] = []
var _seq: int = 0
## The server tick now, as far as this client can tell.
var _clock: float = 0.0
var _next: MatchSim
var _latest: MatchSim
var _ball: Vector3 = Vector3.ZERO
## Events the screen has not reached yet: [tick, kind, a, b, frame it came].
var _events: Array = []
## The last Intent answered, the smoothed ticks from sending one to its answer (-1: none yet), and the frame the
## newest snapshot came.
var _acked: int = 0
var _delay: float = -1.0
var _heard_at: int = 0
## Simulated one-way delay in ticks (0: none), and what is held back: [release frame, Callable].
var lag_ticks: int = 0
var _held: Array = []
var _frame: int = 0
var _releasing: bool = false


func _init(match_params: MatchParams, team_size: int, seat: int, first_tick: int, first_snapshot: PackedByteArray) -> void:
	params = match_params
	my_seat = seat
	sim = MatchSim.new(params, team_size, 1)
	_next = MatchSim.new(params, team_size, 1)
	_latest = MatchSim.new(params, team_size, 1)
	on_snapshot(0, first_tick, first_snapshot)
	_clock = first_tick
	_show()


## The tick the screen shows now (others and the ball).
func render_tick() -> int:
	return int(_clock) - INTERP_TICKS


func pending_count() -> int:
	return _pending.size()


## The time (ms) from a key to the server's answer, or -1 before the first one.
func delay_ms() -> int:
	return roundi(_delay * 1000.0 / 60.0) if _delay >= 0.0 else -1


## Nothing has come from the server for a while.
func is_stalled() -> bool:
	return _frame - _heard_at > STALL_TICKS


## Where the ball is drawn.
func ball_point() -> Vector3:
	return _ball


## A snapshot from the server: the match at `tick`, with the last Intent applied for this seat.
func on_snapshot(ack_seq: int, tick: int, bytes: PackedByteArray) -> void:
	if lag_ticks > 0 and not _releasing:
		_held.append([_frame + lag_ticks, on_snapshot.bind(ack_seq, tick, bytes)])
		return
	if not _snapshots.is_empty() and tick < int(_snapshots.back()[0]):
		return  # older than what is known
	_heard_at = _frame
	if ack_seq > _acked:
		_acked = ack_seq
		var ticks := float(maxi(_seq - ack_seq, 0))
		_delay = ticks if _delay < 0.0 else lerpf(_delay, ticks, DELAY_SMOOTHING)
	if not _snapshots.is_empty() and tick == int(_snapshots.back()[0]):
		_snapshots.pop_back()  # the same tick again: how the match ended
	_snapshots.append([tick, bytes, ack_seq])
	while _snapshots.size() > SNAPSHOTS_KEPT:
		_snapshots.pop_front()
	if absf(_clock - tick) > RESYNC_TICKS:
		_clock = tick
	else:
		_clock = maxf(_clock, float(tick))


func on_event(tick: int, kind: StringName, a: int, b: int) -> void:
	if lag_ticks > 0 and not _releasing:
		_held.append([_frame + lag_ticks, on_event.bind(tick, kind, a, b)])
		return
	_events.append([tick, kind, a, b, _frame])


## One tick on the client: sends the player's Intent (null for someone who watches) and moves the view on.
func advance(intent: Intent) -> void:
	_frame += 1
	_releasing = true
	while not _held.is_empty() and int(_held[0][0]) <= _frame:
		(_held.pop_front()[1] as Callable).call()
	_releasing = false
	_clock += 1.0
	if my_seat >= 0 and intent != null:
		_seq += 1
		intent.seq = _seq
		intent.view_tick = render_tick()
		_pending.append(intent)
		while _pending.size() > PENDING_LIMIT:
			_pending.pop_front()
		var packed := PackedInt32Array()
		var first := maxi(_pending.size() - REDUNDANCY, 0)
		for index in range(first, _pending.size()):
			packed.append(_pending[index].encode())
		if send_input.is_valid():
			if lag_ticks > 0:
				_held.append([_frame + lag_ticks, send_input.bind(_pending[first].seq, intent.view_tick, packed)])
			else:
				send_input.call(_pending[first].seq, intent.view_tick, packed)
	_show()
	while not _events.is_empty() and (int(_events[0][0]) <= render_tick() or _frame - int(_events[0][4]) >= EVENT_WAIT):
		var due: Array = _events.pop_front()
		event.emit(due[0], due[1], due[2], due[3])


## Rebuilds `sim` for the tick the screen shows.
func _show() -> void:
	var at := float(render_tick())
	var from := 0
	for index in _snapshots.size():
		if float(_snapshots[index][0]) <= at:
			from = index
	sim.restore(_snapshots[from][1])
	_ball = sim.ball_world()
	if from + 1 < _snapshots.size() and float(_snapshots[from][0]) <= at:
		_next.restore(_snapshots[from + 1][1])
		var span := float(_snapshots[from + 1][0]) - float(_snapshots[from][0])
		var weight := clampf((at - float(_snapshots[from][0])) / span, 0.0, 1.0) if span > 0.0 else 0.0
		for seat in sim.athletes.size():
			sim.athletes[seat].pos = sim.athletes[seat].pos.lerp(_next.athletes[seat].pos, weight)
			sim.athletes[seat].z = lerpf(sim.athletes[seat].z, _next.athletes[seat].z, weight)
		_ball = _ball.lerp(_next.ball_world(), weight)
	if my_seat < 0:
		return
	# The player's own athlete: the newest state from the server plus the Intents it has not applied yet.
	_latest.restore(_snapshots.back()[1])
	var own := _latest.athletes[my_seat]
	while not _pending.is_empty() and _pending[0].seq <= own.last_seq:
		_pending.pop_front()
	if not _latest.rules.is_over():
		_latest.predict(own, _pending.slice(0, PREDICT_LIMIT))
	var shown := sim.athletes[my_seat]
	var buffer := StreamPeerBuffer.new()
	own.write(buffer)
	buffer.seek(0)
	shown.read(buffer)
	if sim.holder == my_seat and sim.ball_mode == MatchSim.BallMode.HELD:
		_ball = sim.hand_of(shown)
