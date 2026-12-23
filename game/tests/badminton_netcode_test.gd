extends SceneTreeTest
## godot --headless --path game --script res://tests/badminton_netcode_test.gd
## Online badminton without sockets (PD-101): the core's snapshot and forfeit, then BadmintonMatchClient ↔ LinkSim ↔
## BadmintonServerMatch. A match restored from a snapshot steps bit for bit like the one it was taken from; a forfeit
## ends the match for the other seat. The lobby (two seats, ready, only the host starts, nobody joins a running match).
## Over a clean link the court a client shows at a tick is exactly the server's at that tick while the other player
## keeps its keys; with 100 and 200 ms of delay, jitter and 10 % of the unreliable messages lost the player's own
## moves answer at once, no mask is applied twice or out of order, and the client lands on the server once the keys
## rest. Two computer players drive a whole match through the link: the server decides every point, no client shows
## a point before the server has it, both end on the server's score and hear every point once. At 150 and 300 ms the
## shuttle and the other player do not jump when a late snapshot corrects them, and the chip's delay is the link's
## (NET-05). Leaving forfeits at once and the one who stays is told. A dropped connection holds the seat (NET-04): the
## match stands still with its score, the one who stays sees the wait count down, the account's next connection gets
## the seat and the court back and play goes on after a short count; a hold that runs out is a forfeit, dropping out again
## and again uses up the match's allowance, and with both away the match is cancelled. With one player on a slower link
## the faster one's messages wait, so both hear of a stroke about as late. Too many masks at once are cut down; a stalled
## link says so.

const PARAMS: BadmintonParams = preload("res://data/minigames/badminton/match.tres")
const Keys = BadmintonPlayer.Action
const Phase = BadmintonMatch.Phase
## NET-05: the most a frame's drawing may stray from the flight, apart from a fading offset (px).
const SMOOTH_STEP := 8.0

var server: BadmintonServerMatch
var clients: Dictionary[int, BadmintonMatchClient] = {}
var up: Dictionary[int, LinkSim] = {}
var down: Dictionary[int, LinkSim] = {}
var down_reliable: Dictionary[int, LinkSim] = {}
var now: int = 0
var results: Array = []
var lobby_states: Dictionary[int, Dictionary] = {}
var started: Dictionary[int, Dictionary] = {}
## peer → [kind, seat] rows its client told the screen.
var told: Dictionary[int, Array] = {}
var delay: int = 6
var jitter: int = 1
var loss: float = 0.1
## Called after every tick of the whole system.
var watch: Callable


func run_tests() -> void:
	_test_snapshot()
	_test_forfeit()
	_test_lobby()
	_test_exact_on_a_clean_link()
	# One-way delay in 60 Hz ticks for each target round-trip latency.
	for rtt: int in [30, 80, 150, 250]:
		_test_prediction(roundi(rtt * 0.03), "%d ms RTT" % rtt)
	for case: Array in [[6, "100 ms"], [12, "200 ms"]]:
		_test_prediction(case[0], case[1])
	_test_whole_match()
	for there_and_back: int in [9, 18]:
		_test_smooth_strokes(there_and_back)
	_test_leaving_forfeits()
	_test_held_seat()
	_test_return()
	_test_late_keys()
	_test_fair_delays()
	_test_input_queue()
	_test_stall()


# --- the core ---

func _masks(rng: RandomNumberGenerator) -> int:
	# Keys that stay down for a while, so runs, jumps, swings and slides all happen.
	return rng.randi_range(0, 31) if rng.randf() < 0.15 else -1


func _test_snapshot() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var first := BadmintonMatch.new(PARAMS, 1, true)
	var keys := [0, 0]
	for tick in 700:
		for seat in 2:
			var next := _masks(rng)
			keys[seat] = next if next >= 0 else keys[seat]
		first.step(keys[0], keys[1])
	check(first.score[0] + first.score[1] > 0 and first.phase != Phase.FINISHED, "The scripted keys played some points")
	var bytes := first.snapshot()
	var second := BadmintonMatch.new(PARAMS)
	second.restore(bytes)
	check(second.snapshot() == bytes, "A restored match gives the same snapshot")
	check(second.players[0].stamina == first.players[0].stamina and second.shuttle == first.shuttle
			and second.players[1].move == first.players[1].move and second.stats[0] == first.stats[0], "with the same stamina, shuttle, pose and counts")
	var same := true
	var steps := 0
	while steps < 2400 and first.phase != Phase.FINISHED:
		for seat in 2:
			var next := _masks(rng)
			keys[seat] = next if next >= 0 else keys[seat]
		first.step(keys[0], keys[1])
		second.step(keys[0], keys[1])
		same = same and first.snapshot() == second.snapshot()
		steps += 1
	check(same and steps >= 300, "and steps bit for bit like the original (%d ticks, %d-%d)" % [steps, first.score[0], first.score[1]])


