class_name BadmintonMatchClient
extends RefCounted
## The client side of an online badminton match (PD-101). The server runs the match; this keeps a BadmintonMatch (`sim`)
## for the screen to draw. Badminton is a game of timing, so the whole court is shown at the tick the player's keys are
## for, not a moment behind: on every snapshot the match is restored from it, the masks the server has not applied yet
## are played again on top (the other player keeps the keys it held), and each tick after that one more mask is played.
## The match is deterministic, so the shuttle the player swings at is where the server will have it when the swing
## arrives; what cannot be known ahead (a key the other player pressed since) is put right by the next snapshot.
## A point is never awarded ahead of the server: a shuttle that is down here rests on the floor, and the players play on,
## until a snapshot has the point or the stroke that saved it (BadmintonMatch.await_verdict).
## Each tick advance() numbers the player's mask and sends it with the two before it, so a lost message loses nothing, and
## with the newest snapshot it has, from which the server knows this connection's delay.
## Events reach the screen on `sim.event`, as from a local match: the player's own swing, whiff, slide, tiredness,
## serve and hit at once, from what was played here (one that only the server saw, when it tells it); everything else
## when the server tells it and its snapshot is in.
## No nodes and no sockets: `send_input` carries the masks away, and on_snapshot / on_event bring the server's messages
## in, so tests run it over a simulated link. For playtests `lag_ticks` holds every message back that many ticks in each
## direction (the development option `--net-lag-ms`).
## A snapshot that puts the shuttle or the other player somewhere else than it was predicted (the other player's stroke
## comes in late) does not make them jump: `shuttle_offset` and `opponent_offset` keep them where they were drawn and
## fade each frame, for the court to add when it draws (NET-05); `own_offset` does the same for the player, whom the end
## of a point stops a moment late. `sim` itself is never shifted. `delay_ms()` is what the chip shows, measured as
## MatchClient does.
## While the other player's connection is gone (the server's `away`, until `back`) the server holds the match still
## (NET-04): nothing is played ahead, the court stays as the snapshots have it, and opponent_wait_seconds() counts
## down the time the server waits for it. After `back` it stands a moment longer, counted down by resume_left().

## The kinds a player causes with its own keys.
const OWN_KINDS: Array[StringName] = [&"swing", &"whiff", &"slide", &"tired", &"serve", &"hit"]
## Masks sent each time: the new one and the ones before it.
const REDUNDANCY := 3
const PENDING_LIMIT := 64
## An event waits at most this long for the snapshot of its tick.
const EVENT_WAIT := 18
## An event of the player's own keys that the server tells is the one told here when their ticks are this close: a mask
## that came late, by PREDICT_LIMIT at most, is played that much later there.
const OWN_WINDOW := 36
## At most this many unanswered masks are played ahead: a connection that stalls does not run the match far away.
const PREDICT_LIMIT := 30
## No snapshot for this many ticks: the connection stalls.
const STALL_TICKS := 30
## How much each new answer moves the measured delay.
const DELAY_SMOOTHING := 0.1
## A snapshot that moves the shuttle or the other player farther than this (px) is smoothed, and the share of the
## offset left after each frame.
const SMOOTH_MIN := 4.0
const SMOOTH_KEEP := 0.75

## Draw-only shifts: where the shuttle and the other player are drawn, from where `sim` has them.
var shuttle_offset := Vector2.ZERO
var opponent_offset := Vector2.ZERO
var own_offset := Vector2.ZERO

## What the screen draws.
var sim: BadmintonMatch
var my_seat: int = 0
## (first_seq: int, view_tick: int, packed: PackedInt32Array).
var send_input: Callable
## Simulated one-way delay in ticks (0: none).
var lag_ticks: int = 0
## The newest snapshot: its tick, its bytes and the last mask the server applied for this seat.
var _tick: int = -1
var _bytes: PackedByteArray
var _acked: int = 0
## It has not been played from yet.
var _fresh: bool = false
## Masks the server has not answered: Vector2i(seq, mask), oldest first; and how many of them `_work` has played.
var _pending: Array[Vector2i] = []
var _played: int = 0
## Ticks played since the newest snapshot.
var _ahead: int = 0
var _seq: int = 0
## The measured delay in ticks, smoothed (-1: nothing measured yet).
var _delay: float = -1.0
## The match played ahead (nothing listens to it but this).
var _work: BadmintonMatch
## Whether what `_work` tells now is for the screen, and what it told: [kind, seat].
var _telling: bool = false
var _told: Array = []
## What the player's own keys did, as told here and not yet by the server: [kind, tick].
var _said: Array = []
## Events from the server the screen has not had yet: [tick, kind, seat, frame it came, value].
var _events: Array = []
var _frame: int = 0
var _heard_at: int = 0
## What `lag_ticks` holds back: [release frame, Callable].
var _held: Array = []
var _releasing: bool = false
## Frames the server still waits for the other player's connection (-1: it is here).
var _away_left: int = -1
## Frames until play goes on after a return (0: it goes on), and the match's tick meanwhile.
var _still_left: int = 0
var _still_tick: int = 0


