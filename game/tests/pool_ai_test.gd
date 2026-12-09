extends SceneTreeTest
## godot --headless --path game --script res://tests/pool_ai_test.gd
## The pool computer player (PD-102): it finds the straight pot, leaves a blocked one, never means to meet a ball it
## may not, plays the 8 when its group is cleared, breaks from the kitchen, uses the cue ball in hand, decides the
## same with the same seed however its work is cut, and stays inside its budget of trial ticks.

const EASY: PoolAIParams = preload("res://data/minigames/pool/ai_easy.tres")
const NORMAL: PoolAIParams = preload("res://data/minigames/pool/ai_normal.tres")
const HARD: PoolAIParams = preload("res://data/minigames/pool/ai_hard.tres")
const Group = PoolRules.Group
const CUE := PoolSim.CUE
const EIGHT := PoolSim.EIGHT


func run_tests() -> void:
	_levels()
	_straight_pot()
	_blocked()
	_legal_first_ball()
	_eight_last()
	_break()
	_in_hand()
	_no_pot()
	_repeatable()
	_sliced()
	_budget()
	check(true, "Ran to the end")


func _game(balls: Dictionary, groups: Array = [Group.SOLIDS, Group.STRIPES]) -> PoolMatch:
	var game := PoolMatch.new()
	for ball in PoolSim.BALLS:
		game.sim.remove(ball)
	for ball: int in balls:
		game.sim.potted[ball] = 0
		check(game.sim.place(ball, balls[ball]), "Ball %d can be placed" % ball)
	game.breaking = false
	game.in_hand = false
	game.groups = PackedInt32Array(groups)
	return game


func _decide(level: PoolAIParams, game: PoolMatch, rng_seed: int = 1) -> PoolAI:
	var ai := PoolAI.new(level, rng_seed)
	ai.begin(game)
	var rounds := 0
	while not ai.think(1000000) and rounds < 100:
		rounds += 1
	check(ai.state == PoolAI.State.DONE, "The computer player decides")
	return ai


## Plays the decision on the game and runs the shot; the trace of it.
func _play(game: PoolMatch, ai: PoolAI, steady: bool = true) -> PoolTrace:
	if ai.moves_cue:
		check(game.place_cue(game.turn, ai.place), "The place it chose for the cue ball is allowed")
	check(game.shoot(game.turn, ai.intended if steady else ai.shot), "Its shot is accepted")
	for tick in 2400:
		if game.phase != PoolMatch.Phase.MOVING:
			break
		game.step()
	return game.trace


func _levels() -> void:
	var seen := {}
	for level: PoolAIParams in [EASY, NORMAL, HARD]:
		seen[level.level_id] = true
		check(level.display_name != "" and level.rival_name != "", "Level %s has its names" % level.level_id)
		check(level.think_ticks_min <= level.think_ticks_max and level.think_ticks_min >= 30, "Level %s waits before it shoots" % level.level_id)
	check_eq(seen.keys(), [&"easy", &"normal", &"hard"], "Three levels")
	check(EASY.aim_error > NORMAL.aim_error and NORMAL.aim_error > HARD.aim_error, "A higher level has a steadier hand")
	check(EASY.trials == 0 and NORMAL.trials > 0 and HARD.trials > NORMAL.trials, "A higher level tries more shots")
	check(not EASY.use_spin and not NORMAL.use_spin and HARD.use_spin, "Only the hard level uses spin")


