extends SceneTreeTest
## godot --headless --path game --script res://tests/versus_netcode_test.gd
## G9, PD-055; side view G8R (PD-059, 1v1 only): the online match without sockets: MatchClient ↔ LinkSim ↔
## ServerMatch. The lobby (seats, teams, ready, the host starts, a computer player fills up and makes it unrated; the
## same 60-second clock as offline). With 100 and 200 ms of delay, jitter and 10 % of the unreliable messages lost:
## the player's own athlete is predicted close to where the server puts it and lands exactly on it once it stops, no
## Intent is applied twice or out of order, almost none is lost, the other athlete and the ball are shown where the
## server had them 100 ms before; the player's own jump and shot meter answer at once (a release the meter shows as green
## is green on the server), and the other athlete's height moves smoothly. Events are passed on once, in order, when the
## screen reaches their tick, and the last snapshot shows how it ended. After a stall the queue of Intents drains. A steal judged by what the player saw
## connects with about 150 ms of view lag and misses with more, and misses without compensation. Too many Intents at
## once are cut down. Dropping out: the computer plays the seat, the account gets it back within 30 seconds, after
## that (or on Rời trận) the player has left and a 1v1 is forfeited. People who watch get snapshots and send nothing.

const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")

var server: ServerMatch
var clients: Dictionary[int, MatchClient] = {}
var up: Dictionary[int, LinkSim] = {}
var down: Dictionary[int, LinkSim] = {}
var down_reliable: Dictionary[int, LinkSim] = {}
var now: int = 0
var results: Array = []
var lobby_states: Dictionary[int, Dictionary] = {}
var started: Dictionary[int, Dictionary] = {}
## peer → [tick, kind, a, b] rows the client passed on.
var client_events: Dictionary[int, Array] = {}
var delay: int = 6
var jitter: int = 1
var loss: float = 0.1


func run_tests() -> void:
	_test_lobby()
	# One-way delay in 60 Hz ticks for each target round-trip latency.
	for rtt: int in [30, 80, 150, 250]:
		_test_prediction(roundi(rtt * 0.03), "%d ms RTT" % rtt)
	for case: Array in [[6, "100 ms"], [12, "200 ms"]]:
		_test_prediction(case[0], case[1])
	_test_steal_over_the_link()
	_test_simulated_lag()
	_test_input_queue()
	_test_drop_and_return()
	_test_both_drop()
	_test_spectator()
	_test_own_moves_at_once()
	_test_events_on_time()
	_test_last_snapshot()
	_test_delay()
	_test_stall_and_burst()
	_test_stalled_shot()


func _new_match(mode: StringName, link_delay: int = 6, link_jitter: int = 1, link_loss: float = 0.1) -> void:
	delay = link_delay
	jitter = link_jitter
	loss = link_loss
	clients.clear()
	up.clear()
	down.clear()
	down_reliable.clear()
	lobby_states.clear()
	started.clear()
	client_events.clear()
	now = 0
	server = ServerMatch.new(PARAMS, mode, "UIT", "loc_basketball_court_1", _from_server)
	server.rng_seed = 7
	results = record(server.ended)


func _link(peer_id: int) -> void:
	if not up.has(peer_id):
		up[peer_id] = LinkSim.new(delay, jitter, loss, false, peer_id * 3 + 1)
		down[peer_id] = LinkSim.new(delay, jitter, loss, false, peer_id * 3 + 2)
		down_reliable[peer_id] = LinkSim.new(delay, jitter, 0.0, true, peer_id * 3 + 3)


func _from_server(peer_id: int, kind: StringName, payload: Array) -> void:
	_link(peer_id)
	(down[peer_id] if kind == &"snapshot" else down_reliable[peer_id]).send(now, [kind, payload])


func _to_client(peer_id: int, message: Array) -> void:
	var payload: Array = message[1]
	match message[0]:
		&"lobby":
			lobby_states[peer_id] = payload[0]
		&"started":
			var info: Dictionary = payload[0]
			started[peer_id] = info
			var client := MatchClient.new(server.params, int(info.team_size), int(info.seat), int(info.tick), payload[1])
			client.send_input = func(first_seq: int, view_tick: int, packed: PackedInt32Array) -> void:
				up[peer_id].send(now, [first_seq, view_tick, packed])
			client_events[peer_id] = record(client.event)
			clients[peer_id] = client
		&"snapshot":
			if clients.has(peer_id):
				clients[peer_id].on_snapshot(payload[0], payload[1], payload[2])
		&"event":
			if clients.has(peer_id):
				clients[peer_id].on_event(payload[0], payload[1], payload[2], payload[3])