func _test_forfeit() -> void:
	var sim := BadmintonMatch.new(PARAMS)
	var seen := record(sim.event)
	for tick in 30:
		sim.step(0, 0)
	sim.forfeit(1)
	check(sim.phase == Phase.FINISHED and sim.winner == 0, "A forfeit ends the match for the other seat")
	check_eq(seen.slice(-2), [[&"forfeit", 1], [&"match", 0]], "and tells who gave up and who won")
	var ticks_then := sim.ticks
	sim.step(Keys.RIGHT, 0)
	sim.forfeit(0)
	check(sim.ticks == ticks_then and sim.winner == 0, "A finished match stays as it is")
	var copy := BadmintonMatch.new(PARAMS)
	copy.restore(sim.snapshot())
	check(copy.phase == Phase.FINISHED and copy.winner == 0, "The forfeit is in the snapshot")


# --- the link ---

func _new_match(link_delay: int = 6, link_jitter: int = 1, link_loss: float = 0.1) -> void:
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
	watch = Callable()
	now = 0
	server = BadmintonServerMatch.new(PARAMS, &"friend_1v1", "UIT", "loc_badminton_court_1", _from_server)
	server.rng_seed = 8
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
			var client := BadmintonMatchClient.new(PARAMS, int(info.seat), int(info.tick), payload[1])
			client.send_input = func(first_seq: int, view_tick: int, packed: PackedInt32Array) -> void:
				up[peer_id].send(now, [first_seq, packed, view_tick])
			told[peer_id] = record(client.sim.event)
			clients[peer_id] = client
		&"snapshot":
			if clients.has(peer_id):
				clients[peer_id].on_snapshot(payload[0], payload[1], payload[2])
		&"event":
			if clients.has(peer_id):
				clients[peer_id].on_event(payload[0], payload[1], payload[2], payload[3])


## Runs `ticks` of the whole system; `script` gives each person's mask (peer → int).
func _run(ticks: int, script: Callable = Callable()) -> void:
	for step in ticks:
		now += 1
		for peer_id: int in clients:
			clients[peer_id].advance(int(script.call(peer_id)) if script.is_valid() else 0)
		for peer_id: int in up:
			for message: Array in up[peer_id].deliver(now):
				server.input(peer_id, message[0], message[1], message[2])
		server.tick()
		for peer_id: int in down:
			for message: Array in down_reliable[peer_id].deliver(now):
				_to_client(peer_id, message)
			for message: Array in down[peer_id].deliver(now):
				_to_client(peer_id, message)
		if watch.is_valid():
			watch.call()


## Two people in a started match (peer 1 on seat 0, peer 2 on seat 1), both clients there.
func _start(link_delay: int = 6, link_jitter: int = 1, link_loss: float = 0.1) -> void:
	_new_match(link_delay, link_jitter, link_loss)
	server.join(1, 101, "An")
	server.join(2, 102, "Bình")
	server.set_ready(1, true)
	server.set_ready(2, true)
	server.start(1)
	_run(link_delay + link_jitter + 2)


func _test_lobby() -> void:
	_new_match()
	check(server.slots.size() == 2 and server.phase == BadmintonServerMatch.Phase.LOBBY, "A lobby has two seats")
	check(server.join(1, 101, "An", "{\"a\":1}") and server.seat_of(1) == 0 and server.host() == 1, "The first person takes the left seat and hosts")
	check(not server.join(1, 101, "An") and not server.join(9, 101, "An"), "Nobody sits twice, by connection or by account")
	server.set_ready(1, true)
	check(not server.can_start() and not server.start(1), "One person cannot start: there is no computer seat")
	check(server.join(2, 102, "Bình") and server.seat_of(2) == 1, "The second takes the right seat")
	check(not server.join(3, 103, "Chi"), "A lobby is full with two")
	check(not server.can_start(), "The match waits until both are ready")
	server.set_ready(2, true)
	check(server.can_start() and not server.start(2), "Only the host starts")
	_run(delay + 3)
	var state: Dictionary = lobby_states.get(2, {})
	check(state.get("can_start", false) and int(state.host) == 1 and (state.seats as Array).size() == 2 and not state.rated
			and state.seats[0].look == "{\"a\":1}", "Both get the lobby's state: seats, looks, host, unrated")
	server.leave(1)
	check(server.seat_of(1) == -1 and server.host() == 2 and not server.can_start(), "Someone who leaves the lobby frees the seat; the other hosts")
	_run(delay + 3)
	check(lobby_states[2].seats[0].npc and lobby_states[2].seats[1].name == "Bình", "and the one who stays sees the free seat")
	check(server.join(1, 101, "An") and server.seat_of(1) == 0, "The free seat is taken again")
	server.set_ready(1, true)
	check(server.host() == 1 and not server.start(2) and server.start(1) and server.phase == BadmintonServerMatch.Phase.PLAYING, "The left seat hosts again and starts once both are ready")
	check(server.sim.phase == Phase.COUNTDOWN and server.sim.server == server.rng_seed % 2, "The match opens with the 3-2-1; the seed says who serves")
	check(not server.join(4, 104, "Dũng"), "Nobody joins a running match")
	_run(delay + 3)
	check(started.has(1) and int(started[1].seat) == 0 and int(started[2].seat) == 1, "Each is told its seat")
	check_eq(Array(started[1].names), ["An", "Bình"], "and both names")
	server.leave(2)
	server.leave(1)


