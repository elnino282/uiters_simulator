extends SceneTreeTest
## Two independent views, including batched taps, a dropped link and a complete clock; then bursts, long delays and
## whole matches over simulated links.

const K := FootballPlayer.Action
var server: FootballServerMatch
var views: Dictionary[int, FootballMatchClient] = {}
var results: Array


func run_tests() -> void:
	_start()
	var sim := server.sim
	var left := views[11]
	var right := views[22]
	check(left.seat == 0 and right.seat == 1, "Both seats start")
	while sim.phase == FootballMatch.Phase.KICKOFF:
		server.tick()
	check_eq(sim.ticks_left, 3600, "Kickoff does not spend play time")
	for bad: PackedInt32Array in [PackedInt32Array([6, 16]), PackedInt32Array([7, 32]), PackedInt32Array([7])]:
		server.input(22, 1, 0, bad)
	server.input(33, 1, 0, PackedInt32Array([7, 16]))
	server.input(11, 1, 99999, PackedInt32Array([7, 16]))
	server.tick()
	check(sim.players[0].super_available and sim.players[1].super_available, "Reject wrong round, keys, sender and clock")
	var x := right.sim.players[1].feet.x
	right.step(K.LEFT | K.JUMP)
	check(right.sim.players[1].feet.x < x and sim.players[1].feet.x == x, "Guest predicts its own movement immediately")
	right.step(K.LEFT)
	server.input(22, 2, 0, PackedInt32Array([7, 16]))
	server.tick()
	check(sim.players[1].feet.y < FootballMatch.FLOOR and sim.players[1].super_available, "Tap kept, duplicate ignored")
	for i in FootballServerMatch.HOLD_TICKS + 8:
		server.tick()
	check(sim.players[1].velocity.x == 0, "Stale movement expires")
	left.step(K.SUPER)
	server.tick()
	check(not sim.players[0].super_available and sim.players[1].super_available, "Independent super kicks")
	server.peer_left(22)
	var frozen := sim.ticks_left
	for i in 45:
		server.tick()
	check(sim.ticks_left == frozen and left.away_left > 0, "Held seat freezes the clock")
	server.rejoin(33, 999)
	check(not views.has(33), "A different account cannot reclaim the seat")
	server.rejoin(33, 102)
	var back := views[33]
	check(back.seat == 1 and back.waiting() and not back.sim.players[0].super_available, "Rejoin restores the game")
	for i in FootballServerMatch.RESUME_TICKS:
		server.tick()
	check(sim.ticks_left == frozen, "Resume countdown is outside the match clock")
	for i in 40:
		left.step(K.RIGHT)
		back.step(K.LEFT)
		server.tick()
	check(not left.waiting() and not back.waiting() and sim.ticks_left == frozen - 40, "Play resumes for both")
	for i in 6:
		sim.ball = sim.players[0].boot()
		sim.velocity = Vector2.ZERO
		left.step(K.KICK if i == 0 else 0)
		server.tick()
	check_eq(sim.players[0].hit, true, "The host kicks through the input channel")
	sim.ball = Vector2(FootballMatch.WIDTH - FootballMatch.LINE + FootballMatch.BALL - 1, 265)
	sim.velocity = Vector2(600, 0)
	for i in 4:
		server.tick()
	check(sim.score[0] == 1 and left.sim.score == sim.score and back.sim.score == sim.score, "Both clients see the goal")
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	for i in 6500:
		left.step(rng.randi_range(0, 15))
		back.step(rng.randi_range(0, 15))
		server.tick()
		if server.finished:
			break
	server.tick()
	server.leave(11)
	check(results.size() == 1 and results[0][0].ticks == 3600 and not results[0][0].forfeit, "One result after 60 s")
	check(left.sim.score == sim.score and back.sim.score == sim.score and back.sim.ticks_left == 0, "Final state reaches both")
	check(results[0][0].stats[0].shots > 0, "Server counts the shots")
	_start()
	server.peer_left(11)
	for i in FootballServerMatch.REJOIN_TICKS + 1:
		server.tick()
	check(results.size() == 1 and results[0][0].winner == 1 and results[0][0].forfeit, "Missing player forfeits")
	_start()
	server.peer_left(11)
	for i in 60:
		server.tick()
	server.peer_left(22)
	for i in FootballServerMatch.REJOIN_TICKS - 59:
		server.tick()
	check(not server.rejoin(33, 101) and not views.has(33), "An expired seat cannot return while the other player is away")
	check(server.rejoin(44, 102), "The later disconnect still has time to return")
	server.tick()
	check(results.size() == 1 and results[0][0].winner == 1, "The player who returned in time wins")
	_start()
	var cancelled := record(server.cancelled)
	server.peer_left(11)
	server.peer_left(22)
	for i in FootballServerMatch.REJOIN_TICKS + 1:
		server.tick()
	check(cancelled.size() == 1 and results.is_empty(), "Two expired seats cancel the match")
	_test_queue()
	_test_burst_presses()
	_test_late_masks()
	_test_drain()
	_test_replay_limit()
	_test_smoothing()
	_test_chip_numbers()
	_test_links()


