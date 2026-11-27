extends SceneTreeTest
## godot --headless --path game --script res://tests/badminton_balance_test.gd
## Balance of UIT Badminton (PD-074), measured on series of whole matches between two computer players with fixed
## seeds: how long a rally lasts, which strokes are played, how the racket meets the shuttle and how points end.
## The numbers are bounds wide enough for tuning, not targets; docs/BADMINTON.md records the measured values.

const Phase = BadmintonMatch.Phase
const Grade = BadmintonMatch.Grade
const TICK_CAP := 60000
const GAMES := 12


func run_tests() -> void:
	var easy := _series("easy", "easy")
	var normal := _series("normal", "normal")
	var hard := _series("hard", "hard")
	for series: Dictionary in [easy, normal, hard]:
		check_eq(series.finished, GAMES, "%s: every match ends within the tick cap" % series.name)
		check(series.seconds > 40.0 and series.seconds < 330.0, "%s: a match lasts %.0f s on average" % [series.name, series.seconds])
		print("%s: rally %.1f (longest %d), match %.0f s, strokes %s, grades L/E/G/P %s, points %s" % [series.name, series.rally,
				series.longest, series.seconds, series.shots, series.grades, series.reasons])
	check(easy.rally >= 3.0 and easy.rally <= 9.0, "Easy rallies are short (%.1f strokes)" % easy.rally)
	check(normal.rally >= 5.0 and normal.rally <= 16.0, "Normal rallies last a while (%.1f strokes)" % normal.rally)
	check(hard.rally >= normal.rally and hard.rally <= 32.0, "Hard rallies are the longest, but end (%.1f strokes)" % hard.rally)
	# Normal against normal is the reference match: every stroke is in use, none takes over, points end in more
	# than one way, and timing matters.
	var strokes: int = 0
	for count: int in normal.shots.values():
		strokes += count
	for shot: StringName in [&"clear", &"drive", &"lift", &"drop", &"jump_smash"]:
		check(int(normal.shots.get(shot, 0)) * 100 >= strokes * 2, "The %s is played (%d of %d)" % [shot, normal.shots.get(shot, 0), strokes])
	check(int(normal.shots.get(&"lift", 0)) * 100 <= strokes * 55, "The lift does not take over")
	var points: int = 0
	for count: int in normal.reasons.values():
		points += count
	var winners := int(normal.reasons.get(&"in", 0))
	check(winners * 100 >= points * 35 and winners * 100 <= points * 90, "Points are won on the floor and lost by errors (%d of %d on the floor)" % [winners, points])
	var grades: Array = normal.grades
	check(grades[Grade.PERFECT] * 100 >= strokes * 20 and grades[Grade.PERFECT] * 100 <= strokes * 70, "Perfect contacts are neither rare nor the rule (%d of %d)" % [
			grades[Grade.PERFECT], strokes])
	check(grades[Grade.EARLY] + grades[Grade.LATE] > 0, "Some contacts are early or late")
	check(absi(normal.wins[0] - normal.wins[1]) <= 8, "Neither side of the net is favoured (%s)" % [normal.wins])
	check(true, "Ran to the end")


func _level(id: String) -> BadmintonAIParams:
	return load("res://data/minigames/badminton/ai_%s.tres" % id) as BadmintonAIParams


## GAMES whole matches of `left` against `right`, alternating the first server.
func _series(left: String, right: String) -> Dictionary:
	var out := {"name": "%s v %s" % [left, right], "finished": 0, "wins": [0, 0], "shots": {}, "grades": [0, 0, 0, 0],
			"reasons": {}, "rallies": 0, "hits": 0, "longest": 0, "ticks": 0}
	for game in GAMES:
		var sim := BadmintonMatch.new(BadmintonMatch.PARAMS, game % 2)
		var a := BadmintonAI.new(_level(left), 0, 100 + game * 7)
		var b := BadmintonAI.new(_level(right), 1, 500 + game * 13)
		sim.event.connect(func(kind: StringName, _seat: int) -> void:
			if kind == &"hit":
				out.shots[sim.last_shot] = int(out.shots.get(sim.last_shot, 0)) + 1
				out.grades[sim.last_grade] += 1
			elif kind == &"point":
				out.reasons[sim.point_reason] = int(out.reasons.get(sim.point_reason, 0)) + 1
				out.rallies += 1
				out.hits += sim.rally_hits
				out.longest = maxi(out.longest, sim.rally_hits))
		var count := 0
		while sim.phase != Phase.FINISHED and count < TICK_CAP:
			sim.step(a.decide(sim), b.decide(sim))
			count += 1
		out.ticks += count
		if sim.phase == Phase.FINISHED:
			out.finished += 1
			out.wins[sim.winner] += 1
	out["rally"] = float(out.hits) / maxi(out.rallies, 1)
	out["seconds"] = out.ticks / 60.0 / GAMES
	return out