func _test_exact_on_a_clean_link() -> void:
	_start(6, 0, 0.0)
	var truth: Dictionary[int, PackedByteArray] = {}
	var shown: Dictionary[int, PackedByteArray] = {}
	var compared := [0, 0]
	var me := clients[1]
	watch = func() -> void:
		truth[server.sim.ticks] = server.sim.snapshot()
		if not me.sim.grounded:  # a shuttle that is down waits for the server's word
			shown[me.sim.ticks] = me.sim.snapshot()
		# Once the first masks of both have reached the server.
		if server.sim.ticks > 30 and shown.has(server.sim.ticks):
			compared[0] += 1
			compared[1] += int(shown[server.sim.ticks] == truth[server.sim.ticks])
	# Through the 3-2-1 and the serve's time-out into a rally, each holding its keys.
	_run(PARAMS.countdown_ticks + 30, func(peer_id: int) -> int: return Keys.RIGHT if peer_id == 1 else Keys.LEFT)
	check(me.sim.ticks > server.sim.ticks, "The client shows the court ahead of the server, at the tick its keys are for (%d > %d)" % [me.sim.ticks, server.sim.ticks])
	_run(240, func(peer_id: int) -> int: return Keys.LEFT if peer_id == 1 else Keys.LEFT)
	check(compared[0] >= 200 and compared[1] == compared[0], "and tick for tick it is exactly the server's court while the other holds its keys (%d of %d)" % [compared[1], compared[0]])


func _test_prediction(link_delay: int, label: String) -> void:
	_start(link_delay)
	var me := clients[1]
	var truth := server.sim.players[0]
	_run(PARAMS.countdown_ticks + PARAMS.serve_timeout_ticks + 20)
	check(server.sim.phase != Phase.COUNTDOWN and server.sim.phase != Phase.FINISHED, "%s: the match is under way" % label)
	# Wait for a moment the player may run: a rally, or the other seat's serve.
	var guard := 0
	while not (server.sim.phase == Phase.RALLY and me.sim.phase == Phase.RALLY) and guard < 600:
		_run(1)
		guard += 1
	var seqs: Array[int] = []
	var worst := 0.0
	var at_once := true
	var before := me.sim.players[0].feet.x
	for step in 40:
		var keys := Keys.LEFT if step < 20 else Keys.RIGHT
		_run(1, func(peer_id: int) -> int: return keys if peer_id == 1 else 0)
		if step == 0 and me.sim.phase == Phase.RALLY:
			at_once = me.sim.players[0].velocity.x < 0.0
		worst = maxf(worst, absf(me.sim.players[0].feet.x - truth.feet.x))
		seqs.append(int(server.seats[0].applied_seq))
	var lead := (link_delay * 2 + jitter * 2 + BadmintonServerMatch.QUEUE_LIMIT) * PARAMS.run_speed / 60.0
	check(at_once, "%s: the player's own run answers on the tick of the key" % label)
	check(worst <= lead + 2.0, "%s: the shown player is at most the link's lead from the server's (%.1f of %.1f px)" % [label, worst, lead])
	var in_order := true
	for index in range(1, seqs.size()):
		in_order = in_order and seqs[index] >= seqs[index - 1]
	check(in_order and seqs.back() > seqs.front(), "%s: masks are applied in order, none twice" % label)
	check(int(server.seats[0].dropped) <= 3, "%s: almost no mask is skipped (%d)" % [label, int(server.seats[0].dropped)])
	_run(link_delay * 2 + 40)
	if server.sim.phase == me.sim.phase:
		check(me.sim.players[0].feet == truth.feet, "%s: with the keys at rest the client lands exactly on the server (%s, %s)" % [label, me.sim.players[0].feet, truth.feet])
	check(absf(me.sim.players[0].feet.x - before) < 400.0, "%s: and stays on its half" % label)


