class_name PoolAI
extends RefCounted
## The computer player of a pool match (PD-102). begin() looks at the table as a person would: for every ball it may
## play and every pocket, where the cue ball must meet the ball (the ghost ball), whether the two paths are open and
## how thin the cut is. A level that tries shots (PoolAIParams.trials) then plays its best ones on a copy of the
## table, at a few powers, and keeps the one whose outcome it likes best: a pot, no foul, a good next shot, or a bad
## table for the rival. Then its hand is as steady as its level: the shot it plays is the one it chose, a little off.
##
## The trials are cut into small pieces of work: think() does pieces until its time is up and is called again on the
## next frame (the Web build has no thread). What it decides does not depend on how the work was cut. It runs on
## the player's machine only: an online match has no computer seat (PD-103).

enum State { IDLE, TRIALS, DONE }

## Ticks of a trial simulated in one piece of work, and the longest a trial runs.
const CHUNK_TICKS := 20
const TRIAL_CAP := 720
## A ball must travel into a pocket within this of its way in: cos of 50° for a corner, of 60° for a side pocket.
const CORNER_ENTRY := 0.64
const SIDE_ENTRY := 0.5
## With the cue ball in hand it is put this far behind the ghost ball, the first distance that fits.
const HAND_BACK: Array[float] = [70.0, 110.0, 45.0, 150.0, 28.0]
const Group = PoolRules.Group

var params: PoolAIParams
var rng := RandomNumberGenerator.new()
var state := State.IDLE
## What it decided: where it puts the cue ball (when `moves_cue`) and the stroke it plays.
var shot: PoolShot
var moves_cue: bool = false
var place: Vector2
## The stroke it meant, before its hand's error.
var intended: PoolShot
## Ticks it should wait before shooting, so that it does not answer at once.
var wait_ticks: int = 0
## The work this decision took.
var trial_ticks: int = 0
var trials_run: int = 0

var _base: PoolSim
var _trial: PoolSim
var _trace := PoolTrace.new()
var _group := Group.NONE
var _cleared := false
var _breaking := false
var _plans: Array[Dictionary] = []
var _index: int = 0
var _running: bool = false
var _ticks: int = 0
var _best: int = -1
var _best_score: float = -INF


func _init(level: PoolAIParams, rng_seed: int = 0) -> void:
	params = level
	rng.seed = rng_seed


## Starts thinking about the turn of the seat at the table in `game`.
func begin(game: PoolMatch) -> void:
	var seat := game.turn
	_base = PoolSim.new(game.table, game.params)
	_base.copy_state_from(game.sim)
	_trial = PoolSim.new(game.table, game.params)
	_group = game.groups[seat] as Group
	_cleared = game.cleared(seat)
	_breaking = game.breaking
	_plans.clear()
	_index = 0
	_running = false
	_best = -1
	_best_score = -INF
	trial_ticks = 0
	trials_run = 0
	moves_cue = false
	wait_ticks = rng.randi_range(params.think_ticks_min, params.think_ticks_max)
	if _breaking:
		_plan_break(game.in_hand)
		_decide(_plans[0])
		return
	var options := options_for(_base, _group, _cleared, game.in_hand, params.max_cut)
	if options.is_empty():
		_plan_contact(game.in_hand)
	elif params.trials <= 0:
		_plans.append(_plan(options[0], _power_for(options[0]), Vector2.ZERO))
	else:
		for index in mini(params.trials, options.size()):
			for power in params.powers:
				_plans.append(_plan(options[index], power, Vector2.ZERO))
			if params.use_spin and index < 2:
				for spin: Vector2 in [Vector2(0.0, 0.7), Vector2(0.0, -0.7)]:
					_plans.append(_plan(options[index], params.powers[int(params.powers.size() * 0.5)], spin))
	if params.trials <= 0 or _plans.size() == 1:
		_decide(_plans[0])
		return
	state = State.TRIALS


## Does pieces of work for about `budget_usec`; true once it has decided.
func think(budget_usec: int) -> bool:
	var start := Time.get_ticks_usec()
	while state == State.TRIALS:
		_work()
		if Time.get_ticks_usec() - start >= budget_usec:
			break
	return state == State.DONE


