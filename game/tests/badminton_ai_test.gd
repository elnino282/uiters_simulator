extends SceneTreeTest
## godot --headless --path game --script res://tests/badminton_ai_test.gd
## The badminton computer player (PD-074): its three levels, repeatable matches, returns from both seats, the
## strokes it picks, what it leaves, and that the harder level wins.

const Keys = BadmintonPlayer.Action
const Phase = BadmintonMatch.Phase
const TICK_CAP := 60000


func run_tests() -> void:
	_levels()
	_repeatable()
	_returns()
	_strokes()
	_leaves_outs()
	_forecast()
	_leaves_dead()
	_idle_phases()
	_ranking()
	check(true, "Ran to the end")


func _level(id: String) -> BadmintonAIParams:
	return load("res://data/minigames/badminton/ai_%s.tres" % id) as BadmintonAIParams


## Plays a whole match between two computer players (null: a seat that never presses a key).
func _play(left: BadmintonAIParams, right: BadmintonAIParams, seed_value: int, first_server: int = 0) -> BadmintonMatch:
	var sim := BadmintonMatch.new(BadmintonMatch.PARAMS, first_server)
	var a := BadmintonAI.new(left, 0, seed_value) if left != null else null
	var b := BadmintonAI.new(right, 1, seed_value + 1000) if right != null else null
	var count := 0
	while sim.phase != Phase.FINISHED and count < TICK_CAP:
		sim.step(a.decide(sim) if a != null else 0, b.decide(sim) if b != null else 0)
		count += 1
	return sim


func _levels() -> void:
	var easy := _level("easy")
	var normal := _level("normal")
	var hard := _level("hard")
	check(easy != null and normal != null and hard != null, "The three levels load")
	check_eq([easy.level_id, normal.level_id, hard.level_id], [&"easy", &"normal", &"hard"], "Each knows its level")
	check(easy.reaction_ticks > normal.reaction_ticks and normal.reaction_ticks > hard.reaction_ticks, "A harder level reacts sooner")
	check(easy.speed <= normal.speed and normal.speed <= hard.speed and hard.speed <= 1.0, "No level runs faster than a person")
	check(easy.read_error > hard.read_error and easy.mistake_chance > hard.mistake_chance, "A harder level reads the flight better")
	check(not easy.rival_name.is_empty() and not hard.display_name.is_empty(), "Each has a name to show")


func _repeatable() -> void:
	var first := _play(_level("normal"), _level("normal"), 42)
	var again := _play(_level("normal"), _level("normal"), 42)
	check(first.phase == Phase.FINISHED and first.score == again.score and first.ticks == again.ticks and first.stats == again.stats,
			"The same seed gives the same match")
	var other := _play(_level("normal"), _level("normal"), 43)
	check(other.ticks != first.ticks or other.stats != first.stats, "Another seed gives another match")


## Each seat returns a high serve over the net, most of the time, at every level.
func _returns() -> void:
	for id: String in ["easy", "normal", "hard"]:
		for seat in 2:
			var good := 0
			for seed_value in 8:
				var sim := BadmintonMatch.new(BadmintonMatch.PARAMS, 1 - seat)
				var ai := BadmintonAI.new(_level(id), seat, 300 + seed_value)
				var count := 0
				# The other seat never presses a key: its serve goes by the timeout.
				while sim.phase in [Phase.SERVE, Phase.RALLY] and sim.last_hitter != seat and count < 800:
					var keys := ai.decide(sim)
					sim.step(keys if seat == 0 else 0, keys if seat == 1 else 0)
					count += 1
				if sim.last_hitter != seat or sim.phase != Phase.RALLY:
					continue
				var land := BadmintonFlight.landing(sim.shuttle, sim.velocity, sim.params, BadmintonMatch.FLOOR)
				var far := (land.x - BadmintonMatch.NET_X) * (1 if seat == 0 else -1) > 0.0
				if far and land.x >= BadmintonMatch.LINE_LEFT and land.x <= BadmintonMatch.LINE_RIGHT:
					good += 1
			check(good >= (5 if id == "easy" else 6), "Level %s on seat %d returns a serve into the court (%d of 8)" % [id, seat, good])


