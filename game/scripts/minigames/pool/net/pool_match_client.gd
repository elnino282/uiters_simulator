class_name PoolMatchClient
extends RefCounted
## The client side of an online pool match (PD-103). The server runs the match; this keeps a PoolMatch (`game`) for
## the screen to draw. A player's machine only says what it means to do (PoolWire): aim() where the cue points,
## place() where the cue ball in hand goes, shoot() the shot. A place shows at once (it is put on again over every
## snapshot until the server has it); a shot shows when the server has played it. Commands are sent again until a
## snapshot's `ack_seq` reaches them.
## A shot is decided the moment it is struck, so the whole of it runs here on the same PoolSim from its first snapshot:
## one tick a frame, also while the connection stalls, and a little faster while the newest snapshot is ahead. Every
## snapshot is compared with this table at its tick; when the newest of them differs it is run up to the tick on show,
## however far that is, so the balls never go back. The end of a shot (foul, groups, whose turn, who won) is the server's to say: a tick that would judge the
## shot is not shown until a snapshot has it. Events reach the screen on `game.event`, as from a local match, once the
## table on show has reached their tick.
## No nodes and no sockets: `send_input` carries the records away, and on_snapshot / on_event bring the server's
## messages in, so tests run it over a simulated link. For playtests `lag_ticks` holds every message back that many
## ticks in each direction (the development option `--net-lag-ms`).
## Measuring (audit QA-03): one of those snapshots that puts a ball more than CORRECTION_PX away (or in or out of a
## pocket) is a correction, a sign that the simulation here and the server's went apart. `shot_measured` tells each
## shot's count when it ends.

signal shot_measured(shot_no: int, corrected: int, compared: int, largest: float)

## Commands not answered are sent again this often; the aim at most this often, and again after KEEP while it rests.
const RESEND_TICKS := 4
const AIM_TICKS := 4
const AIM_KEEP_TICKS := 30
## A table behind the newest snapshot plays one more tick a frame for every CATCH_UP_SPAN ticks it is behind, at most
## CATCH_UP_MOST more; further behind than BEHIND_LIMIT it goes to the snapshot at once.
const CATCH_UP_SPAN := 15.0
const CATCH_UP_MOST := 3.0
const BEHIND_LIMIT := 150
## An event waits at most this long for the table to reach its tick (longer while the table is catching up).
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
## The newest snapshot: its tick, its bytes, the match in it and the player's last command the server took.
var _tick: int = -1
var _bytes: PackedByteArray
var _truth: PoolMatch
var _acked: int = 0
## It has not been looked at yet.
var _fresh: bool = false
## The first snapshot of the newest shot: its number, tick and bytes.
var _start_shot: int = -1
var _start_tick: int = 0
var _start_bytes: PackedByteArray
## Snapshots of a running shot not compared yet, oldest first: [tick, shot number, bytes].
var _due: Array = []
## The table on show (nothing listens to it), and a copy to step back to.
var _work: PoolMatch
var _undo: PoolMatch
## The share of a tick the catching up has saved, and what the balls met in the ticks of this frame.
var _credit: float = 0.0
var _hits := PackedInt32Array()
## What the balls met in the tick that would judge the shot: shown with the server's end of it.
var _last_hits := PackedInt32Array()
## Commands the server has not answered (PoolWire records), oldest first; `_unsent`: one of them never went out.
var _pending: Array[PackedInt32Array] = []
var _unsent: bool = false
var _sent_at: int = 0
var _seq: int = 0
## The shot sent and not answered: its command number and its shot number (0: none).
var _shot_seq: int = 0
var _shot_no: int = -1
## The command whose answer is timed (0: none), when it went out, and how long answers take (-1: not known yet).
var _asked_seq: int = 0
var _asked_at: int = 0
var _answer_ticks: float = -1.0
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
## The balls here at each tick of the shot not compared yet: tick → [pos, vel, roll, side, potted].
var _ran: Dictionary[int, Array] = {}


## `first_seq`: the number the player's commands go on from (the server's `seq`; not 0 for a seat taken back).
func _init(seat: int, first_tick: int, first_snapshot: PackedByteArray, first_seq: int = 0) -> void:
	my_seat = seat
	game = PoolMatch.new()
	_work = PoolMatch.new()
	_undo = PoolMatch.new()
	_truth = PoolMatch.new()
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


## Ticks from sending a command to seeing its answer, as they were lately (0: not known yet).
func answer_ticks() -> int:
	return maxi(roundi(_answer_ticks), 0)


