class_name PoolMatchClient
extends RefCounted
## The client side of an online pool match (PD-103). The server runs the match; this keeps a PoolMatch (`game`) for
## the screen to draw. A player's machine only says what it means to do (PoolWire): aim() where the cue points,
## place() where the cue ball in hand goes, shoot() the shot. A place shows at once (it is put on again over every
## snapshot until the server has it); a shot shows when the server has played it. Commands are sent again until a
## snapshot's `ack_seq` reaches them.
## Balls move too fast to draw a line between two snapshots, so between them the same PoolSim runs here: each tick
## the table is one tick further, and every snapshot puts it right. A snapshot that comes late is run up to the tick
## on show, so the balls never go back. The end of a shot (foul, groups, whose turn, who won) is the server's to say:
## a tick that would judge the shot is not shown until a snapshot has it. Events reach the screen on `game.event`, as
## from a local match, once the table on show has reached their tick.
## No nodes and no sockets: `send_input` carries the records away, and on_snapshot / on_event bring the server's
## messages in, so tests run it over a simulated link. For playtests `lag_ticks` holds every message back that many
## ticks in each direction (the development option `--net-lag-ms`).
## Measuring (audit QA-03): a snapshot of a tick this machine had already run while the balls moved is compared with
## what it had there; one that puts a ball more than CORRECTION_PX away (or in or out of a pocket) is a correction, a
## sign that the simulation here and the server's went apart. `shot_measured` tells each shot's count when it ends.

signal shot_measured(shot_no: int, corrected: int, compared: int, largest: float)

## Commands not answered are sent again this often; the aim at most this often, and again after KEEP while it rests.
const RESEND_TICKS := 4
const AIM_TICKS := 4
const AIM_KEEP_TICKS := 30
## At most this many ticks are played past the newest snapshot.
const AHEAD_LIMIT := 9
## A late snapshot is run forward at most this many ticks in one frame.
const CATCH_UP_LIMIT := 12
## An event waits at most this long for the table to reach its tick.
const EVENT_WAIT := 24
## No snapshot for this many ticks: the connection stalls.
const STALL_TICKS := 45
## How fast the other player's cue follows what the server says (a share of the way each tick).
const AIM_EASE := 0.35
## A snapshot that moves a ball further than this (px) from where it was here at the same tick corrects the table.
const CORRECTION_PX := 1.0

## What the screen draws.
var game: PoolMatch
var my_seat: int = 0
## (first_seq: int, view_tick: int, packed: PackedInt32Array).
var send_input: Callable
## Simulated one-way delay in ticks (0: none).
var lag_ticks: int = 0
## The newest snapshot: its tick, its bytes and the player's last command the server took.
var _tick: int = -1
var _bytes: PackedByteArray
var _acked: int = 0
## It has not been shown yet.
var _fresh: bool = false
## The match as the server has it, run on between snapshots (nothing listens to it), and a copy to step back to.
var _work: PoolMatch
var _undo: PoolMatch
## Commands the server has not answered (PoolWire records), oldest first; `_unsent`: one of them never went out.
var _pending: Array[PackedInt32Array] = []
var _unsent: bool = false
var _sent_at: int = 0
var _seq: int = 0
## The shot sent and not answered: its command number and its shot number (0: none).
var _shot_seq: int = 0
var _shot_no: int = -1
## Where the player's cue points (PoolShot steps; -1: nothing to say), what was sent last and when.
var _aim: int = -1
var _aim_sent: int = -1
var _aim_at: int = 0
## Where the other player's cue is drawn (radians), easing towards the server's.
var _aim_shown: float = 0.0
## Events from the server the screen has not had yet: [tick, kind, a, b, frame it came].
var _events: Array = []
var _frame: int = 0
var _heard_at: int = 0
## What `lag_ticks` holds back: [release frame, Callable].
var _held: Array = []
var _releasing: bool = false
## Corrections in the whole match; in the shot running: snapshots compared, those that corrected, the largest move.
var corrections: int = 0
var _shot_compared: int = 0
var _shot_corrected: int = 0
var _shot_largest: float = 0.0
## Where the balls were here at each tick run past the newest snapshot: tick → [pos, potted].
var _ran: Dictionary[int, Array] = {}


