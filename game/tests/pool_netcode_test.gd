extends SceneTreeTest
## godot --headless --path game --script res://tests/pool_netcode_test.gd
## Online pool without sockets (PD-103): PoolMatchClient ↔ LinkSim ↔ PoolServerMatch. The lobby (two seats, ready, only
## the host starts, nobody joins a running match, who breaks). A place and a shot sent over a link with 100 and 200 ms
## of delay, jitter and 10 % of the unreliable messages lost are taken exactly once; the table a client shows at a
## tick is the server's at that tick, the balls never go back, and no client shows the end of a shot before the
## server has it. What the server refuses: the other seat's shot, a shot for another number, one sent twice, numbers
## out of range, messages of the wrong size. Two computer players drive a whole game through the link and end on the
## server's result, each told the end once. The shot clock's foul reaches both. Leaving forfeits at once. A dropped
## player's seat is held: the clock stands while it is its turn, the balls of a shot run on, the account's next
## connection gets the table and goes on with its command numbers; not back in time it has lost, and with both away
## the match is cancelled. The absences of one seat together have a limit. A stalled link says so, and a shot runs on
## through a stall without a ball standing still or jumping. Measuring (QA-03): a client compares the snapshots with the
## ticks it ran itself and finds nothing to correct, and a snapshot with a ball moved counts as a correction.

const Phase = PoolMatch.Phase
const Kind = PoolWire.Kind
const NUDGE_PX := 4.0

var params: PoolParams
var server: PoolServerMatch
var clients: Dictionary[int, PoolMatchClient] = {}
var up: Dictionary[int, LinkSim] = {}
var down: Dictionary[int, LinkSim] = {}
var down_reliable: Dictionary[int, LinkSim] = {}
var now: int = 0
var results: Array = []
var cancels: Array = []
var lobby_states: Dictionary[int, Dictionary] = {}
var started: Dictionary[int, Dictionary] = {}
## peer → [kind, a, b] rows its client told the screen.
var told: Dictionary[int, Array] = {}
## peer → [shot_no, corrected, compared, largest] rows its client measured.
var measured: Dictionary[int, Array] = {}
## The first snapshot to peer 2 of this server tick or later has a ball moved NUDGE_PX (-1: none).
var nudge_from: int = -1
## Server tick and shot number (_moment) → the server's snapshot at it.
var history: Dictionary[int, PackedByteArray] = {}
var delay: int = 6
var jitter: int = 1
var loss: float = 0.1
## What every tick of a run must keep true: how often it did not.
var ahead: int = 0
var different: int = 0
var went_back: int = 0
var _last_ticks: Dictionary[int, int] = {}
var _scratch := PoolMatch.new()


func run_tests() -> void:
	params = PoolMatch.PARAMS.duplicate() as PoolParams
	_test_lobby()
	_test_clean_link()
	# One-way delay in 60 Hz ticks for each target round-trip latency.
	for rtt: int in [30, 80, 150, 250]:
		_test_lossy_link(roundi(rtt * 0.03), "%d ms RTT" % rtt)
	for case: Array in [[6, "100 ms"], [12, "200 ms"]]:
		_test_lossy_link(case[0], case[1])
	_test_refusals()
	_test_shot_clock()
	_test_leaving()
	_test_held_seat()
	_test_hold_runs_out()
	_test_hold_budget()
	_test_stall()
	_test_shot_through_a_stall()
	_test_difference_after_a_stall()
	for jam: int in [0, 90, 400]:
		_test_pot_on_the_last_tick(jam)
	_test_shot_after_a_lost_one()
	_test_corrections()
	_test_whole_game()
	check(true, "Ran to the end")


# --- the link ---

func _new_match(link_delay: int = 6, link_jitter: int = 1, link_loss: float = 0.1, tuning: PoolParams = null) -> void:
	delay = link_delay
	jitter = link_jitter
	loss = link_loss
	clients.clear()
	up.clear()
	down.clear()
	down_reliable.clear()
	lobby_states.clear()
	started.clear()
	told.clear()
	measured.clear()
	nudge_from = -1
	history.clear()
	_last_ticks.clear()
	ahead = 0
	different = 0
	went_back = 0
	now = 0
	server = PoolServerMatch.new(tuning if tuning != null else params, &"friend_1v1", "UIT", "loc_pool_toa_a_1", _from_server)
	server.rack_seed = 8
	results = record(server.ended)
	cancels = record(server.cancelled)


func _link(peer_id: int) -> void:
	if not up.has(peer_id):
		up[peer_id] = LinkSim.new(delay, jitter, loss, false, peer_id * 3 + 1)
		down[peer_id] = LinkSim.new(delay, jitter, loss, false, peer_id * 3 + 2)
		down_reliable[peer_id] = LinkSim.new(delay, jitter, 0.0, true, peer_id * 3 + 3)


