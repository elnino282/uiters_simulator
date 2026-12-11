extends SceneTreeTest
## godot --headless --path game --script res://tests/pingpong_ai_test.gd
## The computer at table tennis (PD-104), playing itself without a scene: every match ends, a serve is never a fault,
## a stronger level rallies longer and beats a weaker one, the same seed plays the same match.

const PARAMS: PingpongParams = preload("res://data/minigames/pingpong/match.tres")
const MATCHES := 6
const LIMIT := 60 * 60 * 10


func run_tests() -> void:
	var easy := _play(&"easy", &"easy")
	var normal := _play(&"normal", &"normal")
	var hard := _play(&"hard", &"hard")
	for played: Dictionary in [easy, normal, hard]:
		check_eq(played.finished, MATCHES, "%s against itself: every match ends" % played.name)
		check_eq(played.serve_faults, 0, "%s never faults a serve" % played.name)
	check(easy.rally >= 1.5 and easy.rally < normal.rally and normal.rally < hard.rally and hard.rally < 40.0,
			"A stronger level rallies longer (%.1f, %.1f, %.1f strokes a point)" % [easy.rally, normal.rally, hard.rally])
	var up := _play(&"easy", &"normal")
	check(up.wins[1] > up.wins[0], "Vừa beats Dễ (%s)" % [up.wins])
	up = _play(&"normal", &"hard")
	check(up.wins[1] > up.wins[0], "Khó beats Vừa (%s)" % [up.wins])
	var again := _play(&"normal", &"normal")
	check(again.ticks == normal.ticks and again.wins == normal.wins, "The same seeds play the same matches")
	check(true, "Ran to the end")


func _play(first: StringName, second: StringName) -> Dictionary:
	var wins := [0, 0]
	var counts := {"faults": 0, "points": 0, "strokes": 0, "ticks": 0, "finished": 0}
	for number in MATCHES:
		var game := PingpongMatch.new(PARAMS, number % 2)
		game.point_scored.connect(func(_seat: int, reason: StringName) -> void:
			if game.rules.strokes == 1 and reason != PingpongMatch.DOUBLE_BOUNCE and reason != PingpongMatch.WINNER:
				counts.faults += 1)
		var near := PingpongAI.new(0, PARAMS, load("res://data/minigames/pingpong/ai_%s.tres" % first) as PingpongAIParams, 100 + number)
		var far := PingpongAI.new(1, PARAMS, load("res://data/minigames/pingpong/ai_%s.tres" % second) as PingpongAIParams, 200 + number)
		for tick in LIMIT:
			if game.is_over():
				break
			game.step(near.input(game), far.input(game))
		if game.is_over():
			counts.finished += 1
			wins[game.winner] += 1
		counts.ticks += game.tick
		counts.points += game.score[0] + game.score[1]
		counts.strokes += game.stats[0].strokes + game.stats[1].strokes
	return {"name": first, "wins": wins, "finished": counts.finished, "serve_faults": counts.faults, "ticks": counts.ticks,
			"rally": float(counts.strokes) / maxi(counts.points, 1)}