func _work() -> void:
	if not _running:
		if _index >= _plans.size():
			_decide(_plans[maxi(_best, 0)])
			return
		var plan := _plans[_index]
		_trial.copy_state_from(_base)
		if plan.has("place"):
			_trial.place(PoolSim.CUE, plan.place)
		_trial.strike(plan.shot)
		_trace.clear()
		_running = true
		_ticks = 0
	for tick in CHUNK_TICKS:
		_trial.step()
		_trace.absorb(_trial.hits)
		_ticks += 1
		trial_ticks += 1
		if _trial.is_at_rest() or _ticks >= TRIAL_CAP:
			var score := _score()
			if score > _best_score:
				_best_score = score
				_best = _index
			_running = false
			_index += 1
			trials_run += 1
			return


## How much it likes the trial that just ended.
func _score() -> float:
	var verdict := PoolRules.judge(_group, _cleared, _breaking, _trace)
	if verdict.outcome == PoolRules.Outcome.WIN:
		return 1000.0
	if verdict.outcome == PoolRules.Outcome.LOSS:
		return -1000.0
	if verdict.foul != PoolRules.Foul.NONE:
		return -300.0
	var group := verdict.takes if verdict.takes != Group.NONE else _group
	var score := 0.0
	for ball in _trace.potted:
		var its := PoolRules.group_of(ball)
		if its == Group.NONE:
			continue
		score += 100.0 if group == Group.NONE or its == group else -30.0
	var cleared := group != Group.NONE and PoolRules.left(_trial, group) == 0
	if verdict.again:
		score += 50.0 + 100.0 * params.position_weight * best_rate(_trial, group, cleared, params.max_cut)
	else:
		var rival := PoolRules.other(group)
		var rival_cleared := rival != Group.NONE and PoolRules.left(_trial, rival) == 0
		score -= 100.0 * params.safety_weight * best_rate(_trial, rival, rival_cleared, 80.0)
	return score


## The stroke of `plan`, as steady as its level.
func _decide(plan: Dictionary) -> void:
	intended = plan.shot
	moves_cue = plan.has("place")
	if moves_cue:
		place = plan.place
	var poor := 3.0 if rng.randf() < params.mistake_chance else 1.0
	var angle := intended.direction().angle() + deg_to_rad(rng.randfn(0.0, params.aim_error) * poor)
	var power := intended.strength() * (1.0 + rng.randfn(0.0, params.power_error) * poor)
	shot = PoolShot.make(Vector2.from_angle(angle), clampf(power, 0.05, 1.0), intended.spin())
	state = State.DONE


func _plan(option: Dictionary, power: float, spin: Vector2) -> Dictionary:
	var plan := {"shot": PoolShot.make(option.aim, power, spin)}
	if option.has("place"):
		plan["place"] = option.place
	return plan


## The power for a shot it does not try: more for a long way and a thin cut.
func _power_for(option: Dictionary) -> float:
	return clampf(0.28 + float(option.distance) / 900.0 + float(option.cut) * 0.2, 0.25, 0.8)


## The opening shot: from near the head spot into the first ball of the rack.
func _plan_break(in_hand: bool) -> void:
	var table := _base.table
	var plan := {}
	var from := _base.pos[PoolSim.CUE]
	if in_hand:
		from = PoolSim._on_grid(Vector2(table.head_x() - 24.0, table.height * 0.5 + rng.randf_range(-28.0, 28.0)))
		if _base.can_place(PoolSim.CUE, from):
			plan["place"] = from
		else:
			from = _base.pos[PoolSim.CUE]
	var apex := -1
	for ball in range(1, PoolSim.BALLS):
		if _base.on_table(ball) and (apex == -1 or _base.pos[ball].x < _base.pos[apex].x):
			apex = ball
	var target := table.foot_spot() if apex == -1 else _base.pos[apex]
	plan["shot"] = PoolShot.make((target - from).normalized(), params.break_power)
	_plans.append(plan)