func _from_server(peer_id: int, kind: StringName, payload: Array) -> void:
	_link(peer_id)
	# The game's link is a WebSocket, which loses nothing: a lost message only tests that the next one makes up for it. The
	# snapshot of the end has no next one.
	var may_lose := kind == &"snapshot" and server.phase != PoolServerMatch.Phase.ENDED
	(down[peer_id] if may_lose else down_reliable[peer_id]).send(now, [kind, payload])


func _to_client(peer_id: int, message: Array) -> void:
	var payload: Array = message[1]
	match message[0]:
		&"lobby":
			lobby_states[peer_id] = payload[0]
		&"started":
			var info: Dictionary = payload[0]
			started[peer_id] = info
			var client := PoolMatchClient.new(int(info.seat), int(info.tick), payload[1], int(info.seq))
			client.send_input = func(_first_seq: int, _view_tick: int, packed: PackedInt32Array) -> void:
				up[peer_id].send(now, packed)
			told[peer_id] = record(client.game.event)
			measured[peer_id] = record(client.shot_measured)
			clients[peer_id] = client
			_last_ticks.erase(peer_id)
		&"snapshot":
			var bytes: PackedByteArray = payload[2]
			if peer_id == 2 and nudge_from >= 0 and int(payload[1]) >= nudge_from:
				nudge_from = -1
				var doctored := PoolMatch.new()
				doctored.restore(bytes)
				var ball := range(1, PoolSim.BALLS).filter(func(index: int) -> bool: return doctored.sim.on_table(index))[0] as int
				doctored.sim.pos[ball] += Vector2(NUDGE_PX, 0.0)
				bytes = doctored.snapshot()
			if clients.has(peer_id):
				clients[peer_id].on_snapshot(payload[0], payload[1], bytes)
		&"event":
			if clients.has(peer_id):
				clients[peer_id].on_event(payload[0], payload[1], payload[2], payload[3])


## Runs `ticks` of the whole system. `script`, if given, is called before each tick (the people's hands).
func _run(ticks: int, script: Callable = Callable()) -> void:
	for step in ticks:
		now += 1
		if script.is_valid():
			script.call()
		for peer_id: int in clients:
			clients[peer_id].advance()
		for peer_id: int in up:
			for packed: PackedInt32Array in up[peer_id].deliver(now):
				server.input(peer_id, packed)
		# A shot struck now is sent before its first tick: that table is one of the server's too.
		if server.game != null and not history.has(_moment(server.game)):
			history[_moment(server.game)] = server.game.snapshot()
		server.tick()
		if server.game != null:
			history[_moment(server.game)] = server.game.snapshot()
		for peer_id: int in down:
			for message: Array in down_reliable[peer_id].deliver(now):
				_to_client(peer_id, message)
			for message: Array in down[peer_id].deliver(now):
				_to_client(peer_id, message)
		_watch()


## The same tick is of two tables when a shot was struck in it.
func _moment(game: PoolMatch) -> int:
	return game.ticks * 1000 + game.shot_no


## After every tick: no client is ahead of the server, its balls never go back, and with nothing of its own waiting
## its table is the server's of that tick.
func _watch() -> void:
	if server.game == null:
		return
	for peer_id: int in clients:
		var client := clients[peer_id]
		var shown := client.game.ticks
		if shown > server.game.ticks:
			ahead += 1
		if client.game.phase == Phase.MOVING and shown < int(_last_ticks.get(peer_id, 0)):
			went_back += 1
		_last_ticks[peer_id] = shown
		if client.pending_count() == 0 and history.has(_moment(client.game)):
			_scratch.restore(history[_moment(client.game)])
			if not _same_table(client.game, _scratch):
				different += 1


## The balls and the rules' state (not the cue's direction, which a client eases).
func _same_table(a: PoolMatch, b: PoolMatch) -> bool:
	if a.sim.potted != b.sim.potted:
		return false
	# A snapshot carries no place for a ball in a pocket, so only the balls on the table are compared.
	for ball in PoolSim.BALLS:
		if a.sim.potted[ball] == 0 and (a.sim.pos[ball] != b.sim.pos[ball] or a.sim.vel[ball] != b.sim.vel[ball]):
			return false
	return (a.phase == b.phase and a.turn == b.turn and a.shot_no == b.shot_no and a.groups == b.groups
			and a.in_hand == b.in_hand and a.winner == b.winner and a.breaking == b.breaking)


## Two people in a started match (peer 1 on seat 0, peer 2 on seat 1), both clients there.
func _start(link_delay: int = 6, link_jitter: int = 1, link_loss: float = 0.1, tuning: PoolParams = null) -> void:
	_new_match(link_delay, link_jitter, link_loss, tuning)
	server.join(1, 101, "An")
	server.join(2, 102, "Bình", "{\"hair\":2}")
	server.set_ready(1, true)
	server.set_ready(2, true)
	server.start(1)
	_run(link_delay + link_jitter + 2)