func _straight_pot() -> void:
	var mouth := PoolMatch.TABLE.build().pocket_mouths[5]
	var line := (mouth - Vector2(140, 40)).normalized()
	for level: PoolAIParams in [EASY, NORMAL, HARD]:
		var game := _game({CUE: mouth - line * 180, 3: mouth - line * 90, EIGHT: Vector2(300, 30), 11: Vector2(60, 200)})
		var ai := _decide(level, game)
		check(absf(ai.intended.direction().angle_to(line)) < deg_to_rad(0.2), "%s: it aims down the line of a straight pot" % level.level_id)
		check(not ai.moves_cue, "%s: it does not move a cue ball it has not in hand" % level.level_id)
		var trace := _play(game, ai)
		check(trace.potted.has(3) and not trace.cue_potted(), "%s: the shot it means pots the ball" % level.level_id)
	var options := PoolAI.options_for(_game({CUE: mouth - line * 180, 3: mouth - line * 90}).sim, Group.SOLIDS, false, false, 70.0)
	check(options.size() >= 1 and options[0].ball == 3 and options[0].pocket == 5 and options[0].cut < 0.01, "The straight pot heads its list")
	for index in range(1, options.size()):
		check(options[index].rate <= options[index - 1].rate, "The list is in order of likelihood")


func _blocked() -> void:
	var table := PoolMatch.TABLE.build()
	var mouth := table.pocket_mouths[5]
	var line := (mouth - Vector2(140, 40)).normalized()
	# A stripe sits between the 3 and the corner; the 5 has an open (if longer) way to the top right corner.
	var game := _game({CUE: Vector2(200, 116), 3: mouth - line * 90, 12: mouth - line * 45, 5: Vector2(330, 70), EIGHT: Vector2(60, 30)})
	var options := PoolAI.options_for(game.sim, Group.SOLIDS, false, false, 70.0)
	var blocked := false
	for option in options:
		blocked = blocked or (option.ball == 3 and option.pocket == 5)
	check(not blocked, "A pot with a ball in the way is not on its list")
	check(options.size() > 0, "It still sees another pot")
	for level: PoolAIParams in [NORMAL, HARD]:
		var ai := _decide(level, game)
		var met: Dictionary = PoolAim.first_contact(game.sim, game.sim.pos[CUE], ai.intended.direction())
		check(met.kind == PoolAim.Kind.BALL and PoolRules.group_of(met.ball) == Group.SOLIDS, "%s: it plays a ball of its group" % level.level_id)
	# The cue ball's way to the ghost ball blocked.
	var hidden := _game({CUE: mouth - line * 200, 12: mouth - line * 150, 3: mouth - line * 90, EIGHT: Vector2(60, 30)})
	for option in PoolAI.options_for(hidden.sim, Group.SOLIDS, false, false, 70.0):
		check(not (option.ball == 3 and option.pocket == 5), "A pot it cannot reach is not on its list")


## On many tables, the stroke it means meets a ball it may play first whenever one can be reached in a straight line.
func _legal_first_ball() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var wrong := 0
	var fouls := 0
	var tables := 0
	for round in 60:
		var game := PoolMatch.new(PoolMatch.TABLE, PoolMatch.PARAMS, round)
		game.sim.strike(PoolShot.make(Vector2.RIGHT, 1.0))
		for tick in 900:
			game.sim.step()
		game.sim.halt()
		if not game.sim.on_table(CUE) or not game.sim.on_table(EIGHT):
			continue
		game.breaking = false
		game.in_hand = false
		game.groups = PackedInt32Array([Group.SOLIDS, Group.STRIPES] if round % 3 != 0 else [Group.NONE, Group.NONE])
		game.turn = round % 2
		tables += 1
		var level: PoolAIParams = [EASY, NORMAL, HARD][round % 3]
		var ai := _decide(level, game, round)
		var met: Dictionary = PoolAim.first_contact(game.sim, game.sim.pos[CUE], ai.intended.direction())
		var reachable := false
		for ball in game.targets():
			var toward: Dictionary = PoolAim.first_contact(game.sim, game.sim.pos[CUE], (game.sim.pos[ball] - game.sim.pos[CUE]).normalized())
			reachable = reachable or (toward.kind == PoolAim.Kind.BALL and toward.ball == ball)
		if reachable and not (met.kind == PoolAim.Kind.BALL and game.may_hit(met.ball)):
			wrong += 1
		if level.trials > 0 and reachable:
			_play(game, ai)
			if game.last_foul == PoolRules.Foul.WRONG_BALL or game.last_foul == PoolRules.Foul.NO_HIT:
				fouls += 1
	check(tables >= 40, "Enough tables to judge (%d)" % tables)
	check_eq(wrong, 0, "It never means to meet a ball it may not play")
	check_eq(fouls, 0, "A level that tries its shots does not choose one that fouls on the first ball")