## Both seats played by the computer, each from what its own client shows.
func _test_whole_match() -> void:
	_start()
	var ai: Dictionary[int, BadmintonAI] = {}
	for peer_id: int in [1, 2]:
		ai[peer_id] = BadmintonAI.new(load("res://data/minigames/badminton/ai_normal.tres") as BadmintonAIParams, peer_id - 1, 40 + peer_id)
	var ahead := [false]
	var frozen := [0]
	var longest_freeze := [0]
	var last_ticks := [-1]
	var points := [0]
	server.sim.event.connect(func(kind: StringName, _seat: int) -> void:
		if kind == &"point":
			points[0] += 1)
	var swung := {1: -1000, 2: -1000}
	var closest := {1: 1000, 2: 1000}
	for peer_id: int in [1, 2]:
		clients[peer_id].sim.event.connect(func(kind: StringName, seat: int) -> void:
			if kind == &"swing" and seat == peer_id - 1:
				closest[peer_id] = mini(closest[peer_id], now - swung[peer_id])
				swung[peer_id] = now)
	watch = func() -> void:
		for peer_id: int in clients:
			var sim := clients[peer_id].sim
			ahead[0] = ahead[0] or sim.score[0] + sim.score[1] > server.sim.score[0] + server.sim.score[1]
		frozen[0] = frozen[0] + 1 if clients[1].sim.phase == Phase.RALLY and clients[1].sim.ticks == last_ticks[0] else 0
		longest_freeze[0] = maxi(longest_freeze[0], frozen[0])
		last_ticks[0] = clients[1].sim.ticks
	var guard := 0
	while results.is_empty() and guard < 60 * 600:
		_run(1, func(peer_id: int) -> int: return ai[peer_id].decide(clients[peer_id].sim))
		guard += 1
	check(results.size() == 1 and server.phase == BadmintonServerMatch.Phase.ENDED, "Two computer players finish a match through the link (%d ticks)" % guard)
	var result: Dictionary = results[0][0]
	var won := int(result.score[int(result.winner)])
	var lost := int(result.score[1 - int(result.winner)])
	check(PARAMS.decides(won, lost) and not PARAMS.decides(won - 1, lost) and not bool(result.forfeit), "on a finished badminton score (%d-%d)" % [won, lost])
	check(won + lost == points[0] and (result.players as Array).size() == 2 and not result.players[0].left
			and int(result.stats[0].hits) + int(result.stats[1].hits) > 0, "The result names both players and their counts")
	check(not ahead[0], "No client showed a point before the server had it")
	check(longest_freeze[0] <= 3, "and none stood still while it waited for the word (%d frames in a row at most)" % longest_freeze[0])
	_run(delay * 2 + 30)
	for peer_id: int in [1, 2]:
		var sim := clients[peer_id].sim
		check(sim.phase == Phase.FINISHED and sim.winner == int(result.winner) and sim.score[0] == int(result.score[0])
				and sim.score[1] == int(result.score[1]), "Client %d ends on the server's score" % peer_id)
		var heard := told[peer_id].filter(func(row: Array) -> bool: return row[0] == &"point").size()
		check_eq(heard, points[0], "and heard every point once")
		check_eq(told[peer_id].filter(func(row: Array) -> bool: return row[0] == &"match").size(), 1, "and the end of the match once")
		var seat := peer_id - 1
		var swings := told[peer_id].filter(func(row: Array) -> bool: return row[0] == &"swing" and row[1] == seat).size()
		var real := int(server.sim.stats[seat][&"swings"])
		# One swung just as the point ended, before the word of it came, is on the screen only.
		check(swings >= real - 1 and swings <= real + points[0], "Its own swings are told (%d told, %d on the server, %d points)" % [swings, real, points[0]])
		check(closest[peer_id] >= PARAMS.windup_ticks + PARAMS.active_ticks, "once each (the closest two %d ticks apart)" % closest[peer_id])
		var others := told[peer_id].filter(func(row: Array) -> bool: return row[0] == &"hit" and row[1] == 1 - seat).size()
		check_eq(others, int(server.sim.stats[1 - seat][&"hits"]), "and every hit of the other player")
		var mine := told[peer_id].filter(func(row: Array) -> bool: return row[0] == &"hit" and row[1] == seat).size()
		check(absi(mine - int(server.sim.stats[seat][&"hits"])) <= 2, "and its own (%d told, %d on the server)" % [mine, int(server.sim.stats[seat][&"hits"])])


