class_name BadmintonServerMatch
extends RefCounted
## One online badminton match on the server (PD-101), laid out like basketball's ServerMatch: first a lobby (two
## seats, who is ready), then the BadmintonMatch the server runs at 60 Hz. No nodes and no sockets: everything it tells
## a peer goes through `send` (peer_id, kind, payload), so the netcode test runs it against a simulated link.
##
## Lobby: the first to join takes the left seat; whoever sits furthest left hosts and starts the match once both seats are taken and ready. There is no computer seat.
## Match: each client sends its button masks (BadmintonPlayer.Action) with sequence numbers, the last few every time, so
## a lost message loses nothing; the server applies one a tick in order, repeats the last one for a moment when none has
## come, and never applies one twice. Every third tick each player gets a snapshot with the last mask applied for it,
## and every event of the match with its tick. A player who presses Rời trận forfeits at once; no computer takes a seat.
## One whose connection ends keeps its seat for REJOIN_TICKS (audit NET-04, as basketball's and pool's), and for
## AWAY_BUDGET in all of the match, so dropping out again and again does not stall it: the match stands still where it is
## (no serve, no point; the other player's keys are taken and dropped, the snapshots go on), the other player is told
## (`away`, then `back`), and the account's next connection gets the seat back (rejoin) with the court as it is. Play goes
## on after RESUME_TICKS more, so neither is caught in the middle of a stroke. Not back in time, it has lost, once the
## other one is there; when both are away for too long nobody has, and the match is cancelled unsaved.
## A player on a slower connection hears of the other's strokes later and has less time to answer them. The clients say
## with their masks which snapshot they have seen, so the server knows each one's delay, and what it sends to the faster
## one waits by the difference, up to BALANCE_LIMIT: both have about the same time. The player's own moves are not held.

## The match is over: {mode, court, room, score, winner, ticks, forfeit, longest_rally, players: [{account_id, peer_id,
## seat, left, away}], stats: [seat 0's counts, seat 1's]}. `away`: its connection had ended.
signal ended(result: Dictionary)
## Both players were away for too long: nothing is saved.
signal cancelled

enum Phase { LOBBY, PLAYING, ENDED }

## A snapshot goes out every this many ticks (20 a second).
const SNAPSHOT_EVERY := 3
## With no new mask the last one is repeated this long, then the player stands.
const HOLD_TICKS := 12
## More masks than this waiting means the client ran ahead (a stall): the oldest are dropped.
const QUEUE_LIMIT := 6
## When so many ticks in a row always leave masks over, one of them is skipped.
const DRAIN_TICKS := 60
## A first sequence number this far ahead of the last one is from another match.
const SEQ_GAP := 600
## How long a seat whose connection ended waits for its account (30 s, as basketball's ServerMatch.REJOIN_TICKS).
const REJOIN_TICKS := 1800
## How long a seat may be away in all of one match (60 s; each return counts its RESUME_TICKS too).
const AWAY_BUDGET := 3600
## The match stands still this long after both are there again.
const RESUME_TICKS := 120
## The most the messages to the faster player wait (100 ms), how often that is looked at (one tick more or less at a
## time), and how much each mask moves a seat's measured delay. A delay is never taken for longer than DELAY_LIMIT.
const BALANCE_LIMIT := 6
const BALANCE_EVERY := 12
const DELAY_SMOOTHING := 0.05
const DELAY_LIMIT := 60.0

var params: BadmintonParams
var mode: StringName
var room: String
var court: String
var phase: Phase = Phase.LOBBY
var sim: BadmintonMatch
## Seat → {account_id, peer_id, name, look, ready} or null. `look` is the account's avatar_json.
var slots: Array = [null, null]
## Seat → {left, away: ticks its player has been gone (-1: here), used: ticks of AWAY_BUDGET spent, queue: masks waiting
## as Vector2i(seq, mask), last: the mask applied last, idle, queued_seq, applied_seq: the last sequence number applied or
## skipped, low, spare, dropped, delay: ticks there and back (-1: not known), hold: ticks its messages wait, held: those
## waiting as [tick of _clock, kind, payload]}.
var seats: Array[Dictionary] = []
## Ticks left before play goes on after a return.
var resume_left: int = 0
## Server ticks since the start; it runs on while the match stands still.
var _clock: int = 0
var send: Callable
## Decides who serves first.
var rng_seed: int = 1


func _init(tuning: BadmintonParams, match_mode: StringName, room_code: String, court_id: String, sender: Callable) -> void:
	params = tuning
	mode = match_mode
	room = room_code
	court = court_id
	send = sender