## Runs `ticks` of the whole system; `script` gives each person's Intent (peer → Intent, or nothing to stand).
func _run(ticks: int, script: Callable = Callable()) -> void:
	for step in ticks:
		now += 1
		for peer_id: int in clients:
			var intent: Variant = script.call(peer_id) if script.is_valid() else null
			clients[peer_id].advance((intent as Intent) if intent != null else (Intent.new() if clients[peer_id].my_seat >= 0 else null))
		for peer_id: int in up:
			for message: Array in up[peer_id].deliver(now):
				server.input(peer_id, message[0], message[1], message[2])
		server.tick()
		for peer_id: int in down:
			for message: Array in down_reliable[peer_id].deliver(now):
				_to_client(peer_id, message)
			for message: Array in down[peer_id].deliver(now):
				_to_client(peer_id, message)


## Two people in a started 1v1 (peer 1 on seat 0, peer 2 on seat 1), the ball live with team `possession`.
func _start_1v1(possession: int, link_delay: int = 6, link_jitter: int = 1, link_loss: float = 0.1) -> void:
	_new_match(&"friend_1v1", link_delay, link_jitter, link_loss)
	server.join(1, 101, "An")
	server.join(2, 102, "Bình")
	server.set_ready(1, true)
	server.set_ready(2, true)
	server.start(1)
	server.sim.rules.possession = possession
	server.sim._setup_inbound(-1)
	_run(PARAMS.inbound_ticks + 40)


func _test_lobby() -> void:
	_new_match(&"online_2v2")
	check(server.team_size == 1 and server.slots.size() == 2, "Every lobby is 1v1 now, whatever the mode says")
	_new_match(&"friend_1v1")
	check(server.team_size == 1 and server.slots.size() == 2 and server.phase == ServerMatch.Phase.LOBBY, "A 1v1 lobby has two seats")
	check(server.join(1, 101, "An") and server.seat_of(1) == 0 and server.host() == 1, "The first person takes Đỏ and hosts")
	check(not server.join(1, 101, "An") and not server.join(9, 101, "An"), "Nobody sits twice, by connection or by account")
	server.choose_team(1, 1)
	check_eq(server.seat_of(1), 1, "A person may move to the other team")
	server.choose_team(1, 0)
	check(server.join(2, 102, "Bình") and server.seat_of(2) == 1, "The second takes the free seat")
	server.choose_team(2, 0)
	check_eq(server.seat_of(2), 1, "A full team takes nobody else")
	check(not server.join(3, 103, "Chi"), "A 1v1 lobby is full with two")
	check(not server.can_start() and not server.start(1), "The match waits until everyone is ready")
	for peer_id: int in [1, 2]:
		server.set_ready(peer_id, true)
	check(server.can_start() and not server.start(2), "Only the host starts")
	_run(delay + 3)
	var state: Dictionary = lobby_states.get(2, {})
	check(state.get("can_start", false) and int(state.host) == 1 and (state.seats as Array).size() == 2 and state.rated, "Everyone gets the lobby's state")
	server.peer_left(2)
	check(server.seat_of(2) == -1 and server.can_start(), "Someone who leaves the lobby frees the seat")
	_run(delay + 3)
	state = lobby_states.get(1, {})
	check(state.seats[1].npc and state.seats[0].name == "An" and state.seats[0].ready and not state.rated, "with the free seat shown as a computer player, so the match is not rated")
	check(not state.confirm_npc and not server.start(1) and server.phase == ServerMatch.Phase.LOBBY, "The host starts after someone left: the server asks first")
	_run(delay + 3)
	check(lobby_states[1].confirm_npc, "in the lobby's state")
	server.set_ready(1, false)
	_run(delay + 3)
	check(not lobby_states[1].confirm_npc and not server.start(1), "Chờ bạn: the question is gone and nothing starts")
	server.set_ready(1, true)
	check(not server.start(1), "Ready again it is asked again")
	check(server.join(2, 102, "Bình") and not server.lobby_state().confirm_npc, "Someone comes: nothing to ask")
	server.set_ready(2, true)
	server.peer_left(2)
	check(not server.start(1), "and leaves again: asked again")
	check(server.start(1) and server.phase == ServerMatch.Phase.PLAYING and not server.rated, "Starting a second time says yes; a computer player fills up; unrated")
	check_eq(server.sim.rules.ticks_left, PARAMS.match_seconds * 60, "An online match has the same 60-second clock as offline")
	check(not server.join(4, 104, "Dũng"), "Nobody joins a running match")
	_run(delay + 3)
	check(started.has(1) and int(started[1].seat) == 0 and int(started[1].team_size) == 1 and not started[1].resumed, "The person is told its seat")
	check_eq(Array(started[1].names), ["An", "Minh Anh"], "and everyone's names")

	_new_match(&"friend_1v1")
	server.join(1, 101, "An")
	server.join(2, 102, "Bình")
	check(not server.join(3, 103, "Chi"), "A 1v1 lobby is full with two")
	server.set_ready(1, true)
	server.set_ready(2, true)
	check(server.start(1) and server.rated, "Two people and no computer player: the match is rated")


