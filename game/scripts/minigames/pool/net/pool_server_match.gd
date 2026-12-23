class_name PoolServerMatch
extends RefCounted
## One online pool match on the server (PD-103), laid out like badminton's BadmintonServerMatch: first a lobby (two
## seats, who is ready), then the PoolMatch the server runs at 60 Hz, shot clock on. No nodes and no sockets:
## everything it tells a peer goes through `send` (peer_id, kind, payload), so the netcode test runs it against a
## simulated link.
##
## Lobby: the first to join takes seat 0; whoever sits there hosts and starts the match once both seats are taken and
## ready. `breaker` says which seat breaks (ServerPoolMatches alternates it between two players' games).
## Match: a client only says what it means to do (PoolWire: where the cue points, where the cue ball in hand goes, the
## shot). The server takes a command once, only from the seat whose turn it is and only for the shot being played,
## and PoolMatch checks the rest. Every third tick while the balls run, every sixth otherwise, and at once when a shot
## is played, each player gets a snapshot with the number of its last command taken; every event of the match goes out
## with its tick.
## A player who presses Rời trận has lost. One whose connection ends keeps its seat for `params.hold_ticks`: the
## shot clock stands still while it is that seat's turn, the balls of a shot played run on and are judged, and the
## account's next connection gets the seat back (rejoin) with the whole table. Not back in time, it has lost, as soon
## as the other is there to win; when both have used up their time nobody has, and the match is cancelled unsaved. All the absences of a seat together
## may take `params.hold_total_ticks`, so dropping out again and again buys no endless time to think.

## The match is over: {mode, court, room, score, winner, ticks, forfeit, ending, groups, players: [{account_id,
## peer_id, seat, left}], stats: [seat 0's counts, seat 1's]}.
signal ended(result: Dictionary)
## Both players were away for too long: nothing is saved.
signal cancelled

enum Phase { LOBBY, PLAYING, ENDED }

## A snapshot goes out every this many ticks: while the balls run, and otherwise.
const MOVING_EVERY := 3
const AIMING_EVERY := 6

var params: PoolParams
var mode: StringName
var room: String
var court: String
var phase: Phase = Phase.LOBBY
var game: PoolMatch
## Seat → {account_id, peer_id, name, look, ready} or null. `look` is the account's avatar_json.
var slots: Array = [null, null]
## Seat → {left: it gave the game up, away: ticks its player has been gone (-1: here), gone: ticks of all its absences
## before this one, seq: its last command taken}.
var seats: Array[Dictionary] = []
var send: Callable
## Decides the rack.
var rack_seed: int = 1
## The seat that breaks.
var breaker: int = 0


func _init(tuning: PoolParams, match_mode: StringName, room_code: String, court_id: String, sender: Callable) -> void:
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


## The accounts by seat (0 for an empty seat).
func accounts() -> Array[int]:
	var ids: Array[int] = []
	for slot: Variant in slots:
		ids.append(int(slot.account_id) if slot != null else 0)
	return ids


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
	game = PoolMatch.new(PoolMatch.TABLE, params, rack_seed, clampi(breaker, 0, 1), true)
	game.event.connect(_on_event)
	seats.clear()
	for seat in slots.size():
		seats.append({"left": false, "away": -1, "gone": 0, "seq": 0})
	for peer in people():
		send.call(peer, &"started", [_info(seat_of(peer), false), game.snapshot()])
	return true


# --- match ---

## A player's records (PoolWire).
func input(peer_id: int, packed: PackedInt32Array) -> void:
	var seat := seat_of(peer_id)
	if phase != Phase.PLAYING or seat < 0 or packed.size() > PoolWire.SIZE * PoolWire.MAX_RECORDS or packed.size() % PoolWire.SIZE != 0:
		return
	for at in range(0, packed.size(), PoolWire.SIZE):
		var kind := packed[at]
		var seq := packed[at + 1]
		var current := packed[at + 2] == game.shot_no
		if kind == PoolWire.Kind.AIM:
			if current:
				game.set_aim(seat, packed[at + 3])
			continue
		if seq <= int(seats[seat].seq):
			continue  # taken already
		seats[seat].seq = seq
		if not current:
			continue  # meant for another shot
		match kind:
			PoolWire.Kind.PLACE:
				game.place_cue(seat, PoolWire.point_of(Vector2i(packed[at + 3], packed[at + 4])))
			PoolWire.Kind.SHOOT:
				if game.shoot(seat, PoolShot.from_numbers(packed[at + 3], packed[at + 4], packed[at + 5], packed[at + 6])):
					# The struck table, before its first tick: both clients run the whole shot from here.
					_send_snapshots()