## Runs until the server's balls rest and a new turn has begun (or the game is over), and the clients have it.
## Runs until what the clients sent has reached the server, the balls have stopped and everybody has been told.
func _settle(limit: int = 2400) -> void:
	var ticks := 0
	while ticks < 240 and clients.values().any(func(client: PoolMatchClient) -> bool: return client.pending_count() > 0):
		_run(1)
		ticks += 1
	ticks = 0
	while ticks < limit and server.phase == PoolServerMatch.Phase.PLAYING and server.game.phase != Phase.AIM:
		_run(1)
		ticks += 1
	_run(delay * 2 + jitter + PoolServerMatch.AIMING_EVERY + 4)


func _shot(angle_degrees: float, power: float) -> PoolShot:
	return PoolShot.make(Vector2.from_angle(deg_to_rad(angle_degrees)), power)


# --- tests ---

func _test_lobby() -> void:
	_new_match(0, 0, 0.0)
	check(server.join(1, 101, "An"), "The first player takes a seat")
	check(not server.join(1, 101, "An") and not server.join(5, 101, "An"), "A peer or an account sits once")
	check(not server.can_start(), "One player cannot start")
	check(server.join(2, 102, "Bình"), "The second takes the other seat")
	check(not server.join(3, 103, "Chi"), "The lobby is full")
	server.set_ready(1, true)
	check(not server.can_start(), "Both must be ready")
	server.set_ready(2, true)
	var state := server.lobby_state()
	check(state.can_start and state.host == 1 and state.rated == false and (state.seats as Array).size() == 2, "The lobby says who hosts and that it can start")
	check(not server.start(2), "Only the host starts")
	server.breaker = 1
	check(server.start(1), "The host starts the match")
	check(server.game.timed and server.game.turn == 1 and server.game.breaking, "with the shot clock on and the seat named breaking")
	check(not server.join(3, 103, "Chi") and server.phase == PoolServerMatch.Phase.PLAYING, "Nobody joins a running match")
	_run(2)
	check(clients.size() == 2 and started[1].seat == 0 and started[2].seat == 1 and started[2].names == PackedStringArray(["An", "Bình"]),
			"Both are told their seat and the names")
	check(clients[2].game.turn == 1 and _same_table(clients[2].game, server.game), "and get the table as the server has it")


func _test_clean_link() -> void:
	_start(2, 0, 0.0)
	var mine := clients[1]
	var spot := Vector2(server.game.table.head_x() - 40.0, 96.0)
	mine.place(spot)
	check(mine.game.sim.pos[PoolSim.CUE].distance_to(spot) < 0.01, "A place shows at once on the player's own table")
	_run(12)
	check(server.game.sim.pos[PoolSim.CUE] == mine.game.sim.pos[PoolSim.CUE] and mine.pending_count() == 0, "and the server takes it and says so")
	check(clients[2].game.sim.pos[PoolSim.CUE] == server.game.sim.pos[PoolSim.CUE], "The other player sees the cue ball where it was put")
	mine.place(Vector2(server.game.table.head_x() + 60.0, 96.0))
	_run(12)
	check(server.game.sim.pos[PoolSim.CUE].distance_to(spot) < 0.01, "A place past the head string on the break is not taken by anyone")
	mine.aim(roundi(PoolShot.TURN * 0.02))
	_run(PoolMatchClient.AIM_KEEP_TICKS + 12)
	check_eq(server.game.aim_angle, roundi(PoolShot.TURN * 0.02), "The server knows where the cue points")
	check(absi(clients[2].game.aim_angle - server.game.aim_angle) < PoolShot.TURN / 720, "and the other player's screen turns the cue there")
	var before := server.game.sim.pos[PoolSim.CUE]
	mine.shoot(_shot(0.0, 0.9))
	check(mine.game.phase == Phase.AIM and mine.game.sim.pos[PoolSim.CUE] == before, "A shot does not move the balls before the server plays it")
	_run(8)
	check(server.game.shot_no == 1 and server.game.phase == Phase.MOVING, "The server plays the shot")
	check(mine.game.phase == Phase.MOVING and clients[2].game.phase == Phase.MOVING, "and both tables run")
	check(told[2].has([&"shot", 0, 900]) and told[1].has([&"shot", 0, 900]), "Both hear the stroke")
	_settle()
	check_eq(server.game.shot_no, 1, "One shot was played")
	check(_same_table(mine.game, server.game) and _same_table(clients[2].game, server.game), "At rest both tables are the server's")
	check_eq([ahead, went_back, different], [0, 0, 0], "No client was ever ahead, went back or showed another table than the server's of that tick")
	check(told[1].filter(func(row: Array) -> bool: return row[0] == &"turn").size() == 1
			and told[1].filter(func(row: Array) -> bool: return row[0] == &"turn") == told[2].filter(func(row: Array) -> bool: return row[0] == &"turn"),
			"Both are told once whose turn it is")


