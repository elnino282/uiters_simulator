class_name ServerMatch
extends RefCounted
## One online versus match on the server (G9, PD-055): first a lobby (who sits where, who is ready), then the
## MatchSim the server runs at 60 Hz. No nodes and no sockets: everything it tells a peer goes through `send`
## (peer_id, kind, payload), so the netcode tests run it against a simulated link.
##
## Lobby: one seat per team (1v1 only since the side view, G8R, PD-059); the first to join is the host and starts the
## match once every person is ready; a seat nobody took is played by the computer, and such a match is not rated. When
## someone has left the lobby, the first start is answered with the question whether to play the computer instead
## (`confirm_npc` in the lobby's state); starting again says yes.
## The clock is the match's own (MatchParams.match_seconds, overtime while tied), as offline.
## Match: each person's client sends its Intents with sequence numbers (the last few every time, so a lost message
## loses nothing); the server applies one per tick in order, repeats the last one for a moment when none has come,
## and never applies one twice. Every third tick each peer gets a snapshot with the last Intent applied for it.
## A person who drops out is played by the computer and may come back to the seat within 30 seconds (the seat belongs
## to the account, not the connection); after that, or on Rời trận, the person has left: a loss, and in 1v1 the end
## of the match. While both people of a 1v1 are away nobody loses: whoever comes back plays on (and wins once the other's
## time is over), and when neither does, or the clock runs out meanwhile, the match is cancelled.
## People who only watch get the snapshots and send nothing.

## The match is over: {mode, court, room, score, winner, rated, ticks, cancelled, players: [{account_id, peer_id, team,
## seat, left}], stats (MatchStats.teams)}. A cancelled match counts for nothing.
signal ended(result: Dictionary)

enum Phase { LOBBY, PLAYING, ENDED }

## A snapshot goes out every this many ticks (20 a second).
const SNAPSHOT_EVERY := 3
## With no new Intent the last one is repeated this long, then the athlete stands.
const HOLD_TICKS := 12
## More Intents than this waiting means the client ran ahead (a stall): the oldest are dropped.
const QUEUE_LIMIT := 6
## When so many ticks in a row always leave Intents over, one of them is skipped: a stall does not delay the player for
## the rest of the match.
const DRAIN_TICKS := 60
## A first sequence number this far ahead of the last one is from another match.
const SEQ_GAP := 600
## Ticks a dropped person may come back to the seat (30 seconds).
const REJOIN_TICKS := 1800
const NPC_NAMES: PackedStringArray = ["Minh Anh", "Gia Huy", "Lan Chi", "Quốc Bảo"]

var params: MatchParams
var mode: StringName
var room: String
var court: String
var team_size: int
var phase: Phase = Phase.LOBBY
var sim: MatchSim
var rated: bool = false
var stats := MatchStats.new()
## Seat → {account_id, peer_id, name, look, ready} for a person (look: the account's avatar_json), or null (played by
## the computer once the match starts).
var slots: Array = []
## Seat → what the match needs: {npc, left, deadline, queue, last, idle, queued_seq, ai}; low, spare and dropped are for
## the queue: the fewest Intents waiting lately, how many may be skipped, and how many have been.
var seats: Array[Dictionary] = []
var spectators: Array[int] = []
## Someone left the lobby and the seat is still free; and the host has been asked about it.
var _deserted: bool = false
var _asked: bool = false
var send: Callable
## (state: Dictionary, match: ServerMatch) -> Dictionary: adds what the match itself cannot know (Elo, who to invite).
var decorate: Callable
var ai_level: AIParams = preload("res://data/minigames/basketball/ai_normal.tres")
var rng_seed: int = 1


func _init(match_params: MatchParams, match_mode: StringName, room_code: String, court_id: String, sender: Callable) -> void:
	params = match_params.duplicate()
	mode = match_mode
	room = room_code
	court = court_id
	team_size = 1
	send = sender
	slots.resize(team_size * 2)


func seat_of(peer_id: int) -> int:
	for seat in slots.size():
		if slots[seat] != null and int(slots[seat].peer_id) == peer_id:
			return seat
	return -1


