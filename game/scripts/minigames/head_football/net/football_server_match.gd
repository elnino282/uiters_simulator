class_name FootballServerMatch
extends RefCounted
## The shared lobby has already checked the two accounts, court and readiness (PD-115).
## Only button masks cross from clients. Time, contacts, goals and the final statistics belong to the server.
## Each seat's masks wait in a queue by sequence number and one is played per tick, as in basketball's ServerMatch; a
## snapshot acknowledges the last one played. With none waiting the last keys are held for a moment (HOLD_TICKS), then
## the player stands. Masks that come late with just the keys that were held for them are not played a second time
## (`_ahead`); the snapshot says how many ticks were, so that the client replays what is really left.

signal ended(result: Dictionary)
signal cancelled

const SNAPSHOT_EVERY := 3
const HOLD_TICKS := 12
## More masks than this waiting (a burst after a stall): the oldest are dropped, but no press in them.
const QUEUE_LIMIT := 6
## When so many ticks in a row always leave masks over, a repeated one is skipped: a stall does not delay the player for
## the rest of the match.
const DRAIN_TICKS := 60
const REJOIN_TICKS := 1800
const AWAY_BUDGET := 3600
const RESUME_TICKS := 120
const BUTTONS := 31
const ACTIONS := FootballPlayer.Action.JUMP | FootballPlayer.Action.KICK | FootballPlayer.Action.SUPER

var sim := FootballMatch.new(FootballMatch.VariantMode.WOW, FootballMatch.Scenario.MATCH, false, true,
		FootballMatch.PARAMS, true)
var tally := FootballStats.new()
var round_id: int
var resume_left := 0
var finished := false
var _clock := 0
var _peers: Array[int]
var _ids: Array[int]
var _names: Array[String]
var _looks: Array[String]
var _court: String
var _send: Callable
## Per seat: the last mask played (its number and keys), the masks waiting as Vector2i(number, keys) and the newest
## number taken in.
var _ack := [0, 0] as Array[int]
var _keys := [0, 0] as Array[int]
var _queues: Array[Array] = [[], []]
var _queued := [0, 0] as Array[int]
## Action keys let go in a dropped mask: holding them again is a new press.
var _released := [0, 0] as Array[int]
## Ticks played on held keys that no mask has answered for yet.
var _ahead := [0, 0] as Array[int]
## Ticks without a mask, the fewest waiting lately, and how many may be skipped (DRAIN_TICKS).
var _idle := [0, 0] as Array[int]
var _low := [QUEUE_LIMIT, QUEUE_LIMIT] as Array[int]
var _spare := [0, 0] as Array[int]
var _away := [0, 0] as Array[int]
var _used := [0, 0] as Array[int]
var _events: Array = []


func _init(id: int, sender: Callable) -> void:
	round_id = id
	_send = sender
	sim.contact.connect(_contact)
	sim.touched.connect(_touched)


func start(court: String, peers: Array[int], ids: Array[int], names: Array[String], looks: Array[String]) -> void:
	_court = court
	_peers = peers.duplicate()
	_ids = ids
	_names = names
	_looks = looks
	for seat in 2:
		_begin(seat, false)


func _begin(seat: int, resumed: bool) -> void:
	_send.call(_peers[seat], &"started", [{"round_id": round_id, "court": _court, "seat": seat,
			"names": _names, "looks": _looks, "resumed": resumed, "tick": _clock}, _snapshot()])


## The match stands still: a seat is held, or somebody has just come back to one.
func is_still() -> bool:
	return _peers.has(0) or resume_left > 0


## Sequence numbers order a player's masks, never advance the clock. One already taken in is ignored.
func input(peer: int, seq: int, view_tick: int, packed: PackedInt32Array) -> void:
	var seat := _peers.find(peer)
	if finished or seat < 0 or peer == 0 or packed.size() != 2 or packed[0] != round_id \
			or packed[1] < 0 or packed[1] > BUTTONS or view_tick > _clock or view_tick < _clock - 120 \
			or seq <= _queued[seat] or seq > _clock + 600:
		return
	_queued[seat] = seq
	if is_still():
		_ack[seat] = seq  # the match stands still: nothing to play it on
		return
	var queue := _queues[seat]
	if queue.is_empty() and _ahead[seat] > 0:
		if packed[1] == _keys[seat]:
			_ahead[seat] -= 1
			_ack[seat] = seq  # its tick has been played, with these keys
			return
		_ahead[seat] = 0
	queue.append(Vector2i(seq, packed[1]))
	while queue.size() > QUEUE_LIMIT:
		_drop_oldest(seat)