func _test_lossy_link(link_delay: int, label: String) -> void:
	_start(link_delay, 2, 0.1)
	var mine := clients[1]
	# The cue ball dragged about: only the last place counts.
	for step in 20:
		mine.place(Vector2(60.0 + step * 2.0, 80.0 + step))
		_run(1)
	_run(link_delay * 2 + 30)
	check(server.game.sim.pos[PoolSim.CUE].distance_to(Vector2(98.0, 99.0)) < 0.01 and mine.pending_count() == 0,
			"%s, 10 %% lost: the server ends on the last place of a drag" % label)
	mine.shoot(_shot(3.0, 1.0))
	mine.shoot(_shot(90.0, 0.2))
	check_eq(mine.pending_count(), 1, "A second shot is not sent while the first waits")
	_settle()
	check(server.game.shot_no == 1 and server.game.stats[0][&"shots"] == 1, "%s: the shot is played exactly once" % label)
	check(up[1].lost + down[1].lost + down[2].lost > 0, "Messages were lost on the way (%d)" % (up[1].lost + down[1].lost + down[2].lost))
	check(_same_table(mine.game, server.game) and _same_table(clients[2].game, server.game), "%s: at rest both tables are the server's" % label)
	check_eq([ahead, went_back, different], [0, 0, 0], "%s: never ahead, never back, never another table than the server's of that tick" % label)
	check(mine.pending_count() == 0 and clients[2].pending_count() == 0, "Nothing is left to send")
	# A second shot by whoever has the table, so that a turn change went over the link too.
	var seat := server.game.turn
	var shooter := clients[seat + 1]
	if server.game.in_hand:
		shooter.place(server.game.sim.free_spot(PoolSim.CUE, Vector2(120.0, 116.0)))
	shooter.shoot(_shot(10.0 if seat == 0 else 170.0, 0.6))
	_settle()
	check(server.game.shot_no == 2 and server.game.stats[seat][&"shots"] >= 1, "%s: the next shot comes from the seat whose turn it is" % label)
	check_eq([ahead, went_back, different], [0, 0, 0], "%s: and still the same table everywhere" % label)


func _test_refusals() -> void:
	_start(1, 0, 0.0)
	var cue := server.game.sim.pos[PoolSim.CUE]
	clients[2].shoot(_shot(0.0, 0.8))
	check_eq(clients[2].pending_count(), 0, "The other seat's client does not even send a shot")
	server.input(2, PoolWire.shoot(1, 0, _shot(0.0, 0.8)))
	server.input(2, PoolWire.place(2, 0, PoolWire.cell_of(Vector2(50.0, 50.0))))
	server.input(2, PoolWire.aim(0, 123456))
	check(server.game.shot_no == 0 and server.game.sim.pos[PoolSim.CUE] == cue and server.game.aim_angle != 123456, "The server takes nothing from the seat whose turn it is not")
	check_eq(int(server.seats[1].seq), 2, "but notes the commands as answered")
	server.input(1, PoolWire.shoot(1, 7, _shot(0.0, 0.8)))
	check_eq(server.game.shot_no, 0, "A shot for another shot number is stale")
	for bad: PackedInt32Array in [PackedInt32Array([Kind.SHOOT, 2, 0]), PackedInt32Array(), PackedInt32Array([9, 2, 0, 0, 0, 0, 0])]:
		server.input(1, bad)
	var long := PackedInt32Array()
	for index in PoolWire.MAX_RECORDS + 1:
		long.append_array(PoolWire.shoot(3 + index, 0, _shot(0.0, 0.8)))
	server.input(1, long)
	check(server.game.shot_no == 0 and server.game.phase == Phase.AIM, "Messages of the wrong size or kind change nothing")
	server.input(9, PoolWire.shoot(1, 0, _shot(0.0, 0.8)))
	check_eq(server.game.shot_no, 0, "Nor does anything from a peer with no seat")
	server.input(1, PoolWire.place(3, 0, Vector2i(2000000000, -2000000000)))
	check(server.game.sim.pos[PoolSim.CUE] == cue, "A place off the table is refused")
	var wild := PackedInt32Array([Kind.SHOOT, 4, 0, -7200001, 999999, 5000, -5000])
	wild.append_array(PoolWire.shoot(4, 0, _shot(90.0, 0.1)))
	wild.append_array(PoolWire.shoot(5, 0, _shot(90.0, 0.1)))
	server.input(1, wild)
	check(server.game.shot_no == 1 and server.game.stats[0][&"shots"] == 1, "Numbers out of range are brought into range, and a number or a shot sent again is not played again")
	check(server.game.sim.vel[PoolSim.CUE].length() <= params.max_speed + 0.01, "The cue ball is no faster than the strongest shot (%.0f)" % server.game.sim.vel[PoolSim.CUE].length())
	server.input(1, PoolWire.shoot(4, 0, _shot(0.0, 0.5)))
	check_eq(server.game.shot_no, 1, "A command number already taken is never taken again")


func _test_shot_clock() -> void:
	var quick := params.duplicate() as PoolParams
	quick.shot_clock_ticks = 90
	_start(3, 0, 0.0, quick)
	_run(140)
	check(server.game.turn == 1 and server.game.in_hand and server.game.timeouts[0] == 1, "With no shot in time the turn passes, cue ball in hand")
	for peer_id: int in [1, 2]:
		check(told[peer_id].has([&"foul", 0, PoolRules.Foul.TIMEOUT]) and told[peer_id].has([&"turn", 1, 1]), "Peer %d is told of the clock's foul and the turn" % peer_id)
	check(clients[1].game.turn == 1 and clients[2].game.clock_left <= 90, "Both tables show the new turn and its clock")
	_run(90 * 5 + 40)
	check(results.size() == 1 and results[0][0].forfeit and results[0][0].ending == PoolRules.Ending.FORFEIT, "Three clocks run out by one seat give the game up")


