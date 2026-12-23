class_name FootballServerMatch
extends RefCounted
## The shared lobby has already checked the two accounts, court and readiness (PD-115).
## Only button masks cross from clients. Time, contacts, goals and the final statistics belong to the server.

signal ended(result: Dictionary)
signal cancelled

const SNAPSHOT_EVERY := 3
const HOLD_TICKS := 12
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
var _ack := [0, 0] as Array[int]
var _keys := [0, 0] as Array[int]
var _pressed := [0, 0] as Array[int]
var _last := [0, 0] as Array[int]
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


## Sequence numbers acknowledge a player's inputs, never advance the clock. Keep quick taps across a burst.
func input(peer: int, seq: int, view_tick: int, packed: PackedInt32Array) -> void:
	var seat := _peers.find(peer)
	if finished or seat < 0 or peer == 0 or packed.size() != 2 or packed[0] != round_id \
			or packed[1] < 0 or packed[1] > BUTTONS or view_tick > _clock or view_tick < _clock - 120 \
			or seq <= _ack[seat] or seq > _clock + 600:
		return
	_ack[seat] = seq
	if _peers.has(0) or resume_left > 0:
		return
	_last[seat] = _clock
	_pressed[seat] |= packed[1] & ~_keys[seat] & ACTIONS
	_keys[seat] = packed[1]


func _buttons(seat: int) -> int:
	if _clock - _last[seat] > HOLD_TICKS:
		_keys[seat] = 0
	var mask := _keys[seat] | _pressed[seat]
	sim.players[seat].previous &= ~_pressed[seat]
	_pressed[seat] = 0
	return mask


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
	return FootballSnapshot.encode(sim, left, resume_left, _events)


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
	_keys.fill(0)
	_pressed.fill(0)
	resume_left = 0


func rejoin(peer: int, account: int) -> bool:
	var seat := _ids.find(account)
	# When both links dropped, one seat can expire while the other still has time to return.
	if seat < 0 or _peers[seat] != 0 or finished or _expired(seat):
		return false
	_peers[seat] = peer
	_away[seat] = 0
	_ack[seat] = 0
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