## NET-05: two computer players over a link of `there_and_back` ticks (150 and 300 ms). Each frame the shuttle and the
## other player are drawn where the court drawn last frame would be one tick on (its own flight, the player's own
## stroke) give or take the fading offset: a late snapshot that moves them (the other player's stroke) is spread over
## the frames after it, a quarter of what is left at a time, and nothing else strays more than SMOOTH_STEP. The chip's
## delay is about the link's.
func _test_smooth_strokes(there_and_back: int) -> void:
	_start(there_and_back - there_and_back / 2, 0, 0.0)
	for peer_id: int in up:
		up[peer_id].delay_ticks = there_and_back / 2
	var me := clients[1]
	var ai: Dictionary[int, BadmintonAI] = {}
	for peer_id: int in [1, 2]:
		ai[peer_id] = BadmintonAI.new(load("res://data/minigames/badminton/ai_normal.tres") as BadmintonAIParams, peer_id - 1, 60 + peer_id)
	var masks := {}
	var last := BadmintonMatch.new(PARAMS)
	last.copy_state_from(me.sim)
	var offsets: Array[Vector2] = [me.shuttle_offset, me.opponent_offset]
	var worst := [0.0, 0.0]
	var moved := [0.0, 0.0]
	var frames := 0
	var odd := 0
	var guard := 0
	var strokes := int(server.sim.stats[1][&"hits"])
	while int(server.sim.stats[1][&"hits"]) - strokes < 20 and results.is_empty() and guard < 60 * 300:
		_run(1, func(peer_id: int) -> int:
			masks[peer_id] = ai[peer_id].decide(clients[peer_id].sim)
			return masks[peer_id])
		guard += 1
		# The court of the last frame one tick on, as the client plays it ahead: the player's mask, the other's held keys.
		var ahead := BadmintonMatch.new(PARAMS)
		ahead.copy_state_from(last)
		ahead.step(int(masks[1]), last.players[1].previous)
		var now: Array[Vector2] = [me.shuttle_offset, me.opponent_offset]
		if me.sim.ticks == last.ticks + 1 and me.sim.phase == Phase.RALLY and last.phase == Phase.RALLY and ahead.phase == Phase.RALLY:
			frames += 1
			# Where the snapshot put them, against where they would have been without it.
			var shift: Array[Vector2] = [me.sim.shuttle - ahead.shuttle, me.sim.players[1].feet - ahead.players[1].feet]
			for part in 2:
				var stray := (shift[part] + now[part] - offsets[part]).length()
				worst[part] = maxf(worst[part], stray)
				moved[part] = maxf(moved[part], shift[part].length())
				if stray > SMOOTH_STEP and stray > (1.0 - BadmintonMatchClient.SMOOTH_KEEP) * offsets[part].length() + 0.5:
					odd += 1
		offsets = now
		last.copy_state_from(me.sim)
	var label := "%d ms" % roundi(there_and_back * 1000.0 / 60.0)
	check(int(server.sim.stats[1][&"hits"]) - strokes >= 20 and frames >= 300, "%s: the other player struck 20 times in %d rally frames" % [label, frames])
	check(moved[0] > BadmintonMatchClient.SMOOTH_MIN * 4.0, "%s: late snapshots move the shuttle up to %.0f px and the other player up to %.0f px at once" % [label, moved[0], moved[1]])
	check(worst[0] <= moved[0] / 2.0 and worst[1] <= moved[1] / 2.0 + 1.0, "%s: drawn, they stray at most %.0f and %.0f px in one frame" % [label, worst[0], worst[1]])
	check_eq(odd, 0, "%s: frames that stray more than %.0f px, other than a quarter of a fading offset" % [label, SMOOTH_STEP])
	var measured := me.delay_ms()
	check(absf(measured - there_and_back * 1000.0 / 60.0) <= there_and_back * 1000.0 / 60.0 * 0.3, "%s: the chip measures %d ms" % [label, measured])