func _test_leaving() -> void:
	_start(3, 0, 0.0)
	server.leave(2)
	check_eq(results.size(), 1, "Leaving a match ends it at once")
	var result: Dictionary = results[0][0]
	check(result.winner == 0 and result.forfeit and result.players[1].left and not result.players[0].left and result.players[1].peer_id == 0,
			"The one who stays wins by forfeit; the one who left is marked")
	check(result.score == [0, 0] and result.groups == [PoolRules.Group.NONE, PoolRules.Group.NONE] and result.stats.size() == 2, "with the score, groups and numbers of the table")
	_run(8)
	check(told[1].has([&"forfeit", 1, 0]) and told[1].has([&"win", 0, PoolRules.Ending.FORFEIT]) and clients[1].game.winner == 0, "The one who stays is told and sees the end")
	server.tick()
	check_eq(results.size(), 1, "An ended match does nothing more")
	# In the lobby a seat is simply free again.
	_new_match(0, 0, 0.0)
	server.join(1, 101, "An")
	server.join(2, 102, "Bình")
	server.peer_left(1)
	check(server.phase == PoolServerMatch.Phase.LOBBY and server.seat_of(1) < 0 and server.host() == 2 and results.is_empty(), "A lobby seat is free when its player goes")


func _test_held_seat() -> void:
	_start(6, 1, 0.1)
	# The breaker shoots and drops out while the balls run.
	clients[1].shoot(_shot(2.0, 1.0))
	_run(30)
	check(server.game.phase == Phase.MOVING, "The break is on its way")
	server.peer_left(1)
	clients.erase(1)
	check(server.phase == PoolServerMatch.Phase.PLAYING and server.people().size() == 1 and server.people()[0] == 2, "A dropped player's seat is held; the match goes on")
	_settle()
	check(server.game.phase == Phase.AIM and server.game.shot_no == 1, "The balls ran on and the shot was judged")
	check(told[2].has([&"away", 0, ceili(params.hold_ticks / 60.0)]), "The other player is told who is away and for how long the seat is held")
	var holder := server.game.turn
	if holder != 0:
		# Give the turn to the one who is away: its clock must stand.
		server.game.turn = 0
	var clock := server.game.clock_left
	_run(200)
	check(server.game.clock_paused and server.game.clock_left == clock and server.game.turn == 0, "The shot clock stands while it is the absent player's turn")
	check(clients[2].game.clock_paused, "and the other player's screen knows it stands")
	check(not server.rejoin(7, 999), "Another account gets no seat")
	check(server.rejoin(7, 101), "The account's next connection gets its seat back")
	_run(delay + jitter + 4)
	check(started[7].resumed and started[7].seat == 0 and clients.has(7), "It is told so, with its seat")
	check(_same_table(clients[7].game, server.game), "and gets the table as it stands")
	check(told[2].has([&"back", 0, 0]), "The other player is told it is back")
	_run(60)
	check(not server.game.clock_paused and server.game.clock_left < clock, "The clock runs again")
	# Its commands go on from the number the server has.
	var back := clients[7]
	if server.game.in_hand:
		back.place(server.game.sim.free_spot(PoolSim.CUE, Vector2(100.0, 120.0)))
	back.shoot(_shot(5.0, 0.5))
	_settle()
	check(server.game.shot_no == 2 and back.pending_count() == 0, "It plays on: its next shot is taken")
	check(_same_table(back.game, server.game) and _same_table(clients[2].game, server.game), "and all tables agree again")
	# A connection the server has not seen end is replaced by the account's new one.
	check(server.rejoin(8, 101) and server.seat_of(8) == 0 and server.seat_of(7) < 0, "A newer connection of the account takes the seat over")