## A snapshot from the server: the match at `tick`, with the player's last command taken.
func on_snapshot(ack_seq: int, tick: int, bytes: PackedByteArray) -> void:
	if lag_ticks > 0 and not _releasing:
		_held.append([_frame + lag_ticks, on_snapshot.bind(ack_seq, tick, bytes)])
		return
	_heard_at = _frame
	if tick < _tick:
		return  # older than what is known
	_undo.restore(bytes)
	if tick == _tick and _undo.shot_no < _truth.shot_no:
		return  # of the same tick, before the shot was struck
	_tick = tick
	_bytes = bytes
	_truth.copy_state_from(_undo)
	_acked = maxi(_acked, ack_seq)
	_fresh = true
	if _truth.phase == PoolMatch.Phase.MOVING:
		if _start_shot != _truth.shot_no:
			_start_shot = _truth.shot_no
			_start_tick = tick
			_start_bytes = bytes
		_due.append([tick, _truth.shot_no, bytes])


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


## Plays `shot`: the server is told; the balls move when it has played it. False (and nothing is sent) when it is not
## the player's to play, or the same shot is on its way already.
func shoot(shot: PoolShot) -> bool:
	if not _work.can_shoot(my_seat) or (_shot_seq > 0 and _shot_no == _work.shot_no):
		return false
	_seq += 1
	_shot_seq = _seq
	_shot_no = _work.shot_no
	_pending.append(PoolWire.shoot(_seq, _work.shot_no, shot))
	_unsent = true
	return true


## One tick on the client: sends what the player means to do and moves the table on.
func advance() -> void:
	_frame += 1
	_releasing = true
	while not _held.is_empty() and int(_held[0][0]) <= _frame:
		(_held.pop_front()[1] as Callable).call()
	_releasing = false
	_send()
	_show()
	var behind := _work.phase == PoolMatch.Phase.MOVING and _tick > _work.ticks
	while not _events.is_empty() and (int(_events[0][0]) <= _work.ticks or (not behind and _frame - int(_events[0][4]) >= EVENT_WAIT)):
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
		if _unsent and _asked_seq == 0:
			_asked_seq = _seq
			_asked_at = _frame
		_unsent = false
		_sent_at = _frame
	if packed.is_empty() or not send_input.is_valid():
		return
	if lag_ticks > 0:
		_held.append([_frame + lag_ticks, send_input.bind(_seq, 0, packed)])
	else:
		send_input.call(_seq, 0, packed)


## Brings `game` to this tick: one tick further while a shot runs, else the newest snapshot.
func _show() -> void:
	_hits.clear()
	if _fresh:
		_answer()
	if _work.phase == PoolMatch.Phase.MOVING and _truth.shot_no == _work.shot_no and _tick - _work.ticks <= BEHIND_LIMIT:
		_run_on()
		_work.clock_paused = _truth.clock_paused
	elif _fresh:
		# A shot not shown yet is played from its first snapshot, also when a whole burst of them came at once.
		var unseen := _truth.shot_no != _work.shot_no and _start_shot == _truth.shot_no
		if _work.phase == PoolMatch.Phase.MOVING and _truth.shot_no == _work.shot_no and _truth.phase != PoolMatch.Phase.MOVING and not _step():
			# The shot had run to its end here and waited long for the server's word: its last tick is still to be shown.
			_hits.append_array(_last_hits)
		_take(_start_bytes if unseen and _tick - _start_tick <= BEHIND_LIMIT else _bytes)
	_fresh = false
	game.copy_state_from(_work)
	game.sim.hits = _hits.duplicate()
	# The other player's cue turns smoothly between the angles the server passes on.
	if game.phase == PoolMatch.Phase.AIM and game.turn != my_seat:
		_aim_shown = lerp_angle(_aim_shown, _work.aim_angle * TAU / PoolShot.TURN, AIM_EASE)
		game.aim_angle = posmod(roundi(_aim_shown / TAU * PoolShot.TURN), PoolShot.TURN)
	else:
		_aim_shown = game.aim_angle * TAU / PoolShot.TURN


## The commands the newest snapshot answers.
func _answer() -> void:
	while not _pending.is_empty() and _pending[0][1] <= _acked:
		_pending.pop_front()
	if _asked_seq > 0 and _acked >= _asked_seq:
		var waited := float(_frame - _asked_at)
		_answer_ticks = waited if _answer_ticks < 0.0 else lerpf(_answer_ticks, waited, 0.5)
		_asked_seq = 0
	if _shot_seq > 0 and _acked >= _shot_seq:
		# The server has answered the shot. If the turn still stands as it was, it did not play it: the player may
		# shoot again.
		if _truth.phase == PoolMatch.Phase.AIM and _truth.turn == my_seat and _truth.shot_no == _shot_no:
			_events.append([_work.ticks, &"turn", my_seat, int(_truth.in_hand), _frame])
		_shot_seq = 0