## One stroke of a computer player on seat 1 against a shuttle put in play (seat 0 never moves).
func _one_stroke(tuning: BadmintonAIParams, at: Vector2, speed: Vector2, seed_value: int, rival_x: float = 170.0) -> BadmintonMatch:
	var sim := BadmintonMatch.new()
	sim.players[0].feet = Vector2(rival_x, BadmintonMatch.FLOOR)
	sim.put_in_play(at, speed, 0)
	var ai := BadmintonAI.new(tuning, 1, seed_value)
	var count := 0
	while sim.phase == Phase.RALLY and sim.last_hitter != 1 and count < 600:
		sim.step(0, ai.decide(sim))
		count += 1
	return sim


func _strokes() -> void:
	var sure := _level("hard").duplicate() as BadmintonAIParams
	sure.mistake_chance = 0.0
	sure.pressure_errors = 0.0
	sure.read_error = 0.0
	sure.timing_jitter = 0
	sure.drop_rate = 0.0
	sure.lift_rate = 0.0
	# A high, short shuttle into the middle of its half: it jumps and smashes.
	var smasher := sure.duplicate() as BadmintonAIParams
	smasher.smash_rate = 1.0
	var smashes := 0
	for seed_value in 6:
		var sim := _one_stroke(smasher, Vector2(300, 60), Vector2(380, -500), 10 + seed_value)
		smashes += int(sim.last_hitter == 1 and sim.last_shot == &"jump_smash")
	check(smashes >= 5, "It jumps to smash a high shuttle near the net (%d of 6)" % smashes)
	# With no taste for smashes it plays an overhead stroke, and times it well.
	var calm := sure.duplicate() as BadmintonAIParams
	calm.smash_rate = 0.0
	var overheads := 0
	var perfect := 0
	for seed_value in 6:
		var sim := _one_stroke(calm, Vector2(200, 80), Vector2(700, -700), 20 + seed_value)
		overheads += int(sim.last_hitter == 1 and sim.last_shot in [&"clear", &"drive"])
		perfect += int(sim.last_grade == BadmintonMatch.Grade.PERFECT)
	check(overheads == 6 and perfect >= 5, "Otherwise a clear or a drive, on the sweet band (%d, %d of 6)" % [overheads, perfect])
	# It drops when it likes to, more so while the rival stands deep.
	var dropper := calm.duplicate() as BadmintonAIParams
	dropper.drop_rate = 1.0
	var drops := 0
	for seed_value in 6:
		var sim := _one_stroke(dropper, Vector2(200, 80), Vector2(700, -700), 30 + seed_value, 60.0)
		drops += int(sim.last_hitter == 1 and sim.last_shot == &"drop")
	check(drops >= 5, "With the rival deep it plays a drop (%d of 6)" % drops)
	# A fast, low shuttle leaves no time for an overhead stroke: it lifts or scrambles, but gets it back.
	var low := _one_stroke(calm, Vector2(260, 200), Vector2(900, 100), 41)
	check(low.last_hitter == 1 and low.last_shot in [&"lift", &"save", &"drop"], "It digs out a fast, low shuttle (%s)" % low.last_shot)


## A shuttle it reads as well out is left to fall; the easy level plays everything.
func _leaves_outs() -> void:
	var sharp := _level("normal").duplicate() as BadmintonAIParams
	sharp.read_error = 0.0
	sharp.mistake_chance = 0.0
	sharp.pressure_errors = 0.0
	var sim := BadmintonMatch.new()
	sim.put_in_play(Vector2(250, 120), Vector2(1700, -500), 0)
	var land := BadmintonFlight.landing(sim.shuttle, sim.velocity, sim.params, BadmintonMatch.FLOOR)
	check(land.x > BadmintonMatch.LINE_RIGHT + sharp.leave_margin, "The test's shuttle is going out (%.1f)" % land.x)
	var ai := BadmintonAI.new(sharp, 1, 5)
	var swings := record(sim.event)
	var count := 0
	while sim.phase == Phase.RALLY and count < 600:
		sim.step(0, ai.decide(sim))
		count += 1
	var mine := swings.filter(func(e: Array) -> bool: return e[0] == &"swing" and e[1] == 1)
	check(mine.is_empty() and sim.point_winner == 1 and sim.point_reason == &"out", "It leaves a shuttle that is going out")
	check(_level("easy").leave_margin > 1000.0, "The easy level plays everything")