func _test_prediction(link_delay: int, label: String) -> void:
	_start_1v1(1, link_delay)
	var me := clients[1]
	var truth := server.sim.athletes[0]
	check(me.my_seat == 0 and clients[2].my_seat == 1, "%s: both clients know their seats" % label)
	# Room to run towards each other on the one line of the side view.
	truth.pos = Vector2(60, 0)
	server.sim.athletes[1].pos = Vector2(600, 0)
	_run(link_delay * 2 + 12)
	var start_x := truth.pos.x
	var worst := 0.0
	var seqs: Array[int] = []
	var other_error := 0.0
	var ball_error := 0.0
	var history: Dictionary[int, Array] = {}
	var moving := func(peer_id: int) -> Intent:
		return Intent.make(Vector2.RIGHT if peer_id == 1 else Vector2.LEFT)
	for step in 100:
		_run(1, moving)
		worst = maxf(worst, me.sim.athletes[0].pos.distance_to(truth.pos))
		seqs.append(truth.last_seq)
		history[server.sim.tick] = [server.sim.athletes[1].pos, server.sim.ball_world()]
		var shown: Array = history.get(me.render_tick(), [])
		if step > 60 and not shown.is_empty():
			other_error = maxf(other_error, me.sim.athletes[1].pos.distance_to(shown[0]))
			ball_error = maxf(ball_error, me.ball_point().distance_to(shown[1]))
	var ahead := (link_delay * 2 + jitter * 2 + ServerMatch.QUEUE_LIMIT) * PARAMS.run_speed / 60.0
	check(worst <= ahead + 2.0, "%s: while running, the predicted athlete is at most the link's lead ahead of the server (%.1f of %.1f px)" % [label, worst, ahead])
	var in_order := true
	for index in range(1, seqs.size()):
		in_order = in_order and seqs[index] >= seqs[index - 1]
	check(in_order and seqs.back() > 100, "%s: the server applies the Intents in order" % label)
	check(up[1].lost > 5, "%s: (the link did lose messages: %d of %d)" % [label, up[1].lost, up[1].sent])
	# Between snapshots the view may hold a snapshot for up to two ticks: two ticks of the holder's dribble.
	var two_ticks := 2.0 * PARAMS.dribble_speed / 60.0 + 0.25
	check(other_error <= two_ticks, "%s: the other athlete is shown where the server had it 100 ms before (%.1f of %.1f px off at most)" % [label, other_error, two_ticks])
	check(ball_error <= 6.0, "%s: the ball follows the server (%.1f px off at most)" % [label, ball_error])
	_run(90)
	check(me.sim.athletes[0].pos.distance_to(truth.pos) < 0.5, "%s: once the player stops, the prediction lands on the server's place" % label)
	# What is still unanswered is one round trip of Intents: there and back, plus the gap between snapshots.
	var round_trip := link_delay * 2 + jitter * 2 + ServerMatch.SNAPSHOT_EVERY + 4
	check(me.pending_count() <= round_trip, "%s: only one round trip of Intents is waiting for the server's answer (%d of %d)" % [label, me.pending_count(), round_trip])
	var expected := 100.0 * PARAMS.run_speed / 60.0
	var moved := truth.pos.x - start_x
	check(moved >= expected * 0.95 and moved <= expected + 0.5, "%s: every Intent counted once: the server moved the athlete %.1f of %.1f px" % [label, moved, expected])

	# Both jump: the player's own jump is predicted and lands where the server's does, the other's height moves smoothly.
	var heights: Dictionary[int, float] = {}
	var own_top := 0.0
	var other_z_error := 0.0
	for step in 90:
		var jump := Intent.make(Vector2.ZERO, Intent.JUMP if step < 2 else 0)
		_run(1, func(_peer_id: int) -> Intent: return jump)
		heights[server.sim.tick] = server.sim.athletes[1].z
		own_top = maxf(own_top, me.sim.athletes[0].z)
		var other_z: float = heights.get(me.render_tick(), -1.0)
		if other_z >= 0.0:
			other_z_error = maxf(other_z_error, absf(me.sim.athletes[1].z - other_z))
	var apex := PARAMS.jump_velocity * PARAMS.jump_velocity / (2.0 * PARAMS.jump_gravity)
	check(own_top > apex * 0.8 and own_top <= apex + 0.5, "%s: the player's jump shows at the server's height, not predicted twice (top %.1f of %.1f)" % [label, own_top, apex])
	var two_ticks_up := 2.0 * PARAMS.jump_velocity / 60.0 + 0.25
	check(other_z_error <= two_ticks_up, "%s: the other athlete's jump is shown 100 ms late and smooth (%.1f of %.1f px off at most)" % [label, other_z_error, two_ticks_up])
	_run(30)
	check(me.sim.athletes[0].z == 0.0 and me.sim.athletes[0].pos.distance_to(truth.pos) < 0.5, "%s: landed, the player's athlete is where the server put it" % label)

	server.sim._score(0, 2, 0)
	_run(link_delay + MatchClient.INTERP_TICKS + ServerMatch.SNAPSHOT_EVERY + 6)
	var got: Array = client_events[2]
	check(got.any(func(entry: Array) -> bool: return entry[1] == &"score" and entry[2] == 0 and entry[3] == 2), "%s: events reach the clients" % label)
	check_eq(clients[2].sim.rules.score[0], 2, "%s: and the score is in the snapshots" % label)


