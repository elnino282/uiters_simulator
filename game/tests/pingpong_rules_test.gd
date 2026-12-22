extends SceneTreeTest
## godot --headless --path game --script res://tests/pingpong_rules_test.gd
## The table-tennis rules (PD-104): the verdict on each thing the ball does in a rally, the rule a match file can turn
## off (a serve's bounce on its own half), who may strike and when, who serves, when a match is decided, and a whole match
## played by serves nobody returns: points, the pause, the serve changing hands, the end, the statistics, giving up.

const PARAMS: PingpongParams = preload("res://data/minigames/pingpong/match.tres")
const NOBODY := PingpongRules.NOBODY
const DT := PingpongSim.DT


func run_tests() -> void:
	_verdicts()
	_options()
	_turns()
	_server()
	_decides()
	_match()
	_return()
	_forfeit()
	check(true, "Ran to the end")


func _rally(params: PingpongParams = PARAMS) -> PingpongRules:
	var rules := PingpongRules.new(params)
	rules.begin()
	return rules


func _verdicts() -> void:
	# The table of verdicts, without the serve's own bounce (_options has it).
	var plain := PARAMS.duplicate() as PingpongParams
	plain.serve_own_bounce = false
	var rules := _rally(plain)
	check_eq(rules.bounced(0), NOBODY, "A bounce before any stroke decides nothing")
	check_eq(rules.lost(), NOBODY, "Nor does the floor")
	rules.struck(0)
	check(rules.serving and rules.strokes == 1, "The first stroke is counted as the serve")
	check_eq(rules.bounced(1), NOBODY, "A first bounce on the receiver's half: play on")
	rules.struck(1)
	check(not rules.serving and rules.striker == 1 and rules.bounces == 0, "The return is not a serve")
	check_eq(rules.bounced(0), NOBODY, "It bounces on the first seat's half")
	check_eq(rules.bounced(0), 1, "A second bounce there: the striker's point")

	rules = _rally(plain)
	rules.struck(0)
	check_eq(rules.bounced(0), 1, "A stroke onto one's own half: the other seat's point")
	rules = _rally(plain)
	rules.struck(1)
	check_eq(rules.lost(), 0, "A stroke that meets no table: the other seat's point")
	rules = _rally(plain)
	rules.struck(1)
	rules.bounced(0)
	check_eq(rules.lost(), 1, "A ball that leaves after its bounce on the receiver's half: the striker's point")
	rules = _rally(plain)
	rules.struck(0)
	rules.bounced(1)
	rules.struck(1)
	check_eq(rules.strokes, 2, "Strokes are counted")
	rules.restore(_rally(plain).snapshot())
	check(rules.striker == NOBODY and rules.strokes == 0, "A snapshot restores the rally")


func _options() -> void:
	var own := PARAMS.duplicate() as PingpongParams
	own.serve_own_bounce = true
	check(PARAMS.serve_own_bounce, "The match is played with the serve's own bounce")
	var rules := _rally(own)
	rules.struck(0)
	check_eq(rules.bounced(0), NOBODY, "With the option, a serve bounces on its own half first")
	check_eq(rules.bounced(0), 1, "But only once")
	rules = _rally(own)
	rules.struck(0)
	check_eq(rules.bounced(1), 1, "With the option, a serve straight onto the far half is a fault")
	rules = _rally(own)
	rules.struck(0)
	rules.bounced(0)
	check_eq(rules.bounced(1), NOBODY, "Own half, then the far half: a good serve")
	rules.struck(1)
	check_eq(rules.bounced(1), 0, "The option is for the serve only")


## Only the receiver strikes, and only after the bounce on its half: no volley, no second stroke, no early one.
func _turns() -> void:
	var rules := _rally()
	check(not rules.may_strike(0) and not rules.may_strike(1), "Before the serve nobody returns")
	rules.struck(0)
	rules.bounced(0)
	check(not rules.may_strike(0) and not rules.may_strike(1), "Nor while the serve is on its way")
	rules.bounced(1)
	check(rules.may_strike(1) and not rules.may_strike(0), "After its bounce there the receiver may, the server may not")
	rules.struck(1)
	check(not rules.may_strike(1) and not rules.may_strike(0), "A stroke is over once struck")
	# A paddle at the net that covers every ball as soon as it has crossed: the ball goes by it to its bounce.
	for depth: float in [0.2, 0.5, 0.9]:
		var game := PingpongMatch.new(PARAMS)
		var early := 0
		for tick in 400:
			var before := game.rules.bounces
			var ball := game.sim.position
			var net := PingpongInput.pack(-ball.x, clampf(PARAMS.cover_point(1, ball).y + 0.03 * (tick % 4), 0.15, depth))
			game.step(_swing(tick, 0, 4.0) if game.phase == PingpongMatch.Phase.SERVE else PingpongInput.pack(-1.2, 2.2), net)
			if game.sim.hitter == 1 and game.rules.strokes == 2 and before == 0:
				early += 1
			if game.phase == PingpongMatch.Phase.POINT:
				break
		check_eq(early, 0, "A paddle at the net (%.1f m) does not take the ball before its bounce" % depth)


func _server() -> void:
	var order: Array[int] = []
	for played in 8:
		order.append(PARAMS.server_at(0, played, 0))
	check_eq(order, [0, 0, 1, 1, 0, 0, 1, 1] as Array[int], "The serve changes hands every two points")
	check_eq(PARAMS.server_at(1, 3, 1), 1, "Counted from the seat that served first")
	check_eq(PARAMS.server_at(0, 7, 2), PARAMS.server_at(0, 2, 7), "Whoever has the points")
	var close := PARAMS.points_to_win - 1
	var at_close := PARAMS.server_at(0, close, close)
	check(PARAMS.server_at(0, close + 1, close) != at_close and PARAMS.server_at(0, close + 1, close + 1) == at_close,
			"From a point short of winning each, it changes hands every point")