## `first_seq`: the number the player's commands go on from (the server's `seq`; not 0 for a seat taken back).
func _init(seat: int, first_tick: int, first_snapshot: PackedByteArray, first_seq: int = 0) -> void:
	my_seat = seat
	game = PoolMatch.new()
	_work = PoolMatch.new()
	_undo = PoolMatch.new()
	_seq = first_seq
	on_snapshot(first_seq, first_tick, first_snapshot)
	_show()


func pending_count() -> int:
	return _pending.size()


## The server's tick of the newest snapshot.
func server_tick() -> int:
	return _tick


## Nothing has come from the server for a while.
func is_stalled() -> bool:
	return _frame - _heard_at > STALL_TICKS


## A snapshot from the server: the match at `tick`, with the player's last command taken.
func on_snapshot(ack_seq: int, tick: int, bytes: PackedByteArray) -> void:
	if lag_ticks > 0 and not _releasing:
		_held.append([_frame + lag_ticks, on_snapshot.bind(ack_seq, tick, bytes)])
		return
	_heard_at = _frame
	if tick < _tick:
		return  # older than what is known
	_tick = tick
	_bytes = bytes
	_acked = maxi(_acked, ack_seq)
	_fresh = true


func on_event(tick: int, kind: StringName, a: int, b: int = 0) -> void:
	if lag_ticks > 0 and not _releasing:
		_held.append([_frame + lag_ticks, on_event.bind(tick, kind, a, b)])
		return
	_events.append([tick, kind, a, b, _frame])


## Where the player's cue points now (the screen says it every tick of its turn).
func aim(angle: int) -> void:
	_aim = posmod(angle, PoolShot.TURN)


## Puts the cue ball in hand at `at`: shown at once, and the server is told.
func place(at: Vector2) -> void:
	var cell := PoolWire.cell_of(at)
	var spot := PoolWire.point_of(cell)
	if not _work.can_place_cue(my_seat, spot):
		return
	# Only the last place matters: the ones before it need not arrive.
	_pending = _pending.filter(func(record: PackedInt32Array) -> bool: return record[0] != PoolWire.Kind.PLACE)
	_seq += 1
	_pending.append(PoolWire.place(_seq, _work.shot_no, cell))
	_unsent = true
	_work.place_cue(my_seat, spot)
	game.place_cue(my_seat, spot)


## Plays `shot`: the server is told; the balls move when it has played it.
func shoot(shot: PoolShot) -> void:
	if not _work.can_shoot(my_seat) or _shot_seq > 0:
		return
	_seq += 1
	_shot_seq = _seq
	_shot_no = _work.shot_no
	_pending.append(PoolWire.shoot(_seq, _work.shot_no, shot))
	_unsent = true


## One tick on the client: sends what the player means to do and moves the table on.
func advance() -> void:
	_frame += 1
	_releasing = true
	while not _held.is_empty() and int(_held[0][0]) <= _frame:
		(_held.pop_front()[1] as Callable).call()
	_releasing = false
	_send()
	_show()
	while not _events.is_empty() and (int(_events[0][0]) <= _work.ticks or _frame - int(_events[0][4]) >= EVENT_WAIT):
		var due: Array = _events.pop_front()
		game.event.emit(due[1], due[2], due[3])


func _send() -> void:
	var packed := PackedInt32Array()
	var aiming := _aim >= 0 and _work.phase == PoolMatch.Phase.AIM and _work.turn == my_seat
	if aiming and ((_aim != _aim_sent and _frame - _aim_at >= AIM_TICKS) or _frame - _aim_at >= AIM_KEEP_TICKS):
		packed.append_array(PoolWire.aim(_work.shot_no, _aim))
		_aim_sent = _aim
		_aim_at = _frame
	if not _pending.is_empty() and (_unsent or _frame - _sent_at >= RESEND_TICKS):
		for index in range(maxi(_pending.size() - (PoolWire.MAX_RECORDS - 1), 0), _pending.size()):
			packed.append_array(_pending[index])
		_unsent = false
		_sent_at = _frame
	if packed.is_empty() or not send_input.is_valid():
		return
	if lag_ticks > 0:
		_held.append([_frame + lag_ticks, send_input.bind(_seq, 0, packed)])
	else:
		send_input.call(_seq, 0, packed)