## The holder (peer 2) stands next to the stealer (peer 1) and runs away; the stealer lunges the moment its screen
## shows the holder moving. Returns 0 when the lunge connected (G8T: the holder is stunned and the ball pops loose),
## 1 when the holder got away with it.
func _steal_with(link_delay: int, lag_comp: int) -> int:
	_start_1v1(1, link_delay, 0, 0.0)
	server.params.lag_comp_ticks = lag_comp
	var holder := server.sim.athletes[1]
	var thief := server.sim.athletes[0]
	var start := 320.0 - PARAMS.athlete_radius * 2.0
	thief.pos = Vector2(320, 0)
	thief.facing = Vector2.LEFT
	holder.pos = Vector2(start, 0)
	server.sim._give(holder)
	_run(40)
	var pressed := [false]
	var script := func(peer_id: int) -> Intent:
		if peer_id == 2:
			return Intent.make(Vector2.LEFT)
		var shown := clients[1].sim.athletes[1].pos.x
		if shown < start - 1.0 and not pressed[0]:
			pressed[0] = true
		return Intent.make(Vector2.ZERO, Intent.STEAL if pressed[0] else 0)
	var seen := record(server.sim.event)
	_run(60, script)
	return 0 if seen.any(func(entry: Array) -> bool: return entry[1] == &"steal" and entry[2] == 0) else 1


func _test_steal_over_the_link() -> void:
	check_eq(_steal_with(1, PARAMS.lag_comp_ticks), 0, "With about 150 ms of view lag, the steal the player saw connect does connect")
	check_eq(_steal_with(1, 1), 1, "Without compensation the same steal misses")
	check_eq(_steal_with(5, PARAMS.lag_comp_ticks), 1, "With about 270 ms of view lag it misses: compensation stops at 150 ms")


## The playtest option: a client that holds its messages back behaves like one on a slower link.
func _test_simulated_lag() -> void:
	check_eq(VersusWiring.simulated_lag_ticks(PackedStringArray(["--net-lag-ms", "200"])), 6, "--net-lag-ms 200 is 100 ms each way: 6 ticks")
	check_eq(VersusWiring.simulated_lag_ticks(PackedStringArray(["--server", "ws://x"])), 0, "Without the option there is no delay")
	check_eq(VersusWiring.simulated_lag_ticks(PackedStringArray(["--net-lag-ms", "99999"])), 30, "The delay is capped")
	_start_1v1(1, 1, 0, 0.0)
	server.sim.athletes[1].pos = Vector2(40, 0)  # out of the way on the one line
	clients[1].lag_ticks = 6
	var truth := server.sim.athletes[0]
	var start := truth.pos.x
	var worst := 0.0
	for step in 120:
		_run(1, func(peer_id: int) -> Intent: return Intent.make(Vector2.RIGHT) if peer_id == 1 else null)
		worst = maxf(worst, clients[1].sim.athletes[0].pos.distance_to(truth.pos))
	# The prediction leads the server by what is still on its way up: at least the six held-back ticks of running.
	check(worst >= 6.0 * PARAMS.run_speed / 60.0 - 0.5, "With the delay the client runs ahead of the server by the held-back ticks (%.1f px)" % worst)
	_run(60)
	check(clients[1].sim.athletes[0].pos.distance_to(truth.pos) < 0.5 and truth.pos.x - start > 250.0, "and still lands on the server's place: nothing is lost")