func _test_hold_runs_out() -> void:
	var quick := params.duplicate() as PoolParams
	quick.hold_ticks = 120
	_start(3, 0, 0.0, quick)
	server.peer_left(2)
	_run(110)
	check(results.is_empty() and server.phase == PoolServerMatch.Phase.PLAYING, "A held seat waits for its time")
	_run(20)
	check_eq(results.size(), 1, "A player not back in time has lost")
	var result: Dictionary = results[0][0]
	check(result.winner == 0 and result.forfeit and result.players[1].left and cancels.is_empty(), "by forfeit, to the one who stayed")
	check(told[1].has([&"win", 0, PoolRules.Ending.FORFEIT]) or clients[1].game.winner == 0, "who is told")
	_start(3, 0, 0.0, quick)
	server.peer_left(1)
	_run(60)
	server.peer_left(2)
	_run(70)
	check(cancels.is_empty() and results.is_empty() and server.phase == PoolServerMatch.Phase.PLAYING,
			"One's time is up while the other is away: the other still has the rest of its own")
	_run(60)
	check(cancels.size() == 1 and results.is_empty() and server.phase == PoolServerMatch.Phase.ENDED, "With both times used up the match is cancelled: nobody won")
	_start(3, 0, 0.0, quick)
	server.peer_left(2)
	_run(60)
	server.peer_left(1)
	_run(70)
	check(server.rejoin(5, 101) and server.seat_of(5) == 0, "The one whose connection failed last comes back")
	_run(1)
	check(results.size() == 1 and results[0][0].winner == 0 and cancels.is_empty(), "and has won: leaving while it was gone voided nothing")
	_start(3, 0, 0.0, quick)
	server.peer_left(1)
	server.peer_left(2)
	_run(60)
	check(server.rejoin(5, 102), "With both away one may still come back in time")
	_run(8)
	check(told[5].has([&"away", 0, 1]), "It is told that the other is away, and for how long yet (%s)" % [told[5]])
	_run(62)
	check(results.size() == 1 and results[0][0].winner == 1 and cancels.is_empty(), "and then wins when the other's time is up")


## Dropping out again and again: every absence stops the clock, but all of them together only for so long.
func _test_hold_budget() -> void:
	var quick := params.duplicate() as PoolParams
	quick.hold_ticks = 120
	quick.hold_total_ticks = 200
	_start(2, 0, 0.0, quick)
	var clock := server.game.clock_left
	server.peer_left(1)
	_run(110)
	check(server.rejoin(5, 101) and server.game.clock_left == clock, "The first absence stops the clock and ends in time")
	_run(4)
	server.peer_left(5)
	_run(4)
	check(told[2].has([&"away", 0, 2]), "The second is held only for what is left (%s)" % [told[2].filter(func(row: Array) -> bool: return row[0] == &"away")])
	_run(70)
	check(results.is_empty() and server.phase == PoolServerMatch.Phase.PLAYING, "and is still held within it")
	_run(20)
	check(results.size() == 1 and results[0][0].winner == 1 and results[0][0].forfeit, "Past the total the seat is lost, before its %d ticks are up" % quick.hold_ticks)
	_start(2, 0, 0.0, quick)
	server.peer_left(1)
	_run(100)
	server.rejoin(5, 101)
	var gone := int(server.seats[0].gone)
	check(gone == 100 and server.rejoin(6, 101) and int(server.seats[0].gone) == gone, "Taking the seat over from a live connection costs nothing (%d)" % gone)


func _test_stall() -> void:
	_start(3, 0, 0.0)
	check(not clients[1].is_stalled(), "A live link is not stalled")
	for tick in PoolMatchClient.STALL_TICKS + 2:
		clients[1].advance()
	check(clients[1].is_stalled(), "No snapshot for %d ticks: the client says the link stalls" % PoolMatchClient.STALL_TICKS)
	_run(PoolServerMatch.AIMING_EVERY + 6)
	check(not clients[1].is_stalled(), "A snapshot ends the stall")


## The connection says nothing for a second in the middle of a break, then everything at once: the balls on the client
## run every tick of it, none stands still or jumps, and the end is the server's. A stall over the start of a shot shows
## the shot from its first tick, a little faster until it has caught up.
func _test_shot_through_a_stall() -> void:
	for case: Array in [["in the middle of a shot", 20], ["over its first tick", 0]]:
		_start(3, 0, 0.0)
		clients[1].shoot(_shot(1.0, 1.0))
		var client := clients[2]
		var waited := 0
		while server.game.phase != Phase.MOVING and waited < 60:
			_run(1)
			waited += 1
		_run(int(case[1]))
		var jam := now + 60
		var still := 0
		var most := 0
		var first := -1
		for step in 420:
			# The jam: what is on its way to peer 2 arrives when it is over.
			if now < jam:
				for link: LinkSim in [down[2], down_reliable[2]]:
					link.delay_ticks = jam - now + 3
			else:
				down[2].delay_ticks = 3
				down_reliable[2].delay_ticks = 3
			var before := client.game.ticks
			var ran := client.game.phase == Phase.MOVING
			_run(1)
			if client.game.phase != Phase.MOVING:
				continue
			if first < 0:
				first = client.game.shot_ticks
			if ran:
				most = maxi(most, client.game.ticks - before)
				still += int(client.game.ticks == before and server.game.phase == Phase.MOVING)
		_settle()
		check(first >= 0 and first <= int(case[1]) + 1, "A stall %s: the shot is seen from tick %d" % [case[0], first])
		check(still == 0, "No ball stands still while the server's run (%d ticks did)" % still)
		check(most >= 1 and most <= 4, "At most %d ticks go by in one frame: nothing jumps" % most)
		check(_same_table(client.game, server.game) and client.corrections == 0, "and the table ends as the server's, with nothing corrected")
		check_eq(told[2].filter(func(row: Array) -> bool: return row[0] == &"pot").size(),
				told[1].filter(func(row: Array) -> bool: return row[0] == &"pot").size(), "Both heard the same balls drop")
		check_eq([ahead, went_back, different], [0, 0, 0], "Never ahead, never back, never another table")