func _test_leaving_forfeits() -> void:
	_start()
	_run(PARAMS.countdown_ticks + 40)
	var score := [server.sim.score[0], server.sim.score[1]]
	server.leave(2)
	check(server.phase == BadmintonServerMatch.Phase.ENDED and results.size() == 1, "Leaving a match ends it at once")
	var result: Dictionary = results[0][0]
	check(int(result.winner) == 0 and bool(result.forfeit) and result.score == score, "The one who stays wins with the score as it stood")
	check(bool(result.players[1].left) and int(result.players[1].peer_id) == 0 and not bool(result.players[0].left)
			and int(result.players[0].peer_id) == 1, "and the result says who left")
	_run(delay * 2 + 10)
	var sim := clients[1].sim
	check(sim.phase == Phase.FINISHED and sim.winner == 0, "The last snapshot shows the one who stays how it ended")
	check(told[1].has([&"forfeit", 1]) and told[1].has([&"match", 0]), "and it is told that the other gave up")
	var ticks_then := server.sim.ticks
	server.tick()
	server.leave(1)
	check(server.sim.ticks == ticks_then and results.size() == 1, "An ended match does nothing more")


## NET-04: peer_left in a match holds the seat, rejoin within REJOIN_TICKS gives it back to the account; later it is a
## forfeit, and both away cancel the match.
func _test_held_seat() -> void:
	_start(6, 0, 0.0)
	var cancelled := record(server.cancelled)
	_run(PARAMS.countdown_ticks + 90, func(peer_id: int) -> int: return Keys.RIGHT if peer_id == 1 else Keys.LEFT)
	server.peer_left(2)
	for links: Dictionary in [clients, up, down, down_reliable]:
		links.erase(2)
	var ticks_then := server.sim.ticks
	var score := [server.sim.score[0], server.sim.score[1]]
	check(server.phase == BadmintonServerMatch.Phase.PLAYING and server.seat_of(2) == -1 and int(server.slots[1].account_id) == 102,
			"A dropped connection in a match keeps its seat for the account")
	_run(120, func(_peer_id: int) -> int: return Keys.RIGHT | Keys.SWING)
	var me := clients[1]
	check(server.sim.ticks == ticks_then and [server.sim.score[0], server.sim.score[1]] == score and results.is_empty(),
			"The match stands still meanwhile: no tick, no point, nobody has lost")
	check(me.opponent_wait_seconds() >= 27 and me.opponent_wait_seconds() <= 30, "The one who stays sees the wait count down (%d s)" % me.opponent_wait_seconds())
	check(me.sim.snapshot() == server.sim.snapshot() and not me.is_stalled(), "and the court as the server holds it, the snapshots still coming")
	check(server.rejoin(3, 102) and server.seat_of(3) == 1 and not server.rejoin(4, 104), "The account's next connection gets its seat back; another account does not")
	_run(delay + 3)
	check(started.has(3) and bool(started[3].resumed) and int(started[3].seat) == 1 and int(started[3].tick) == ticks_then,
			"It is told its seat and the match as it stands")
	check(clients.has(3) and [clients[3].sim.score[0], clients[3].sim.score[1]] == score, "with the score as it stood")
	check(me.opponent_wait_seconds() == -1, "The one who stays is told it is back")
	_run(BadmintonServerMatch.RESUME_TICKS + 60, func(peer_id: int) -> int: return Keys.LEFT if peer_id == 3 else 0)
	check(server.sim.ticks > ticks_then and int(server.seats[1].applied_seq) > 0, "Play goes on, the new connection's keys taken")
	# It drops again and stays away: the hold runs out.
	server.peer_left(3)
	server.seats[1].away = BadmintonServerMatch.REJOIN_TICKS - 5
	_run(10)
	check(results.size() == 1 and server.phase == BadmintonServerMatch.Phase.ENDED, "Away for longer than the hold: the match ends")
	var result: Dictionary = results[0][0] if not results.is_empty() else {}
	check(int(result.get("winner", -1)) == 0 and bool(result.get("forfeit", false)) and bool(result.players[1].away)
			and not bool(result.players[0].away), "The one who stayed wins by forfeit; the result says who was away")
	check(cancelled.is_empty(), "nothing cancelled")
	# Both away until the hold runs out: nobody wins.
	_start(6, 0, 0.0)
	cancelled = record(server.cancelled)
	_run(30)
	server.peer_left(1)
	server.peer_left(2)
	server.seats[0].away = BadmintonServerMatch.REJOIN_TICKS - 5
	server.seats[1].away = BadmintonServerMatch.REJOIN_TICKS - 20
	_run(10)
	check(cancelled.is_empty() and results.is_empty() and server.phase == BadmintonServerMatch.Phase.PLAYING, "With both away, one out of time ends nothing yet")
	_run(20)
	check(cancelled.size() == 1 and results.is_empty() and server.phase == BadmintonServerMatch.Phase.ENDED, "With both out of time the match is cancelled, unsaved")


