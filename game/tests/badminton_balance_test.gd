extends SceneTreeTest
## godot --headless --path game --script res://tests/badminton_balance_test.gd
## Balance of UIT Badminton (PD-074), measured on series of whole matches between two computer players with fixed
## seeds: how long a rally lasts, which strokes are played, how the racket meets the shuttle and how points end.
## It also plays two plan-less players against the easy level, one that presses the swing key blindly and one that
## swings once as the shuttle comes within reach: the stamina makes the blind one lose.
## Three one-minded ways to play (dropping at the net, driving from the middle, moving the rival near and far) meet each
## other: none may be the answer to everything.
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
	for series: Dictionary in [easy, normal, hard]:
		print("%s: per match whiffs %.1f, slides %.1f, saves %.1f, tired %.1f" % [series.name, series.stats[&"whiffs"] / float(GAMES),
				series.stats[&"slides"] / float(GAMES), series.stats[&"saves"] / float(GAMES), series.stats[&"tired"] / float(GAMES)])
	check(normal.stats[&"slides"] > 0 and normal.stats[&"saves"] > 0, "The computer slides, and some slides save the shuttle")
	check(hard.stats[&"tired"] <= easy.stats[&"tired"] + GAMES, "The hard level keeps its breath better than it spends it")
	# No spamming: blind swinging tires a player out and loses to swinging once, in time.
	var blind := _plain(true)
	var timed := _plain(false)
	for bot: Dictionary in [blind, timed]:
		print("%s: %d points to %d, whiffs %d, tired %d, hits %d" % [bot.name, bot.points, bot.against, bot.whiffs, bot.tired, bot.hits])
	check(blind.tired >= GAMES, "A blind swinger runs out of breath every match (%d times in %d)" % [blind.tired, GAMES])
	check(timed.tired * 4 <= blind.tired, "A timed swinger keeps its breath (%d times tired)" % timed.tired)
	check(timed.points * 2 >= blind.points * 3, "Timing wins more points than blind swinging (%d against %d)" % [timed.points, blind.points])
	check(blind.whiffs >= timed.whiffs * 3, "Blind swinging is mostly air (%d whiffs against %d)" % [blind.whiffs, timed.whiffs])
	_policies()
	check(true, "Ran to the end")


func _level(id: String) -> BadmintonAIParams:
	return load("res://data/minigames/badminton/ai_%s.tres" % id) as BadmintonAIParams


## GAMES whole matches of `left` against `right`, alternating the first server.
func _series(left: String, right: String) -> Dictionary:
	var out := {"name": "%s v %s" % [left, right], "finished": 0, "wins": [0, 0], "shots": {}, "grades": [0, 0, 0, 0],
			"reasons": {}, "rallies": 0, "hits": 0, "longest": 0, "ticks": 0, "stats": {&"whiffs": 0, &"slides": 0, &"saves": 0, &"tired": 0}}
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
		for seat in 2:
			for key: StringName in out.stats:
				out.stats[key] += int(sim.stats[seat][key])
		if sim.phase == Phase.FINISHED:
			out.finished += 1
			out.wins[sim.winner] += 1
	out["rally"] = float(out.hits) / maxi(out.rallies, 1)
	out["seconds"] = out.ticks / 60.0 / GAMES
	return out