## Drops the oldest waiting mask; a key pressed in it is pressed in the next one instead.
func _drop_oldest(seat: int) -> void:
	var queue := _queues[seat]
	var oldest: Vector2i = queue.pop_front()
	_released[seat] |= _keys[seat] & ~oldest.y & ACTIONS
	queue[0].y |= oldest.y & (~_keys[seat] | _released[seat]) & ACTIONS


## The keys `seat` plays this tick: the next mask of its queue, or the last ones again when none has come.
func _buttons(seat: int) -> int:
	var queue := _queues[seat]
	_low[seat] = mini(_low[seat], queue.size())
	if _clock % DRAIN_TICKS == 0:
		_spare[seat] = maxi(_low[seat] - 1, 0)
		_low[seat] = QUEUE_LIMIT
	if _spare[seat] > 0 and queue.size() > 1 and queue[0].y == queue[1].y:
		queue.pop_front()
		_spare[seat] -= 1
	if queue.is_empty():
		_idle[seat] += 1
		if _idle[seat] > HOLD_TICKS:
			return _keys[seat] & ACTIONS  # it stands, but lets go of nothing: a key held on is not a new press
		_ahead[seat] += 1
		return _keys[seat]
	var next: Vector2i = queue.pop_front()
	_idle[seat] = 0
	_ahead[seat] = 0
	_ack[seat] = next.x
	_keys[seat] = next.y
	sim.players[seat].previous &= ~_released[seat]
	_released[seat] = 0
	return next.y


## Forgets what `seat` sent and has not been played: the match stands still, or somebody else's device takes over.
func _clear_input(seat: int) -> void:
	_queues[seat].clear()
	_ack[seat] = _queued[seat]
	_keys[seat] = 0
	_released[seat] = 0
	_ahead[seat] = 0
	_idle[seat] = 0
	_low[seat] = QUEUE_LIMIT
	_spare[seat] = 0


func tick() -> void:
	if finished:
		return
	_clock += 1
	if _peers.has(0):
		for seat in 2:
			if _peers[seat] == 0:
				_away[seat] += 1
				_used[seat] += 1
		if _expired(0) and _expired(1):
			finished = true
			cancelled.emit()
			return
		for seat in 2:
			if _expired(seat) and _peers[1 - seat] != 0:
				_finish(1 - seat, true)
				return
	elif resume_left > 0:
		resume_left -= 1
	else:
		sim.step(_buttons(0), _buttons(1))
		tally.watch_moves(sim)
		if sim.phase == FootballMatch.Phase.FINISHED:
			_broadcast()
			_finish(-1 if sim.score[0] == sim.score[1] else int(sim.score[1] > sim.score[0]), false)
			return
	if _clock % SNAPSHOT_EVERY == 0:
		_broadcast()


func _contact(kind: StringName, seat: int) -> void:
	tally.contact(sim, kind, seat)
	if kind not in [&"head", &"body"]:
		_events.append([kind, seat, false])


func _touched(kind: StringName, seat: int) -> void:
	tally.touched(kind, seat)
	_events.append([kind, seat, true])


func _expired(seat: int) -> bool:
	return _away[seat] > REJOIN_TICKS or _used[seat] > AWAY_BUDGET


func _snapshot() -> PackedByteArray:
	var missing := _peers.find(0)
	var left := 0
	if missing >= 0:
		left = maxi(1, mini(REJOIN_TICKS - _away[missing], AWAY_BUDGET - _used[missing]))
	return FootballSnapshot.encode(sim, left, resume_left, _events, _ahead)


func _broadcast() -> void:
	var bytes := _snapshot()
	_events.clear()
	for seat in 2:
		if _peers[seat] != 0:
			_send.call(_peers[seat], &"snapshot", [_ack[seat], _clock, bytes])


func peer_left(peer: int) -> void:
	var seat := _peers.find(peer)
	if seat < 0 or finished:
		return
	_peers[seat] = 0
	for each in 2:
		_clear_input(each)
	resume_left = 0


func rejoin(peer: int, account: int) -> bool:
	var seat := _ids.find(account)
	# When both links dropped, one seat can expire while the other still has time to return.
	if seat < 0 or _peers[seat] != 0 or finished or _expired(seat):
		return false
	_peers[seat] = peer
	_away[seat] = 0
	_queued[seat] = 0
	_clear_input(seat)
	if not _peers.has(0):
		resume_left = RESUME_TICKS
	_begin(seat, true)
	return true


func leave(peer: int) -> void:
	var seat := _peers.find(peer)
	if seat >= 0 and not finished:
		_finish(1 - seat, true)


func _finish(winner: int, forfeit: bool) -> void:
	finished = true
	ended.emit({"winner": winner, "score": Array(sim.score), "stats": tally.stats, "forfeit": forfeit,
			"ticks": sim.params.match_seconds * 60 - sim.ticks_left})