## Brings `game` to this tick: the newest snapshot if it is new, else one tick further while the balls run.
func _show() -> void:
	if _fresh:
		_fresh = false
		_take_snapshot()
	elif _work.phase == PoolMatch.Phase.MOVING and _work.ticks - _tick < AHEAD_LIMIT:
		_step()
	game.copy_state_from(_work)
	game.sim.hits = _work.sim.hits
	# The other player's cue turns smoothly between the angles the server passes on.
	if game.phase == PoolMatch.Phase.AIM and game.turn != my_seat:
		_aim_shown = lerp_angle(_aim_shown, _work.aim_angle * TAU / PoolShot.TURN, AIM_EASE)
		game.aim_angle = posmod(roundi(_aim_shown / TAU * PoolShot.TURN), PoolShot.TURN)
	else:
		_aim_shown = game.aim_angle * TAU / PoolShot.TURN


func _take_snapshot() -> void:
	var shown := _work.ticks
	var moving := _work.phase == PoolMatch.Phase.MOVING
	# The tick the snapshot is of is played here first when it is the next one, for what the balls met in it.
	var hits := PackedInt32Array()
	if moving and shown == _tick - 1 and _step():
		hits = _work.sim.hits
	_work.restore(_bytes)
	_work.sim.hits = hits
	if moving:
		_measure()
	while not _pending.is_empty() and _pending[0][1] <= _acked:
		_pending.pop_front()
	for record in _pending:
		if record[0] == PoolWire.Kind.PLACE and record[2] == _work.shot_no:
			_work.place_cue(my_seat, PoolWire.point_of(Vector2i(record[3], record[4])))
	if _shot_seq > 0 and _acked >= _shot_seq:
		# The server has answered the shot. If the turn still stands as it was, it did not play it: the player may
		# shoot again.
		if _work.phase == PoolMatch.Phase.AIM and _work.turn == my_seat and _work.shot_no == _shot_no:
			_events.append([_work.ticks, &"turn", my_seat, int(_work.in_hand), _frame])
		_shot_seq = 0
	# A snapshot of an earlier tick than the one on show (it came late): run on to there, so the balls never go back.
	var steps := 0
	while moving and _work.phase == PoolMatch.Phase.MOVING and _work.ticks <= shown and steps < CATCH_UP_LIMIT and _step():
		steps += 1
	if moving and _work.phase != PoolMatch.Phase.MOVING:
		shot_measured.emit(_work.shot_no, _shot_corrected, _shot_compared, _shot_largest)
		_shot_compared = 0
		_shot_corrected = 0
		_shot_largest = 0.0
		_ran.clear()


## The snapshot just restored against what this machine had at its tick, if it had run that tick.
func _measure() -> void:
	var tick := _tick
	var had: Array = _ran.get(tick, [])
	for old: int in _ran.keys():
		if old <= tick:
			_ran.erase(old)
	if had.is_empty():
		return
	var was: PackedVector2Array = had[0]
	var was_potted: PackedByteArray = had[1]
	var largest := 0.0
	for ball in PoolSim.BALLS:
		if was_potted[ball] != _work.sim.potted[ball]:
			largest = INF
		elif _work.sim.potted[ball] == 0:
			largest = maxf(largest, was[ball].distance_to(_work.sim.pos[ball]))
	_shot_compared += 1
	if largest > CORRECTION_PX:
		_shot_corrected += 1
		_shot_largest = maxf(_shot_largest, largest)
		corrections += 1


## One tick past what the server has told. False (and nothing changes) when that tick would judge the shot.
func _step() -> bool:
	_undo.copy_state_from(_work)
	_work.step()
	if _work.phase != PoolMatch.Phase.MOVING:
		_work.copy_state_from(_undo)
		_work.sim.hits = PackedInt32Array()
		return false
	_ran[_work.ticks] = [_work.sim.pos.duplicate(), _work.sim.potted.duplicate()]
	return true