## The flight the match foretells is the one that comes: into the mesh, off the tape, under the net and clear of it.
func _forecast() -> void:
	# [from, speed, whether the net stops it]
	for case: Array in [[Vector2(220, 260), Vector2(700, 0), true], [Vector2(250, 246), Vector2(400, -40), true],
			[Vector2(280, 242), Vector2(700, 0), false], [Vector2(240, 290), Vector2(900, 0), true],
			[Vector2(200, 80), Vector2(700, -700), false], [Vector2(250, 120), Vector2(1700, -500), false]]:
		for seat in 2:
			var sim := BadmintonMatch.new()
			var from: Vector2 = case[0]
			var speed: Vector2 = case[1]
			if seat == 1:
				from.x = BadmintonMatch.WIDTH - from.x
				speed.x = -speed.x
			# The other side stands where it cannot meet it: nobody presses a key.
			sim.put_in_play(from, speed, seat)
			var flight := sim.forecast()
			var points: PackedVector2Array = flight.points
			var worst := 0.0
			var count := 0
			while sim.phase == Phase.RALLY and count < points.size():
				sim.step(0, 0)
				worst = maxf(worst, sim.shuttle.distance_to(points[count]))
				count += 1
			check(sim.phase != Phase.RALLY and count == points.size() and worst < 0.01, "The forecast from %s at %s is the flight (off by %.2f px)" % [from, speed, worst])
			check_eq(flight.dead, case[2], "And tells whether the net stops it")
			check(sim.landed_at.distance_to(points[points.size() - 1]) <= 2.0, "The mark is where it lands")


## A shuttle the net will stop is nobody's to play: the computer does not run or swing for it.
func _leaves_dead() -> void:
	for case: Array in [[Vector2(220, 180), Vector2(420, 60)], [Vector2(240, 290), Vector2(900, 0)]]:
		var moved := 0.0
		var swings := 0
		for seed_value in 8:
			var sim := BadmintonMatch.new()
			sim.put_in_play(case[0], case[1], 0)
			var seen := record(sim.event)
			var ai := BadmintonAI.new(_level("easy"), 1, 60 + seed_value)
			ai.params = ai.params.duplicate() as BadmintonAIParams
			ai.params.reaction_ticks = 0
			check(sim.forecast().dead, "The net will stop this one")
			var home := sim.players[1].feet.x
			var count := 0
			while sim.phase == Phase.RALLY and count < 600:
				sim.step(0, ai.decide(sim))
				moved = maxf(moved, absf(sim.players[1].feet.x - home))
				count += 1
			swings += seen.filter(func(e: Array) -> bool: return e[0] in [&"swing", &"slide"] and e[1] == 1).size()
		check(moved <= 6.0 and swings == 0, "The computer lets a shuttle the net stops fall (moved %.1f px, %d swings)" % [moved, swings])


func _idle_phases() -> void:
	var sim := BadmintonMatch.new(BadmintonMatch.PARAMS, 0, true)
	var ai := BadmintonAI.new(_level("hard"), 1, 3)
	var pressed := 0
	for i in sim.params.countdown_ticks - 1:
		pressed |= ai.decide(sim)
		sim.step(0, 0)
	check_eq(pressed, 0, "It presses nothing during the 3-2-1")
	var done := _play(_level("hard"), null, 9)
	check(done.phase == Phase.FINISHED and done.winner == 0 and done.score[1] == 0, "It beats a seat that never presses a key")
	check_eq(BadmintonAI.new(_level("hard"), 0, 9).decide(done), 0, "It presses nothing once the match is over")
	# It serves by itself, after a short wait.
	var serving := BadmintonMatch.new(BadmintonMatch.PARAMS, 1)
	var server := BadmintonAI.new(_level("normal"), 1, 4)
	var count := 0
	while serving.phase == Phase.SERVE and count < 120:
		serving.step(0, server.decide(serving))
		count += 1
	check(serving.phase == Phase.RALLY and count >= server.params.serve_wait_min and count <= server.params.serve_wait_max + 2,
			"It serves after a short wait (%d ticks)" % count)


## The harder level wins: twelve seeds on each side of the net.
func _ranking() -> void:
	for pair: Array in [["hard", "easy"], ["normal", "easy"], ["hard", "normal"]]:
		var wins := 0
		var finished := 0
		for game in 24:
			var flip := game % 2 == 1
			var sim := _play(_level(pair[1] if flip else pair[0]), _level(pair[0] if flip else pair[1]), 700 + game * 11, game % 2)
			finished += int(sim.phase == Phase.FINISHED)
			wins += int(sim.winner == (1 if flip else 0))
		check_eq(finished, 24, "%s against %s: every match ends" % [pair[0], pair[1]])
		check(wins >= 18, "%s beats %s (%d of 24)" % [pair[0], pair[1], wins])