func _test_input_queue() -> void:
	_start_1v1(0, 1, 0, 0.0)
	var packed := PackedInt32Array()
	for index in 8:
		packed.append(Intent.make(Vector2.RIGHT).encode())
	var entry: Dictionary = server.seats[0]
	var base := int(entry.queued_seq)
	server.input(1, base + 1, -1, packed)
	check_eq((entry.queue as Array).size(), ServerMatch.QUEUE_LIMIT, "A burst of Intents is cut down to the newest few")
	check_eq(int((entry.queue as Array).back().seq), base + 8, "keeping the newest")
	server.input(1, base + 1, -1, packed)
	check_eq((entry.queue as Array).size(), ServerMatch.QUEUE_LIMIT, "Intents the server has already are skipped")
	server.input(1, base + 9, -1, PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0]))
	check_eq(int(entry.queued_seq), base + 8, "A message with too many Intents is ignored")
	server.input(7, 1, -1, packed)
	var before := server.sim.athletes[0].pos
	(entry.queue as Array).clear()
	entry.last = Intent.make(Vector2.RIGHT)
	for tick in ServerMatch.HOLD_TICKS + 20:
		server.tick()
	var held := server.sim.athletes[0].pos.x - before.x
	check(held > 0.0 and held <= (ServerMatch.HOLD_TICKS + 1) * PARAMS.run_speed / 60.0 + 0.5, "With no new Intent the last one is repeated a moment, then the athlete stands (%.1f px)" % held)


func _test_drop_and_return() -> void:
	_start_1v1(0, 1, 0, 0.0)
	var seat_two := server.sim.athletes[1]
	var at := seat_two.pos
	server.input(2, int(server.seats[1].queued_seq) + 1, -1, PackedInt32Array([0, 0, 0, 0, 0, 0]))
	server.peer_left(2)
	check(server.seat_of(2) == -1 and server.seat_of_account(102) == 1 and not server.is_empty(), "A person who drops out keeps the seat by account")
	_run(120)
	check(seat_two.pos.distance_to(at) > 5.0, "and the computer plays it meanwhile")
	check(not server.rejoin(5, 999) and not server.rejoin(1, 101), "A stranger gets no seat; a seat that is taken is not given again")
	check(server.rejoin(3, 102) and server.seat_of(3) == 1, "The account gets its seat back on a new connection")
	_run(6)
	check(started.has(3) and started[3].resumed and int(started[3].seat) == 1 and clients.has(3), "and is told to resume in its seat")
	var x := seat_two.pos.x
	_run(40, func(peer_id: int) -> Intent: return Intent.make(Vector2.RIGHT) if peer_id == 3 else null)
	check(seat_two.pos.x > x + 40.0, "Its keys drive the athlete again")
	check(clients[3].delay_ms() > 0 and clients[3]._acked <= clients[3]._seq, "and nothing of the old connection is taken for an answer to them")
	check(results.is_empty(), "The match went on all along")

	server.peer_left(3)
	for tick in ServerMatch.REJOIN_TICKS - 5:
		server.tick()
	check(results.is_empty() and not bool(server.seats[1].left), "Until 30 seconds have passed the seat waits")
	for tick in 10:
		server.tick()
	check(results.size() == 1 and server.phase == ServerMatch.Phase.ENDED, "After 30 seconds the player has left and the 1v1 ends")
	var result: Dictionary = results[0][0]
	check(int(result.winner) == 0 and result.rated and (result.players as Array).size() == 2, "The other player wins a rated match")
	check(result.players[1].left and int(result.players[1].account_id) == 102 and not result.players[0].left, "The result names who left")
	check(not server.rejoin(4, 102), "Nobody comes back to a finished match")

	_start_1v1(0, 1, 0, 0.0)
	server.leave(1)
	check(results.size() == 1 and int(results[0][0].winner) == 1 and results[0][0].players[0].left, "Rời trận in a 1v1 is a loss at once")
	check_eq((results[0][0].players as Array).filter(func(row: Dictionary) -> bool: return row.left).size(), 1, "and the result says who left")