func seat_of(peer_id: int) -> int:
	for seat in slots.size():
		if slots[seat] != null and int(slots[seat].peer_id) == peer_id:
			return seat
	return -1


func people() -> Array[int]:
	var peers: Array[int] = []
	for slot: Variant in slots:
		if slot != null and int(slot.peer_id) != 0:
			peers.append(int(slot.peer_id))
	return peers


func is_empty() -> bool:
	return people().is_empty()


func host() -> int:
	var peers := people()
	return peers[0] if not peers.is_empty() else 0


# --- lobby ---

## Takes a free seat. False when the lobby is full, the match has started or the account already sits.
func join(peer_id: int, account_id: int, display_name: String, avatar_json: String = "") -> bool:
	if phase != Phase.LOBBY or seat_of(peer_id) >= 0:
		return false
	for slot: Variant in slots:
		if slot != null and int(slot.account_id) == account_id:
			return false
	var seat := slots.find(null)
	if seat < 0:
		return false
	slots[seat] = {"account_id": account_id, "peer_id": peer_id, "name": display_name, "look": avatar_json, "ready": false}
	_send_lobby()
	return true


func set_ready(peer_id: int, on: bool) -> void:
	var seat := seat_of(peer_id)
	if phase == Phase.LOBBY and seat >= 0:
		slots[seat].ready = on
		_send_lobby()


func can_start() -> bool:
	if phase != Phase.LOBBY:
		return false
	for slot: Variant in slots:
		if slot == null or not bool(slot.ready):
			return false
	return true


## The lobby as its screen shows it, in the shape of basketball's (VersusLobby reads it): no computer, no rating and
## nobody to invite.
func lobby_state() -> Dictionary:
	var rows: Array[Dictionary] = []
	for seat in slots.size():
		var slot: Variant = slots[seat]
		rows.append({"seat": seat, "team": seat, "npc": slot == null, "name": str(slot.name) if slot != null else "",
				"ready": slot != null and bool(slot.ready), "peer_id": int(slot.peer_id) if slot != null else 0,
				"look": str(slot.look) if slot != null else ""})
	return {"mode": String(mode), "court": court, "seats": rows, "host": host(), "can_start": can_start(),
			"rated": false, "confirm_npc": false, "candidates": []}


## The host starts the match.
func start(peer_id: int) -> bool:
	if peer_id != host() or not can_start():
		return false
	phase = Phase.PLAYING
	sim = BadmintonMatch.new(params, rng_seed % 2, true)
	sim.event.connect(_on_event)
	seats.clear()
	for seat in slots.size():
		seats.append({"left": false, "away": -1, "used": 0})
		_reset_keys(seat)
	for peer in people():
		send.call(peer, &"started", [_info(seat_of(peer), false), sim.snapshot()])
	return true


# --- match ---

## A player's masks: `packed` holds consecutive ones from sequence number `first_seq`. Those already queued are skipped.
## `view_tick` is the newest snapshot its client had when it sent them (0: it does not say).
func input(peer_id: int, first_seq: int, packed: PackedInt32Array, view_tick: int = 0) -> void:
	var seat := seat_of(peer_id)
	if phase != Phase.PLAYING or seat < 0 or packed.size() > 8:
		return
	var entry := seats[seat]
	if first_seq > int(entry.queued_seq) + SEQ_GAP:
		return
	if view_tick > 0 and not is_still():
		var delay := clampf(float(sim.ticks - view_tick - int(entry.hold)), 0.0, DELAY_LIMIT)
		entry.delay = delay if float(entry.delay) < 0.0 else lerpf(float(entry.delay), delay, DELAY_SMOOTHING)
	var queue: Array[Vector2i] = entry.queue
	for index in packed.size():
		var seq := first_seq + index
		if seq <= int(entry.queued_seq):
			continue
		queue.append(Vector2i(seq, packed[index] & 31))
		entry.queued_seq = seq
	while queue.size() > QUEUE_LIMIT:
		# The oldest goes, but not a key pressed in it.
		var oldest: Vector2i = queue.pop_front()
		queue[0].y |= oldest.y & ~int(entry.last)
		entry.applied_seq = oldest.x
		entry.dropped = int(entry.dropped) + 1


## A seat is away, or play has not gone on yet after a return.
func is_still() -> bool:
	return resume_left > 0 or seats.any(func(entry: Dictionary) -> bool: return int(entry.away) >= 0)