func _decides() -> void:
	check(PARAMS.decides(11, 9) and not PARAMS.decides(11, 10) and not PARAMS.decides(10, 0), "Eleven points, two clear")
	check(PARAMS.decides(13, 11) and not PARAMS.decides(13, 12), "Two clear past eleven")
	check(PARAMS.decides(PARAMS.points_cap, PARAMS.points_cap - 1), "The cap ends it whatever the lead")


## The input of a paddle that waits `wait` ticks from `since`, then swings from depth 1.7 at `speed` toward the net.
func _swing(tick: int, since: int, speed: float, wait: int = 6) -> int:
	var moving := maxf(tick - since - wait, 0.0) * DT
	return PingpongInput.pack(0.0, maxf(1.7 - speed * moving, 0.3), tick == since)


func _match() -> void:
	var game := PingpongMatch.new(PARAMS)
	var points := record(game.point_scored)
	var ends := record(game.finished)
	var away := PingpongInput.pack(-1.2, 2.2)
	var served_at := 0
	var servers: Array[int] = []
	var paused := 0
	for tick in 60 * 240:
		if game.is_over():
			break
		var was := game.phase
		# Each seat serves in its turn and never returns.
		var swing := _swing(tick, served_at, 3.0)
		game.step(swing if game.server == 0 else away, swing if game.server == 1 else away)
		if was == PingpongMatch.Phase.SERVE and game.phase == PingpongMatch.Phase.RALLY:
			servers.append(game.server)
		if game.phase == PingpongMatch.Phase.POINT:
			paused += 1
		if was == PingpongMatch.Phase.POINT and game.phase == PingpongMatch.Phase.SERVE:
			served_at = tick + 1
			check_eq(paused, PARAMS.point_pause_ticks, "The pause after point %d" % points.size())
			paused = 0
			check(is_equal_approx(game.sim.position.y, PARAMS.serve_height) and game.sim.hitter == -1
					and PingpongParams.side_of(game.sim.position.z) == game.server, "The ball waits on the server's half")
	check(game.is_over() and ends.size() == 1, "The match ends, once")
	check_eq(servers.slice(0, 6), [0, 0, 1, 1, 0, 0] as Array[int], "Two serves each")
	check_eq(points.size(), game.score[0] + game.score[1], "One signal a point")
	check(points.all(func(point: Array) -> bool: return point[1] == PingpongMatch.DOUBLE_BOUNCE or point[1] == PingpongMatch.WINNER),
			"Each won by the serve (%s)" % [points.slice(0, 3)])
	check(PARAMS.decides(game.score[game.winner], game.score[1 - game.winner]) and ends[0][0] == game.winner,
			"The winner has a deciding score (%s)" % [game.score])
	check(game.is_decided() and not PingpongMatch.new(PARAMS).is_decided(), "And the match knows its score is one")
	check_eq(game.stats[0].winners + game.stats[1].winners, points.size(), "Every point is a winner in the statistics")
	check(game.stats[0].errors == 0 and game.stats[0].best_rally == 1 and game.stats[0].strokes == servers.count(0),
			"Which count strokes and the longest rally (%s)" % [game.stats])
	var score := game.score.duplicate()
	for tick in 200:
		game.step(away, away)
	check(game.score == score and game.is_over(), "Nothing is scored after the end")


## A serve of seat 0 that seat 1 meets with a still paddle: the block goes back over the net.
func _return() -> void:
	var probe := PingpongMatch.new(PARAMS)
	var away := PingpongInput.pack(-1.2, 2.2)
	var arrival := Vector3.ZERO
	for tick in 300:
		probe.step(_swing(tick, 0, 5.0), away if tick > 0 else away | PingpongInput.FRESH)
		# Where the serve passes the paddle's surface on the far half after its bounce.
		if probe.rules.bounces == 1 and probe.sim.velocity.y < 0.0 and arrival == Vector3.ZERO:
			arrival = probe.sim.position
	check(arrival.z < 0.0, "The serve reaches the far half (%s)" % arrival)
	var game := PingpongMatch.new(PARAMS)
	var cover := PARAMS.cover_point(1, arrival)
	var block := PingpongInput.pack(cover.x, cover.y)
	var reasons := record(game.point_scored)
	for tick in 400:
		game.step(_swing(tick, 0, 5.0) if tick < 60 else away, block if tick > 0 else block | PingpongInput.FRESH)
		if game.phase == PingpongMatch.Phase.POINT:
			break
	check_eq(game.stats[1].strokes, 1, "A paddle held in the ball's way returns it")
	check(game.score == [0, 1] and reasons[0][1] in [PingpongMatch.DOUBLE_BOUNCE, PingpongMatch.WINNER],
			"And the block, left alone, wins the point (%s, %s)" % [game.score, reasons])
	check_eq(game.stats[0].best_rally, 2, "A rally of two strokes")


func _forfeit() -> void:
	var game := PingpongMatch.new(PARAMS)
	var points := record(game.point_scored)
	game.forfeit(0)
	check(game.is_over() and game.winner == 1 and points == [[1, PingpongMatch.FORFEIT]], "Giving up loses the match")
	game.forfeit(1)
	check_eq(game.winner, 1, "Once")