func _eight_last() -> void:
	var mouth := PoolMatch.TABLE.build().pocket_mouths[5]
	var line := (mouth - Vector2(140, 40)).normalized()
	var game := _game({CUE: mouth - line * 180, EIGHT: mouth - line * 90, 11: Vector2(60, 200), 12: Vector2(100, 30)})
	for level: PoolAIParams in [EASY, NORMAL, HARD]:
		var ai := _decide(level, game)
		var met: Dictionary = PoolAim.first_contact(game.sim, game.sim.pos[CUE], ai.intended.direction())
		check(met.kind == PoolAim.Kind.BALL and met.ball == EIGHT, "%s: with its group cleared it plays the 8" % level.level_id)
	# With a ball of its group left it leaves the 8 alone, however easy.
	var early := _game({CUE: mouth - line * 180, EIGHT: mouth - line * 90, 3: Vector2(60, 60), 11: Vector2(60, 200)})
	for level: PoolAIParams in [EASY, NORMAL, HARD]:
		var ai := _decide(level, early)
		var met: Dictionary = PoolAim.first_contact(early.sim, early.sim.pos[CUE], ai.intended.direction())
		check(not (met.kind == PoolAim.Kind.BALL and met.ball == EIGHT), "%s: it does not play the 8 early" % level.level_id)
	var won := _game({CUE: mouth - line * 180, EIGHT: mouth - line * 90, 11: Vector2(60, 200)})
	_play(won, _decide(HARD, won))
	check(won.winner == 0, "The hard level's 8 wins the game")


func _break() -> void:
	for level: PoolAIParams in [EASY, NORMAL, HARD]:
		var game := PoolMatch.new(PoolMatch.TABLE, PoolMatch.PARAMS, 4, 1)
		var ai := _decide(level, game, 9)
		check(ai.moves_cue and game.can_place_cue(1, ai.place), "%s: it puts the cue ball down in the kitchen" % level.level_id)
		check(ai.intended.power >= 800, "%s: it breaks hard" % level.level_id)
		check_eq(ai.trials_run, 0, "%s: a break takes no trial" % level.level_id)
		var trace := _play(game, ai, false)
		check(trace.first_hit != -1, "%s: its break reaches the rack" % level.level_id)
		check(game.phase != PoolMatch.Phase.MOVING, "%s: the break comes to rest" % level.level_id)


func _in_hand() -> void:
	var game := _game({CUE: Vector2(30, 30), 3: Vector2(360, 150), 4: Vector2(200, 60), EIGHT: Vector2(300, 30), 11: Vector2(60, 200)})
	game.in_hand = true
	for level: PoolAIParams in [EASY, NORMAL, HARD]:
		var fresh := PoolMatch.new()
		fresh.copy_state_from(game)
		var ai := _decide(level, fresh)
		check(ai.moves_cue and fresh.can_place_cue(0, ai.place), "%s: with the cue ball in hand it picks an allowed place" % level.level_id)
		var trace := _play(fresh, ai)
		check(trace.potted.size() > 0 and not trace.cue_potted() and fresh.last_foul == PoolRules.Foul.NONE, "%s: from there the shot it means pots a ball" % level.level_id)


func _no_pot() -> void:
	# The only solid sits against the middle of the foot rail behind two stripes: no pot, but it can be met.
	var game := _game({CUE: Vector2(100, 116), 3: Vector2(456, 116), 11: Vector2(430, 100), 12: Vector2(430, 132), EIGHT: Vector2(60, 30)})
	check_eq(PoolAI.options_for(game.sim, Group.SOLIDS, false, false, 65.0).size(), 0, "No pot on this table")
	for level: PoolAIParams in [EASY, NORMAL, HARD]:
		var fresh := PoolMatch.new()
		fresh.copy_state_from(game)
		var ai := _decide(level, fresh)
		var trace := _play(fresh, ai)
		check_eq(trace.first_hit, 3, "%s: with no pot it still meets its ball" % level.level_id)
	# Its ball hidden behind the 8: it shoots anyway, and the game goes on.
	var hidden := _game({CUE: Vector2(100, 116), EIGHT: Vector2(130, 116), 3: Vector2(160, 116), 11: Vector2(60, 200)})
	var ai := _decide(NORMAL, hidden)
	_play(hidden, ai)
	check(hidden.phase != PoolMatch.Phase.MOVING, "A snookered player still plays a shot")