## Both people of a 1v1 drop out (P0 06): no seat loses for being first.
func _test_both_drop() -> void:
	var late := ServerMatch.REJOIN_TICKS + 5
	for first: int in [1, 2]:
		# Neither comes back: cancelled, whoever dropped first.
		_start_1v1(0, 1, 0, 0.0)
		server.peer_left(first)
		_tick_server(100)
		server.peer_left(3 - first)
		_tick_server(late - 100)
		check(results.is_empty() and not server.seats.any(func(entry: Dictionary) -> bool: return entry.left), "Peer %d's time is over while the other is away too: nobody has lost yet" % first)
		_tick_server(110)
		check(results.size() == 1 and results[0][0].cancelled and server.phase == ServerMatch.Phase.ENDED, "Neither came back: the match is cancelled")
		check(not (results[0][0].players as Array).any(func(row: Dictionary) -> bool: return row.left), "and nobody is marked as having left")
		# One comes back: it wins once the other's time is over.
		for back: int in [1, 2]:
			_start_1v1(0, 1, 0, 0.0)
			server.peer_left(first)
			_tick_server(100)
			server.peer_left(3 - first)
			_tick_server(late - 100)
			check(server.rejoin(10 + back, 100 + back), "Peer %d dropped first, account %d comes back" % [first, 100 + back])
			_tick_server(110)
			check(results.size() == 1 and not results[0][0].cancelled and int(results[0][0].winner) == back - 1, "and wins: the other did not")
	# The clock runs out with nobody there.
	_start_1v1(0, 1, 0, 0.0)
	server.peer_left(1)
	server.peer_left(2)
	server.sim.rules.score[0] = 9
	server.sim.rules.ticks_left = 0
	server.sim._score(0, 2, 0)
	_tick_server(2)
	check(results.size() == 1 and results[0][0].cancelled, "A match that ends with nobody there is cancelled")
	# One away while the other plays to the end: a normal result.
	_start_1v1(0, 1, 0, 0.0)
	server.peer_left(1)
	server.sim.rules.score[1] = 9
	server.sim.rules.ticks_left = 0
	server.sim._score(1, 2, 1)
	_tick_server(2)
	check(results.size() == 1 and not results[0][0].cancelled and int(results[0][0].winner) == 1, "With one of them there it counts")
	# Rời trận with the other away is still a loss.
	_start_1v1(0, 1, 0, 0.0)
	server.peer_left(2)
	server.leave(1)
	check(results.size() == 1 and int(results[0][0].winner) == 1 and not results[0][0].cancelled, "Rời trận while the other is away is still a loss")
	# A person against the computer has nobody to wait for.
	_new_match(&"friend_1v1", 1, 0, 0.0)
	server.join(1, 101, "An")
	server.set_ready(1, true)
	server.start(1)
	server.peer_left(1)
	_tick_server(late)
	check(results.size() == 1 and not results[0][0].cancelled and results[0][0].players[0].left, "Against the computer the person has left after 30 seconds, as before")


func _tick_server(ticks: int) -> void:
	for tick in ticks:
		server.tick()


func _test_spectator() -> void:
	_start_1v1(0, 1, 0, 0.0)
	check(not server.spectate(1, true), "A player does not watch its own match")
	check(server.spectate(9, true) and server.spectators == [9], "Someone else may watch")
	_run(8)
	check(started.has(9) and int(started[9].seat) == -1 and clients.has(9), "The watcher is told there is no seat for it")
	var watcher := clients[9]
	server.sim.athletes[0].pos = Vector2(320, 0)  # G8T: the inbound is at the floor's end; give it room to run left
	_run(8)
	var before := server.sim.athletes[0].pos
	server.input(9, 1, -1, PackedInt32Array([Intent.make(Vector2.RIGHT).encode()]))
	_run(60, func(peer_id: int) -> Intent: return Intent.make(Vector2.LEFT) if peer_id == 1 else null)
	check(server.sim.athletes[0].pos.x < before.x - 50.0, "A watcher's input (right) moves nobody; the player's (left) does")
	check(watcher.sim.athletes[0].pos.x < before.x - 30.0 and up[9].sent == 0, "The watcher sees the match and sends nothing")
	server.spectate(9, false)
	check(server.spectators.is_empty(), "A watcher can stop watching")
	server.spectate(9, true)
	server.peer_left(9)
	check(server.spectators.is_empty(), "and is forgotten when it disconnects")