func seat_of_account(account_id: int) -> int:
	for seat in slots.size():
		if slots[seat] != null and int(slots[seat].account_id) == account_id:
			return seat
	return -1


func people() -> Array[int]:
	var peers: Array[int] = []
	for slot: Variant in slots:
		if slot != null and int(slot.peer_id) != 0:
			peers.append(int(slot.peer_id))
	return peers


func is_empty() -> bool:
	return people().is_empty() and (phase != Phase.PLAYING or not _someone_may_return())


func host() -> int:
	var peers := people()
	return peers[0] if not peers.is_empty() else 0


# --- lobby ---

## Takes a free seat (on the team with fewer people). False when the lobby is full or the match has started.
## `avatar_json` is the person's AvatarLook, sent with the match so every screen dresses its athlete alike.
func join(peer_id: int, account_id: int, display_name: String, avatar_json: String = "") -> bool:
	if phase != Phase.LOBBY or seat_of(peer_id) >= 0 or seat_of_account(account_id) >= 0:
		return false
	var counts := [0, 0]
	for seat in slots.size():
		if slots[seat] != null:
			counts[seat / team_size] += 1
	for team: int in ([0, 1] if counts[0] <= counts[1] else [1, 0]):
		if _sit(team, {"account_id": account_id, "peer_id": peer_id, "name": display_name, "look": avatar_json,
				"ready": false}):
			_deserted = false
			_asked = false
			_send_lobby()
			return true
	return false


## Moves a person to the other team if it has a free seat.
func choose_team(peer_id: int, team: int) -> void:
	var seat := seat_of(peer_id)
	if phase != Phase.LOBBY or seat < 0 or team < 0 or team > 1 or seat / team_size == team:
		return
	var slot: Dictionary = slots[seat]
	slots[seat] = null
	if not _sit(team, slot):
		slots[seat] = slot
	_send_lobby()


func set_ready(peer_id: int, on: bool) -> void:
	var seat := seat_of(peer_id)
	if phase == Phase.LOBBY and seat >= 0:
		slots[seat].ready = on
		_asked = false
		_send_lobby()


func can_start() -> bool:
	var peers := people()
	if phase != Phase.LOBBY or peers.is_empty():
		return false
	for slot: Variant in slots:
		if slot != null and not bool(slot.ready):
			return false
	return true


## The lobby as its screen shows it (each seat's avatar_json as "look", for the face on its row).
func lobby_state() -> Dictionary:
	var rows: Array[Dictionary] = []
	for seat in slots.size():
		var slot: Variant = slots[seat]
		rows.append({"seat": seat, "team": seat / team_size, "npc": slot == null, "name": str(slot.name) if slot != null else "",
				"ready": slot != null and bool(slot.ready), "peer_id": int(slot.peer_id) if slot != null else 0,
				"look": str(slot.get("look", "")) if slot != null else ""})
	var state := {"mode": String(mode), "court": court, "seats": rows, "host": host(), "can_start": can_start(),
			"rated": not slots.has(null), "confirm_npc": _asked}
	return decorate.call(state, self) if decorate.is_valid() else state


## The host starts the match; empty seats go to the computer.
func start(peer_id: int) -> bool:
	if peer_id != host() or not can_start():
		return false
	if _deserted and not _asked:
		_asked = true
		_send_lobby()
		return false
	phase = Phase.PLAYING
	rated = not slots.has(null)
	sim = MatchSim.new(params, team_size, rng_seed)
	sim.event.connect(_on_event)
	seats.clear()
	for seat in slots.size():
		seats.append({"npc": slots[seat] == null, "left": false, "deadline": -1, "queue": [] as Array[Intent], "last": Intent.new(),
				"idle": 0, "queued_seq": 0, "low": QUEUE_LIMIT, "spare": 0, "dropped": 0, "ai": BasketballAI.new(ai_level, seat, rng_seed * 100 + seat)})
	for peer in people():
		_send_started(peer, false)
	return true


# --- match ---