func _init(params: BadmintonParams, seat: int, first_tick: int, first_snapshot: PackedByteArray) -> void:
	my_seat = seat
	sim = BadmintonMatch.new(params)
	_work = BadmintonMatch.new(params)
	_work.await_verdict = true
	_work.unseen_seat = 1 - my_seat
	_work.event.connect(_on_played)
	on_snapshot(0, first_tick, first_snapshot)
	_show(false)


func pending_count() -> int:
	return _pending.size()


## The server's tick of the newest snapshot.
func server_tick() -> int:
	return _tick


## The time from a mask to its answer, there and back (-1: not known yet).
func delay_ms() -> int:
	return roundi(_delay * 1000.0 / 60.0) if _delay >= 0.0 else -1


## Nothing has come from the server for a while.
func is_stalled() -> bool:
	return _frame - _heard_at > STALL_TICKS


## A snapshot from the server: the match at `tick`, with the last mask applied for this seat.
func on_snapshot(ack_seq: int, tick: int, bytes: PackedByteArray) -> void:
	if lag_ticks > 0 and not _releasing:
		_held.append([_frame + lag_ticks, on_snapshot.bind(ack_seq, tick, bytes)])
		return
	if tick < _tick:
		return  # older than what is known
	_heard_at = _frame
	_tick = tick
	if tick > _still_tick:
		_still_left = 0  # it goes on
	_bytes = bytes
	if ack_seq > _acked:
		_acked = ack_seq
		var ticks := float(maxi(_seq - ack_seq, 0))
		_delay = ticks if _delay < 0.0 else lerpf(_delay, ticks, DELAY_SMOOTHING)
	_fresh = true


## `value`: how fast the shuttle left (px/s) for a stroke, the ticks to wait for `away` and `back`.
func on_event(tick: int, kind: StringName, seat: int, value: int = 0) -> void:
	if lag_ticks > 0 and not _releasing:
		_held.append([_frame + lag_ticks, on_event.bind(tick, kind, seat, value)])
		return
	if kind == &"away":
		if seat != my_seat:
			_away_left = value if value > 0 else BadmintonServerMatch.REJOIN_TICKS
		return
	if kind == &"back":
		if seat != my_seat:
			_away_left = -1
		stand_still(value, tick)
		return
	_events.append([tick, kind, seat, _frame, value])


## The other player's connection is gone and the server waits for it: the seconds left (0 once it is up), -1 when it
## is here.
func opponent_wait_seconds() -> int:
	return ceili(_away_left / 60.0) if _away_left >= 0 else -1


## The match stands still at `tick` for `ticks` more: somebody is just back.
func stand_still(ticks: int, tick: int) -> void:
	_still_left = ticks
	_still_tick = tick


## Ticks until play goes on after a return (0: it does).
func resume_left() -> int:
	return _still_left if _away_left < 0 else 0