func _repeatable() -> void:
	var game := PoolMatch.new(PoolMatch.TABLE, PoolMatch.PARAMS, 6)
	game.sim.strike(PoolShot.make(Vector2.RIGHT, 1.0))
	for tick in 900:
		game.sim.step()
	game.breaking = false
	game.in_hand = false
	var first := _decide(HARD, game, 21)
	var second := _decide(HARD, game, 21)
	check_eq([first.shot.angle, first.shot.power, first.shot.spin_y], [second.shot.angle, second.shot.power, second.shot.spin_y], "The same seed on the same table decides the same")
	check_eq(first.wait_ticks, second.wait_ticks, "And waits as long")
	var other := _decide(HARD, game, 22)
	check_eq(other.intended.angle, first.intended.angle, "Another seed means the same shot")
	check(other.shot.angle != first.shot.angle or other.shot.power != first.shot.power, "But its hand errs differently")
	check(first.wait_ticks >= HARD.think_ticks_min and first.wait_ticks <= HARD.think_ticks_max, "It waits inside its level's limits")


## Thinking in the smallest pieces gives the decision of thinking in one go.
func _sliced() -> void:
	var game := PoolMatch.new(PoolMatch.TABLE, PoolMatch.PARAMS, 12)
	game.sim.strike(PoolShot.make(Vector2.RIGHT, 1.0))
	for tick in 900:
		game.sim.step()
	game.breaking = false
	game.in_hand = false
	var whole := _decide(HARD, game, 3)
	var sliced := PoolAI.new(HARD, 3)
	sliced.begin(game)
	var calls := 0
	while not sliced.think(0) and calls < 100000:
		calls += 1
	check(sliced.state == PoolAI.State.DONE and calls > 5, "Thinking a piece at a time takes many calls (%d)" % calls)
	check_eq([sliced.shot.angle, sliced.shot.power, sliced.shot.spin_x, sliced.shot.spin_y, sliced.trials_run, sliced.trial_ticks],
			[whole.shot.angle, whole.shot.power, whole.shot.spin_x, whole.shot.spin_y, whole.trials_run, whole.trial_ticks], "And decides the same")


func _budget() -> void:
	var most_ticks := 0
	var most_time := 0
	for round in 12:
		var game := PoolMatch.new(PoolMatch.TABLE, PoolMatch.PARAMS, round + 30)
		game.sim.strike(PoolShot.make(Vector2.RIGHT, 1.0))
		for tick in 900:
			game.sim.step()
		if not game.sim.on_table(CUE):
			continue
		game.breaking = false
		game.in_hand = false
		var start := Time.get_ticks_usec()
		var ai := _decide(HARD, game, round)
		most_time = maxi(most_time, Time.get_ticks_usec() - start)
		most_ticks = maxi(most_ticks, ai.trial_ticks)
		var plans := HARD.trials * HARD.powers.size() + 4
		check(ai.trials_run <= plans, "It tries at most %d shots (%d)" % [plans, ai.trials_run])
		check(ai.trial_ticks <= ai.trials_run * PoolAI.TRIAL_CAP, "No trial runs past its cap")
	check(most_ticks <= (HARD.trials * HARD.powers.size() + 4) * PoolAI.TRIAL_CAP, "The work of a decision has a ceiling (%d ticks)" % most_ticks)
	# The time is printed only: it says more about the machine than about the computer player.
	print("pool hard decision: most trial ticks %d, slowest %d us" % [most_ticks, most_time])