func _start_live() -> void:
	_start()
	while server.sim.phase == FootballMatch.Phase.KICKOFF:
		server.tick()
	server.sim.ball = Vector2(320, 60)  # away from both players


## Sends `keys` as the left player's masks number `first` and on, without a client.
func _send(first: int, keys: Array) -> void:
	for i in keys.size():
		server.input(11, first + i, server._clock, PackedInt32Array([7, keys[i]]))


## A snapshot answers a mask once it is played, one a tick, never when it comes in.
func _test_queue() -> void:
	_start_live()
	var x := server.sim.players[0].feet.x
	_send(1, [K.RIGHT, K.RIGHT, K.LEFT, 0])
	check_eq(server._ack[0], 0, "Coming in is not being played")
	var seen: Array = []
	for i in 4:
		server.tick()
		seen.append(server._ack[0])
	check_eq(seen, [1, 2, 3, 4], "One mask a tick, in order")
	check(server.sim.players[0].feet.x > x, "Each mask moved the player")
	_send(3, [K.LEFT, K.LEFT])
	check(server._queues[0].is_empty() and server._queued[0] == 4, "Played ones are ignored")
	_send(5, [K.LEFT, K.LEFT])
	server.peer_left(22)
	check(server._queues[0].is_empty() and server._ack[0] == 6, "A stopped match forgets what waits")
	_send(7, [K.LEFT])
	check_eq(server._ack[0], 7, "and answers what comes meanwhile")