## One server tick. While a seat is away, and for a moment after, the match stands still.
func tick() -> void:
	if phase != Phase.PLAYING:
		return
	_clock += 1
	for seat in seats.size():
		_release(seat, false)
	var waiting := false
	for seat in seats.size():
		var entry := seats[seat]
		if int(entry.away) < 0:
			continue
		entry.away = int(entry.away) + 1
		entry.used = int(entry.used) + 1
		waiting = true
	if _is_late(0) and _is_late(1):
		phase = Phase.ENDED
		cancelled.emit()
		return
	for seat in seats.size():
		# With the other one gone too, nobody has won yet: its own time has to run out first, or it comes back.
		if _is_late(seat) and int(seats[1 - seat].away) < 0:
			seats[seat].left = true
			sim.forfeit(seat)
			_finish()
			return
	if waiting or resume_left > 0:
		if not waiting:
			resume_left -= 1
		# Nothing moves; what a player presses is answered and dropped, so the snapshots keep its view still.
		for entry: Dictionary in seats:
			(entry.queue as Array).clear()
			entry.applied_seq = entry.queued_seq
			entry.last = 0
			entry.idle = 0
		if _clock % SNAPSHOT_EVERY == 0:
			_send_snapshots()
		return
	if _clock % BALANCE_EVERY == 0:
		_balance()
	sim.step(_keys_of(0), _keys_of(1))
	if sim.phase == BadmintonMatch.Phase.FINISHED:
		_finish()
	elif sim.ticks % SNAPSHOT_EVERY == 0:
		_send_snapshots()


## `seat` is away and the match waits for it no longer.
func _is_late(seat: int) -> bool:
	var entry := seats[seat]
	return int(entry.away) > REJOIN_TICKS or (int(entry.away) >= 0 and int(entry.used) > AWAY_BUDGET)


## Moves each seat's hold a tick toward the difference between the two delays.
func _balance() -> void:
	for seat in seats.size():
		var entry := seats[seat]
		var want := 0.0
		if float(entry.delay) >= 0.0 and float(seats[1 - seat].delay) >= 0.0:
			want = clampf(float(seats[1 - seat].delay) - float(entry.delay), 0.0, BALANCE_LIMIT)
		if absf(want - int(entry.hold)) >= 0.75:
			entry.hold = int(entry.hold) + int(signf(want - int(entry.hold)))


## Sends a message of the match to `seat`'s player, after its hold and never before an earlier one.
func _post(seat: int, kind: StringName, payload: Array) -> void:
	var peer := int(slots[seat].peer_id)
	if peer == 0:
		return
	var entry := seats[seat]
	var held: Array = entry.held
	if int(entry.hold) == 0 and held.is_empty():
		send.call(peer, kind, payload)
		return
	var due := _clock + int(entry.hold)
	if not held.is_empty():
		due = maxi(due, int(held.back()[0]))
	held.append([due, kind, payload])


## Sends what has waited long enough for `seat`, or everything.
func _release(seat: int, everything: bool) -> void:
	var held: Array = seats[seat].held
	while not held.is_empty() and (everything or int(held[0][0]) <= _clock):
		var message: Array = held.pop_front()
		if int(slots[seat].peer_id) != 0:
			send.call(int(slots[seat].peer_id), message[1], message[2])


## How much longer the match waits for `seat`, which is away (ticks).
func away_left(seat: int) -> int:
	var entry := seats[seat]
	return maxi(mini(REJOIN_TICKS - int(entry.away), AWAY_BUDGET - int(entry.used)), 0)


## The peer pressed Rời trận / Rời phòng chờ, or left its room: in the lobby its seat is free again, in a match it has
## lost.
func leave(peer_id: int) -> void:
	var seat := seat_of(peer_id)
	if seat < 0:
		return
	if phase == Phase.LOBBY:
		slots[seat] = null
		_send_lobby()
	elif phase == Phase.PLAYING:
		slots[seat].peer_id = 0
		seats[seat].left = true
		sim.forfeit(seat)
		_finish()


## The peer's connection ended: in the lobby its seat is free again, in a match the seat is held (REJOIN_TICKS).
func peer_left(peer_id: int) -> void:
	var seat := seat_of(peer_id)
	if seat < 0:
		return
	if phase != Phase.PLAYING:
		leave(peer_id)
		return
	slots[seat].peer_id = 0
	seats[seat].away = 0
	_tell(&"away", seat, away_left(seat))