## The shot running on this machine's own table: one tick a frame, a little more while the newest snapshot is ahead
## of it, up to the tick that ends the shot (the server's to show).
func _run_on() -> void:
	_check()
	for step in _steps_due():
		var over := _truth.phase != PoolMatch.Phase.MOVING
		var reached := over and _work.ticks + 1 >= _tick
		var ran := _step()
		if ran:
			_hits.append_array(_work.sim.hits)
		if reached or not ran:
			# The end is there, or the server's balls run on where these have stopped: its table is the true one.
			if over and not ran:
				_hits.append_array(_last_hits)
			if over or _tick > _work.ticks:
				_take(_bytes)
			return
		_check()


## Ticks to play in this frame: 1, and the more on top the further the newest snapshot is ahead.
func _steps_due() -> int:
	var behind := _tick - _work.ticks
	if behind <= 1:
		_credit = 0.0
		return 1
	_credit += minf(behind / CATCH_UP_SPAN, CATCH_UP_MOST)
	var extra := int(_credit)
	_credit -= extra
	return 1 + extra


## Puts the table on show at a snapshot, whatever it was before.
func _take(bytes: PackedByteArray) -> void:
	var ran := _work.phase == PoolMatch.Phase.MOVING
	var shot := _work.shot_no
	_work.restore(bytes)
	for record in _pending:
		if record[0] == PoolWire.Kind.PLACE and record[2] == _work.shot_no:
			_work.place_cue(my_seat, PoolWire.point_of(Vector2i(record[3], record[4])))
	_credit = 0.0
	_due = _due.filter(func(due: Array) -> bool: return int(due[0]) > _work.ticks and int(due[1]) == _work.shot_no)
	if ran and (_work.phase != PoolMatch.Phase.MOVING or _work.shot_no != shot):
		shot_measured.emit(shot, _shot_corrected, _shot_compared, _shot_largest)
		_shot_compared = 0
		_shot_corrected = 0
		_shot_largest = 0.0
		_ran.clear()


## Compares the snapshots of the ticks the table has reached with what it had there. Where the newest of them is the
## same (the rule: it is the same simulation) nothing changes; from one that differs the shot is run again up to the
## tick on show, so the balls never go back. After a stall many come at once and only the newest is run from: it is the
## closest to the tick on show.
func _check() -> void:
	var differs := PackedByteArray()
	while not _due.is_empty() and int(_due[0][0]) <= _work.ticks:
		var due: Array = _due.pop_front()
		var tick: int = due[0]
		var had: Array = _ran.get(tick, [])
		for old: int in _ran.keys():
			if old <= tick:
				_ran.erase(old)
		if int(due[1]) != _work.shot_no or had.is_empty():
			continue
		_undo.restore(due[2])
		differs = PackedByteArray() if _measure(had, _undo.sim) else (due[2] as PackedByteArray)
	if differs.is_empty():
		return
	var shown := _work.ticks
	_work.restore(differs)
	while _work.ticks < shown and _step():
		pass


## What this machine had at a tick against the server's balls there: whether they are the same. Counts a snapshot
## that moves a ball further than CORRECTION_PX as a correction.
func _measure(had: Array, theirs: PoolSim) -> bool:
	var largest := 0.0
	var same: bool = had[4] == theirs.potted
	for ball in PoolSim.BALLS:
		if had[4][ball] != theirs.potted[ball]:
			largest = INF
		elif theirs.potted[ball] == 0:
			largest = maxf(largest, (had[0][ball] as Vector2).distance_to(theirs.pos[ball]))
			same = (same and had[0][ball] == theirs.pos[ball] and had[1][ball] == theirs.vel[ball]
					and had[2][ball] == theirs.roll[ball] and had[3][ball] == theirs.side[ball])
	_shot_compared += 1
	if largest > CORRECTION_PX:
		_shot_corrected += 1
		_shot_largest = maxf(_shot_largest, largest)
		corrections += 1
	return same


## One tick of the shot. False (and nothing changes) when that tick would judge it.
func _step() -> bool:
	_undo.copy_state_from(_work)
	_work.step()
	if _work.phase != PoolMatch.Phase.MOVING:
		_last_hits = _work.sim.hits.duplicate()
		_work.copy_state_from(_undo)
		_work.sim.hits = PackedInt32Array()
		return false
	var sim := _work.sim
	_ran[_work.ticks] = [sim.pos.duplicate(), sim.vel.duplicate(), sim.roll.duplicate(), sim.side.duplicate(), sim.potted.duplicate()]
	return true
