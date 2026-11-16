extends SceneTreeTest
## godot --headless --path game --script res://tests/basketball_ai_test.gd
## G8: the computer player (BasketballAI) and its three levels. The levels are data (reaction 400 / 250 / 150 ms).
## An AI never stands idle: with the ball against a standing opponent it walks in and scores; without it, it goes to
## the holder and takes the ball; it stands still only during an inbound. Whole matches of AI against AI end with a
## winner, at every level, 1v1 and 2v2 (with passes), and repeat exactly with the same seeds. Khó beats Dễ.

const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")
const LEVELS: Array[StringName] = [&"easy", &"normal", &"hard"]


func run_tests() -> void:
	_test_levels()
	_test_never_idle()
	_test_matches()
	_test_levels_differ()


func _level(id: StringName) -> AIParams:
	return load("res://data/minigames/basketball/ai_%s.tres" % id)


func _test_levels() -> void:
	var names := {&"easy": "Dễ", &"normal": "Vừa", &"hard": "Khó"}
	var reaction := {&"easy": 24, &"normal": 15, &"hard": 9}
	var last: AIParams = null
	for id in LEVELS:
		var level := _level(id)
		check(level != null and level.level_id == id and level.display_name == names[id], "%s is a level named %s" % [id, names[id]])
		check_eq(level.reaction_ticks, reaction[id], "%s reacts after %d ms" % [id, reaction[id] * 1000 / 60])
		if last != null:
			check(level.think_ticks < last.think_ticks and level.timing_spread < last.timing_spread and level.speed >= last.speed
					and level.steal_rate > last.steal_rate and level.block_rate > last.block_rate, "%s is sharper than %s" % [id, last.level_id])
		last = level


## Plays `ticks` with a computer player on every seat in `ai_seats` (level by seat) and nobody on the others.
func _play(sim: MatchSim, players: Dictionary, ticks: int) -> void:
	for tick in ticks:
		var row: Array[Intent] = []
		for seat in sim.athletes.size():
			row.append((players[seat] as BasketballAI).decide(sim) if players.has(seat) else null)
		sim.step(row)
		if sim.rules.is_over():
			return


func _test_never_idle() -> void:
	for id in LEVELS:
		# The AI (seat 0, team 0) has the ball; the opponent stands still.
		var sim := MatchSim.new(PARAMS, 1, 3)
		sim.rules.possession = 0
		sim._setup_inbound(-1)
		var ai := BasketballAI.new(_level(id), 0, 11)
		check_eq(ai.decide(sim).encode(), Intent.new().encode(), "%s: stands still during the inbound" % id)
		var start := sim.athletes[0].pos
		var events := record(sim.event)
		_play(sim, {0: ai}, PARAMS.inbound_ticks + 120)
		check(sim.athletes[0].pos.distance_to(start) > 100.0 and sim.athletes[0].pos.x > start.x, "%s: with the ball it goes at the hoop" % id)
		_play(sim, {0: ai}, 2400)
		check(sim.rules.score[0] >= 2, "%s: and scores against a standing opponent (%d points in 40 s)" % [id, sim.rules.score[0]])
		check(events.any(func(entry: Array) -> bool: return entry[1] == &"shot" or entry[1] == &"dunk"), "%s: by shooting or dunking" % id)

		# The opponent (seat 0) has the ball and stands still; the AI (seat 1) comes and takes it.
		var chase := MatchSim.new(PARAMS, 1, 3)
		chase.rules.possession = 0
		chase._setup_inbound(-1)
		var thief := BasketballAI.new(_level(id), 1, 12)
		var away := chase.athletes[1].pos.distance_to(chase.athletes[0].pos)
		var taken := record(chase.event)
		_play(chase, {1: thief}, PARAMS.inbound_ticks + 150)
		check(chase.holder == 1 or chase.athletes[1].pos.distance_to(chase.athletes[0].pos) < away * 0.5, "%s: without the ball it goes to the holder" % id)
		_play(chase, {1: thief}, 1800)
		check(taken.any(func(entry: Array) -> bool: return entry[1] == &"steal" and entry[2] == 1), "%s: and takes the ball from a standing holder" % id)


## A whole match of computer players; returns the MatchSim and the event kinds counted.
func _match(level_a: StringName, level_b: StringName, size: int, rng_seed: int, ticks: int = 9000) -> Array:
	var sim := MatchSim.new(PARAMS, size, rng_seed)
	var counts := {}
	sim.event.connect(func(_tick: int, kind: StringName, _a: int, _b: int) -> void: counts[kind] = counts.get(kind, 0) + 1)
	var players := {}
	for seat in size * 2:
		players[seat] = BasketballAI.new(_level(level_a if seat < size else level_b), seat, rng_seed * 100 + seat)
	_play(sim, players, ticks)
	return [sim, counts]


func _test_matches() -> void:
	for id in LEVELS:
		for size: int in [1, 2]:
			var played := _match(id, id, size, 7)
			var sim: MatchSim = played[0]
			var counts: Dictionary = played[1]
			var label := "%s %dv%d" % [id, size, size]
			check(sim.rules.is_over() and sim.rules.winner >= 0 and sim.rules.score[sim.rules.winner] >= PARAMS.win_score,
					"%s: a match of computer players ends with a winner (%s after %d s)" % [label, sim.rules.score, sim.tick / 60])
			check(int(counts.get(&"shot", 0)) + int(counts.get(&"dunk", 0)) >= 6, "%s: they shoot" % label)
			check(sim.rules.score[0] > 0 and sim.rules.score[1] > 0 or id == &"hard", "%s: both sides score" % label)
			if size == 2:
				check(int(counts.get(&"pass", 0)) >= 1, "%s: teammates pass" % label)
			var again: MatchSim = _match(id, id, size, 7)[0]
			check(again.snapshot() == sim.snapshot(), "%s: the same seeds play the same match" % label)


func _test_levels_differ() -> void:
	for size: int in [1, 2]:
		var hard := 0
		var easy := 0
		for rng_seed in 4:
			var first: MatchSim = _match(&"hard", &"easy", size, rng_seed + 1)[0]
			var second: MatchSim = _match(&"easy", &"hard", size, rng_seed + 1)[0]
			hard += first.rules.score[0] + second.rules.score[1]
			easy += first.rules.score[1] + second.rules.score[0]
		check(hard > easy * 2, "%dv%d: Khó beats Dễ over eight matches (%d to %d)" % [size, size, hard, easy])
	var normal := 0
	var easy_points := 0
	for rng_seed in 4:
		var played: MatchSim = _match(&"normal", &"easy", 1, rng_seed + 1)[0]
		normal += played.rules.score[0]
		easy_points += played.rules.score[1]
	check(normal > easy_points, "1v1: Vừa beats Dễ over four matches (%d to %d)" % [normal, easy_points])