## One tick on the client: sends the player's mask and moves the view on.
func advance(mask: int) -> void:
	_frame += 1
	if _away_left > 0:
		_away_left -= 1
	elif _still_left > 0:
		_still_left -= 1
	_releasing = true
	while not _held.is_empty() and int(_held[0][0]) <= _frame:
		(_held.pop_front()[1] as Callable).call()
	_releasing = false
	_seq += 1
	_pending.append(Vector2i(_seq, mask))
	while _pending.size() > PENDING_LIMIT:
		_pending.pop_front()
		_played = maxi(_played - 1, 0)
	var packed := PackedInt32Array()
	var first := maxi(_pending.size() - REDUNDANCY, 0)
	for index in range(first, _pending.size()):
		packed.append(_pending[index].y)
	if send_input.is_valid():
		if lag_ticks > 0:
			_held.append([_frame + lag_ticks, send_input.bind(_pending[first].x, _tick, packed)])
		else:
			send_input.call(_pending[first].x, _tick, packed)
	_show(true)
	while not _events.is_empty() and (int(_events[0][0]) <= _tick or _frame - int(_events[0][3]) >= EVENT_WAIT):
		var due: Array = _events.pop_front()
		if int(due[2]) == my_seat and due[1] in OWN_KINDS and _was_said(due[1], int(due[0])):
			continue
		if (due[1] == &"hit" or due[1] == &"serve") and int(due[4]) > 0:
			_work.hit_speed = float(due[4])
			sim.hit_speed = _work.hit_speed
		sim.event.emit(due[1], due[2])


## Whether the screen has had this event of the player's own keys already; it answers yes once for each.
func _was_said(kind: StringName, tick: int) -> bool:
	while not _said.is_empty() and int(_said[0][1]) < tick - PENDING_LIMIT:
		_said.pop_front()
	for index in _said.size():
		if _said[index][0] == kind and absi(int(_said[index][1]) - tick) <= OWN_WINDOW:
			_said.remove_at(index)
			return true
	return false


## Brings `sim` to the tick of the newest mask. With `telling`, what that mask does is told on `sim.event`.
func _show(telling: bool) -> void:
	shuttle_offset = _faded(shuttle_offset)
	opponent_offset = _faded(opponent_offset)
	own_offset = _faded(own_offset)
	var corrected := _fresh
	var was_phase := _work.phase
	var was_shuttle := Vector2.ZERO
	var was_opponent := Vector2.ZERO
	var was_own := Vector2.ZERO
	if _fresh:
		# Where the court would be without this snapshot, to keep what is drawn where it was.
		_play_pending(false)
		was_phase = _work.phase
		was_shuttle = _work.shuttle
		was_opponent = _work.players[1 - my_seat].feet
		was_own = _work.players[my_seat].feet
		_fresh = false
		_work.restore(_bytes)
		while not _pending.is_empty() and _pending[0].x <= _acked:
			_pending.pop_front()
		_played = 0
		_ahead = 0
	_told.clear()
	_play_pending(telling)
	if corrected:
		if was_phase != _work.phase and _work.phase in [BadmintonMatch.Phase.SERVE, BadmintonMatch.Phase.COUNTDOWN]:
			# A cut (everybody back in place for a serve): nothing to smooth across.
			shuttle_offset = Vector2.ZERO
			opponent_offset = Vector2.ZERO
			own_offset = Vector2.ZERO
		else:
			shuttle_offset += _correction(was_shuttle - _work.shuttle)
			opponent_offset += _correction(was_opponent - _work.players[1 - my_seat].feet)
			own_offset += _correction(was_own - _work.players[my_seat].feet)
	sim.copy_state_from(_work)
	for told: Array in _told:
		sim.event.emit(told[0], told[1])


## Plays the masks `_work` has not played yet; with `telling`, what the newest one does is told.
func _play_pending(telling: bool) -> void:
	while _played < _pending.size() and _ahead < PREDICT_LIMIT:
		_telling = telling and _played == _pending.size() - 1
		_play(_pending[_played].y)
		_played += 1
		_ahead += 1
	_telling = false


static func _correction(moved: Vector2) -> Vector2:
	return moved if moved.length() > SMOOTH_MIN else Vector2.ZERO


static func _faded(offset: Vector2) -> Vector2:
	offset *= SMOOTH_KEEP
	return offset if offset.length() >= 0.5 else Vector2.ZERO


## One tick ahead of the server: the player's mask, and for the other seat the keys it held.
func _play(mask: int) -> void:
	if _work.phase == BadmintonMatch.Phase.FINISHED or _away_left >= 0 or _still_left > 0:
		return
	var other := _work.players[1 - my_seat].previous
	if my_seat == 0:
		_work.step(mask, other)
	else:
		_work.step(other, mask)


func _on_played(kind: StringName, seat: int) -> void:
	if _telling and seat == my_seat and kind in OWN_KINDS:
		_told.append([kind, seat])
		_said.append([kind, _work.ticks])
