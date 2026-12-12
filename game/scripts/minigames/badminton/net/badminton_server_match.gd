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
## One whose connection ends keeps its seat for REJOIN_TICKS (audit NET-04, as basketball's and pool's): the match
## stands still where it is (no serve, no point; the other player's keys are taken and dropped, the snapshots go on),
## the other player is told (`away`, then `back`), and the account's next connection gets the seat back (rejoin) with
## the court as it is. Not back in time, it has lost; with both away when that time is up nobody has, and the match is
## cancelled unsaved.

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

var params: BadmintonParams
var mode: StringName
var room: String
var court: String
var phase: Phase = Phase.LOBBY
var sim: BadmintonMatch
## Seat → {account_id, peer_id, name, look, ready} or null. `look` is the account's avatar_json.
var slots: Array = [null, null]
## Seat → {left, away: ticks its player has been gone (-1: here), queue: masks waiting as Vector2i(seq, mask), last: the
## mask applied last, idle, queued_seq, applied_seq: the last sequence number applied or skipped, low, spare, dropped}.
var seats: Array[Dictionary] = []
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
		seats.append({"left": false, "away": -1})
		_reset_keys(seat)
	for peer in people():
		send.call(peer, &"started", [_info(seat_of(peer), false), sim.snapshot()])
	return true


# --- match ---

## A player's masks: `packed` holds consecutive ones from sequence number `first_seq`. Those already queued are skipped.
func input(peer_id: int, first_seq: int, packed: PackedInt32Array) -> void:
	var seat := seat_of(peer_id)
	if phase != Phase.PLAYING or seat < 0 or packed.size() > 8:
		return
	var entry := seats[seat]
	if first_seq > int(entry.queued_seq) + SEQ_GAP:
		return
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


## One server tick. While a seat is away the match stands still.
func tick() -> void:
	if phase != Phase.PLAYING:
		return
	var waiting := -1
	for seat in seats.size():
		if int(seats[seat].away) < 0:
			continue
		seats[seat].away = int(seats[seat].away) + 1
		if int(seats[seat].away) > REJOIN_TICKS:
			if int(seats[1 - seat].away) >= 0:
				phase = Phase.ENDED
				cancelled.emit()
				return
			seats[seat].left = true
			sim.forfeit(seat)
			_finish()
			return
		waiting = seat
	if waiting >= 0:
		# Nothing moves; what the one who stays presses is answered and dropped, so the snapshots keep its view still.
		for entry: Dictionary in seats:
			(entry.queue as Array).clear()
			entry.applied_seq = entry.queued_seq
			entry.last = 0
			entry.idle = 0
		if int(seats[waiting].away) % SNAPSHOT_EVERY == 0:
			_send_snapshots()
		return
	sim.step(_keys_of(0), _keys_of(1))
	if sim.phase == BadmintonMatch.Phase.FINISHED:
		_finish()
	elif sim.ticks % SNAPSHOT_EVERY == 0:
		_send_snapshots()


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
	_on_event(&"away", seat)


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
			_reset_keys(seat)
			send.call(peer_id, &"started", [_info(seat, true), sim.snapshot()])
			_on_event(&"back", seat)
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


## No masks of the seat waiting or applied: a new match, a new connection, or a match standing still.
func _reset_keys(seat: int) -> void:
	seats[seat].merge({"queue": [] as Array[Vector2i], "last": 0, "idle": 0, "queued_seq": 0, "applied_seq": 0,
			"low": QUEUE_LIMIT, "spare": 0, "dropped": 0}, true)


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


func _on_event(kind: StringName, seat: int) -> void:
	for peer in people():
		send.call(peer, &"event", [sim.ticks, kind, seat, 0])


func _send_lobby() -> void:
	var state := lobby_state()
	for peer in people():
		send.call(peer, &"lobby", [state])


func _send_snapshots() -> void:
	var bytes := sim.snapshot()
	for seat in slots.size():
		if int(slots[seat].peer_id) != 0:
			send.call(int(slots[seat].peer_id), &"snapshot", [int(seats[seat].applied_seq), sim.ticks, bytes])


func _finish() -> void:
	if phase == Phase.ENDED:
		return
	phase = Phase.ENDED
	_send_snapshots()  # the last point and the final score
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