## A person's Intents: `packed` holds consecutive Intents (Intent.encode) from sequence number `first_seq`;
## `view_tick` is the tick its screen showed (for lag compensation). Those already queued are skipped.
func input(peer_id: int, first_seq: int, view_tick: int, packed: PackedInt32Array) -> void:
	var seat := seat_of(peer_id)
	if phase != Phase.PLAYING or seat < 0 or packed.size() > 8:
		return
	var entry := seats[seat]
	if first_seq > int(entry.queued_seq) + SEQ_GAP:
		return
	var queue: Array[Intent] = entry.queue
	for index in packed.size():
		var seq := first_seq + index
		if seq <= int(entry.queued_seq):
			continue
		var intent := Intent.decode(seq, packed[index])
		intent.view_tick = view_tick
		queue.append(intent)
		entry.queued_seq = seq
	while queue.size() > QUEUE_LIMIT:
		# The oldest goes, but not a key pressed in it.
		var oldest: Intent = queue.pop_front()
		queue[0].buttons |= oldest.buttons & ~(entry.last as Intent).buttons
		entry.dropped = int(entry.dropped) + 1


## One server tick.
func tick() -> void:
	if phase != Phase.PLAYING:
		return
	var intents: Array[Intent] = []
	for seat in seats.size():
		intents.append(_intent_of(seat))
	sim.step(intents)
	if _nobody_here() and (sim.rules.is_over() or range(seats.size()).all(_is_overdue)):
		_finish(true)
		return
	if not _nobody_here():
		for seat in seats.size():
			if _is_overdue(seat):
				_mark_left(seat)
	if sim.rules.is_over():
		_finish()
		return
	if sim.tick % SNAPSHOT_EVERY == 0:
		_send_snapshots()


## The peer's connection ended. In the lobby its seat is free again; in a match the computer plays it until the
## person is back or the time to return is over.
func peer_left(peer_id: int) -> void:
	spectators.erase(peer_id)
	var seat := seat_of(peer_id)
	if seat < 0:
		return
	if phase == Phase.LOBBY:
		slots[seat] = null
		_deserted = true
		_asked = false
		_send_lobby()
	elif phase == Phase.PLAYING:
		slots[seat].peer_id = 0
		seats[seat].deadline = sim.tick + REJOIN_TICKS
		(seats[seat].queue as Array).clear()


## Rời trận: the person gives the seat up for good.
func leave(peer_id: int) -> void:
	var seat := seat_of(peer_id)
	if seat < 0:
		spectators.erase(peer_id)
		return
	if phase == Phase.LOBBY:
		peer_left(peer_id)
		return
	if phase == Phase.PLAYING:
		slots[seat].peer_id = 0
		_mark_left(seat)
		if sim.rules.is_over():
			_finish()


## A person who dropped out is back (a new connection of the same account): it gets its seat again.
func rejoin(peer_id: int, account_id: int) -> bool:
	var seat := seat_of_account(account_id)
	if phase != Phase.PLAYING or seat < 0 or int(slots[seat].peer_id) != 0 or bool(seats[seat].left):
		return false
	slots[seat].peer_id = peer_id
	seats[seat].deadline = -1
	seats[seat].queued_seq = 0
	seats[seat].last = Intent.make(Vector2.ZERO, Intent.CANCEL)
	_send_started(peer_id, true)
	return true


## Starts or stops showing the match to a peer who only watches.
func spectate(peer_id: int, on: bool) -> bool:
	spectators.erase(peer_id)
	if not on or phase != Phase.PLAYING or seat_of(peer_id) >= 0:
		return false
	spectators.append(peer_id)
	_send_started(peer_id, false)
	return true


func names() -> PackedStringArray:
	var result := PackedStringArray()
	var npc := 0
	for seat in slots.size():
		if slots[seat] != null:
			result.append(str(slots[seat].name))
		else:
			result.append(NPC_NAMES[npc % NPC_NAMES.size()])
			npc += 1
	return result


## Each seat's avatar_json ("" for a seat the computer plays: every client then picks the same look for it).
func looks() -> PackedStringArray:
	var result := PackedStringArray()
	for slot: Variant in slots:
		result.append(str(slot.get("look", "")) if slot != null else "")
	return result


func _sit(team: int, slot: Dictionary) -> bool:
	for seat in range(team * team_size, (team + 1) * team_size):
		if slots[seat] == null:
			slots[seat] = slot
			return true
	return false


