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
## the match is cancelled. A stalled link says so. Measuring (QA-03): a client compares the snapshots with the ticks it
## ran itself and finds nothing to correct, and a snapshot with a ball moved counts as a correction.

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
## Server tick → the server's snapshot at it.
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
	_test_stall()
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
		server.tick()
		if server.game != null:
			history[server.game.ticks] = server.game.snapshot()
		for peer_id: int in down:
			for message: Array in down_reliable[peer_id].deliver(now):
				_to_client(peer_id, message)
			for message: Array in down[peer_id].deliver(now):
				_to_client(peer_id, message)
		_watch()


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
		if client.pending_count() == 0 and history.has(shown):
			_scratch.restore(history[shown])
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
	check(told[2].has([&"away", 0, 0]), "The other player is told who is away")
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
	check(cancels.size() == 1 and results.is_empty() and server.phase == PoolServerMatch.Phase.ENDED, "With both away when the time is up the match is cancelled: nobody won")
	_start(3, 0, 0.0, quick)
	server.peer_left(1)
	server.peer_left(2)
	_run(60)
	check(server.rejoin(5, 102), "With both away one may still come back in time")
	_run(70)
	check(results.size() == 1 and results[0][0].winner == 1 and cancels.is_empty(), "and then wins when the other's time is up")


func _test_stall() -> void:
	_start(3, 0, 0.0)
	check(not clients[1].is_stalled(), "A live link is not stalled")
	for tick in PoolMatchClient.STALL_TICKS + 2:
		clients[1].advance()
	check(clients[1].is_stalled(), "No snapshot for %d ticks: the client says the link stalls" % PoolMatchClient.STALL_TICKS)
	_run(PoolServerMatch.AIMING_EVERY + 6)
	check(not clients[1].is_stalled(), "A snapshot ends the stall")


## Over a 150 ms link the clients run ahead of the snapshots and check each against their own tick: on one machine
## nothing needs correcting. One snapshot with a ball moved does.
func _test_corrections() -> void:
	_start(9, 1, 0.1)
	clients[1].shoot(_shot(1.0, 1.0))
	_settle()
	for peer_id: int in [1, 2]:
		var rows: Array = measured[peer_id]
		check(rows.size() == 1 and rows[0][0] == 1 and rows[0][2] > 10, "Peer %d measured the shot against its own ticks (%s)" % [peer_id, rows])
		check(rows.size() == 1 and rows[0][1] == 0 and clients[peer_id].corrections == 0, "and no snapshot corrected it")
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