## No pot in sight: shots that at least meet a ball it may play, full and to either side; with no open line to one,
## shots all round the table (one of them may get there off a cushion).
func _plan_contact(in_hand: bool) -> void:
	var cue := _base.pos[PoolSim.CUE]
	var reach := _base.table.ball_radius * 2.0
	var open: Array[int] = []
	for ball in range(1, PoolSim.BALLS):
		if _base.on_table(ball) and PoolRules.may_hit(ball, _group, _cleared, false):
			open.append(ball)
	open.sort_custom(func(a: int, b: int) -> bool:
		var da := _base.pos[a].distance_squared_to(cue)
		var db := _base.pos[b].distance_squared_to(cue)
		return da < db if da != db else a < b)
	for ball in open:
		var line := _base.pos[ball] - cue
		var across := Vector2(-line.y, line.x).normalized()
		for offset: float in [0.0, 0.6, -0.6]:
			var aim := (_base.pos[ball] + across * (offset * reach) - cue).normalized()
			var met: Dictionary = PoolAim.first_contact(_base, cue, aim)
			if met.kind == PoolAim.Kind.BALL and met.ball == ball:
				for power: float in [0.3, 0.5]:
					_plans.append({"shot": PoolShot.make(aim, power)})
		if _plans.size() >= 12:
			break
	if _plans.is_empty():
		for step in 24:
			_plans.append({"shot": PoolShot.make(Vector2.from_angle(TAU * step / 24.0), 0.5)})
	if in_hand and not open.is_empty():
		# With the cue ball in hand and no pot, put it beside the nearest ball it may play.
		var ball := open[0]
		for step in 8:
			var from := PoolSim._on_grid(_base.pos[ball] + Vector2.from_angle(TAU * step / 8.0) * 60.0)
			if _base.can_place(PoolSim.CUE, from) and PoolAim.path_clear(_base, from, _base.pos[ball], PackedInt32Array([PoolSim.CUE, ball])):
				_plans.clear()
				_plans.append({"shot": PoolShot.make((_base.pos[ball] - from).normalized(), 0.4), "place": from})
				break


## The pots a player with `group` could go for on `sim`, the likeliest first. Each: `ball`, `pocket`, `aim` (the
## cue's direction), `cut` (radians), `distance` (cue ball to ghost ball plus ball to pocket), `rate` (0…1), and
## with the cue ball `in_hand` the `place` to shoot from.
static func options_for(sim: PoolSim, group: Group, cleared: bool, in_hand: bool, max_cut_degrees: float) -> Array[Dictionary]:
	var table := sim.table
	var reach := table.ball_radius * 2.0
	var cue := sim.pos[PoolSim.CUE]
	var max_cut := deg_to_rad(max_cut_degrees)
	var options: Array[Dictionary] = []
	for ball in range(1, PoolSim.BALLS):
		if not sim.on_table(ball) or not PoolRules.may_hit(ball, group, cleared, false):
			continue
		for pocket in table.pockets.size():
			var target := table.pocket_mouths[pocket]
			var to_pocket := target - sim.pos[ball]
			var run := to_pocket.length()
			if run < 0.5:
				continue
			var way := to_pocket / run
			var entry := way.dot(table.pocket_axes[pocket])
			var side_pocket := pocket == 1 or pocket == 4
			var least := SIDE_ENTRY if side_pocket else CORNER_ENTRY
			if entry < least:
				continue
			if not PoolAim.path_clear(sim, sim.pos[ball], target, PackedInt32Array([ball, PoolSim.CUE])):
				continue
			var ghost := sim.pos[ball] - way * reach
			var from := cue
			var option := {"ball": ball, "pocket": pocket}
			if in_hand:
				var found := false
				for back in HAND_BACK:
					from = PoolSim._on_grid(ghost - way * back)
					if sim.can_place(PoolSim.CUE, from) and PoolAim.path_clear(sim, from, ghost, PackedInt32Array([PoolSim.CUE, ball])):
						found = true
						break
				if not found:
					continue
				option["place"] = from
			elif not table.holds(ghost) or not PoolAim.path_clear(sim, from, ghost, PackedInt32Array([PoolSim.CUE, ball])):
				continue
			var to_ghost := ghost - from
			var travel := to_ghost.length()
			if travel < 0.5:
				continue
			var aim := to_ghost / travel
			var cut := absf(aim.angle_to(way))
			if cut > max_cut:
				continue
			option["aim"] = aim
			option["cut"] = cut
			option["distance"] = travel + run
			option["rate"] = (pow(cos(cut), 1.5) * (0.4 + 0.6 * (entry - least) / (1.0 - least))
					/ (1.0 + (travel + run * 1.5) / 400.0))
			options.append(option)
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.rate != b.rate:
			return a.rate > b.rate
		return a.ball * 8 + a.pocket < b.ball * 8 + b.pocket)
	return options


## The rate of the likeliest pot a player with `group` has on `sim`; 0 when there is none.
static func best_rate(sim: PoolSim, group: Group, cleared: bool, max_cut_degrees: float) -> float:
	if not sim.on_table(PoolSim.CUE):
		return 1.0
	var options := options_for(sim, group, cleared, false, max_cut_degrees)
	return 0.0 if options.is_empty() else float(options[0].rate)