## One server tick.
func tick() -> void:
	if phase != Phase.PLAYING:
		return
	for seat in seats.size():
		if int(seats[seat].away) < 0:
			continue
		seats[seat].away = int(seats[seat].away) + 1
		if int(seats[seat].away) > _hold_of(seat):
			if int(seats[1 - seat].away) >= 0:
				# The other is away too. It still has its own time to come back and win: a player who is losing cannot
				# void the match by leaving while the other's connection is down.
				if int(seats[1 - seat].away) <= _hold_of(1 - seat):
					continue
				phase = Phase.ENDED
				cancelled.emit()
				return
			seats[seat].left = true
			game.forfeit(seat)
	if game.phase != PoolMatch.Phase.FINISHED:
		game.clock_paused = int(seats[game.turn].away) >= 0
		game.step()
	if game.phase == PoolMatch.Phase.FINISHED:
		_finish()
	elif game.ticks % (MOVING_EVERY if game.phase == PoolMatch.Phase.MOVING else AIMING_EVERY) == 0:
		_send_snapshots()


## The peer pressed Rời trận / Rời phòng chờ, or left its room: in the lobby its seat is free again, in a match it
## has lost.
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
		game.forfeit(seat)
		_finish()


## The peer's connection ended: in the lobby its seat is free again, in a match the seat is held.
func peer_left(peer_id: int) -> void:
	var seat := seat_of(peer_id)
	if seat < 0:
		return
	if phase != Phase.PLAYING:
		leave(peer_id)
		return
	slots[seat].peer_id = 0
	seats[seat].away = 0
	_on_event(&"away", seat, ceili(_hold_of(seat) / 60.0))


## The account is back on a new connection: it sits where it sat, and gets the table as it is. False when it holds
## no seat here.
func rejoin(peer_id: int, account_id: int) -> bool:
	if phase != Phase.PLAYING:
		return false
	for seat in slots.size():
		# A seat whose old connection the server has not seen end yet is taken over too: the account is the same.
		if int(slots[seat].account_id) == account_id and int(slots[seat].peer_id) != peer_id:
			slots[seat].peer_id = peer_id
			seats[seat].gone = int(seats[seat].gone) + maxi(int(seats[seat].away), 0)
			seats[seat].away = -1
			send.call(peer_id, &"started", [_info(seat, true), game.snapshot()])
			_on_event(&"back", seat, 0)
			if int(seats[1 - seat].away) >= 0:
				# It has not heard that the other is away: that happened while it was away itself.
				var left := maxi(_hold_of(1 - seat) - int(seats[1 - seat].away), 0)
				send.call(peer_id, &"event", [game.ticks, &"away", 1 - seat, ceili(left / 60.0)])
			return true
	return false


## Ticks the absence of `seat` that runs now (or would begin now) may last.
func _hold_of(seat: int) -> int:
	return mini(params.hold_ticks, maxi(params.hold_total_ticks - int(seats[seat].gone), 0))


func names() -> PackedStringArray:
	return PackedStringArray([str(slots[0].name), str(slots[1].name)])


func looks() -> PackedStringArray:
	return PackedStringArray([str(slots[0].look), str(slots[1].look)])


## What a player's screen needs to show the match from `seat`. `seq`: the number its commands go on from.
func _info(seat: int, resumed: bool) -> Dictionary:
	return {"seat": seat, "mode": String(mode), "court": court, "names": names(), "looks": looks(), "tick": game.ticks,
			"seq": int(seats[seat].seq), "resumed": resumed}


## The match's events, and two of the seats: `away` (seat, the seconds it is held for) and `back` (seat, 0).
func _on_event(kind: StringName, a: int, b: int) -> void:
	for peer in people():
		send.call(peer, &"event", [game.ticks, kind, a, b])


func _send_lobby() -> void:
	var state := lobby_state()
	for peer in people():
		send.call(peer, &"lobby", [state])


func _send_snapshots() -> void:
	var bytes := game.snapshot()
	for seat in slots.size():
		if int(slots[seat].peer_id) != 0:
			send.call(int(slots[seat].peer_id), &"snapshot", [int(seats[seat].seq), game.ticks, bytes])


func _finish() -> void:
	if phase == Phase.ENDED:
		return
	phase = Phase.ENDED
	_send_snapshots()  # the table as the game ended
	var players: Array[Dictionary] = []
	var stats: Array[Dictionary] = []
	for seat in slots.size():
		players.append({"account_id": int(slots[seat].account_id), "peer_id": int(slots[seat].peer_id), "seat": seat,
				"left": bool(seats[seat].left)})
		var counts := {}
		for key: StringName in game.stats[seat]:
			counts[String(key)] = int(game.stats[seat][key])
		stats.append(counts)
	ended.emit({"mode": String(mode), "court": court, "room": room, "score": [game.score_of(0), game.score_of(1)],
			"winner": game.winner, "ticks": game.ticks, "forfeit": game.ending == PoolRules.Ending.FORFEIT,
			"ending": int(game.ending), "groups": [game.groups[0], game.groups[1]], "players": players, "stats": stats})