## Both people of a match between people are away (neither has left for good).
func _nobody_here() -> bool:
	if not people().is_empty():
		return false
	for seat in seats.size():
		if seats[seat].npc or seats[seat].left:
			return false
	return true


## The seat's person dropped out and the time to come back is over.
func _is_overdue(seat: int) -> bool:
	var entry := seats[seat]
	return not entry.npc and not entry.left and int(entry.deadline) >= 0 and sim.tick > int(entry.deadline)


func _someone_may_return() -> bool:
	for seat in slots.size():
		if slots[seat] != null and not bool(seats[seat].left):
			return true
	return false


func _intent_of(seat: int) -> Intent:
	var entry := seats[seat]
	if entry.npc or entry.left or int(slots[seat].peer_id) == 0:
		return (entry.ai as BasketballAI).decide(sim)
	var queue: Array[Intent] = entry.queue
	entry.low = mini(int(entry.low), queue.size())
	if sim.tick % DRAIN_TICKS == 0:
		entry.spare = maxi(int(entry.low) - 1, 0)
		entry.low = QUEUE_LIMIT
	if int(entry.spare) > 0 and queue.size() > 1 and queue[0].buttons == queue[1].buttons and not queue[0].has(Intent.THROW):
		queue.pop_front()  # the same keys twice (never in a shot: its meter counts every tick)
		entry.spare = int(entry.spare) - 1
		entry.dropped = int(entry.dropped) + 1
	if not queue.is_empty():
		entry.last = queue.pop_front()
		entry.idle = 0
		return entry.last
	entry.idle = int(entry.idle) + 1
	if int(entry.idle) > HOLD_TICKS:
		# Nothing comes through: it stands, but let go of nothing.
		var still := Intent.make(Vector2.ZERO, (entry.last as Intent).buttons | Intent.CANCEL)
		still.seq = (entry.last as Intent).seq
		return still
	return entry.last


func _mark_left(seat: int) -> void:
	seats[seat].left = true
	seats[seat].deadline = -1
	if team_size == 1 and not sim.rules.is_over():
		sim.rules.forfeit(sim.team_of(seat))
		_broadcast(&"event", [sim.tick, &"over", sim.rules.winner, 0])


func _on_event(event_tick: int, kind: StringName, a: int, b: int) -> void:
	stats.count(sim, kind, a, b)
	_broadcast(&"event", [event_tick, kind, a, b])


func _broadcast(kind: StringName, payload: Array) -> void:
	for peer in people():
		send.call(peer, kind, payload)
	for peer in spectators:
		send.call(peer, kind, payload)


func _send_lobby() -> void:
	var state := lobby_state()
	for peer in people():
		send.call(peer, &"lobby", [state])


func _send_snapshots() -> void:
	var bytes := sim.snapshot()
	for seat in slots.size():
		if slots[seat] != null and int(slots[seat].peer_id) != 0:
			send.call(int(slots[seat].peer_id), &"snapshot", [sim.athletes[seat].last_seq, sim.tick, bytes])
	for peer in spectators:
		send.call(peer, &"snapshot", [0, sim.tick, bytes])


func _send_started(peer_id: int, resumed: bool) -> void:
	send.call(peer_id, &"started", [{"seat": seat_of(peer_id), "team_size": team_size, "mode": String(mode), "court": court,
			"names": names(), "looks": looks(), "rated": rated, "resumed": resumed, "tick": sim.tick}, sim.snapshot()])


func _finish(cancelled: bool = false) -> void:
	if phase == Phase.ENDED:
		return
	phase = Phase.ENDED
	_send_snapshots()  # the last basket and the final score
	var players: Array[Dictionary] = []
	for seat in slots.size():
		if slots[seat] != null:
			players.append({"account_id": int(slots[seat].account_id), "peer_id": int(slots[seat].peer_id),
					"team": seat / team_size, "seat": seat, "left": bool(seats[seat].left)})
	ended.emit({"mode": String(mode), "court": court, "room": room, "score": [sim.rules.score[0], sim.rules.score[1]],
			"winner": sim.rules.winner, "rated": rated, "ticks": sim.tick, "cancelled": cancelled, "players": players,
			"stats": stats.teams})
