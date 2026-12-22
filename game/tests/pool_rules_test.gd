extends SceneTreeTest
## godot --headless --path game --script res://tests/pool_rules_test.gd
## The rules of pool (PD-102, POOL.md §3): the verdict on a shot as a table of cases, then whole turns on a match:
## the break, the open table, the groups, each foul, the cue ball in hand, the 8, the shot clock, giving up, and the
## snapshot.

const Group = PoolRules.Group
const Foul = PoolRules.Foul
const Outcome = PoolRules.Outcome
const Ending = PoolRules.Ending
const Phase = PoolMatch.Phase
const CUE := PoolSim.CUE
const EIGHT := PoolSim.EIGHT


func run_tests() -> void:
	_groups()
	_verdicts()
	_break_turn()
	_open_table()
	_wrong_ball()
	_no_rail()
	_no_hit()
	_scratch()
	_eight()
	_eight_on_break()
	_clock()
	_forfeit()
	_refused()
	_snapshot()
	_events()
	_practice()
	check(true, "Ran to the end")


func _trace(first: int, rail: bool, potted: Array[int]) -> PoolTrace:
	var trace := PoolTrace.new()
	trace.first_hit = first
	trace.rail_after_hit = rail
	for ball in potted:
		trace.potted.append(ball)
		trace.pockets.append(0)
	return trace


func _groups() -> void:
	check_eq(PoolRules.group_of(1), Group.SOLIDS, "1 is a solid")
	check_eq(PoolRules.group_of(7), Group.SOLIDS, "7 is a solid")
	check_eq(PoolRules.group_of(9), Group.STRIPES, "9 is a stripe")
	check_eq(PoolRules.group_of(15), Group.STRIPES, "15 is a stripe")
	check_eq(PoolRules.group_of(EIGHT), Group.NONE, "The 8 is in no group")
	check_eq(PoolRules.group_of(CUE), Group.NONE, "The cue ball is in no group")
	check_eq(PoolRules.other(Group.SOLIDS), Group.STRIPES, "The other group of solids is stripes")
	check(PoolRules.may_hit(3, Group.NONE, false, false) and PoolRules.may_hit(12, Group.NONE, false, false), "On an open table either group may be met first")
	check(not PoolRules.may_hit(EIGHT, Group.NONE, false, false), "On an open table the 8 may not be met first")
	check(PoolRules.may_hit(EIGHT, Group.NONE, false, true), "On the break any ball may be met first")
	check(PoolRules.may_hit(3, Group.SOLIDS, false, false) and not PoolRules.may_hit(12, Group.SOLIDS, false, false), "A player meets its own group first")
	check(not PoolRules.may_hit(EIGHT, Group.SOLIDS, false, false), "The 8 is not its ball while its group has balls left")
	check(PoolRules.may_hit(EIGHT, Group.SOLIDS, true, false) and not PoolRules.may_hit(12, Group.SOLIDS, true, false), "With its group cleared, only the 8 is")