## The keys of a player with no plan on `seat`: it runs under the shuttle and either presses the swing key every other
## tick (`blind`) or once, as the shuttle comes within its reach.
func _plain_keys(sim: BadmintonMatch, seat: int, blind: bool) -> int:
	var me := sim.players[seat]
	var rules := sim.params
	if sim.phase == Phase.SERVE:
		return BadmintonPlayer.Action.SWING if sim.server == seat and sim.serve_ticks % 30 == 29 else 0
	if sim.phase != Phase.RALLY:
		return 0
	var keys := 0
	var land := BadmintonFlight.landing(sim.shuttle, sim.velocity, rules, BadmintonMatch.FLOOR).x
	var mine := (land - BadmintonMatch.NET_X) * me.side < 0.0
	var spot := land - me.side * 20.0 if mine else BadmintonMatch.NET_X - me.side * (BadmintonMatch.NET_X - BadmintonMatch.HOME)
	if absf(spot - me.feet.x) > 6.0:
		keys |= BadmintonPlayer.Action.RIGHT if spot > me.feet.x else BadmintonPlayer.Action.LEFT
	if blind:
		return keys | (BadmintonPlayer.Action.SWING if sim.ticks % 2 == 0 else 0)
	if sim.last_hitter == seat or me.swing_tick > 0:
		return keys
	var ahead := BadmintonFlight.path(sim.shuttle, sim.velocity, rules, BadmintonMatch.FLOOR, rules.windup_ticks + 2)
	var rel: Vector2 = ahead[ahead.size() - 1] - me.chest()
	if rel.length() >= rules.reach_min + 8.0 and rel.length() <= rules.reach_max - 4.0 and rel.x * me.side > -20.0:
		keys |= BadmintonPlayer.Action.SWING
	return keys


## A computer player of the normal level that plays one way: &"net" waits close and drops, &"mid" only drives, &"far"
## drops on a deep rival and clears over a near one.
func _policy(kind: StringName, seat: int, seed_value: int) -> BadmintonAI:
	var tuning := _level("normal").duplicate() as BadmintonAIParams
	tuning.drop_rate = {&"net": 2.0, &"mid": 0.0, &"far": 0.5}[kind]
	tuning.clear_share = 1.0 if kind == &"far" else 0.0
	var ai := BadmintonAI.new(tuning, seat, seed_value)
	if kind == &"net":
		ai._home = BadmintonMatch.NET_X - ai.side * 90.0
	return ai


func _policies() -> void:
	var wins := {&"net": 0, &"mid": 0, &"far": 0}
	for pair: Array in [[&"net", &"mid"], [&"net", &"far"], [&"mid", &"far"]]:
		for game in GAMES * 2:
			var names: Array = pair if game % 2 == 0 else [pair[1], pair[0]]
			var sim := BadmintonMatch.new(BadmintonMatch.PARAMS, (game / 2) % 2)
			var a := _policy(names[0], 0, 700 + game * 11)
			var b := _policy(names[1], 1, 1700 + game * 11)
			var count := 0
			while sim.phase != Phase.FINISHED and count < TICK_CAP:
				sim.step(a.decide(sim), b.decide(sim))
				count += 1
			if sim.winner >= 0:
				wins[names[sim.winner]] += 1
	print("policies, wins of %d: %s" % [GAMES * 4, wins])
	for kind: StringName in wins:
		check(wins[kind] * 100 <= GAMES * 4 * 80, "Playing only %s is not the answer to everything (%d of %d)" % [kind, wins[kind], GAMES * 4])


## GAMES matches of a plan-less player against the easy level, half on each seat.
func _plain(blind: bool) -> Dictionary:
	var out := {"name": "blind swinger" if blind else "timed swinger", "points": 0, "against": 0, "whiffs": 0, "tired": 0, "hits": 0}
	for game in GAMES:
		var seat := game % 2
		var sim := BadmintonMatch.new(BadmintonMatch.PARAMS, game % 2)
		var rival := BadmintonAI.new(_level("easy"), 1 - seat, 900 + game * 11)
		var count := 0
		while sim.phase != Phase.FINISHED and count < TICK_CAP:
			var mine := _plain_keys(sim, seat, blind)
			var theirs := rival.decide(sim)
			sim.step(mine if seat == 0 else theirs, theirs if seat == 0 else mine)
			count += 1
		out.points += sim.score[seat]
		out.against += sim.score[1 - seat]
		out.whiffs += int(sim.stats[seat][&"whiffs"])
		out.tired += int(sim.stats[seat][&"tired"])
		out.hits += int(sim.stats[seat][&"hits"])
	return out
