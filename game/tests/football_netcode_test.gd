extends SceneTreeTest
## Two independent views, including batched taps, a dropped link and a complete clock.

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
	for i in 18:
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