## The player's own jump, and the meter of its shot, answer on the tick of the key; a release the meter shows on the
## sweet tick is judged so, whatever the delay.
func _test_own_moves_at_once() -> void:
	for link_delay: int in [3, 6, 12]:
		_start_1v1(0, link_delay, 0, 0.0)
		server.sim.athletes[0].pos = Vector2(480, 0)
		server.sim.athletes[1].pos = Vector2(60, 0)
		_run(link_delay * 2 + 12)
		var me := clients[1].sim.athletes[0]
		_run(1, func(peer_id: int) -> Intent: return Intent.make(Vector2.ZERO, Intent.JUMP) if peer_id == 1 else null)
		_run(1)
		check(me.z > 0.0 and server.sim.athletes[0].z == 0.0, "%d ticks of delay: the player's jump starts before the server has the key" % link_delay)
		_run(120)
		check(me.z == 0.0 and me.action == AthleteState.Action.FREE, "and lands")
		var shots := record(server.sim.event)
		var held := [0]
		for tick in 60:
			var green := me.action == AthleteState.Action.JUMP_SHOT and me.action_tick >= PARAMS.sweet_tick - 1
			if held[0] == 0 and green:
				held[0] = 1
			_run(1, func(peer_id: int) -> Intent: return Intent.make(Vector2.ZERO, Intent.THROW if held[0] == 0 else 0) if peer_id == 1 else null)
			if tick == 1:
				check(me.action == AthleteState.Action.JUMP_SHOT, "the shot's meter runs at once")
		var shot: Array = shots.filter(func(row: Array) -> bool: return row[1] == &"shot")
		check(shot.size() == 1 and shot[0][3] == 100, "and what it shows as perfect is perfect on the server (%s)" % [shot])
	# Nobody runs during an inbound, so nothing is predicted.
	_start_1v1(0, 12, 0, 0.0)
	server.sim._score(0, 2, 0)
	_run(40, func(_peer_id: int) -> Intent: return Intent.make(Vector2.LEFT))
	check_eq(clients[1].sim.athletes[0].pos.x, server.sim.athletes[0].pos.x, "During an inbound the player's athlete stands still on its screen too")


## Every event comes once, in order, and not before the screen shows its tick.
func _test_events_on_time() -> void:
	_start_1v1(0, 6, 2, 0.1)
	var sent := record(server.sim.event)
	var early := [0]
	clients[1].event.connect(func(tick: int, _kind: StringName, _a: int, _b: int) -> void:
		if tick > clients[1].render_tick():
			early[0] += 1)
	client_events[1].clear()
	sent.clear()
	_run(400, func(peer_id: int) -> Intent: return Intent.make(Vector2.RIGHT, Intent.THROW if (now / 25) % 2 == 0 else 0) if peer_id == 1 else null)
	_run(60)
	check(sent.size() > 5 and early[0] == 0, "No event is passed on before the screen reaches it (%d events)" % sent.size())
	check_eq(client_events[1], sent.slice(0, client_events[1].size()), "every one once and in order")
	check(client_events[1].size() >= sent.size() - 2, "and soon")


## The final score is on every screen when the match is over.
func _test_last_snapshot() -> void:
	_start_1v1(0, 3, 0, 0.0)
	server.spectate(9, true)
	_run(12)
	server.sim.rules.ticks_left = 0
	server.sim._score(0, 3, 0)
	_run(40)
	for peer_id: int in [1, 2, 9]:
		check(clients[peer_id].sim.rules.is_over() and clients[peer_id].sim.rules.score[0] == 3, "Peer %d sees the last basket and the end" % peer_id)
		check_eq(client_events[peer_id].filter(func(row: Array) -> bool: return row[1] == &"over").size(), 1, "and one end")
	_start_1v1(0, 3, 0, 0.0)
	server.leave(1)
	_run(20)
	check(clients[2].sim.rules.is_over() and clients[2].sim.rules.winner == 1, "also when the other left")