## After a return the match stands still a moment longer, counted down on both screens; every absence takes from one
## allowance for the whole match; and one who comes back to an empty court is told so.
func _test_return() -> void:
	var cancelled: Array
	_start(6, 0, 0.0)
	_run(PARAMS.countdown_ticks + PARAMS.serve_timeout_ticks + 40)
	server.peer_left(2)
	for links: Dictionary in [clients, up, down, down_reliable]:
		links.erase(2)
	_run(30)
	var ticks_then := server.sim.ticks
	var used := int(server.seats[1].used)
	server.rejoin(3, 102)
	_run(delay + 3)
	clients[3].stand_still(BadmintonServerMatch.RESUME_TICKS, ticks_then)  # as BadmintonWiring does for a resumed match
	_run(20)
	check(server.is_still() and server.sim.ticks == ticks_then, "Back in its seat, the match still stands still")
	check(clients[1].resume_left() > 60 and clients[3].resume_left() > 60, "and both screens count down (%d, %d ticks)" % [clients[1].resume_left(), clients[3].resume_left()])
	check(clients[1].sim.ticks == ticks_then and clients[3].sim.ticks == ticks_then, "with the court as it was")
	_run(BadmintonServerMatch.RESUME_TICKS + 10)
	check(not server.is_still() and server.sim.ticks > ticks_then and clients[1].resume_left() == 0 and clients[3].resume_left() == 0
			and clients[1].sim.ticks > server.sim.ticks - 3, "Then play goes on for both")
	check_eq(int(server.seats[1].used) - used, BadmintonServerMatch.RESUME_TICKS, "The return counts toward the allowance")
	# Dropping out again and again: what is left of the allowance is all the match waits.
	server.seats[1].used = BadmintonServerMatch.AWAY_BUDGET - 90
	server.peer_left(3)
	check_eq(server.away_left(1), 90, "With the allowance nearly spent the match waits only what is left of it")
	_run(delay + 3)
	check_eq(clients[1].opponent_wait_seconds(), 2, "and says so")
	_run(100)
	check(results.size() == 1 and int(results[0][0].winner) == 0 and bool(results[0][0].forfeit), "The match cannot be stalled by dropping out again and again")
	# One who is losing cannot take the match away by spending its allowance and waiting for the other to blink.
	_start(6, 0, 0.0)
	cancelled = record(server.cancelled)
	_run(30)
	server.seats[0].used = BadmintonServerMatch.AWAY_BUDGET - 10
	server.peer_left(2)
	server.peer_left(1)
	_run(60)
	check(cancelled.is_empty() and results.is_empty(), "Out of allowance while the other is briefly away too: the match waits for the other")
	server.rejoin(5, 102)
	_run(2)
	check(results.size() == 1 and int(results[0][0].winner) == 1 and bool(results[0][0].forfeit) and cancelled.is_empty(), "and it wins once it is back")
	# Taking the seat over again and again, with no tick away in between, does not hold the match either.
	_start(6, 0, 0.0)
	_run(30)
	ticks_then = server.sim.ticks
	for time in 60:
		server.rejoin(10 + time, 102)
		_run(100)
	check(server.sim.ticks - ticks_then > 1500 and int(server.seats[1].used) <= BadmintonServerMatch.AWAY_BUDGET,
			"Sixty takeovers stop using up time once the allowance is spent (%d of 6000 ticks played)" % (server.sim.ticks - ticks_then))
	# Both away; the first one back is told the other is not there.
	_start(6, 0, 0.0)
	_run(30)
	server.peer_left(1)
	server.peer_left(2)
	for links: Dictionary in [clients, up, down, down_reliable]:
		links.clear()
	_run(30)
	server.rejoin(4, 101)
	_run(delay + 6)
	check(clients[4].opponent_wait_seconds() >= 28, "One who comes back to an empty court sees the wait for the other (%d s)" % clients[4].opponent_wait_seconds())


## A mask the network holds up is played that much later on the server: the player still hears its own serve once.
func _test_late_keys() -> void:
	for stall: int in [0, 8, 16, 24]:
		_start(3, 0, 0.0)
		_run(PARAMS.countdown_ticks + 30)
		var seat := server.sim.server
		var peer := seat + 1
		var server_told := record(server.sim.event)
		told[peer].clear()
		# As TCP does it: what follows waits behind the message that is held up.
		up[peer].reliable = true
		up[peer]._last_arrival = now + 1 + 3 + stall
		_run(1, func(peer_id: int) -> int: return Keys.SWING if peer_id == peer else 0)
		_run(90)
		var heard := func(rows: Array) -> int: return rows.filter(func(row: Array) -> bool: return row[0] == &"serve" and row[1] == seat).size()
		check_eq([heard.call(server_told), heard.call(told[peer])], [1, 1], "A serve held up %d ticks is told once" % stall)