## The account is back on a new connection: it sits where it sat, and gets the court as it is; its masks count from 1
## again. False when it holds no seat here.
func rejoin(peer_id: int, account_id: int) -> bool:
	if phase != Phase.PLAYING:
		return false
	for seat in slots.size():
		# A seat whose old connection the server has not seen end yet is taken over too: the account is the same.
		if int(slots[seat].account_id) == account_id and int(slots[seat].peer_id) != peer_id:
			slots[seat].peer_id = peer_id
			seats[seat].away = -1
			# The moment before play goes on comes out of its allowance; with none left there is none.
			var pause := clampi(AWAY_BUDGET - int(seats[seat].used), 0, RESUME_TICKS)
			seats[seat].used = int(seats[seat].used) + pause
			_reset_keys(seat)
			resume_left = maxi(resume_left, pause)
			send.call(peer_id, &"started", [_info(seat, true), sim.snapshot()])
			_tell(&"back", seat, resume_left)
			if int(seats[1 - seat].away) >= 0:
				_post(seat, &"event", [sim.ticks, &"away", 1 - seat, away_left(1 - seat)])
			return true
	return false


func names() -> PackedStringArray:
	return PackedStringArray([str(slots[0].name), str(slots[1].name)])


func looks() -> PackedStringArray:
	return PackedStringArray([str(slots[0].look), str(slots[1].look)])


## What a player's screen needs to show the match from `seat`; `resumed`: the seat given back after a lost connection.
func _info(seat: int, resumed: bool) -> Dictionary:
	return {"seat": seat, "mode": String(mode), "court": court, "names": names(), "looks": looks(), "tick": sim.ticks,
			"resumed": resumed}


## No masks of the seat waiting or applied, nothing measured or held: a new match or a new connection.
func _reset_keys(seat: int) -> void:
	seats[seat].merge({"queue": [] as Array[Vector2i], "last": 0, "idle": 0, "queued_seq": 0, "applied_seq": 0,
			"low": QUEUE_LIMIT, "spare": 0, "dropped": 0, "delay": -1.0, "hold": 0, "held": []}, true)


func _keys_of(seat: int) -> int:
	var entry := seats[seat]
	var queue: Array[Vector2i] = entry.queue
	entry.low = mini(int(entry.low), queue.size())
	if sim.ticks % DRAIN_TICKS == 0:
		entry.spare = maxi(int(entry.low) - 1, 0)
		entry.low = QUEUE_LIMIT
	if int(entry.spare) > 0 and queue.size() > 1 and queue[0].y == queue[1].y:
		queue.pop_front()  # the same keys twice
		entry.spare = int(entry.spare) - 1
		entry.dropped = int(entry.dropped) + 1
	if not queue.is_empty():
		var next: Vector2i = queue.pop_front()
		entry.last = next.y
		entry.applied_seq = next.x
		entry.idle = 0
		return next.y
	entry.idle = int(entry.idle) + 1
	# Nothing comes through: the keys stay as they were for a moment, then the player stands.
	return int(entry.last) if int(entry.idle) <= HOLD_TICKS else 0


## An event of the match; a stroke's carries how fast the shuttle left (px/s).
func _on_event(kind: StringName, seat: int) -> void:
	_tell(kind, seat, roundi(sim.hit_speed) if kind == &"hit" or kind == &"serve" else 0)


func _tell(kind: StringName, seat: int, value: int) -> void:
	for to in slots.size():
		_post(to, &"event", [sim.ticks, kind, seat, value])


func _send_lobby() -> void:
	var state := lobby_state()
	for peer in people():
		send.call(peer, &"lobby", [state])


func _send_snapshots() -> void:
	var bytes := sim.snapshot()
	for seat in slots.size():
		_post(seat, &"snapshot", [int(seats[seat].applied_seq), sim.ticks, bytes])


func _finish() -> void:
	if phase == Phase.ENDED:
		return
	phase = Phase.ENDED
	_send_snapshots()  # the last point and the final score
	for seat in seats.size():
		_release(seat, true)
	var players: Array[Dictionary] = []
	var stats: Array[Dictionary] = []
	for seat in slots.size():
		players.append({"account_id": int(slots[seat].account_id), "peer_id": int(slots[seat].peer_id), "seat": seat,
				"left": bool(seats[seat].left), "away": int(seats[seat].away) >= 0})
		var counts := {}
		for key: StringName in sim.stats[seat]:
			counts[String(key)] = int(sim.stats[seat][key])
		stats.append(counts)
	ended.emit({"mode": String(mode), "court": court, "room": room, "score": [sim.score[0], sim.score[1]],
			"winner": sim.winner, "ticks": sim.ticks, "forfeit": bool(seats[0].left) or bool(seats[1].left),
			"longest_rally": sim.longest_rally, "players": players, "stats": stats})