func _test_delay() -> void:
	for link_delay: int in [3, 12]:
		_start_1v1(0, link_delay, 0, 0.0)
		_run(120)
		var least := link_delay * 2 * 1000.0 / 60.0
		check(clients[1].delay_ms() >= least and clients[1].delay_ms() <= least + 120.0, "With %.0f ms there and back the chip measures %d ms" % [least, clients[1].delay_ms()])
	check(not clients[1].is_stalled(), "The connection is fine")
	_stall(MatchClient.STALL_TICKS + 20)
	check(clients[1].is_stalled(), "Half a second without a word is a stall")
	_run(30)
	check(not clients[1].is_stalled(), "that is over with the next snapshot")
	_run(30)
	server.sim.athletes[0].pos = Vector2(60, 0)
	server.sim.athletes[1].pos = Vector2(600, 0)
	_run(40)
	var from := clients[1].sim.athletes[0].pos.x
	_stall(70, Intent.make(Vector2.RIGHT))
	var limit := MatchClient.PREDICT_LIMIT * PARAMS.run_speed / 60.0 + 1.0
	check(clients[1].sim.athletes[0].pos.x - from <= limit, "Meanwhile the player's athlete runs no farther than half a second (%.0f of %.0f px)" % [clients[1].sim.athletes[0].pos.x - from, limit])


## The line stands still for `ticks` in both directions (what is sent comes later, all at once).
func _stall(ticks: int, intent: Intent = null) -> void:
	for step in ticks:
		now += 1
		for peer_id: int in clients:
			clients[peer_id].advance(Intent.make(intent.move, intent.buttons) if intent != null and peer_id == 1 else Intent.new())
		server.tick()


## A stall, then everything at once: no key is lost, and the delay it built up goes away again.
func _test_stall_and_burst() -> void:
	_start_1v1(0, 2, 0, 0.0)
	server.sim.athletes[0].pos = Vector2(200, 0)
	var entry: Dictionary = server.seats[0]
	_run(130)
	check((entry.queue as Array).size() <= 1 and int(entry.dropped) == 0, "A steady line leaves nothing waiting and drops nothing")
	var jumps := [0]
	var was := [0.0]
	_stall(4)
	_stall(2, Intent.make(Vector2.ZERO, Intent.JUMP))
	_stall(14)
	var deepest := 0
	for tick in 60:
		_run(1)
		deepest = maxi(deepest, (entry.queue as Array).size())
		if was[0] == 0.0 and server.sim.athletes[0].z > 0.0:
			jumps[0] += 1
		was[0] = server.sim.athletes[0].z
	check(deepest >= 3, "(the burst fills the queue: %d)" % deepest)
	check_eq(jumps[0], 1, "The jump pressed during the stall happens, once")
	_run(ServerMatch.DRAIN_TICKS * 6)
	check((entry.queue as Array).size() <= 1, "Some seconds later nothing waits any more (%d)" % (entry.queue as Array).size())
	_run(60)
	check(clients[1].sim.athletes[0].pos.distance_to(server.sim.athletes[0].pos) < 0.5, "and the two agree where the player stands")
	var queued := int(entry.queued_seq)
	server.input(1, queued + ServerMatch.SEQ_GAP + 50, -1, PackedInt32Array([0]))
	check_eq(int(entry.queued_seq), queued, "A message left over from another match is ignored")


## A connection that stalls in the middle of a shot lets nothing go; nor does a key held through it shoot afterwards.
func _test_stalled_shot() -> void:
	_start_1v1(0, 1, 0, 0.0)
	server.sim.athletes[0].pos = Vector2(400, 0)
	server.sim.athletes[1].pos = Vector2(60, 0)
	var shots := record(server.sim.event)
	var throwing := func(peer_id: int) -> Intent: return Intent.make(Vector2.ZERO, Intent.THROW) if peer_id == 1 else null
	_run(8, throwing)
	check_eq(server.sim.athletes[0].action, AthleteState.Action.JUMP_SHOT, "(a shot is on its way up)")
	for tick in 60:
		server.tick()
	check(server.sim.holder == 0 and server.sim.athletes[0].z == 0.0, "The connection stalls: the shooter comes down with the ball")
	_run(40, throwing)
	check(not shots.any(func(row: Array) -> bool: return row[1] == &"shot"), "The key still held shoots nothing")
	_run(4)
	_run(PARAMS.sweet_tick, throwing)
	_run(20)
	check_eq(shots.filter(func(row: Array) -> bool: return row[1] == &"shot").size(), 1, "A new press shoots, once")