## [what, group, cleared, breaking, first hit, rail after, potted, foul, again, takes, outcome, ending, respot]
func _verdicts() -> void:
	var cases: Array[Array] = [
		["break, nothing drops", Group.NONE, false, true, 1, true, [], Foul.NONE, false, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["break, a solid drops: shoots again, table still open", Group.NONE, false, true, 1, true, [3], Foul.NONE, true, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["soft break, no ball to a rail", Group.NONE, false, true, 1, false, [], Foul.NO_RAIL, false, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["break, cue ball drops", Group.NONE, false, true, 1, true, [3, CUE], Foul.SCRATCH, false, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["break, the 8 drops: it comes back", Group.NONE, false, true, 1, true, [EIGHT], Foul.NONE, false, Group.NONE, Outcome.NONE, Ending.NONE, true],
		["break, the 8 and a stripe drop", Group.NONE, false, true, 1, true, [EIGHT, 12], Foul.NONE, true, Group.NONE, Outcome.NONE, Ending.NONE, true],
		["break, the 8 and the cue ball drop: a foul, no loss", Group.NONE, false, true, 1, true, [EIGHT, CUE], Foul.SCRATCH, false, Group.NONE, Outcome.NONE, Ending.NONE, true],
		["break, the cue ball meets nothing", Group.NONE, false, true, -1, false, [], Foul.NO_HIT, false, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["open table, a solid drops: solids", Group.NONE, false, false, 2, false, [2], Foul.NONE, true, Group.SOLIDS, Outcome.NONE, Ending.NONE, false],
		["open table, a stripe drops off a solid: stripes", Group.NONE, false, false, 2, false, [11], Foul.NONE, true, Group.STRIPES, Outcome.NONE, Ending.NONE, false],
		["open table, one of each drops: still open, shoots again", Group.NONE, false, false, 2, false, [2, 11], Foul.NONE, true, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["open table, nothing drops, a rail", Group.NONE, false, false, 2, true, [], Foul.NONE, false, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["open table, the 8 first", Group.NONE, false, false, EIGHT, true, [], Foul.WRONG_BALL, false, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["open table, a ball drops with the cue ball: no group", Group.NONE, false, false, 2, true, [2, CUE], Foul.SCRATCH, false, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["open table, the 8 drops: loss", Group.NONE, false, false, 2, true, [EIGHT], Foul.NONE, false, Group.NONE, Outcome.LOSS, Ending.EIGHT_EARLY, false],
		["solids, a solid drops", Group.SOLIDS, false, false, 4, false, [4], Foul.NONE, true, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["solids, only a stripe drops: turn passes", Group.SOLIDS, false, false, 4, false, [13], Foul.NONE, false, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["solids, a solid and a stripe drop", Group.SOLIDS, false, false, 4, false, [13, 5], Foul.NONE, true, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["solids, a stripe first", Group.SOLIDS, false, false, 13, true, [4], Foul.WRONG_BALL, false, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["solids, the 8 first too early", Group.SOLIDS, false, false, EIGHT, true, [], Foul.WRONG_BALL, false, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["solids, no rail and no ball", Group.SOLIDS, false, false, 4, false, [], Foul.NO_RAIL, false, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["solids, a rail and no ball", Group.SOLIDS, false, false, 4, true, [], Foul.NONE, false, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["solids, the cue ball meets nothing", Group.SOLIDS, false, false, -1, false, [], Foul.NO_HIT, false, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["solids, the cue ball drops", Group.SOLIDS, false, false, 4, true, [CUE], Foul.SCRATCH, false, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["solids, the 8 drops early: loss", Group.SOLIDS, false, false, 4, true, [4, EIGHT], Foul.NONE, false, Group.NONE, Outcome.LOSS, Ending.EIGHT_EARLY, false],
		["stripes cleared, the 8 drops: win", Group.STRIPES, true, false, EIGHT, false, [EIGHT], Foul.NONE, false, Group.NONE, Outcome.WIN, Ending.EIGHT, false],
		["stripes cleared, the 8 and the cue ball drop: loss", Group.STRIPES, true, false, EIGHT, false, [EIGHT, CUE], Foul.SCRATCH, false, Group.NONE, Outcome.LOSS, Ending.EIGHT_FOUL, false],
		["stripes cleared, a solid first and the 8 drops: loss", Group.STRIPES, true, false, 3, true, [EIGHT], Foul.WRONG_BALL, false, Group.NONE, Outcome.LOSS, Ending.EIGHT_FOUL, false],
		["stripes cleared, the 8 met, nothing drops, a rail", Group.STRIPES, true, false, EIGHT, true, [], Foul.NONE, false, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["stripes cleared, the 8 met, no rail", Group.STRIPES, true, false, EIGHT, false, [], Foul.NO_RAIL, false, Group.NONE, Outcome.NONE, Ending.NONE, false],
		["stripes cleared, a stripe... a solid first", Group.STRIPES, true, false, 2, true, [], Foul.WRONG_BALL, false, Group.NONE, Outcome.NONE, Ending.NONE, false],
	]
	for case in cases:
		var potted: Array[int] = []
		potted.assign(case[6])
		var verdict := PoolRules.judge(case[1], case[2], case[3], _trace(case[4], case[5], potted))
		check_eq([verdict.foul, verdict.again, verdict.takes, verdict.outcome, verdict.ending, verdict.respot_eight],
				[case[7], case[8], case[9], case[10], case[11], case[12]], "Verdict: %s" % case[0])


## A match past the break with only the balls of `balls` (ball → place) on the table.
func _game(balls: Dictionary, with_clock: bool = false) -> PoolMatch:
	var game := PoolMatch.new(PoolMatch.TABLE, PoolMatch.PARAMS, 1, 0, with_clock)
	for ball in PoolSim.BALLS:
		game.sim.remove(ball)
	for ball: int in balls:
		game.sim.potted[ball] = 0
		check(game.sim.place(ball, balls[ball]), "Ball %d can be placed" % ball)
	game.breaking = false
	game.in_hand = false
	return game


## Steps until the next turn begins or the game ends.
func _play(game: PoolMatch, limit: int = 2400) -> void:
	for tick in limit:
		if game.phase == Phase.AIM or game.phase == Phase.FINISHED:
			return
		game.step()
	check(false, "The shot ends within %d ticks" % limit)


func _shoot_at(game: PoolMatch, target: Vector2, power: float, spin: Vector2 = Vector2.ZERO) -> bool:
	return game.shoot(game.turn, PoolShot.make((target - game.sim.pos[CUE]).normalized(), power, spin))


## The mouth of the bottom right pocket, and a straight pot into it: the cue ball at `back` and the ball at `near`
## from the mouth, on a line that does not run into the opposite corner.
func _line() -> Vector2:
	return (PoolMatch.TABLE.build().pocket_mouths[5] - Vector2(140, 40)).normalized()


func _on_line(from_mouth: float) -> Vector2:
	return PoolMatch.TABLE.build().pocket_mouths[5] - _line() * from_mouth


func _break_turn() -> void:
	var game := PoolMatch.new(PoolMatch.TABLE, PoolMatch.PARAMS, 3, 1)
	check_eq(game.turn, 1, "The breaker has the first turn")
	check(game.breaking and game.in_hand and game.phase == Phase.AIM, "A game opens with the break and the cue ball in hand")
	check_eq(game.groups, PackedInt32Array([Group.NONE, Group.NONE]), "The table is open")
	var head := game.table.head_x()
	check(not game.can_place_cue(1, Vector2(head + 20, 100)), "On the break the cue ball stays behind the head string")
	check(not game.can_place_cue(0, Vector2(head - 20, 100)), "Only the breaker places it")
	check(game.place_cue(1, Vector2(head - 30, 90)) and game.sim.pos[CUE] == Vector2(head - 30, 90), "The breaker puts it down in the kitchen")
	check_eq(game.targets().size(), 15, "On the break every ball may be met")
	check(not game.shoot(0, PoolShot.make(Vector2.RIGHT, 1.0)), "The other seat cannot break")
	check(game.shoot(1, PoolShot.make((game.table.foot_spot() - game.sim.pos[CUE]).normalized(), 1.0)), "The breaker breaks")
	check(game.phase == Phase.MOVING and game.shot_no == 1 and not game.in_hand, "The balls run")
	check(not game.place_cue(1, Vector2(50, 50)), "No placing while the balls run")
	_play(game)
	check(not game.breaking, "The break is played once")
	check_eq(game.groups, PackedInt32Array([Group.NONE, Group.NONE]), "The table is still open after the break")
	check_eq(game.stats[1][&"shots"], 1, "The shot is counted")
	if game.phase == Phase.AIM and game.last_foul == Foul.NONE:
		check_eq(game.turn, 1 if game.trace.potted.size() > 0 else 0, "The breaker shoots again only when a ball dropped")


func _open_table() -> void:
	var game := _game({CUE: _on_line(170), 2: _on_line(90), 11: Vector2(100, 60), 12: Vector2(60, 180), 5: Vector2(200, 60), EIGHT: Vector2(300, 40)})
	check(game.may_hit(2) and game.may_hit(11) and not game.may_hit(EIGHT), "Open table: both groups may be met, the 8 may not")
	check(not game.can_place_cue(0, Vector2(50, 50)), "No moving the cue ball without it in hand")
	check(_shoot_at(game, PoolAim.ghost(game.sim, 2, game.table.pocket_mouths[5]), 0.4), "Seat 0 shoots the 2 at the corner")
	_play(game)
	check(not game.sim.on_table(2), "The 2 drops")
	check_eq(game.groups, PackedInt32Array([Group.SOLIDS, Group.STRIPES]), "Seat 0 has the solids, seat 1 the stripes")
	check(game.turn == 0 and not game.in_hand and game.last_foul == Foul.NONE, "It shoots again, without the cue ball in hand")
	check_eq([game.stats[0][&"potted"], game.stats[0][&"best_run"], game.run], [1, 1, 1], "The pot is counted in its run")
	check(game.may_hit(5) and not game.may_hit(11) and not game.may_hit(EIGHT), "Now only solids are its balls")
	check_eq(game.left(0), 1, "One solid left")
	check_eq(game.left(1), 2, "Two stripes left")


func _wrong_ball() -> void:
	var game := _game({CUE: Vector2(100, 116), 11: Vector2(200, 116), 3: Vector2(60, 40), EIGHT: Vector2(300, 40)})
	game.groups = PackedInt32Array([Group.SOLIDS, Group.STRIPES])
	check(_shoot_at(game, game.sim.pos[11], 0.5), "Seat 0 (solids) plays at a stripe")
	_play(game)
	check_eq(game.last_foul, Foul.WRONG_BALL, "Meeting the other group first is a foul")
	check(game.turn == 1 and game.in_hand, "The other seat has the cue ball in hand")
	check_eq(game.stats[0][&"fouls"], 1, "The foul is counted")
	check(game.can_place_cue(1, Vector2(400, 200)), "After a foul the cue ball goes anywhere, not only behind the head string")
	check(not game.can_place_cue(1, game.sim.pos[3]), "But not on a ball")
	check(game.place_cue(1, Vector2(400, 200)), "It puts it down")
	check(game.place_cue(1, Vector2(380, 180)), "And may move it again before shooting")
	check(game.shoot(1, PoolShot.make(Vector2.LEFT, 0.3)), "Then shoots")
	check(not game.in_hand, "The cue ball is no longer in hand once the shot is played")


func _no_rail() -> void:
	var game := _game({CUE: Vector2(200, 116), 3: Vector2(230, 116), EIGHT: Vector2(300, 40), 11: Vector2(60, 40)})
	game.groups = PackedInt32Array([Group.SOLIDS, Group.STRIPES])
	check(_shoot_at(game, game.sim.pos[3], 0.02), "Seat 0 taps its ball softly")
	_play(game)
	check(game.trace.first_hit == 3 and not game.trace.rail_after_hit, "The balls meet and none reaches a rail")
	check_eq(game.last_foul, Foul.NO_RAIL, "No ball potted and no rail after the hit is a foul")
	check(game.turn == 1 and game.in_hand, "The other seat has the cue ball in hand")
	var harder := _game({CUE: Vector2(200, 116), 3: Vector2(230, 116), EIGHT: Vector2(300, 40), 11: Vector2(60, 40)})
	harder.groups = PackedInt32Array([Group.SOLIDS, Group.STRIPES])
	_shoot_at(harder, harder.sim.pos[3], 0.5)
	_play(harder)
	check(harder.last_foul == Foul.NONE and harder.turn == 1 and not harder.in_hand, "With a rail it is a clean miss: the turn passes, no ball in hand")


func _no_hit() -> void:
	var game := _game({CUE: Vector2(200, 116), 3: Vector2(60, 40), EIGHT: Vector2(300, 40), 11: Vector2(400, 200)})
	game.groups = PackedInt32Array([Group.SOLIDS, Group.STRIPES])
	check(game.shoot(0, PoolShot.make(Vector2.RIGHT, 0.2)), "Seat 0 shoots at nothing")
	_play(game)
	check_eq(game.last_foul, Foul.NO_HIT, "Meeting no ball is a foul")
	check(game.turn == 1 and game.in_hand, "The other seat has the cue ball in hand")


func _scratch() -> void:
	var mouth := PoolMatch.TABLE.build().pocket_mouths[5]
	var game := _game({CUE: _on_line(120), 3: Vector2(60, 40), EIGHT: Vector2(300, 40), 11: Vector2(60, 200)})
	game.groups = PackedInt32Array([Group.SOLIDS, Group.STRIPES])
	check(_shoot_at(game, mouth, 0.5), "Seat 0 shoots the cue ball into the corner")
	var seen := record(game.event)
	_play(game)
	check_eq(game.last_foul, Foul.SCRATCH, "Potting the cue ball is a foul")
	check(game.turn == 1 and game.in_hand, "The other seat has the cue ball in hand")
	check(game.sim.on_table(CUE) and game.sim.is_at_rest(), "The cue ball is back on the table for it")
	check(game.table.holds(game.sim.pos[CUE]), "On the playing surface")
	check(seen.has([&"pot", CUE, 5]), "The pot of the cue ball is told")
	# The head spot taken: it comes back beside it.
	var crowded := _game({CUE: _on_line(120), 3: Vector2(PoolMatch.TABLE.head_x(), 116), EIGHT: Vector2(300, 40), 11: Vector2(60, 200)})
	crowded.groups = PackedInt32Array([Group.SOLIDS, Group.STRIPES])
	_shoot_at(crowded, mouth, 0.5)
	_play(crowded)
	check(crowded.sim.on_table(CUE) and crowded.sim.pos[CUE].distance_to(crowded.sim.pos[3]) >= crowded.table.ball_radius * 2.0, "With the head spot taken it comes back beside it")


func _eight() -> void:
	var mouth := PoolMatch.TABLE.build().pocket_mouths[5]
	# Early.
	var early := _game({CUE: _on_line(170), EIGHT: _on_line(90), 3: Vector2(60, 40), 11: Vector2(60, 200)})
	early.groups = PackedInt32Array([Group.SOLIDS, Group.STRIPES])
	var seen := record(early.event)
	_shoot_at(early, PoolAim.ghost(early.sim, EIGHT, mouth), 0.4)
	_play(early)
	check(early.phase == Phase.FINISHED and early.winner == 1 and early.ending == Ending.EIGHT_FOUL, "Potting the 8 off a wrong first ball loses the game")
	check(seen.has([&"win", 1, Ending.EIGHT_FOUL]), "The win is told")
	# The 8 dropped by a legal shot while a ball of the group is left.
	var combo := _game({CUE: _on_line(200), 3: _on_line(150), EIGHT: _on_line(90), 11: Vector2(60, 200), 4: Vector2(60, 40)})
	combo.groups = PackedInt32Array([Group.SOLIDS, Group.STRIPES])
	_shoot_at(combo, PoolAim.ghost(combo.sim, 3, mouth), 0.7)
	_play(combo)
	check(not combo.sim.on_table(EIGHT), "The 3 knocks the 8 in")
	check(combo.winner == 1 and combo.ending == Ending.EIGHT_EARLY, "The 8 before the group is cleared loses the game")
	# Legal.
	var legal := _game({CUE: _on_line(170), EIGHT: _on_line(90), 11: Vector2(60, 200)})
	legal.groups = PackedInt32Array([Group.SOLIDS, Group.STRIPES])
	check(legal.cleared(0) and legal.may_hit(EIGHT) and legal.targets() == PackedInt32Array([EIGHT]), "With its group cleared the 8 is the ball")
	check_eq(legal.left(0), 0, "No solid left")
	_shoot_at(legal, PoolAim.ghost(legal.sim, EIGHT, mouth), 0.3)
	_play(legal)
	check(legal.phase == Phase.FINISHED and legal.winner == 0 and legal.ending == Ending.EIGHT, "Potting the 8 with the group cleared wins the game")
	check(legal.sim.is_at_rest(), "A finished game is at rest")
	legal.step()
	check(legal.phase == Phase.FINISHED and not legal.shoot(0, PoolShot.make(Vector2.RIGHT, 0.5)), "Nothing more happens in a finished game")
	# The last ball of the group and the 8 in one shot: the group was not cleared before it.
	var both := _game({CUE: _on_line(200), 3: _on_line(60), EIGHT: _on_line(110), 11: Vector2(60, 200)})
	both.groups = PackedInt32Array([Group.STRIPES, Group.SOLIDS])
	both.turn = 1
	_shoot_at(both, PoolAim.ghost(both.sim, EIGHT, mouth), 0.8)
	_play(both)
	if not both.sim.on_table(EIGHT):
		check(both.winner == 0, "The 8 met first while a ball of the group is left loses, even if that ball drops too")
	# Followed in by the cue ball.
	var follow := _game({CUE: _on_line(120), EIGHT: _on_line(80), 11: Vector2(60, 200)})
	follow.groups = PackedInt32Array([Group.SOLIDS, Group.STRIPES])
	_shoot_at(follow, PoolAim.ghost(follow.sim, EIGHT, mouth), 0.5, Vector2(0, 1))
	_play(follow)
	check(follow.trace.cue_potted() and follow.trace.eight_potted(), "A hard follow sends the cue ball in after the 8")
	check(follow.winner == 1 and follow.ending == Ending.EIGHT_FOUL, "The 8 with a foul loses the game")


func _eight_on_break() -> void:
	var mouth := PoolMatch.TABLE.build().pocket_mouths[5]
	var game := _game({CUE: _on_line(170), EIGHT: _on_line(90), 3: Vector2(60, 40), 11: Vector2(60, 200)})
	game.breaking = true
	var seen := record(game.event)
	_shoot_at(game, PoolAim.ghost(game.sim, EIGHT, mouth), 0.4)
	_play(game)
	check(game.phase == Phase.AIM and game.winner == -1, "The 8 on the break does not end the game")
	check(game.sim.on_table(EIGHT), "It comes back on the table")
	check(game.sim.pos[EIGHT].distance_to(game.table.foot_spot()) < 0.01, "On the foot spot")
	check(seen.has([&"respot", EIGHT, 0]), "The respot is told")
	check(game.turn == 1 and not game.in_hand and not game.breaking, "The turn passes, with no ball in hand")
	# The foot spot taken: beside it, towards the foot rail.
	var crowded := _game({CUE: _on_line(170), EIGHT: _on_line(90), 3: PoolMatch.TABLE.foot_spot(), 11: Vector2(60, 200)})
	crowded.breaking = true
	_shoot_at(crowded, PoolAim.ghost(crowded.sim, EIGHT, mouth), 0.4)
	_play(crowded)
	check(crowded.sim.on_table(EIGHT) and crowded.sim.pos[EIGHT].distance_to(crowded.sim.pos[3]) >= crowded.table.ball_radius * 2.0, "With the foot spot taken the 8 goes beside it")
	check(absf(crowded.sim.pos[EIGHT].y - crowded.table.foot_spot().y) < 0.01, "On the long line of the table")


func _clock() -> void:
	var params := PoolMatch.PARAMS
	var game := _game({CUE: Vector2(100, 116), 3: Vector2(200, 116), EIGHT: Vector2(300, 40), 11: Vector2(60, 200)}, true)
	game.groups = PackedInt32Array([Group.SOLIDS, Group.STRIPES])
	check_eq(game.clock_left, params.shot_clock_ticks, "A turn starts with a full clock")
	for tick in 100:
		game.step()
	check_eq(game.clock_left, params.shot_clock_ticks - 100, "The clock runs while a player aims")
	game.clock_paused = true
	for tick in 100:
		game.step()
	check_eq(game.clock_left, params.shot_clock_ticks - 100, "A paused clock stands still")
	game.clock_paused = false
	var seen := record(game.event)
	for tick in game.clock_left:
		game.step()
	check_eq(game.last_foul, Foul.TIMEOUT, "Running out of time is a foul")
	check(game.turn == 1 and game.in_hand and game.phase == Phase.AIM, "The other seat has the cue ball in hand")
	check(seen.has([&"foul", 0, Foul.TIMEOUT]) and seen.has([&"turn", 1, 1]), "The foul and the turn are told")
	check_eq(game.timeouts, PackedInt32Array([1, 0]), "The timeout is counted")
	check_eq(game.clock_left, params.shot_clock_ticks, "The next turn has a full clock")
	# Seat 1 plays; seat 0 lets the clock run out again and again.
	_shoot_at(game, game.sim.pos[11], 0.3)
	_play(game)
	while game.turn != 0 and game.phase == Phase.AIM:
		game.shoot(1, PoolShot.make(Vector2.UP, 0.05))
		_play(game)
	for round in params.timeouts_to_forfeit - 1:
		check(game.phase != Phase.FINISHED, "Not over yet after %d timeouts" % (round + 1))
		while game.turn != 0 and game.phase == Phase.AIM:
			for tick in params.shot_clock_ticks:
				game.step()
			# Seat 1 timed out too: that resets nothing of seat 0's count, and seat 0 is back.
		for tick in params.shot_clock_ticks:
			if game.phase == Phase.AIM and game.turn == 0:
				game.step()
	check(game.phase == Phase.FINISHED and game.winner == 1 and game.ending == Ending.FORFEIT, "%d clocks run out in a row forfeit the game" % params.timeouts_to_forfeit)
	# A shot in between starts the count again.
	var patient := _game({CUE: Vector2(100, 116), 3: Vector2(200, 116), EIGHT: Vector2(300, 40), 11: Vector2(60, 200)}, true)
	patient.groups = PackedInt32Array([Group.SOLIDS, Group.STRIPES])
	patient.timeouts = PackedInt32Array([params.timeouts_to_forfeit - 1, 0])
	_shoot_at(patient, patient.sim.pos[3], 0.3)
	check_eq(patient.timeouts[0], 0, "Playing a shot clears a seat's timeouts")
	# No clock offline.
	var offline := _game({CUE: Vector2(100, 116), 3: Vector2(200, 116), EIGHT: Vector2(300, 40)})
	for tick in params.shot_clock_ticks + 10:
		offline.step()
	check(offline.turn == 0 and offline.last_foul == Foul.NONE, "Without a clock nobody runs out of time")


func _forfeit() -> void:
	var game := _game({CUE: Vector2(100, 116), 3: Vector2(200, 116), EIGHT: Vector2(300, 40)})
	var seen := record(game.event)
	_shoot_at(game, game.sim.pos[3], 0.6)
	game.step()
	game.forfeit(1)
	check(game.phase == Phase.FINISHED and game.winner == 0 and game.ending == Ending.FORFEIT, "A seat that gives up loses")
	check(game.sim.is_at_rest(), "The balls stop")
	check(seen.has([&"forfeit", 1, 0]) and seen.has([&"win", 0, Ending.FORFEIT]), "Giving up and the win are told")
	game.forfeit(0)
	check_eq(game.winner, 0, "Giving up a finished game changes nothing")


func _refused() -> void:
	var game := _game({CUE: Vector2(100, 116), 3: Vector2(200, 116), EIGHT: Vector2(300, 40)})
	check(not game.shoot(1, PoolShot.make(Vector2.RIGHT, 0.5)), "A seat cannot shoot out of turn")
	check(not game.can_shoot(1) and game.can_shoot(0), "can_shoot says whose shot it is")
	game.set_aim(1, 1000)
	check_eq(game.aim_angle, 0, "Only the seat at the table moves the cue")
	game.set_aim(0, PoolShot.TURN + 500)
	check_eq(game.aim_angle, 500, "Its aim is kept, inside one turn")
	check(game.shoot(0, PoolShot.make(Vector2.RIGHT, 0.5)), "The seat at the table shoots")
	check(not game.shoot(0, PoolShot.make(Vector2.RIGHT, 0.5)), "No second shot while the balls run")
	check_eq(game.shot_no, 1, "The refused shot is not counted")


func _snapshot() -> void:
	var first := PoolMatch.new(PoolMatch.TABLE, PoolMatch.PARAMS, 9, 0, true)
	var second := PoolMatch.new(PoolMatch.TABLE, PoolMatch.PARAMS, 0, 1, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var same := true
	var largest := 0
	var shots := 0
	for tick in 6000:
		if first.phase == Phase.FINISHED:
			break
		if first.phase == Phase.AIM:
			if first.in_hand:
				first.place_cue(first.turn, Vector2(rng.randf_range(20, 100), rng.randf_range(20, 200)))
			first.shoot(first.turn, PoolShot.make(Vector2.from_angle(rng.randf_range(-0.5, 0.5)), rng.randf_range(0.4, 1.0), Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))))
			shots += 1
			second.restore(first.snapshot())
		first.step()
		if tick % 3 == 0:
			var bytes := first.snapshot()
			largest = maxi(largest, bytes.size())
			second.restore(bytes)
		else:
			second.step()
		same = same and first.snapshot() == second.snapshot()
	check(shots >= 3, "Several shots were played (%d)" % shots)
	check(same, "A match restored from a snapshot steps as the match it came from, through shots and verdicts")
	check(largest <= 600, "A snapshot is at most 600 bytes (%d)" % largest)
	var copy := PoolMatch.new()
	copy.copy_state_from(first)
	check(copy.snapshot() == first.snapshot(), "A copy holds the same match")


func _events() -> void:
	var mouth := PoolMatch.TABLE.build().pocket_mouths[5]
	var game := _game({CUE: _on_line(170), 2: _on_line(90), 11: Vector2(100, 60), EIGHT: Vector2(300, 40)})
	var seen := record(game.event)
	var shot := PoolShot.make((PoolAim.ghost(game.sim, 2, mouth) - game.sim.pos[CUE]).normalized(), 0.4)
	game.shoot(0, shot)
	_play(game)
	check_eq(seen, [[&"shot", 0, shot.power], [&"pot", 2, 5], [&"groups", 0, Group.SOLIDS], [&"turn", 0, 0]], "A pot on an open table: shot, pot, groups, turn")
	check_eq(game.settle_left, 0, "The table settled before the turn")


## One player alone (PoolMatch.practice): no turn passes, nothing is a foul, nothing ends, the balls are racked again.
func _practice() -> void:
	var game := PoolMatch.new(PoolMatch.TABLE, PoolMatch.PARAMS, 4, 0, false, true)
	var events := record(game.event)
	check(game.practice and not PoolMatch.new().practice, "A match is a practice only when asked for")
	check(game.breaking and game.in_hand and game.turn == 0, "A practice table starts like a break")
	check(game.rerack(9) and game.balls_left() == 15, "Racking the untouched table again keeps fifteen balls")
	events.clear()
	# A shot that meets nothing: a foul in a game, nothing here.
	check(game.shoot(0, PoolShot.make(Vector2.UP, 0.05)), "The player shoots")
	_play(game)
	check_eq(game.phase, Phase.AIM, "After a shot that met nothing the table waits for the next one")
	check_eq(game.turn, 0, "The turn stays with the player")
	check_eq(game.last_foul, Foul.NONE, "Nothing is a foul")
	check(not game.in_hand and not game.breaking, "The cue ball lies where it stopped")
	check(events.all(func(event: Array) -> bool: return event[0] != &"foul" and event[0] != &"win" and event[0] != &"groups"),
			"No foul, no groups, no end is announced")
	# The cue ball in a pocket: it comes back in hand, anywhere on the table.
	var table := game.table
	game.sim.place(CUE, table.pockets[0] + Vector2(30.0, 30.0))
	check(game.shoot(0, PoolShot.make((table.pockets[0] - game.sim.pos[CUE]).normalized(), 0.3)), "A shot into the corner")
	_play(game)
	check(game.sim.on_table(CUE) and game.in_hand and game.turn == 0, "A pocketed cue ball comes back in the player's hand")
	check(game.can_place_cue(0, Vector2(table.width * 0.55, table.height * 0.15)), "and may be put down past the head string")
	# The 8 early ends nothing; any ball may be met first.
	check(game.may_hit(EIGHT), "The 8 may be met first")
	game.sim.remove(EIGHT)
	check_eq(game.phase, Phase.AIM, "The 8 off the table ends nothing")
	# The last ball down: the fifteen are racked again.
	for ball in range(1, PoolSim.BALLS):
		if ball != 1:
			game.sim.remove(ball)
	var pocket := table.pockets[0]
	game.sim.place(1, pocket + Vector2(14.0, 14.0))
	game.sim.place(CUE, pocket + Vector2(60.0, 60.0))
	game.in_hand = false
	events.clear()
	check(game.shoot(0, PoolShot.make(Vector2(-1.0, -1.0).normalized(), 0.25)), "The last ball is played at its pocket")
	_play(game)
	check_eq(game.balls_left(), 15, "With no ball left the fifteen are racked again")
	check(game.breaking and game.in_hand and game.phase == Phase.AIM, "and the next shot is a break, the cue ball in hand")
	check(events.any(func(event: Array) -> bool: return event[0] == &"rack"), "The screen is told of the new rack")
	check(int(game.stats[0][&"potted"]) >= 1 and int(game.stats[0][&"fouls"]) == 0, "Potted balls are counted, fouls never")
	# Asked for by the player.
	game.sim.remove(5)
	check(game.rerack(21) and game.balls_left() == 15, "The player may rack the balls again at rest")
	game.shoot(0, PoolShot.make(Vector2.RIGHT, 0.6))
	game.step()
	check(not game.rerack(22), "but not while the balls run")
	_play(game)
	# An ordinary match never racks again.
	var real := PoolMatch.new(PoolMatch.TABLE, PoolMatch.PARAMS, 4)
	check(not real.rerack(3), "A real game refuses to rack again")