## A burst longer than the queue drops the oldest masks, but none of their presses.
func _test_burst_presses() -> void:
	_start_live()
	_send(1, [K.JUMP, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	check_eq(server._queues[0].size(), FootballServerMatch.QUEUE_LIMIT, "The queue has a limit")
	server.tick()
	check(server.sim.players[0].feet.y < FootballMatch.FLOOR, "A jump tapped in a dropped mask is a jump")
	check_eq(server._ack[0], 5, "The dropped ones count as answered")
	_start_live()
	_send(1, [K.KICK])
	server.tick()
	server.sim.players[0].throw_back(0)
	_send(2, [0, K.KICK, K.KICK, K.KICK, K.KICK, K.KICK, K.KICK, K.KICK])
	server.tick()
	check(server.sim.players[0].swing > 0, "Let go and pressed again in dropped masks is a new kick")
	_start_live()
	_send(1, [K.JUMP])
	for i in 60:
		server.tick()
	_send(2, [K.JUMP])
	server.tick()
	check_eq(server.sim.players[0].feet.y, FootballMatch.FLOOR, "A key held on through a stall is not a new press")


## Ticks played on held keys are not played again when the same keys come late.
func _test_late_masks() -> void:
	_start_live()
	_send(1, [K.RIGHT])
	for i in 6:
		server.tick()
	var x := server.sim.players[0].feet.x
	_send(2, [K.RIGHT, K.RIGHT, K.RIGHT, K.RIGHT, K.RIGHT])
	check(server._queues[0].is_empty() and server._ack[0] == 6, "Five late masks answer for the five held ticks")
	_send(7, [K.RIGHT, 0])
	check_eq(server._queues[0].size(), 2, "The next ones are played")
	server.tick()
	check(server.sim.players[0].feet.x > x, "and move the player on")
	server.tick()
	server.tick()
	_send(9, [K.LEFT])
	check_eq(server._queues[0].size(), 1, "A late mask with other keys is played")


## A queue that never empties gets shorter again.
func _test_drain() -> void:
	_start_live()
	_send(1, [0, 0, 0, 0, 0, 0])
	for i in FootballServerMatch.DRAIN_TICKS * 3:
		_send(7 + i, [0])
		server.tick()
	check(server._queues[0].size() <= 1, "A burst does not delay the player for good (%d waiting)" % server._queues[0].size())


## With no answer the client plays MAX_REPLAY ticks ahead and then waits.
func _test_replay_limit() -> void:
	_start_live()
	server.tick()
	server.tick()
	server.tick()
	var view := views[11]
	var x := view.sim.players[0].feet.x
	view.send_input = func(_seq: int, _tick: int, _keys: PackedInt32Array) -> void: pass
	for i in FootballMatchClient.MAX_REPLAY:
		view.step(K.LEFT if i < 20 else K.RIGHT)
	var limit := view.sim.players[0].feet
	check(limit.x < x and FootballMatchClient.MAX_REPLAY == 30, "Thirty ticks are played ahead")
	for i in 10:
		view.step(K.RIGHT)
	check_eq(view.sim.players[0].feet, limit, "and no more")
	check(view.is_stalled() and view.pending_count() == 40, "The connection reads as stalled; the masks are kept")
	server.tick()
	server.tick()
	server.tick()
	check(view.sim.players[0].feet == limit and not view.is_stalled(), "A snapshot replays the same thirty")


## A correction moves the simulation at once and the drawing little by little; a cut moves both at once.
func _test_smoothing() -> void:
	_start_live()
	var view := views[11]
	for i in 3:
		server.tick()
	var drawn := view.sim.players[0].feet + view.own_offset
	server.sim.players[0].feet.x += 30
	for i in 3:
		server.tick()
	check_eq(view.sim.players[0].feet, server.sim.players[0].feet, "The simulation has the server's position")
	check(view.sim.players[0].feet + view.own_offset == drawn, "The player is still drawn where it was")
	var last := view.own_offset.length()
	for i in 20:
		view.step(0)
		check(view.own_offset.length() < last or last == 0.0, "The offset only fades")
		last = view.own_offset.length()
	check_eq(last, 0.0, "to nothing")
	server.sim.players[0].feet.x += 200
	for i in 3:
		server.tick()
	check_eq(view.own_offset, Vector2.ZERO, "A jump cut is not smoothed")
	server.sim.players[0].feet.x += 30
	for i in 3:
		server.tick()
	check(view.own_offset != Vector2.ZERO, "Smoothing again")
	server.sim.phase = FootballMatch.Phase.KICKOFF
	server.sim.kickoff_ticks = 30
	for i in 6:
		server.tick()
	check_eq(view.own_offset, Vector2.ZERO, "Nothing left at the next kick-off")


func _test_chip_numbers() -> void:
	var run := FootballLinkRun.new(FootballLinkRun.LINKS[1])
	check_eq(run.clients[0].delay_ms(), -1, "No delay before the first answer")
	run.run(600)
	var shown := run.clients[0].delay_ms()
	check(shown >= 60 and shown <= 120, "Five ticks of link read as %d ms" % shown)
	check(not run.clients[0].is_stalled(), "A steady link is not stalled")
	for i in FootballMatchClient.STALL_TICKS + 2:
		run.clients[0].step(0)
	check(run.clients[0].is_stalled(), "Half a second without a snapshot is")


## Whole matches: how often a snapshot moved the player's own athlete by more than 8 px. The limits are a little above
## the measured numbers; what is left on a steady link is the other player and the ball bumping into it.
func _test_links() -> void:
	var limits := [40, 60, 60, 60, 95]
	for i in FootballLinkRun.LINKS.size():
		var link: Array = FootballLinkRun.LINKS[i]
		var run := FootballLinkRun.new(link).run()
		check(run.server.finished, "%s: the match ends" % link[0])
		check(run.tugs <= limits[i], "%s: %d corrections over 8 px (at most %d)" % [link[0], run.tugs, limits[i]])
		check(run.drawn_tugs <= 20, "%s: %d of them seen (at most 20)" % [link[0], run.drawn_tugs])


func _start() -> void:
	views.clear()
	server = FootballServerMatch.new(7, _receive)
	results = record(server.ended)
	server.start("loc_football_pitch", [11, 22], [101, 102], ["An", "Bình"], ["", ""])


func _receive(peer: int, kind: StringName, payload: Array) -> void:
	if kind == &"started":
		views[peer] = FootballMatchClient.new(payload[0], payload[1])
		views[peer].send_input = func(seq: int, tick: int, keys: PackedInt32Array) -> void:
			server.input(peer, seq, tick, keys)
	else:
		views[peer].on_snapshot(payload[0], payload[1], payload[2])
