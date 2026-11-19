extends SceneTree
## godot --headless --path game --fixed-fps 60 --script res://tests/football_ai_test.gd
## The head-football computer player (PD-066): every level plays, matches repeat by seed, shots go forward, and the
## levels are ordered.

const LEVELS: Array[StringName] = [&"easy", &"normal", &"hard"]

var checks := 0
var failures := 0


func _init() -> void:
	_levels_play()
	_repeatable()
	_shots_go_forward()
	_beats_a_statue()
	_hard_beats_easy()
	print("FOOTBALL_AI_TEST: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)


func _params(level: StringName) -> FootballAIParams:
	return load("res://data/minigames/head_football/ai_%s.tres" % level) as FootballAIParams


func _campus_match() -> FootballMatch:
	return FootballMatch.new(FootballMatch.VariantMode.WOW, FootballMatch.Scenario.MATCH, false, true,
			FootballMatch.PARAMS, true)


## Plays a whole match; null for a seat stands still. Returns [score, kicks per seat, ticks moved per seat].
func _play(left_level: StringName, right_level: StringName, rng_seed: int) -> Array:
	var sim := _campus_match()
	var ais: Array = [null, null]
	for seat in 2:
		var level: StringName = [left_level, right_level][seat]
		if not level.is_empty():
			ais[seat] = FootballAI.new(_params(level), seat, rng_seed * 100 + seat)
	var kicks := [0, 0]
	var moved := [0, 0]
	sim.contact.connect(func(kind: StringName, seat: int) -> void:
		if kind == &"kick" and seat >= 0:
			kicks[seat] += 1)
	while sim.phase != FootballMatch.Phase.FINISHED:
		var keys := [0, 0]
		for seat in 2:
			if ais[seat] != null:
				keys[seat] = (ais[seat] as FootballAI).decide(sim)
				if keys[seat] & (FootballPlayer.Action.LEFT | FootballPlayer.Action.RIGHT):
					moved[seat] += 1
		sim.step(keys[0], keys[1])
	return [sim.score, kicks, moved]


func _levels_play() -> void:
	for level in LEVELS:
		var params := _params(level)
		check(params != null and params.level_id == level, "Level %s loads" % level)
		var result := _play(level, level, 3)
		check(result[2][0] > 600 and result[2][1] > 600, "%s moves through a whole match: %s" % [level, result[2]])
		check(result[1][0] + result[1][1] > 0, "%s kicks the ball: %s" % [level, result[1]])
	check(_params(&"easy").reaction_ticks > _params(&"normal").reaction_ticks
			and _params(&"normal").reaction_ticks > _params(&"hard").reaction_ticks, "Harder levels react sooner")


func _repeatable() -> void:
	var first := _play(&"normal", &"hard", 11)
	var again := _play(&"normal", &"hard", 11)
	check(first[0] == again[0] and first[1] == again[1], "The same seed plays the same match")


func _shots_go_forward() -> void:
	for seat in 2:
		var side := 1 if seat == 0 else -1
		var sim := _campus_match()
		sim.phase = FootballMatch.Phase.LIVE
		var ai := FootballAI.new(_params(&"hard"), seat, 5)
		var me := sim.players[seat]
		me.feet.x = FootballMatch.WIDTH * 0.5 + side * 60
		sim.players[1 - seat].feet.x = FootballMatch.WIDTH * 0.5 - side * 250
		sim.ball = me.feet + Vector2(side * 30, -FootballMatch.BALL)
		var shots: Array[Vector2] = []
		sim.contact.connect(func(kind: StringName, who: int) -> void:
			if kind == &"kick" and who == seat:
				shots.append(sim.velocity))
		for tick in 120:
			var keys := ai.decide(sim)
			sim.step(keys if seat == 0 else 0, keys if seat == 1 else 0)
			if not shots.is_empty():
				break
		check(not shots.is_empty() and shots[0].x * side > 0,
				"The AI shoots toward the rival's goal (seat %d): %s" % [seat, shots])


func _beats_a_statue() -> void:
	for level in LEVELS:
		var goals := PackedInt32Array([0, 0])
		for rng_seed in [7, 8, 9]:
			var result := _play(&"", level, rng_seed)
			goals[0] += result[0][0]
			goals[1] += result[0][1]
		check(goals[1] > goals[0], "%s outscores a player who stands still over three matches: %s" % [level, goals])


func _hard_beats_easy() -> void:
	var hard := 0
	var easy := 0
	for rng_seed in range(1, 7):
		var a := _play(&"hard", &"easy", rng_seed)
		var b := _play(&"easy", &"hard", rng_seed)
		hard += a[0][0] + b[0][1]
		easy += a[0][1] + b[0][0]
	check(hard > easy * 2, "Khó scores more than twice as many goals as Dễ over six seeds each side: %d-%d" % [hard, easy])