## A client whose numbers come out a little differently from the server's (another platform), its snapshots a second
## late: all in one burst after a stall, or each on its own. The table takes the server's numbers and still never goes
## back.
func _test_difference_after_a_stall() -> void:
	for burst: bool in [true, false]:
		_start(3, 0, 0.0)
		var client := clients[2]
		var off := params.duplicate() as PoolParams
		off.slide_friction *= 1.001
		off.roll_friction *= 1.001
		client._work.params = off
		client._work.sim.params = off
		clients[1].shoot(_shot(1.0, 1.0))
		var waited := 0
		while server.game.phase != Phase.MOVING and waited < 60:
			_run(1)
			waited += 1
		_run(15)
		var jam := now + 60
		for step in 200:
			for link: LinkSim in [down[2], down_reliable[2]]:
				link.delay_ticks = (jam - now + 3 if now < jam else 3) if burst else 60
			_run(1)
		check(client._shot_compared > 20, "%s: snapshots were compared (%d)" % ["A burst" if burst else "One by one", client._shot_compared])
		check_eq([ahead, went_back], [0, 0], "never ahead and never back")
		_settle()
		_run(80)
		check(_same_table(client.game, server.game), "and the table ends as the server's")


## The last thing that happens in a shot is a ball dropping: the tick that judges the shot is the server's to show, but
## the drop is heard and seen all the same.
## `jam`: ticks the connection says nothing from just after the stroke.
func _test_pot_on_the_last_tick(jam: int) -> void:
	var last := 0
	var heard: Dictionary[int, int] = {1: 0, 2: 0}
	var drops := 0
	for power: float in [0.12, 0.14, 0.16, 0.18, 0.2, 0.22, 0.24, 0.26]:
		_start(2, 0, 0.0)
		var game := server.game
		for ball in range(1, PoolSim.BALLS):
			if ball not in [1, 8, 9]:
				game.sim.remove(ball)
		var middle := game.table.width * 0.5
		for row: Array in [[8, Vector2(40.0, 40.0)], [9, Vector2(420.0, 40.0)], [1, Vector2(middle, 180.0)], [PoolSim.CUE, Vector2(middle, 140.0)]]:
			check(game.sim.place(row[0], row[1]), "Ball %d can be placed" % row[0])
		game.breaking = false
		game.in_hand = false
		game.groups = PackedInt32Array([PoolRules.Group.SOLIDS, PoolRules.Group.STRIPES])
		_run(PoolServerMatch.AIMING_EVERY + 4)
		clients[1].shoot(PoolShot.make(Vector2.DOWN, power, Vector2(0.0, -0.3)))
		var was := game.phase
		var struck := -1
		for step in 900:
			if struck < 0 and clients[1].game.phase == Phase.MOVING and clients[2].game.phase == Phase.MOVING:
				struck = now
			for link: LinkSim in [down[1], down_reliable[1], down[2], down_reliable[2]]:
				link.delay_ticks = struck + jam - now if struck >= 0 and now < struck + jam - 2 else 2
			_run(1)
			if was == Phase.MOVING and game.phase != Phase.MOVING:
				last += int(_drops_in(game.sim.hits) > 0)
			if game.phase == Phase.MOVING or was == Phase.MOVING:
				drops += _drops_in(game.sim.hits)
			was = game.phase
			for peer_id: int in heard:
				heard[peer_id] += _drops_in(clients[peer_id].game.sim.hits)
			if game.shot_no == 1 and game.phase == Phase.AIM and clients[1].game.phase == Phase.AIM and clients[2].game.phase == Phase.AIM and clients[1].game.shot_no == 1:
				break
	check(last > 0, "In %d of 8 soft shots the drop is the shot's last tick" % last)
	check(drops > 0 and heard[1] == drops and heard[2] == drops, "Both clients show every drop once, the connection still for %d ticks (%d; %s)" % [jam, drops, heard])


func _drops_in(hits: PackedInt32Array) -> int:
	var found := 0
	for at in range(0, hits.size(), PoolSim.HIT_SIZE):
		found += int(hits[at] == PoolSim.HIT_POCKET)
	return found


## A shot lost on a jammed way up: the clock ends the turn, and the player's next turn takes a shot again.
func _test_shot_after_a_lost_one() -> void:
	var quick := params.duplicate() as PoolParams
	quick.shot_clock_ticks = 100
	_start(2, 0, 0.0, quick)
	var client := clients[1]
	up[1].delay_ticks = 5000
	check(client.shoot(_shot(0.0, 0.5)) and not client.shoot(_shot(0.0, 0.5)), "A shot is sent once")
	var waited := 0
	while not clients[2].game.can_shoot(1) and waited < 300:
		_run(1)
		waited += 1
	check(server.game.shot_no == 0 and server.game.turn == 1, "It never came: the clock gave the turn away")
	clients[2].place(server.game.sim.free_spot(PoolSim.CUE, Vector2(100.0, 116.0)))
	check(clients[2].shoot(_shot(180.0, 0.1)), "The other plays")
	waited = 0
	while not (client.game.shot_no == 1 and client.game.can_shoot(0)) and waited < 900:
		_run(1)
		waited += 1
	up[1].delay_ticks = 2
	check(client.shoot(_shot(0.0, 0.5)), "Back at the table the player can shoot")
	_run(12)
	check(server.game.shot_no == 2 and server.game.last_shooter == 0, "and the server plays it")