## The faster player's messages wait by the difference between the two links, at most BALANCE_LIMIT.
func _test_fair_delays() -> void:
	# [one-way ticks of each, what the faster one's messages wait]
	for case: Array in [[2, 2, 0], [1, 4, 6], [4, 1, 6], [1, 2, 2], [1, 12, BadmintonServerMatch.BALANCE_LIMIT]]:
		_start(1, 0, 0.0)
		for peer_id: int in [1, 2]:
			for link: LinkSim in [up[peer_id], down[peer_id], down_reliable[peer_id]]:
				link.delay_ticks = int(case[peer_id - 1])
		_run(PARAMS.countdown_ticks + 200)
		var fast := 0 if int(case[0]) <= int(case[1]) else 1
		var holds := [int(server.seats[0].hold), int(server.seats[1].hold)]
		check(absi(holds[fast] - int(case[2])) <= 1 and holds[1 - fast] == 0, "Links of %d and %d ticks: the holds are %s" % [case[0], case[1], holds])
		# How long after a stroke each hears of it, there from its key and back: how far ahead of the news its court is.
		var lead: Array[int] = []
		for peer_id: int in [1, 2]:
			lead.append(clients[peer_id].sim.ticks - clients[peer_id].server_tick())
		var gap := absi(int(case[0]) - int(case[1])) * 2
		check(absi(lead[0] - lead[1]) <= maxi(gap - BadmintonServerMatch.BALANCE_LIMIT, 0) + 4, "and both hear of a stroke about as late (%s ticks)" % [lead])
	# A client that does not say what it has seen is never held back for, nor held.
	_start(1, 0, 0.0)
	for tick in 200:
		now += 1
		server.input(1, tick + 500, PackedInt32Array([0]))
		server.input(2, tick + 500, PackedInt32Array([0]), maxi(server.sim.ticks - 20, 1))
		server.tick()
	check_eq([int(server.seats[0].hold), int(server.seats[1].hold)], [0, 0], "Without both delays nothing waits")
	# The end of a match does not wait.
	server.seats[0].hold = BadmintonServerMatch.BALANCE_LIMIT
	server.leave(2)
	check((server.seats[0].held as Array).is_empty() and results.size() == 1, "What still waits goes out before the result")


func _test_input_queue() -> void:
	_start(0, 0, 0.0)
	var entry := server.seats[0]
	(entry.queue as Array).clear()
	var from := int(entry.queued_seq) + 1
	server.input(1, from, PackedInt32Array([1, 1, 1, 1, 1, 1, 1, 1, 1]))
	check((entry.queue as Array).is_empty(), "A message with more than eight masks is ignored")
	server.input(1, from, PackedInt32Array([1, 1, 1, 1]))
	server.input(1, from + 2, PackedInt32Array([2, 2, 2]))
	check_eq((entry.queue as Array).map(func(item: Vector2i) -> int: return item.y), [1, 1, 1, 1, 2], "Masks sent again are queued once")
	server.input(1, from + 5, PackedInt32Array([0, 0, 0, 8, 0, 0]))
	check((entry.queue as Array).size() == BadmintonServerMatch.QUEUE_LIMIT and int(entry.applied_seq) == from + 4, "A burst is cut down to the newest masks, and the skipped ones count as answered")
	server.input(1, from + 5000, PackedInt32Array([4]))
	check(int(entry.queued_seq) == from + 10, "A sequence number from far ahead is ignored")
	server.input(1, from + 11, PackedInt32Array([255]))
	check_eq(((entry.queue as Array).back() as Vector2i).y, 31, "Only the five keys are read")
	server.input(7, 1, PackedInt32Array([1]))
	check((entry.queue as Array).size() == BadmintonServerMatch.QUEUE_LIMIT, "Someone who is not in the match sends nothing")


func _test_stall() -> void:
	_start(2, 0, 0.0)
	var me := clients[1]
	_run(30)
	check(not me.is_stalled() and me.pending_count() <= 2 * 2 + BadmintonServerMatch.SNAPSHOT_EVERY + 2, "On a good link few masks wait for their answer (%d)" % me.pending_count())
	var shown := me.sim.ticks
	for tick in 120:
		me.advance(Keys.RIGHT)  # nothing comes back
	check(me.is_stalled(), "No snapshot for half a second: the link stalls")
	check(me.sim.ticks - shown <= BadmintonMatchClient.PREDICT_LIMIT and me.pending_count() <= BadmintonMatchClient.PENDING_LIMIT, "and the court is not played far ahead (%d ticks)" % (me.sim.ticks - shown))