## Over a 150 ms link the clients run ahead of the snapshots and check each against their own tick: on one machine
## nothing needs correcting. One snapshot with a ball moved does.
func _test_corrections() -> void:
	_start(9, 1, 0.1)
	check_eq(clients[1].answer_ticks(), 0, "Before the first command nobody knows how long an answer takes")
	clients[1].shoot(_shot(1.0, 1.0))
	_settle()
	for peer_id: int in [1, 2]:
		var rows: Array = measured[peer_id]
		check(rows.size() == 1 and rows[0][0] == 1 and rows[0][2] > 10, "Peer %d measured the shot against its own ticks (%s)" % [peer_id, rows])
		check(rows.size() == 1 and rows[0][1] == 0 and clients[peer_id].corrections == 0, "and no snapshot corrected it")
	check(clients[1].answer_ticks() >= 16 and clients[1].answer_ticks() <= 30, "The shot's answer was timed (%d ticks there and back)" % clients[1].answer_ticks())
	var seat := server.game.turn
	if server.game.in_hand:
		clients[seat + 1].place(server.game.sim.free_spot(PoolSim.CUE, Vector2(120.0, 116.0)))
	clients[seat + 1].shoot(_shot(10.0 if seat == 0 else 170.0, 1.0))
	var waited := 0
	while server.game.phase != Phase.MOVING and waited < 120:
		_run(1)
		waited += 1
	nudge_from = server.game.ticks + 6
	_settle()
	var last: Array = measured[2].back()
	check(nudge_from < 0 and last[0] == 2 and last[1] >= 1 and last[3] >= NUDGE_PX - 0.01,
			"A snapshot with a ball moved %.0f px is a correction (%s)" % [NUDGE_PX, last])
	check(clients[2].corrections == last[1] and clients[1].corrections == 0, "counted on that client only")
	check(_same_table(clients[2].game, server.game), "which follows the server again")


## Two computer players through a 100 ms link with loss: every shot is the server's, and both end on its result.
func _test_whole_game() -> void:
	_start(6, 1, 0.1)
	var level := load("res://data/minigames/pool/ai_normal.tres") as PoolAIParams
	var bots: Dictionary[int, PoolAI] = {1: PoolAI.new(level, 31), 2: PoolAI.new(level, 32)}
	## peer → the shot number it is thinking about or has played (-1: none), and whether the cue ball was put down.
	var thinking: Dictionary[int, int] = {1: -1, 2: -1}
	var acted: Dictionary[int, int] = {1: -1, 2: -1}
	var hands := func() -> void:
		for peer_id: int in [1, 2]:
			var client := clients[peer_id]
			var game := client.game
			if game.phase != Phase.AIM or game.turn != client.my_seat or client.pending_count() > 0:
				continue
			var key := game.shot_no * 8 + game.timeouts[0] + game.timeouts[1] * 3
			if acted[peer_id] == key:
				continue
			var bot := bots[peer_id]
			if thinking[peer_id] != key:
				bot.begin(game)
				thinking[peer_id] = key
			# One piece of work a tick, not so many microseconds: the same game on every machine.
			if not bot.think(0):
				continue
			if bot.moves_cue:
				client.place(bot.place)
			client.shoot(bot.shot)
			acted[peer_id] = key
	var ticks := 0
	while results.is_empty() and ticks < 120000:
		_run(1, hands)
		ticks += 1
	check_eq(results.size(), 1, "Two computer players finish a game over the link (%d ticks, %d shots)" % [ticks, server.game.shot_no])
	if results.is_empty():
		return
	var result: Dictionary = results[0][0]
	check(result.winner in [0, 1] and result.ending != PoolRules.Ending.NONE and server.game.shot_no >= 6, "The server names the winner and how the game ended")
	check(result.stats[0].shots + result.stats[1].shots == server.game.shot_no, "Every shot played is one a client asked for, once")
	_run(40)
	for peer_id: int in [1, 2]:
		check(clients[peer_id].game.winner == result.winner and _same_table(clients[peer_id].game, server.game), "Peer %d ends on the server's table and winner" % peer_id)
		check_eq(told[peer_id].filter(func(row: Array) -> bool: return row[0] == &"win").size(), 1, "and is told the end once")
		check_eq(told[peer_id].filter(func(row: Array) -> bool: return row[0] == &"shot").size(), server.game.shot_no, "having heard every stroke once")
	check_eq([ahead, went_back, different], [0, 0, 0], "Through the whole game no client was ahead, went back or showed another table than the server's of that tick")
