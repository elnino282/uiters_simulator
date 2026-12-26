extends SceneTreeTest
## godot --headless --path game --script res://tests/match_sim_test.gd
## G8, side view G8R (PD-059), controls and rules G8T (PD-061): MatchSim without nodes. The same seed and Intents give
## the same match byte for byte, a snapshot restores it, another seed differs. The start is a jump ball at the centre;
## after a basket the side scored on inbounds from its own end. Running along x only, the slower dribble, the floor's
## ends, the dash (through the other athlete, also from a double tap) and its cooldown; athletes face what they watch.
## A jump steers in the air, lands with a short landing (holding the ball, G8T-2), and the held jump key jumps again;
## a key pressed while busy is done when free (buffer). J held with the ball: a jump shot with the meter, best on the
## sweet tick, the green window narrower far from the rim and with a defender close; letting go shoots. J in the air
## only dunks near the rim: a glide, then the slam or a brick; nothing blocks it. S/↓ with the ball is a held pump fake, without it the block
## stance off which the ball bounces. The super shot needs a full bar, empties it, has no error and cannot be blocked.
## Energy grows by itself and with good plays. J or K without the ball lunges: whoever stands in reach in front is
## stunned and the stealer takes a held ball; a player in the air is safe; a miss costs only the lunge; lag compensation
## judges it by what an online player saw. A jump without the ball blocks with its hand the whole jump, only a ball
## from the front, never at the rim; the blocked ball drops to the blocker while the shooter may not touch it, and one
## that falls through the blocker's attacking rim scores 2 for it.
## A shooter cannot catch its own shot in the air. The 60-second clock, a basket on the buzzer, repeating 15-second
## overtimes from a jump ball. The pose names for the view. G8T-3 (PD-063): J held in a W jump with the ball is a shot
## from the air whose meter is the jump (best at its top, landing shoots); a dash costs stamina, which refills after a
## rest, and without enough a dash is refused.

const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")
const HOOP := Vector2(582, 0)
const CENTRE := 320.0
## The tick of a jump at which it is highest.
var TOP := roundi(PARAMS.jump_velocity / PARAMS.jump_gravity * 60.0)

var events: Array = []


func run_tests() -> void:
	_test_tip_off_and_inbound()
	_test_determinism()
	_test_movement()
	_test_jump()
	_test_set_shot()
	_test_jump_shot()
	_test_fake()
	_test_dunk()
	_test_super()
	_test_energy()
	_test_steal()
	_test_lag_compensation()
	_test_block()
	_test_block_score()
	_test_stance()
	_test_pickup()
	_test_clock()
	_test_overtime()
	_test_poses()
	_test_air_shot()
	_test_stamina()
	_test_counters()
	_test_air_super()
	_test_seats_are_equal()
	_test_walls()
	_test_repeated_steals()
	_test_pressure()
	_test_rebounds()
	_test_last_shot()


## A live 1v1 with seat 0 (team 0, attacking the rim at x 582) holding the ball after an inbound; athletes are then
## placed by the test.
func _live(rng_seed: int = 1, params: MatchParams = PARAMS) -> MatchSim:
	var sim := MatchSim.new(params, 1, rng_seed)
	events = record(sim.event)
	sim.rules.possession = 0
	sim._setup_inbound(-1)
	for tick in params.inbound_ticks:
		sim.step([])
	return sim


func _step(sim: MatchSim, intents: Dictionary, ticks: int = 1) -> void:
	for tick in ticks:
		var list: Array[Intent] = []
		for seat in sim.athletes.size():
			list.append(intents.get(seat))
		sim.step(list)


func _kinds() -> Array:
	return events.map(func(entry: Array) -> StringName: return entry[1])


func _last(kind: StringName) -> Array:
	var found: Array = events.filter(func(entry: Array) -> bool: return entry[1] == kind)
	return found.back() if not found.is_empty() else []


## Seat `seat` jumps (one tick of W) and presses J on the `release`-th tick of the jump (0: never), drifting along
## `drift`; then nobody does anything for `after` ticks.
func _jump_and_shoot(sim: MatchSim, seat: int, release: int, drift: Vector2 = Vector2.ZERO, after: int = 0, others: Dictionary = {}) -> void:
	var first := others.duplicate()
	first[seat] = Intent.make(drift, Intent.JUMP)
	_step(sim, first)
	for tick in range(1, 90):
		if sim.athletes[seat].action != AthleteState.Action.JUMP:
			break
		var row := others.duplicate()
		row[seat] = Intent.make(drift, Intent.THROW if tick == release else 0)
		_step(sim, row)
	_step(sim, {}, after)


func _test_tip_off_and_inbound() -> void:
	var sim := MatchSim.new(PARAMS, 1, 5)
	check_eq(sim.athletes.size(), 2, "1v1 has two seats")
	check(sim.team_of(0) == 0 and sim.team_of(1) == 1, "Seat 0 is team 0, seat 1 team 1")
	check(sim.holder == -1 and sim.tip_pending and sim.ball_mode == MatchSim.BallMode.LOOSE, "The match starts with a jump ball: nobody holds it")
	check(sim.athletes[0].pos == Vector2(CENTRE - PARAMS.tip_gap, 0) and sim.athletes[1].pos == Vector2(CENTRE + PARAMS.tip_gap, 0), "The two stand %d px either side of the centre" % PARAMS.tip_gap)
	check(sim.athletes[0].facing == Vector2.RIGHT and sim.athletes[1].facing == Vector2.LEFT, "facing each other")
	check(is_equal_approx(sim.ball_world().x, CENTRE) and is_equal_approx(sim.ball_world().z, PARAMS.tip_height), "the ball between them")
	var live := record(sim.event)
	_step(sim, {0: Intent.make(Vector2.RIGHT, Intent.JUMP)}, PARAMS.inbound_ticks - 1)
	check(sim.rules.phase == MatchRules.Phase.INBOUND and sim.athletes[0].pos.x == CENTRE - PARAMS.tip_gap, "Nobody moves before the toss")
	check_eq(sim.rules.ticks_left, PARAMS.match_seconds * 60, "and the clock waits")
	_step(sim, {})
	var kinds := live.map(func(entry: Array) -> StringName: return entry[1])
	check(sim.rules.phase == MatchRules.Phase.LIVE and kinds == [&"live", &"tip"], "Then the ball goes up (%s)" % [kinds])
	check(sim.ball_mode == MatchSim.BallMode.LOOSE and sim.ball.velocity.z > 0.0, "straight up from the centre")
	# Seat 0 runs under it and jumps: it wins the tip.
	for tick in 120:
		var go := Intent.make(Vector2.RIGHT if sim.athletes[0].pos.x < CENTRE - 2.0 else Vector2.ZERO, Intent.JUMP if tick == 4 else 0)
		_step(sim, {0: go})
		if sim.holder >= 0:
			break
	check_eq(sim.holder, 0, "Whoever reaches the ball first has it")
	check_eq(sim.rules.possession, 0, "and the possession")
	sim._score(0, 2, 0)
	var inbounder := sim.athletes[1]
	check(sim.holder == 1 and sim.rules.possession == 1, "After a basket the side scored on has the ball")
	check(inbounder.pos.x == PARAMS.max_x() - PARAMS.baseline_margin and inbounder.facing == Vector2.LEFT, "inside its own end (x %.0f), facing the rim it attacks" % inbounder.pos.x)
	check(sim.athletes[0].pos.x == CENTRE and sim.athletes[0].action == AthleteState.Action.CELEBRATE, "The scorer waits at the centre and celebrates")
	_step(sim, {}, PARAMS.inbound_ticks)
	check(sim.rules.is_live() and sim.athletes[0].action == AthleteState.Action.FREE and sim.ball_world().distance_to(sim.hand_of(inbounder)) < 0.01, "Then the ball is live in the inbounder's hand")


## The Intents of a whole match played by two computer players (each with its own seed), tick by tick: a lively
## script to replay.
func _script(rng_seed: int, ticks: int) -> Array:
	var sim := MatchSim.new(PARAMS, 1, rng_seed)
	var level: AIParams = load("res://data/minigames/basketball/ai_normal.tres")
	var players: Array[BasketballAI] = [BasketballAI.new(level, 0, rng_seed * 10), BasketballAI.new(level, 1, rng_seed * 10 + 1)]
	var rows: Array = []
	for tick in ticks:
		var row: Array[Intent] = []
		for player in players:
			row.append(player.decide(sim))
		rows.append(row)
		sim.step(row)
	return rows


func _play(sim: MatchSim, rows: Array) -> void:
	for row: Array[Intent] in rows:
		sim.step(row)


func _test_determinism() -> void:
	var rows := _script(1234, 3000)
	var a := MatchSim.new(PARAMS, 1, 1234)
	var b := MatchSim.new(PARAMS, 1, 1234)
	var kinds := record(a.event)
	_play(a, rows)
	_play(b, rows)
	check(a.snapshot() == b.snapshot(), "The same seed and Intents give the same match, byte for byte")
	check(kinds.size() > 10, "(the script makes things happen: %d events)" % kinds.size())
	var other := MatchSim.new(PARAMS, 1, 1235)
	_play(other, rows)
	check(other.snapshot() != a.snapshot(), "Another seed gives another match")

	var first := MatchSim.new(PARAMS, 1, 1234)
	_play(first, rows.slice(0, 1500))
	var copy := MatchSim.new(PARAMS, 1, 77)
	copy.restore(first.snapshot())
	check(copy.snapshot() == first.snapshot(), "A snapshot restores into another MatchSim")
	_play(first, rows.slice(1500))
	_play(copy, rows.slice(1500))
	check(copy.snapshot() == first.snapshot() and first.snapshot() == a.snapshot(), "and the match goes on exactly the same")
	check(first.snapshot().size() < 240, "A snapshot is small (%d bytes)" % first.snapshot().size())
	check_eq(a.history_at(a.tick).size(), 2 * MatchSim.STRIDE + 5, "A history row holds both athletes and the ball")
	check_eq(a.history_at(a.tick - 9999), a.history_at(a.tick - MatchSim.HISTORY + 1), "The oldest kept tick answers for anything older")
	var flat := true
	for tick in 300:
		a.step(rows[tick])
		flat = flat and a.ball_world().y == 0.0 and a.athletes.all(func(x: AthleteState) -> bool: return x.pos.y == 0.0 and x.z >= 0.0)
	check(flat, "Everything stays on the side-view plane (y = 0, z ≥ 0)")


func _test_movement() -> void:
	var sim := _live()
	var dribbler := sim.athletes[0]
	var runner := sim.athletes[1]
	dribbler.pos = Vector2(CENTRE, 0)
	runner.pos = Vector2(200, 0)
	_step(sim, {1: Intent.make(Vector2.LEFT)}, 30)
	check(is_equal_approx(runner.pos.x, 200.0 - PARAMS.run_speed / 2.0) and runner.facing == Vector2.RIGHT, "A runner without the ball backs away still facing the holder")
	_step(sim, {1: Intent.make(Vector2.DOWN * 0.0)}, 1)
	_step(sim, {0: Intent.make(Vector2.LEFT)}, 60)
	check(is_equal_approx(dribbler.pos.x, CENTRE - PARAMS.dribble_speed) and dribbler.facing == Vector2.RIGHT, "The holder is slower and keeps facing the rim it attacks")
	check(sim.ball_world().distance_to(sim.hand_of(dribbler)) < 0.01, "and the ball goes with it")
	_step(sim, {0: Intent.make(Vector2.RIGHT), 1: Intent.make(Vector2.LEFT)}, 400)
	check(is_equal_approx(dribbler.pos.x, PARAMS.max_x() - PARAMS.athlete_radius) and is_equal_approx(runner.pos.x, PARAMS.min_x() + PARAMS.athlete_radius), "Nobody leaves the floor (x 20 to 620)")

	runner.pos = Vector2(300, 0)
	dribbler.pos = Vector2(450, 0)
	_step(sim, {1: Intent.make(Vector2.RIGHT, Intent.DASH)})
	check_eq(runner.action, AthleteState.Action.DASH, "DASH with a direction dashes")
	_step(sim, {1: Intent.make(Vector2.RIGHT, Intent.DASH)}, PARAMS.dash_ticks)
	check(runner.action == AthleteState.Action.FREE and is_equal_approx(runner.pos.x, 300.0 + PARAMS.dash_speed * PARAMS.dash_ticks / 60.0), "for a burst, then runs on")
	_step(sim, {1: Intent.make(Vector2.LEFT)})
	_step(sim, {1: Intent.make(Vector2.LEFT, Intent.DASH)})
	check_eq(runner.action, AthleteState.Action.FREE, "It cannot dash again at once")
	_step(sim, {1: Intent.make(Vector2.LEFT)}, PARAMS.dash_cooldown_ticks)
	_step(sim, {1: Intent.make(Vector2.LEFT, Intent.DASH)})
	check_eq(runner.action, AthleteState.Action.DASH, "After the cooldown it can")
	var keys := LocalInput.new()
	var taps: Array[bool] = []
	for pair: Array in [[true, false], [false, false], [false, false], [true, false], [true, false], [false, false], [true, false]]:
		taps.append(keys.double_tap(pair[0], pair[1]))
	check_eq(taps, [false, false, false, true, false, false, true], "A second tap of a direction soon after the first is a dash (each quick re-press; the dash cooldown limits them)")
	var slow: Array[bool] = []
	keys = LocalInput.new()
	slow.append(keys.double_tap(false, true))
	slow.append(keys.double_tap(false, false))
	for tick in LocalInput.DOUBLE_TAP_TICKS + 1:
		slow.append(keys.double_tap(false, false))
	slow.append(keys.double_tap(false, true))
	check(not slow.has(true), "but not after a pause")

	var apart := _live()
	apart.athletes[0].pos = Vector2(300, 0)
	apart.athletes[1].pos = Vector2(304, 0)
	_step(apart, {})
	check(absf(apart.athletes[1].pos.x - apart.athletes[0].pos.x) >= PARAMS.athlete_radius * 2.0 - 0.01, "Athletes on the floor do not stand inside each other")
	var dash := _live()
	dash.athletes[0].pos = Vector2(320, 0)
	dash.athletes[1].pos = Vector2(350, 0)
	_step(dash, {0: Intent.make(Vector2.RIGHT, Intent.DASH)}, PARAMS.dash_ticks + 1)
	check(dash.athletes[0].pos.x > dash.athletes[1].pos.x, "A dash goes through it")


func _test_jump() -> void:
	var sim := _live()
	var jumper := sim.athletes[1]
	jumper.pos = Vector2(400, 0)
	_step(sim, {1: Intent.make(Vector2.ZERO, Intent.JUMP)})
	check(jumper.action == AthleteState.Action.JUMP and jumper.vz == PARAMS.jump_velocity, "JUMP jumps")
	var top := 0.0
	var air := 0
	for tick in 120:
		_step(sim, {})
		top = maxf(top, jumper.z)
		if jumper.action != AthleteState.Action.JUMP:
			break
		air += 1
	var height := PARAMS.jump_velocity * PARAMS.jump_velocity / (2.0 * PARAMS.jump_gravity)
	check(absf(top - height) < 3.0, "It rises about %d px (%.1f)" % [roundi(height), top])
	var expected := roundi(2.0 * PARAMS.jump_velocity / PARAMS.jump_gravity * 60.0)
	check(absf(air - expected) <= 2 and jumper.z == 0.0, "and lands after about %d ticks (%d)" % [expected, air])
	check_eq(jumper.action, AthleteState.Action.LAND, "with a short landing")
	_step(sim, {1: Intent.make(Vector2.ZERO, Intent.JUMP)}, PARAMS.land_ticks)
	check_eq(jumper.action, AthleteState.Action.JUMP, "Holding the jump key jumps again after the landing")
	var start := jumper.pos.x
	_step(sim, {1: Intent.make(Vector2.LEFT)}, 10)
	check(is_equal_approx(jumper.pos.x, start - PARAMS.run_speed * 10.0 / 60.0), "In the air it moves where its keys say, as fast as running")
	var hop := _live()
	hop.athletes[0].pos = Vector2(230, 0)
	hop.athletes[1].pos = Vector2(300, 0)
	_step(hop, {0: Intent.make(Vector2.RIGHT, Intent.JUMP)}, 45)
	check(hop.athletes[0].action == AthleteState.Action.JUMP and hop.holder == 0 and hop.athletes[0].pos.x > hop.athletes[1].pos.x, "A jump goes over the other athlete, the ball in the hands")
	_step(hop, {}, 60)
	check(hop.holder == 0 and hop.ball_mode == MatchSim.BallMode.HELD and not _kinds().has(&"shot"), "and lands still holding it: a jump is only a jump (G8T-2)")

	# A key pressed while busy is done as soon as the athlete is free (buffer).
	var busy := _live()
	var thief := busy.athletes[1]
	thief.pos = Vector2(400, 0)
	_step(busy, {1: Intent.make(Vector2.ZERO, Intent.JUMP)})
	while thief.action == AthleteState.Action.JUMP:
		_step(busy, {})
	_step(busy, {1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	check_eq(thief.action, AthleteState.Action.LAND, "(a lunge pressed while landing waits)")
	_step(busy, {}, PARAMS.land_ticks)
	check_eq(thief.action, AthleteState.Action.STEAL, "and happens when the landing ends")
	var late := _live()
	late.athletes[1].pos = Vector2(400, 0)
	_step(late, {1: Intent.make(Vector2.ZERO, Intent.JUMP)})
	while late.athletes[1].action == AthleteState.Action.JUMP:
		_step(late, {})
	_step(late, {1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	late.athletes[1].action_tick = -PARAMS.buffer_ticks - 4  # a long wait: the press is forgotten
	_step(late, {}, PARAMS.land_ticks + PARAMS.buffer_ticks + 6)
	check(late.athletes[1].action != AthleteState.Action.STEAL, "but only for a moment")


## One jump shot by the holder of `team` from `x`, J held for `hold` ticks then let go, the other athlete far away.
## Returns the points scored. With `button` SUPER and a full bar it is a super shot.
func _shoot(rng_seed: int, x: float, hold: int, team: int = 0, button: int = Intent.THROW) -> int:
	var sim := _live(rng_seed)
	if team == 1:
		sim.rules.possession = 1
		sim._setup_inbound(-1)
		_step(sim, {}, PARAMS.inbound_ticks)
	sim.athletes[team].pos = Vector2(x, 0)
	# Out of the way: behind the shooter, or under the rim when it shoots from its own end.
	var side := MatchRules.attack_side(team)
	sim.athletes[1 - team].pos = Vector2(PARAMS.rim_x(side if absf(PARAMS.rim_x(side) - x) > 300.0 else -side), 0)
	sim.athletes[team].energy = PARAMS.energy_max
	_step(sim, {team: Intent.make(Vector2.ZERO, button)}, hold + 1)
	_step(sim, {}, 240)
	var score := _last(&"score")
	return int(score[3]) if not score.is_empty() else 0


func _test_set_shot() -> void:
	var sim := _live()
	var shooter := sim.athletes[0]
	shooter.pos = Vector2(HOOP.x - 100.0, 0)
	shooter.facing = Vector2.LEFT
	sim.athletes[1].pos = Vector2(60, 0)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW)})
	check(shooter.action == AthleteState.Action.JUMP_SHOT and shooter.vz > 0.0, "J with the ball starts a jump shot (G8T-2)")
	check_eq(shooter.facing, Vector2.RIGHT, "facing the rim")
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, PARAMS.sweet_tick)
	check(sim.holder == 0 and shooter.z > 10.0, "The ball stays in the hands while J is held, up in the air")
	check(sim.ball_world().z >= shooter.z + PARAMS.release_height - 0.01, "raised high")
	var energy := shooter.energy
	_step(sim, {})
	check(sim.ball_mode == MatchSim.BallMode.SHOT and sim.holder == -1 and sim.shooter == 0, "Letting go shoots")
	check(_last(&"shot")[3] == 100, "A release on the sweet tick is a full-quality shot")
	check(shooter.action == AthleteState.Action.SHOOT and shooter.energy >= energy + PARAMS.energy_shot, "The shooter comes down, %d energy richer" % PARAMS.energy_shot)
	check_eq(sim.shot_points, 2, "From inside the line it is worth 2")
	var apex := 0.0
	for tick in 200:
		if _kinds().has(&"score"):
			break
		_step(sim, {})
		apex = maxf(apex, sim.ball_world().z)
	check(apex >= PARAMS.ball.rim_z + 40.0, "The arc peaks at least 40 px above the rim (%.0f)" % apex)
	check(sim.rules.score[0] == 2, "It scores (the ball is %d px across now)" % roundi(PARAMS.ball.ball_radius * 2.0))


func _test_jump_shot() -> void:
	var near := ShotModel.green_window(999.0, 100.0, PARAMS)
	var three := ShotModel.green_window(999.0, PARAMS.three_point_distance + 10.0, PARAMS)
	var far := ShotModel.green_window(999.0, 290.0, PARAMS)
	check(near > three and three > far, "The green window narrows with the distance (%.1f, %.1f, %.1f ticks)" % [near, three, far])
	var line := PARAMS.three_point_distance
	var points := []
	for gap: float in [line - 1.0, line]:
		var at := _live()
		at.athletes[0].pos = Vector2(HOOP.x - gap, 0)
		at.athletes[1].pos = Vector2(60, 0)
		_step(at, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, PARAMS.sweet_tick + 1)
		_step(at, {})
		points.append(at.shot_points)
	check_eq(points, [2, 3], "%d px from the rim along x is still 2, %d px is 3" % [line - 1.0, line])

	var perfect := 0
	var late := 0
	var threes := 0
	var mirrored := 0
	var off_far := 0
	for rng_seed in 30:
		perfect += 1 if _shoot(rng_seed, HOOP.x - 100.0, PARAMS.sweet_tick) == 2 else 0
		late += 1 if _shoot(rng_seed, HOOP.x - 100.0, PARAMS.max_hold_ticks + 5) > 0 else 0
		threes += 1 if _shoot(rng_seed, HOOP.x - line - 10.0, PARAMS.sweet_tick) == 3 else 0
		mirrored += 1 if _shoot(rng_seed, PARAMS.rim_x(-1) + 100.0, PARAMS.sweet_tick, 1) == 2 else 0
		off_far += 1 if _shoot(rng_seed, HOOP.x - 280.0, PARAMS.sweet_tick + 3) > 0 else 0
	check_eq(perfect, 30, "A sweet release from mid range always scores 2")
	check_eq(mirrored, 30, "and so does team 1's at the left rim")
	check(late < 20, "Holding too long scores much less often (%d of 30)" % late)
	check(threes >= 27, "A sweet release from beyond the line scores 3 nearly always (%d of 30)" % threes)
	var near_late := 0
	for rng_seed in 30:
		near_late += 1 if _shoot(rng_seed, HOOP.x - 100.0, PARAMS.sweet_tick + 3) > 0 else 0
	check(off_far < near_late, "Three ticks late is still green near the rim but not far out (%d near, %d far, of 30)" % [near_late, off_far])

	# From any distance: a release at once scores now and then, one on the sweet tick far more.
	for distance: float in [100.0, 140.0, 185.0, 200.0, 260.0, 320.0, 420.0, 500.0]:
		var tapped := 0
		var sweet := 0
		for rng_seed in 60:
			tapped += 1 if _shoot(rng_seed * 13 + 1, HOOP.x - distance, 2) > 0 else 0
			sweet += 1 if _shoot(rng_seed * 13 + 1, HOOP.x - distance, PARAMS.sweet_tick) > 0 else 0
		check(tapped <= 21, "%d px: the worst release scores 35 %% at the very most (%d of 60)" % [distance, tapped])
		check(sweet >= (54 if distance <= 320.0 else 36) and sweet >= tapped * 2, "%d px: a sweet one far more (%d of 60)" % [distance, sweet])

	var held := _live()
	held.athletes[0].pos = Vector2(HOOP.x - 100.0, 0)
	held.athletes[1].pos = Vector2(60, 0)
	_step(held, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, PARAMS.max_hold_ticks + 2)
	check(held.ball_mode == MatchSim.BallMode.SHOT and _last(&"shot")[3] < 100, "The ball leaves by itself at the end of the meter, as a poor shot")
	var pressed := _live()
	pressed.athletes[0].pos = Vector2(HOOP.x - 100.0, 0)
	pressed.athletes[1].pos = Vector2(HOOP.x - 100.0 + PARAMS.athlete_radius * 2.0, 0)
	_step(pressed, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, PARAMS.sweet_tick + PARAMS.green_ticks as int + 1)
	_step(pressed, {})
	check(_last(&"shot")[3] < 100, "The edge of the green window is not green with a defender on the shooter")

	var air := _live()
	air.athletes[0].pos = Vector2(HOOP.x - 200.0, 0)
	air.athletes[1].pos = Vector2(60, 0)
	_jump_and_shoot(air, 0, TOP, Vector2.ZERO, 60)
	check(_kinds().has(&"shot") and _last(&"shot")[3] == 100, "A tap of J at the top of a W jump shoots from the air (G8T-3)")


func _test_fake() -> void:
	var sim := _live()
	var shooter := sim.athletes[0]
	shooter.pos = Vector2(HOOP.x - 120.0, 0)
	sim.athletes[1].pos = Vector2(60, 0)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.DOWN)}, 20)
	check(shooter.action == AthleteState.Action.FAKE and sim.holder == 0 and _kinds().count(&"fake") == 1, "S held with the ball is a pump fake: the ball stays up, one fake event")
	check(is_zero_approx(shooter.z) and not _kinds().has(&"shot") and sim.pose_of(0) == &"fake", "on the floor, nothing thrown, the view shows a fake")
	_step(sim, {})
	check_eq(shooter.action, AthleteState.Action.LAND, "Let go, it needs a moment")
	_step(sim, {}, PARAMS.fake_recover_ticks)
	check_eq(shooter.action, AthleteState.Action.FREE, "then it is free again")
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.DOWN)}, 5)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.DOWN | Intent.THROW)})
	check_eq(shooter.action, AthleteState.Action.JUMP_SHOT, "Out of a fake, J goes straight into the jump shot")


func _test_dunk() -> void:
	var sure: MatchParams = PARAMS.duplicate()
	sure.dunk_success = 1.0
	var sim := _live(1, sure)
	var dunker := sim.athletes[0]
	dunker.pos = Vector2(HOOP.x - PARAMS.dunk_range + 10.0, 0)
	sim.athletes[1].pos = Vector2(60, 0)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.JUMP)})
	check(dunker.action == AthleteState.Action.JUMP, "W with the ball near the rim is a jump, not yet a dunk")
	_step(sim, {}, TOP - 1)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW)})
	check(dunker.action == AthleteState.Action.DUNK and dunker.facing == Vector2.RIGHT, "J in the air in the dunk zone is a dunk")
	_step(sim, {}, PARAMS.dunk_ticks - 1)
	check(sim.rules.score[0] == 0 and absf(sim.ball_world().x - HOOP.x) < PARAMS.dunk_reach + PARAMS.hand_forward + 1.0 and sim.ball_world().z > PARAMS.ball.rim_z, "The dunker glides to the rim, the ball over it")
	_step(sim, {})
	check(_kinds().has(&"dunk") and sim.rules.score[0] == 2 and _last(&"score")[3] == 2, "and slams it down: 2 points")

	var plain := _live(1, sure)
	plain.athletes[0].pos = Vector2(HOOP.x - PARAMS.dunk_range + 10.0, 0)
	plain.athletes[1].pos = Vector2(60, 0)
	_jump_and_shoot(plain, 0, 0, Vector2.ZERO, 60)
	check(not _kinds().has(&"dunk") and not _kinds().has(&"shot") and plain.holder == 0, "A jump near the rim without J never dunks: it lands with the ball")
	var low := _live(1, sure)
	low.athletes[0].pos = Vector2(HOOP.x - 30.0, 0)
	low.athletes[1].pos = Vector2(60, 0)
	_jump_and_shoot(low, 0, 2)
	check(low.athletes[0].action != AthleteState.Action.DUNK and not _kinds().has(&"shot"), "Too low in the jump (under %d px), J does nothing" % PARAMS.dunk_min_z)


	var shaky: MatchParams = PARAMS.duplicate()
	shaky.dunk_success = 0.0
	var brick := _live(1, shaky)
	brick.athletes[0].pos = Vector2(HOOP.x - 40.0, 0)
	brick.athletes[1].pos = Vector2(60, 0)
	_jump_and_shoot(brick, 0, TOP, Vector2.ZERO, PARAMS.dunk_ticks + 2)
	check(_kinds().has(&"brick") and not _kinds().has(&"dunk") and brick.rules.score[0] == 0, "A dunk that misses bricks off the rim: no points")
	check(brick.ball_mode == MatchSim.BallMode.LOOSE and brick.ball_world().x < HOOP.x, "the ball loose, back into the court")


func _test_super() -> void:
	var sim := _live()
	var me := sim.athletes[0]
	me.pos = Vector2(HOOP.x - 230.0, 0)
	sim.athletes[1].pos = Vector2(60, 0)
	me.energy = PARAMS.energy_max - 2.0
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.SUPER)})
	check(me.action == AthleteState.Action.FREE and sim.holder == 0 and not _kinds().has(&"super"), "Without a full bar SUPER does nothing")
	_step(sim, {})
	me.energy = PARAMS.energy_max
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.SUPER)})
	check(me.action == AthleteState.Action.SUPER and me.energy <= PARAMS.energy_per_second / 60.0 + 0.001 and _kinds().has(&"super"), "With a full bar it starts a super shot and empties the bar (%.3f: this tick's trickle)" % me.energy)
	_step(sim, {}, PARAMS.super_ticks - 1)
	check(sim.holder == 0, "The ball leaves after a fixed wind-up")
	_step(sim, {})
	check(sim.ball_mode == MatchSim.BallMode.SHOT and sim.shot_super and _last(&"shot")[3] == 100, "as a perfect shot marked super")
	check(me.energy < PARAMS.energy_shot, "A super shot earns no energy (%.1f)" % me.energy)
	check_eq(sim.shot_points, 3, "From beyond the line it is worth 3")
	_step(sim, {}, 200)
	check_eq(sim.rules.score[0], 3, "and scores")
	var makes := 0
	for rng_seed in 10:
		var far := _live(rng_seed + 1)
		far.athletes[0].pos = Vector2(HOOP.x - 280.0, 0)
		far.athletes[1].pos = Vector2(60, 0)
		far.athletes[0].energy = PARAMS.energy_max
		_step(far, {0: Intent.make(Vector2.ZERO, Intent.SUPER)})
		_step(far, {}, 240)
		makes += 1 if far.rules.score[0] == 3 else 0
	check_eq(makes, 10, "A super shot has no error: from 280 px it scores every time")
	var missed := []
	for seat in 2:
		for distance in range(60, 541, 20):
			if _shoot(1, PARAMS.rim_x(MatchRules.attack_side(seat)) - MatchRules.attack_side(seat) * distance, 0, seat, Intent.SUPER) == 0:
				missed.append([seat, distance])
	check_eq(missed, [], "and so it does from anywhere on the court, at either rim")
	for jump_at: int in [PARAMS.super_ticks / 2, PARAMS.super_ticks + 2]:
		var guarded := _live()
		guarded.athletes[0].pos = Vector2(HOOP.x - 120.0, 0)
		guarded.athletes[1].pos = Vector2(HOOP.x - 120.0 + PARAMS.athlete_radius * 2.0, 0)
		guarded.athletes[0].energy = PARAMS.energy_max
		events.clear()
		for tick in 200:
			var go := Intent.make(Vector2.ZERO, Intent.SUPER if tick == 0 else 0)
			var jump := Intent.make(Vector2.ZERO, Intent.JUMP if tick >= jump_at and tick < jump_at + 2 else 0)
			_step(guarded, {0: go, 1: jump})
		check(not _kinds().has(&"block") and guarded.rules.score[0] > 0,
				"A super shot cannot be blocked (jump at tick %d, next to the shooter): it scores" % jump_at)


func _test_energy() -> void:
	var sim := _live()
	var athlete := sim.athletes[1]
	_step(sim, {}, 60)
	check(is_equal_approx(athlete.energy, PARAMS.energy_start + PARAMS.energy_per_second), "Energy grows %.1f a second while the ball is live" % PARAMS.energy_per_second)
	athlete.energy = PARAMS.energy_max - 0.5
	_step(sim, {}, 60)
	check_eq(athlete.energy, PARAMS.energy_max, "up to the full bar")
	var scorer := sim.athletes[0]
	scorer.energy = 10.0
	sim._score(0, 2, 0)
	check_eq(scorer.energy, 10.0 + PARAMS.energy_score, "A basket gives the scorer %d" % PARAMS.energy_score)
	_step(sim, {}, PARAMS.inbound_ticks - 1)
	check_eq(scorer.energy, 10.0 + PARAMS.energy_score, "Nothing grows during an inbound")


## Seat 1 lunges (with `button`) at seat 0 standing `gap` px to its left; returns the sim after the lunge reached.
func _lunge(gap: float, button: int = Intent.THROW, victim_intent: Intent = null) -> MatchSim:
	var sim := _live()
	sim.athletes[0].pos = Vector2(300, 0)
	sim.athletes[1].pos = Vector2(300.0 + gap, 0)
	_step(sim, {})
	_step(sim, {1: Intent.make(Vector2.ZERO, button), 0: victim_intent})
	_step(sim, {0: victim_intent}, PARAMS.steal_active_tick)
	return sim


func _test_steal() -> void:
	var sim := _lunge(30.0)
	var holder := sim.athletes[0]
	var thief := sim.athletes[1]
	check(_kinds().has(&"steal") and _last(&"steal")[2] == 1 and _last(&"steal")[3] == 0, "J without the ball lunges; in reach in front it hits the holder")
	check(sim.holder == 1 and sim.rules.possession == 1 and thief.action == AthleteState.Action.FREE, "and takes the ball (G8T-2)")
	check_eq(holder.action, AthleteState.Action.STUN, "The holder is stunned")
	check(thief.energy >= PARAMS.energy_start + PARAMS.energy_steal, "The stealer gains %d energy" % PARAMS.energy_steal)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.STEAL)}, PARAMS.steal_stun_ticks - 2)
	check(holder.action == AthleteState.Action.STUN and sim.holder == 1, "A stunned athlete does nothing for %d ticks" % PARAMS.steal_stun_ticks)
	check_eq(_lunge(30.0, Intent.STEAL).holder, 1, "K lunges as well")

	var far := _lunge(PARAMS.steal_range_x + PARAMS.steal_lunge_ticks * PARAMS.run_speed / 60.0 + 12.0)
	check(far.holder == 0 and far.athletes[1].action == AthleteState.Action.STUN and far.athletes[1].stun_ticks == PARAMS.whiff_stun_ticks,
			"Out of reach the lunge takes nothing and leaves the stealer off balance (G8T-4)")
	check(_kinds().has(&"whiff"), "(a whiff event)")
	_step(far, {}, PARAMS.whiff_stun_ticks)
	_step(far, {1: Intent.make(Vector2.ZERO, Intent.THROW)})
	check_eq(far.athletes[1].action, AthleteState.Action.STEAL, "then it may lunge again")

	var behind := _live()
	behind.athletes[0].pos = Vector2(300, 0)
	behind.athletes[1].pos = Vector2(326, 0)
	behind.athletes[1].facing = Vector2.RIGHT
	_step(behind, {1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	_step(behind, {}, PARAMS.steal_active_tick)
	check_eq(behind.holder, 0, "A lunge facing away from the holder takes nothing")

	var airborne := _lunge(30.0, Intent.THROW, Intent.make(Vector2.ZERO, Intent.JUMP))
	check(airborne.holder == 0 and airborne.athletes[0].action != AthleteState.Action.STUN, "A holder in the air cannot be reached")
	var shooting := _lunge(30.0, Intent.THROW, Intent.make(Vector2.ZERO, Intent.THROW))
	check(shooting.athletes[0].action != AthleteState.Action.STUN, "nor one already up in its jump shot")
	var empty := _live()
	empty.athletes[0].pos = Vector2(300, 0)
	empty.athletes[1].pos = Vector2(330, 0)
	empty.holder = -1
	empty.ball_mode = MatchSim.BallMode.LOOSE
	empty._set_ball_world(Vector3(100, 0, 20), Vector3.ZERO)
	_step(empty, {})
	_step(empty, {1: Intent.make(Vector2.ZERO, Intent.THROW)})
	_step(empty, {}, PARAMS.steal_active_tick)
	check(empty.athletes[0].stun_ticks == PARAMS.stagger_ticks and empty.athletes[0].action == AthleteState.Action.STUN and _kinds().has(&"stun"), "An opponent without the ball staggers")


## A stealer whose player saw the holder a few ticks ago (an online player): the lunge is judged by what it saw, but
## never further back than the limit. The holder runs away during the lunge (and, in the last case, before it).
func _test_lag_compensation() -> void:
	var start := 40.0
	for case: Array in [[0, true, true, "what it saw a moment ago is honoured"], [0, false, false, "without it the holder got away"],
			[20, true, false, "but no further back than the limit"]]:
		var sim := _live()
		var holder := sim.athletes[0]
		var thief := sim.athletes[1]
		holder.pos = Vector2(300, 0)
		thief.pos = Vector2(300.0 + start, 0)
		_step(sim, {}, 2)
		var seen_at := sim.tick
		_step(sim, {0: Intent.make(Vector2.LEFT)}, int(case[0]))
		var press := Intent.make(Vector2.ZERO, Intent.THROW)
		press.view_tick = seen_at if case[1] else -1
		_step(sim, {0: Intent.make(Vector2.LEFT), 1: press})
		for tick in PARAMS.steal_active_tick:
			var hold := Intent.make(Vector2.ZERO, Intent.THROW)
			hold.view_tick = press.view_tick
			_step(sim, {0: Intent.make(Vector2.LEFT), 1: hold})
		check_eq(holder.action == AthleteState.Action.STUN, case[2], "Lag compensation of a steal: %s" % case[3])


## Seat 0 shoots from `x` (J held to the sweet tick); seat 1 stands `gap` px from it (+ in front, − behind) and jumps
## `jump_at` ticks after the shot began.
func _block_try(gap: float, jump_at: int, x: float = HOOP.x - 120.0) -> MatchSim:
	var sim := _live()
	sim.athletes[0].pos = Vector2(x, 0)
	sim.athletes[1].pos = Vector2(x + gap, 0)
	for tick in 120:
		var shoot := Intent.make(Vector2.ZERO, Intent.THROW if tick < PARAMS.sweet_tick else 0)
		var jump := Intent.make(Vector2.ZERO, Intent.JUMP if tick == jump_at else 0)
		_step(sim, {0: shoot, 1: jump})
		if _kinds().has(&"block") or _kinds().has(&"score"):
			break
	return sim


func _test_block() -> void:
	var sim := _block_try(PARAMS.athlete_radius * 2.0 + 4.0, 6)
	var block := _last(&"block")
	check(not block.is_empty() and block[2] == 1 and block[3] == 0, "A jump in front of a shooter blocks it (the event names blocker and shooter)")
	check(sim.athletes[1].energy >= PARAMS.energy_start + PARAMS.energy_block, "The blocker gains %d energy" % PARAMS.energy_block)
	var blocker := sim.athletes[1]
	var shooter := sim.athletes[0]
	var landed_x := INF
	var shooter_touched := false
	for tick in 120:
		_step(sim, {0: Intent.make(Vector2(signf(sim.ball_world().x - shooter.pos.x), 0.0)), 1: Intent.make(Vector2.ZERO)})
		if tick < PARAMS.block_lock_ticks - 2:
			shooter_touched = shooter_touched or sim.holder == 0
		if sim.holder >= 0:
			break
		if sim.ball_world().z <= PARAMS.ball.ball_radius + 1.0 and landed_x == INF:
			landed_x = sim.ball_world().x
	check(not shooter_touched, "The shooter cannot touch the blocked ball for %d ticks" % PARAMS.block_lock_ticks)
	check(sim.holder == 1, "The blocked ball drops to the blocker, who takes it (G8T-2)")
	check(not _kinds().has(&"score"), "Nothing scores")
	if blocker == null:
		pass
	_block_try(-(PARAMS.athlete_radius * 2.0 + 4.0), 6)
	check(not _kinds().has(&"block"), "A jump behind the shooter blocks nothing: only a ball coming from the front")
	var calm := _live()
	calm.athletes[1].pos = Vector2(300, 0)
	_step(calm, {1: Intent.make(Vector2.ZERO, Intent.JUMP)}, 70)
	check(not _kinds().has(&"block") and calm.holder == 0, "A jump far from any shot does nothing")
	var rim := _live()
	rim.athletes[0].pos = Vector2(HOOP.x - 100.0, 0)
	rim.athletes[1].pos = Vector2(HOOP.x, 0)
	var at_rim := false
	for tick in 150:
		var shoot := Intent.make(Vector2.ZERO, Intent.THROW if tick < PARAMS.sweet_tick else 0)
		var near := rim.ball_mode == MatchSim.BallMode.SHOT and absf(rim.ball_world().x - HOOP.x) < 40.0
		_step(rim, {0: shoot, 1: Intent.make(Vector2.ZERO, Intent.JUMP if near else 0)})
		at_rim = at_rim or (rim.athletes[1].z > 40.0 and near)
	check(at_rim and not _kinds().has(&"block"), "A hand at the rim blocks nothing (no goaltending)")


func _test_block_score() -> void:
	for case: Array in [[1, 1, 2, "A blocked ball that falls through the blocker's attacking rim scores 2 for the blocker"],
			[0, 0, 3, "One that falls through the shooter's rim keeps the shot's points"]]:
		var sim := _live()
		sim.athletes[0].pos = Vector2(CENTRE, 0)
		sim.athletes[1].pos = Vector2(CENTRE + 40.0, 0)
		sim.holder = -1
		sim.shooter = 0
		sim.shot_points = 3
		sim.blocked_by = 1
		var side := MatchRules.attack_side(int(case[0]))
		sim._set_ball_world(Vector3(PARAMS.rim_x(side), 0.0, PARAMS.ball.rim_z + 60.0), Vector3(0.0, 0.0, -50.0))
		sim.ball_mode = MatchSim.BallMode.LOOSE
		_step(sim, {}, 40)
		check(sim.rules.score[int(case[1])] == int(case[2]) and sim.rules.score[1 - int(case[1])] == 0, "%s (%s)" % [case[3], sim.rules.score])
		if int(case[0]) == 1:
			check(_kinds().has(&"block_score") and _last(&"block_score")[2] == 1, "with a block_score event")


func _test_stance() -> void:
	var sim := _live()
	var wall := sim.athletes[1]
	wall.pos = Vector2(400, 0)
	_step(sim, {1: Intent.make(Vector2.LEFT, Intent.DOWN)}, 10)
	check(wall.action == AthleteState.Action.STANCE and wall.pos.x == 400.0 and sim.pose_of(1) == &"stance", "S without the ball plants the block stance: no running")
	sim.holder = -1
	sim._set_ball_world(Vector3(360, 0, 30), Vector3(200, 0, 40))
	sim.ball_mode = MatchSim.BallMode.LOOSE
	var bounced := false
	for tick in 30:
		_step(sim, {1: Intent.make(Vector2.ZERO, Intent.DOWN)})
		bounced = bounced or _kinds().has(&"wall")
	check(bounced and CourtFrame.velocity_to_world(sim.ball.velocity, sim.frame_side).x < 0.0 and sim.holder == -1, "A ball flying into it bounces back, and it does not catch it")
	_step(sim, {})
	check_eq(wall.action, AthleteState.Action.FREE, "Let go of S, it is free")


func _test_pickup() -> void:
	var miss := _live()
	miss.athletes[0].pos = Vector2(HOOP.x - 100.0, 0)
	miss.athletes[1].pos = Vector2(HOOP.x - 30.0, 0)
	_step(miss, {0: Intent.make(Vector2.ZERO, Intent.THROW)})
	_step(miss, {})
	var scored := false
	var inside := true
	for tick in 600:
		var at := miss.ball_world()
		inside = inside and at.x >= PARAMS.min_x() - 1.0 and at.x <= PARAMS.max_x() + 1.0
		_step(miss, {1: Intent.make(Vector2(signf(at.x - miss.athletes[1].pos.x), 0))})
		scored = scored or miss.rules.score[0] > 0
		if miss.holder >= 0:
			break
	check(scored or (miss.holder >= 0 and _kinds().has(&"pickup")), "A missed shot stays in play and can be picked up (or it went in)")
	check(inside, "The ball stays on the court")
	var own := _live()
	var shooter := own.athletes[0]
	shooter.pos = Vector2(HOOP.x - 200.0, 0)
	own.athletes[1].pos = Vector2(60, 0)
	_step(own, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, 6)
	_step(own, {})
	own._set_ball_world(own.hand_of(shooter) - Vector3(0, 0, 20), Vector3.ZERO)
	own.ball_mode = MatchSim.BallMode.LOOSE
	_step(own, {})
	check(own.holder == -1 and shooter.action == AthleteState.Action.SHOOT, "A shooter in the air cannot catch the ball it just let go")


func _test_clock() -> void:
	var sim := _live()
	check_eq(sim.rules.ticks_left, PARAMS.match_seconds * 60, "The 60-second clock starts with the ball live")
	_step(sim, {}, 60)
	check_eq(sim.rules.ticks_left, PARAMS.match_seconds * 60 - 60, "and runs a second in 60 ticks")
	sim.rules.score[0] = 2
	sim.rules.ticks_left = 3
	_step(sim, {}, 3)
	check(sim.rules.is_over() and sim.rules.winner == 0 and events.back() == [sim.tick, &"over", 0, 0], "At zero the side ahead wins")
	var tick := sim.tick
	var bytes := sim.snapshot()
	_step(sim, {0: Intent.make(Vector2.RIGHT, Intent.THROW)}, 30)
	check(sim.tick == tick and sim.snapshot() == bytes, "A finished match stands still")

	var buzzer := _live()
	buzzer.athletes[0].pos = Vector2(HOOP.x - 100.0, 0)
	buzzer.athletes[1].pos = Vector2(60, 0)
	buzzer.rules.ticks_left = 5
	_step(buzzer, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, PARAMS.sweet_tick + 1)
	_step(buzzer, {})
	check(buzzer.rules.ticks_left == 0 and not buzzer.rules.is_over() and buzzer.ball_mode == MatchSim.BallMode.SHOT, "A shot begun before zero is waited for")
	_step(buzzer, {}, 200)
	check(buzzer.rules.is_over() and buzzer.rules.winner == 0 and buzzer.rules.score[0] == 2, "and a basket on the buzzer wins")


func _test_overtime() -> void:
	var sim := _live()
	sim.rules.ticks_left = 1
	_step(sim, {})
	check(not sim.rules.is_over() and sim.rules.overtime == 1 and events.back()[1] == &"overtime", "A tie at zero starts an overtime")
	check(sim.rules.phase == MatchRules.Phase.INBOUND and sim.rules.ticks_left == PARAMS.overtime_seconds * 60, "of %d seconds" % PARAMS.overtime_seconds)
	check(sim.holder == -1 and sim.tip_pending and sim.athletes[0].pos.x == CENTRE - PARAMS.tip_gap, "from a jump ball at the centre")
	_step(sim, {}, PARAMS.inbound_ticks)
	check(sim.rules.phase == MatchRules.Phase.OVERTIME and _last(&"tip").size() > 0, "The ball goes up in the overtime")
	_step(sim, {}, PARAMS.overtime_seconds * 60 + 200)
	check(sim.rules.overtime >= 2 and not sim.rules.is_over(), "Still tied: another overtime")
	_step(sim, {}, PARAMS.inbound_ticks)
	sim._score(1, 3, 1)
	_step(sim, {}, PARAMS.inbound_ticks + PARAMS.overtime_seconds * 60)
	check(sim.rules.is_over() and sim.rules.winner == 1, "A lead at the end of an overtime wins")

	var idle := _live()
	idle.rules.ticks_left = 1
	_step(idle, {}, (PARAMS.inbound_ticks + PARAMS.overtime_seconds * 60) * (MatchRules.MAX_OVERTIMES + 1) + 400)
	check(idle.rules.is_over() and idle.rules.winner == -1 and idle.rules.overtime == MatchRules.MAX_OVERTIMES,
			"A 0-0 idle match ends in a draw after %d overtimes" % MatchRules.MAX_OVERTIMES)


func _test_poses() -> void:
	var sim := _live()
	sim.athletes[0].pos = Vector2(CENTRE, 0)
	sim.athletes[1].pos = Vector2(CENTRE + 80.0, 0)
	check_eq([sim.pose_of(0), sim.pose_of(1)], [&"dribble", &"idle"], "The holder dribbles, the other stands")
	_step(sim, {1: Intent.make(Vector2.RIGHT)})
	check_eq(sim.pose_of(1), &"run", "A runner runs")
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW), 1: Intent.make(Vector2.ZERO, Intent.JUMP)})
	check_eq([sim.pose_of(0), sim.pose_of(1)], [&"shoot_charge", &"block"], "A jump shot with its meter and a jump against it")
	_step(sim, {})
	check_eq(sim.pose_of(0), &"shoot", "After the release the shooter follows through")
	var hop := _live()
	_step(hop, {0: Intent.make(Vector2.ZERO, Intent.JUMP)})
	check_eq(hop.pose_of(0), &"jump", "A jump with the ball is a plain jump")
	var other := _live()
	_step(other, {1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	check_eq(other.pose_of(1), &"steal", "A lunge")
	_step(other, {0: Intent.make(Vector2.RIGHT, Intent.DASH)})
	check_eq(other.pose_of(0), &"dash", "A dash")
	var stance := _live()
	_step(stance, {1: Intent.make(Vector2.ZERO, Intent.DOWN)})
	check_eq(stance.pose_of(1), &"stance", "A block stance")
	var fake := _live()
	_step(fake, {0: Intent.make(Vector2.ZERO, Intent.DOWN)})
	check_eq(fake.pose_of(0), &"fake", "A pump fake")
	var land := _live()
	_step(land, {1: Intent.make(Vector2.ZERO, Intent.JUMP)})
	while land.athletes[1].action == AthleteState.Action.JUMP:
		_step(land, {})
	check_eq(land.pose_of(1), &"land", "A landing")
	var super_shot := _live()
	super_shot.athletes[0].energy = PARAMS.energy_max
	_step(super_shot, {0: Intent.make(Vector2.ZERO, Intent.SUPER)})
	check_eq(super_shot.pose_of(0), &"super", "A super shot")


## Seat 0 jumps from `x` and holds J from the jump's tick `press` to `release` (0: never lets go), drifting along
## `drift`. Returns the sim afterwards.
func _air(rng_seed: int, x: float, press: int, release: int, drift: Vector2 = Vector2.ZERO) -> MatchSim:
	var sim := _live(rng_seed)
	sim.athletes[0].pos = Vector2(x, 0)
	sim.athletes[1].pos = Vector2(60, 0)
	_step(sim, {0: Intent.make(drift, Intent.JUMP)})
	for tick in range(1, 90):
		var held := tick >= press and (release <= 0 or tick < release)
		_step(sim, {0: Intent.make(drift, Intent.THROW if held else 0)})
		if sim.ball_mode != MatchSim.BallMode.HELD:
			break
	return sim


func _test_air_shot() -> void:
	var top := ShotModel.air_sweet(PARAMS)
	var sim := _air(1, HOOP.x - 120.0, 10, 0)
	check(sim.ball_mode == MatchSim.BallMode.SHOT and _last(&"shot")[3] < 100 and sim.athletes[0].action == AthleteState.Action.LAND, "J held in the air until landing goes up on landing, as a poor shot")
	var aiming := _live()
	aiming.athletes[0].pos = Vector2(HOOP.x - 120.0, 0)
	aiming.athletes[1].pos = Vector2(60, 0)
	_step(aiming, {0: Intent.make(Vector2.ZERO, Intent.JUMP)})
	_step(aiming, {}, 8)
	_step(aiming, {0: Intent.make(Vector2.RIGHT, Intent.THROW)})
	check(aiming.athletes[0].action == AthleteState.Action.AIR_SHOT and aiming.pose_of(0) == &"shoot_charge", "J in a jump with the ball, away from the rim, aims a shot from the air")
	var from := aiming.athletes[0].pos.x
	_step(aiming, {0: Intent.make(Vector2.RIGHT, Intent.THROW)}, 5)
	check(aiming.athletes[0].pos.x > from and aiming.holder == 0, "It still drifts while aiming, the ball in the hands")
	var perfect := 0
	var early := 0
	for rng_seed in 30:
		var at_top := _air(rng_seed, HOOP.x - 120.0, 8, top + 1)
		perfect += 1 if at_top.ball_mode == MatchSim.BallMode.SHOT and _last(&"shot")[3] == 100 else 0
		_step(at_top, {}, 200)
		early += 0 if at_top.rules.score[0] > 0 else 1
	check_eq(perfect, 30, "Let go at the top of the jump: a perfect shot from the air")
	check_eq(early, 0, "and it scores every time from 120 px")
	var soon := _air(1, HOOP.x - 120.0, 3, 6)
	check(_last(&"shot")[3] < 100, "Let go early in the jump it is not perfect (%d)" % _last(&"shot")[3])
	check(ShotModel.green_window(999.0, 280.0, PARAMS) < ShotModel.green_window(999.0, 100.0, PARAMS), "Far out the window is narrower in the air too")
	var dunk_params: MatchParams = PARAMS.duplicate()
	dunk_params.dunk_success = 1.0
	var dunk := _live(1, dunk_params)
	dunk.athletes[0].pos = Vector2(HOOP.x - 40.0, 0)
	dunk.athletes[1].pos = Vector2(60, 0)
	_step(dunk, {0: Intent.make(Vector2.ZERO, Intent.JUMP)})
	_step(dunk, {}, top - 1)
	_step(dunk, {0: Intent.make(Vector2.ZERO, Intent.THROW)})
	check_eq(dunk.athletes[0].action, AthleteState.Action.DUNK, "Near the rim, J in the air is still a dunk")
	var guarded := _live()
	guarded.athletes[0].pos = Vector2(HOOP.x - 120.0, 0)
	guarded.athletes[1].pos = Vector2(HOOP.x - 120.0 + PARAMS.athlete_radius * 2.0 + 2.0, 0)
	_step(guarded, {0: Intent.make(Vector2.ZERO, Intent.JUMP), 1: Intent.make(Vector2.ZERO, Intent.JUMP)})
	for tick in 40:
		_step(guarded, {0: Intent.make(Vector2.ZERO, Intent.THROW if tick > 3 else 0)})
	check(_kinds().has(&"block"), "A shot from the air can be blocked by a jump in front")


func _test_stamina() -> void:
	var sim := _live()
	var runner := sim.athletes[1]
	runner.pos = Vector2(200, 0)
	check_eq(runner.stamina, PARAMS.stamina_max, "Stamina starts full")
	var dashes := 0
	for attempt in 3:
		_step(sim, {1: Intent.make(Vector2.RIGHT, Intent.DASH)})
		dashes += 1 if runner.action == AthleteState.Action.DASH else 0
		_step(sim, {1: Intent.make(Vector2.RIGHT)}, PARAMS.dash_cooldown_ticks + 1)
	var full := floori(PARAMS.stamina_max / PARAMS.dash_cost)
	check_eq(dashes, full, "%d dashes in a row, then no more (%.0f stamina left)" % [full, runner.stamina])
	check(_kinds().has(&"tired") and _last(&"tired")[2] == 1, "A refused dash says so (tired)")
	_step(sim, {}, 120)
	check_eq(runner.stamina, PARAMS.stamina_max, "After a rest it refills")
	_step(sim, {1: Intent.make(Vector2.LEFT, Intent.DASH)})
	check_eq(runner.action, AthleteState.Action.DASH, "and dashes again")
	_step(sim, {}, PARAMS.stamina_delay_ticks - 5)
	check(is_equal_approx(runner.stamina, PARAMS.stamina_max - PARAMS.dash_cost), "Stamina waits a moment after a dash before it refills")
	var bytes := sim.snapshot()
	var copy := MatchSim.new(PARAMS, 1, 9)
	copy.restore(bytes)
	check(copy.snapshot() == bytes and is_equal_approx(copy.athletes[1].stamina, runner.stamina), "Stamina is in the snapshot")


## Seat 0 dunks from 40 px before the rim (W, then J at the top); seat 1 waits under the rim and jumps `jump_at` ticks
## after seat 0 pressed J (-1: never). Returns the sim afterwards.
func _dunk_against(jump_at: int, params: MatchParams = null) -> MatchSim:
	var sure: MatchParams = params if params != null else PARAMS.duplicate()
	sure.dunk_success = 1.0
	var sim := _live(1, sure)
	sim.athletes[0].pos = Vector2(HOOP.x - 40.0, 0)
	sim.athletes[1].pos = Vector2(HOOP.x - 4.0, 0)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.JUMP)})
	_step(sim, {}, TOP - 1)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW)})
	for tick in 80:
		_step(sim, {1: Intent.make(Vector2.ZERO, Intent.JUMP if tick == jump_at else 0)})
		if _kinds().has(&"dunk_block") or _kinds().has(&"score"):
			break
	return sim


func _test_counters() -> void:
	# A dunk can be blocked at the rim, in its last ticks only.
	var blocked_at := -1
	for jump_at in range(0, 14):
		var sim := _dunk_against(jump_at)
		if _kinds().has(&"dunk_block"):
			blocked_at = jump_at
			check(sim.rules.score[0] == 0 and sim.holder == -1 and sim.athletes[1].energy >= PARAMS.energy_start + PARAMS.energy_dunk_block,
					"A jump timed at the dunk blocks it at the rim: no basket, the blocker gains %d" % PARAMS.energy_dunk_block)
			_step(sim, {}, 80)
			check(sim.rules.score[0] == 0, "and the swatted ball does not drop back through the rim")
			break
	check(blocked_at >= 0, "Some jump timing blocks a dunk (first at %d ticks after J)" % blocked_at)
	var late := _dunk_against(-1)
	check(not _kinds().has(&"dunk_block") and late.rules.score[0] == 2, "Without a jump the dunk goes down")

	# A swipe in the air takes a ball held in the air.
	var air := _live()
	air.athletes[0].pos = Vector2(400, 0)
	air.athletes[1].pos = Vector2(400 + PARAMS.athlete_radius * 2.0 + 4.0, 0)
	_step(air, {0: Intent.make(Vector2.ZERO, Intent.JUMP), 1: Intent.make(Vector2.ZERO, Intent.JUMP)})
	_step(air, {}, 8)
	_step(air, {1: Intent.make(Vector2.ZERO, Intent.THROW)})
	check(_kinds().has(&"air_steal") and air.holder == 1 and air.athletes[1].energy >= PARAMS.energy_start + PARAMS.energy_air_steal,
			"Jump + J next to a holder in the air steals the ball in the air (+%d)" % PARAMS.energy_air_steal)
	_step(air, {}, 80)
	check(air.holder == 1 and air.athletes[1].z == 0.0, "and the stealer lands with it")
	var ground := _live()
	ground.athletes[0].pos = Vector2(400, 0)
	ground.athletes[1].pos = Vector2(400 + PARAMS.athlete_radius * 2.0 + 4.0, 0)
	_step(ground, {1: Intent.make(Vector2.ZERO, Intent.JUMP)})
	_step(ground, {}, 8)
	_step(ground, {1: Intent.make(Vector2.ZERO, Intent.THROW)})
	check(not _kinds().has(&"air_steal") and ground.holder == 0, "A swipe in the air cannot reach a holder on the floor")
	var once := _live()
	once.athletes[0].pos = Vector2(400, 0)
	once.athletes[1].pos = Vector2(470, 0)
	_step(once, {0: Intent.make(Vector2.ZERO, Intent.JUMP), 1: Intent.make(Vector2.ZERO, Intent.JUMP)})
	_step(once, {}, 6)
	_step(once, {1: Intent.make(Vector2.ZERO, Intent.THROW)})
	once.athletes[1].pos.x = once.athletes[0].pos.x + PARAMS.athlete_radius * 2.0 + 4.0
	_step(once, {})
	_step(once, {1: Intent.make(Vector2.ZERO, Intent.THROW)})
	check(not _kinds().has(&"air_steal"), "One swipe a jump: a missed one cannot be tried again in the same jump")

	# A dash with the ball into a stance falls and loses the ball.
	var charge := _live()
	charge.athletes[0].pos = Vector2(300, 0)
	charge.athletes[1].pos = Vector2(340, 0)
	_step(charge, {1: Intent.make(Vector2.ZERO, Intent.DOWN)}, 3)
	for tick in PARAMS.dash_ticks + 2:
		_step(charge, {0: Intent.make(Vector2.RIGHT, Intent.DASH if tick == 0 else 0), 1: Intent.make(Vector2.ZERO, Intent.DOWN)})
	check(_kinds().has(&"charge") and charge.holder == 1 and charge.athletes[0].action == AthleteState.Action.STUN,
			"A holder dashing into a stance falls and the stance takes the ball")
	check(charge.athletes[0].stun_ticks == PARAMS.charge_stun_ticks and charge.athletes[1].energy >= PARAMS.energy_start + PARAMS.energy_charge, "(stunned %d ticks, +%d)" % [PARAMS.charge_stun_ticks, PARAMS.energy_charge])
	var empty := _live()
	empty.athletes[0].pos = Vector2(200, 0)
	empty.athletes[1].pos = Vector2(300, 0)
	empty.holder = -1
	empty.ball_mode = MatchSim.BallMode.LOOSE
	empty._set_ball_world(Vector3(100, 0, 10), Vector3.ZERO)
	_step(empty, {0: Intent.make(Vector2.ZERO, Intent.DOWN)}, 3)
	for tick in PARAMS.dash_ticks + 2:
		_step(empty, {1: Intent.make(Vector2.LEFT, Intent.DASH if tick == 0 else 0), 0: Intent.make(Vector2.ZERO, Intent.DOWN)})
	check(not _kinds().has(&"charge") and empty.athletes[1].action != AthleteState.Action.STUN and empty.athletes[1].pos.x > 200.0, "Without the ball a dash just stops at the stance")

	# Jumping at a pump fake is punished.
	var bait := _live()
	bait.athletes[0].pos = Vector2(400, 0)
	bait.athletes[1].pos = Vector2(440, 0)
	var faker_energy := bait.athletes[0].energy
	_step(bait, {0: Intent.make(Vector2.ZERO, Intent.DOWN)}, 4)
	_step(bait, {0: Intent.make(Vector2.ZERO, Intent.DOWN), 1: Intent.make(Vector2.ZERO, Intent.JUMP)})
	check(_kinds().has(&"bait") and bait.athletes[0].energy >= faker_energy + PARAMS.energy_bait, "Jumping at a pump fake is a bite: the faker gains %d" % PARAMS.energy_bait)
	var air_ticks := 0
	while bait.athletes[1].action == AthleteState.Action.JUMP:
		_step(bait, {0: Intent.make(Vector2.ZERO, Intent.DOWN)})
	while bait.athletes[1].action == AthleteState.Action.LAND:
		_step(bait, {0: Intent.make(Vector2.ZERO, Intent.DOWN)})
		air_ticks += 1
	check_eq(air_ticks, PARAMS.land_ticks + PARAMS.bait_land_ticks, "and the biter lands %d ticks longer" % PARAMS.bait_land_ticks)


func _test_air_super() -> void:
	var far := _live()
	far.athletes[0].pos = Vector2(HOOP.x - 230.0, 0)
	far.athletes[1].pos = Vector2(HOOP.x - 230.0 + PARAMS.athlete_radius * 2.0 + 2.0, 0)
	far.athletes[0].energy = PARAMS.energy_max
	_step(far, {0: Intent.make(Vector2.ZERO, Intent.JUMP), 1: Intent.make(Vector2.ZERO, Intent.JUMP)})
	_step(far, {}, 10)
	_step(far, {0: Intent.make(Vector2.ZERO, Intent.SUPER)})
	var height := far.athletes[0].z
	check(far.athletes[0].action == AthleteState.Action.SUPER and height > 0.0 and far.athletes[0].energy < 1.0 and _kinds().has(&"super"), "W then I with a full bar: it hangs in the air first")
	_step(far, {0: Intent.make(Vector2.ZERO, Intent.SUPER)}, PARAMS.air_super_ticks - 1)
	check(far.holder == 0 and far.athletes[0].z == height, "for %d ticks, the ball still in its hands" % PARAMS.air_super_ticks)
	_step(far, {})
	check(far.ball_mode == MatchSim.BallMode.SHOT and far.shot_super and far.athletes[0].energy < PARAMS.energy_per_second, "then a super shot from the air")
	check_eq(_kinds().count(&"super"), 1, "One super, one bar")
	_step(far, {}, 200)
	check(not _kinds().has(&"block") and far.rules.score[0] == 3, "never blocked, no error: 3 points")
	var dunk := _live()
	dunk.athletes[0].pos = Vector2(HOOP.x - 40.0, 0)
	dunk.athletes[1].pos = Vector2(HOOP.x - 4.0, 0)
	dunk.athletes[0].energy = PARAMS.energy_max
	_step(dunk, {0: Intent.make(Vector2.ZERO, Intent.JUMP)})
	_step(dunk, {}, TOP - 1)
	_step(dunk, {0: Intent.make(Vector2.ZERO, Intent.SUPER)})
	check(dunk.holder == 0 and _last(&"super")[3] == 1, "Near the rim the same wind-up")
	_step(dunk, {}, PARAMS.air_super_ticks)
	check(dunk.athletes[0].action == AthleteState.Action.DUNK and dunk.dunk_super, "becomes a super dunk")
	for tick in 40:
		_step(dunk, {1: Intent.make(Vector2.ZERO, Intent.JUMP if tick == 6 else 0)})
	check(not _kinds().has(&"dunk_block") and dunk.rules.score[0] == 2, "that no block stops")
	var ground := _live()
	ground.athletes[0].pos = Vector2(300, 0)
	ground.athletes[1].pos = Vector2(330, 0)
	ground.athletes[0].energy = PARAMS.energy_max
	_step(ground, {0: Intent.make(Vector2.ZERO, Intent.SUPER)})
	check(ground.athletes[0].action == AthleteState.Action.SUPER and ground.athletes[0].z == 0.0, "A super shot from the floor winds up on the floor")
	_step(ground, {1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	_step(ground, {}, PARAMS.steal_active_tick)
	check(ground.holder == 1 and _kinds().has(&"steal"), "where it can be stolen (G8T-4)")
	for case: Array in [[3, true, "A swipe while it hangs in the air takes the ball"], [PARAMS.air_super_ticks + 1, false, "a swipe after it let go takes nothing"]]:
		var read := _live()
		read.athletes[0].pos = Vector2(300, 0)
		read.athletes[1].pos = Vector2(330, 0)
		read.athletes[0].energy = PARAMS.energy_max
		_step(read, {0: Intent.make(Vector2.ZERO, Intent.JUMP), 1: Intent.make(Vector2.ZERO, Intent.JUMP)})
		_step(read, {}, 14)
		_step(read, {0: Intent.make(Vector2.ZERO, Intent.SUPER)})
		_step(read, {}, int(case[0]))
		_step(read, {1: Intent.make(Vector2.ZERO, Intent.STEAL)})
		_step(read, {}, 2)
		check_eq(_kinds().has(&"air_steal") and read.holder == 1, case[1], case[2])
		check(read.athletes[0].energy < PARAMS.energy_per_second, "(the bar is spent either way)")


## Puts a still ball on the floor at the centre, both athletes `left` and `right` px from it and free to take it.
func _contest(sim: MatchSim, left: float, right: float) -> int:
	sim.athletes[0].pos = Vector2(CENTRE - left, 0)
	sim.athletes[1].pos = Vector2(CENTRE + right, 0)
	for athlete in sim.athletes:
		sim._reset_athlete(athlete)
	sim.holder = -1
	sim.lock_ticks = 0
	sim._set_ball_world(Vector3(CENTRE, 0.0, PARAMS.ball.ball_radius), Vector3.ZERO)
	sim.ball_mode = MatchSim.BallMode.LOOSE
	_step(sim, {})
	return sim.holder


## The dunk of _dunk_against by the athlete of either seat, the court mirrored for seat 1: how it ended.
func _dunk_result(dunker: int, jump_at: int) -> StringName:
	var sure: MatchParams = PARAMS.duplicate()
	sure.dunk_success = 1.0
	var sim := _live(1, sure)
	if dunker == 1:
		sim.rules.possession = 1
		sim._setup_inbound(-1)
		_step(sim, {}, sure.inbound_ticks)
	var side := MatchRules.attack_side(dunker)
	sim.athletes[dunker].pos = Vector2(PARAMS.rim_x(side) - side * 40.0, 0)
	sim.athletes[1 - dunker].pos = Vector2(PARAMS.rim_x(side) - side * 4.0, 0)
	events.clear()
	_step(sim, {dunker: Intent.make(Vector2.ZERO, Intent.JUMP)})
	_step(sim, {}, TOP - 1)
	_step(sim, {dunker: Intent.make(Vector2.ZERO, Intent.THROW)})
	for tick in 80:
		_step(sim, {1 - dunker: Intent.make(Vector2.ZERO, Intent.JUMP if tick == jump_at else 0)})
		for kind: StringName in [&"dunk_block", &"score"]:
			if _kinds().has(kind):
				return kind
	return &""


## Nothing is decided by the seat number (P0 01, 02): a ball both reach at once goes to each side in turn, a dunk and
## its block end the same whoever dunks, and two lunges at once both land.
func _test_seats_are_equal() -> void:
	check_eq([_contest(_live(), 14.0, 10.0), _contest(_live(), 10.0, 14.0)], [1, 0], "The nearer athlete takes a loose ball")
	check_eq([_contest(_live(), 14.0, 13.0), _contest(_live(), 13.0, 14.0)], [1, 0], "also by a single pixel")
	var sim := _live()
	var takers := []
	for attempt in 4:
		takers.append(_contest(sim, 14.0, 14.0))
	check(takers[0] != takers[1] and takers[0] == takers[2] and takers[1] == takers[3], "Reached at the same moment it goes to each side in turn (%s)" % [takers])
	var copy := MatchSim.new(PARAMS, 1, 99)
	copy.restore(sim.snapshot())
	check(copy.snapshot() == sim.snapshot() and _contest(copy, 14.0, 14.0) == _contest(sim, 14.0, 14.0), "A snapshot keeps whose turn it is")
	var firsts := [0, 0]
	for rng_seed in 40:
		firsts[_contest(_live(rng_seed), 14.0, 14.0)] += 1
	check(firsts[0] >= 8 and firsts[1] >= 8, "and the first turn is drawn by lot (%s)" % [firsts])
	var tips := [0, 0]
	for rng_seed in 40:
		var tip := MatchSim.new(PARAMS, 1, rng_seed)
		_step(tip, {0: Intent.make(Vector2.RIGHT), 1: Intent.make(Vector2.LEFT)}, PARAMS.inbound_ticks + 120)
		if tip.holder >= 0:
			tips[tip.holder] += 1
	check(tips[0] >= 8 and tips[1] >= 8, "Both running to the jump ball from the start: either side may win it (%s)" % [tips])

	var same := true
	var found := {}
	for jump_at in range(0, 24):
		var by_red := _dunk_result(0, jump_at)
		found[by_red] = true
		if by_red != _dunk_result(1, jump_at):
			same = false
			print("  dunk, jump at %d: seat 0 dunks → %s, seat 1 dunks → %s" % [jump_at, by_red, _dunk_result(1, jump_at)])
	check(found.has(&"dunk_block") and found.has(&"score"), "(some jumps block the dunk, some do not)")
	check(same, "A dunk ends the same whichever seat dunks")

	var duel := _live()
	duel.athletes[0].pos = Vector2(300, 0)
	duel.athletes[1].pos = Vector2(330, 0)
	duel.holder = -1
	duel._set_ball_world(Vector3(315, 0, 260), Vector3(0, 0, 300))
	duel.ball_mode = MatchSim.BallMode.LOOSE
	_step(duel, {})
	_step(duel, {0: Intent.make(Vector2.ZERO, Intent.STEAL), 1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	_step(duel, {}, PARAMS.steal_active_tick)
	check(duel.athletes[0].action == AthleteState.Action.STUN and duel.athletes[1].action == AthleteState.Action.STUN
			and duel.athletes[0].stun_ticks == duel.athletes[1].stun_ticks, "Two lunges at the same moment hit both")


## Two athletes pressed against an end of the floor still keep apart (P0 03).
func _test_walls() -> void:
	var low := PARAMS.min_x() + PARAMS.athlete_radius
	var high := PARAMS.max_x() - PARAMS.athlete_radius
	for pinned in 2:
		for case: Array in [[low, 1.0, Vector2.LEFT], [high, -1.0, Vector2.RIGHT]]:
			for gap: float in [0.0, 5.0, 20.0]:
				var sim := _live()
				sim.athletes[pinned].pos = Vector2(case[0], 0)
				sim.athletes[1 - pinned].pos = Vector2(float(case[0]) + float(case[1]) * gap, 0)
				_step(sim, {})
				var apart := absf(sim.athletes[0].pos.x - sim.athletes[1].pos.x)
				check(apart >= PARAMS.athlete_radius * 2.0 - 0.01, "At x %.0f with seat %d in the corner, %.0f px apart: pushed to %.1f" % [case[0], pinned, gap, apart])
				_step(sim, {0: Intent.make(case[2]), 1: Intent.make(case[2])}, 30)
				apart = absf(sim.athletes[0].pos.x - sim.athletes[1].pos.x)
				var inside := sim.athletes.all(func(x: AthleteState) -> bool: return x.pos.x >= low - 0.01 and x.pos.x <= high + 0.01)
				check(apart >= PARAMS.athlete_radius * 2.0 - 0.01 and inside, "and running into the wall keeps them apart on the floor (%.1f)" % apart)


## Someone without the ball, hit again and again by a stealer mashing J, can act between two hits (07).
func _test_repeated_steals() -> void:
	for seat in 2:
		var sim := _live()
		sim.holder = -1
		sim._set_ball_world(Vector3(60 if seat == 1 else 580, 0, 20), Vector3.ZERO)  # both look at the ball: the stealer towards the other
		sim.ball_mode = MatchSim.BallMode.LOOSE
		sim.athletes[0].pos = Vector2(300, 0)
		sim.athletes[1].pos = Vector2(330, 0)
		var victim := sim.athletes[1 - seat]
		var hits := 0
		var free := 0
		var least := 1000
		for tick in 240:
			var before := _kinds().count(&"stun")
			_step(sim, {seat: Intent.make(Vector2.ZERO, Intent.THROW if tick % 2 == 0 else 0)})
			if _kinds().count(&"stun") > before:
				if hits > 0:
					least = mini(least, free)
				hits += 1
				free = 0
			elif victim.action == AthleteState.Action.FREE:
				free += 1
		check(hits >= 3 and least >= 10, "Seat %d mashing J: the other is free at least 10 ticks between two hits (%d hits, %d ticks)" % [seat, hits, least])


## The distance that narrows the meter's green window, and the meter shows just what the release is judged by (08).
func _test_pressure() -> void:
	for seat in 2:
		var side := MatchRules.attack_side(seat)
		var sim := _live()
		var me := sim.athletes[seat]
		var other := sim.athletes[1 - seat]
		me.pos = Vector2(CENTRE, 0)
		other.pos = Vector2(CENTRE + side * 30.0, 0)
		check_eq(sim.pressure_distance(me), 30.0, "Seat %d: a defender in front presses from where it stands" % seat)
		other.pos = Vector2(CENTRE - side * 30.0, 0)
		check_eq(sim.pressure_distance(me), 30.0 * PARAMS.pressure_behind, "one behind presses less")
		other.pos = Vector2(CENTRE + side * 30.0, 0)
		other.z = PARAMS.body_height
		check_eq(sim.pressure_distance(me), INF, "one jumping overhead does not")
		other.z = 10.0
		other.baited = true
		check_eq(sim.pressure_distance(me), INF, "nor one that bit on a pump fake")
		sim._land(other)
		check_eq(sim.pressure_distance(me), INF, "until it has landed from it")
		var copy := MatchSim.new(PARAMS, 1, 9)
		copy.restore(sim.snapshot())
		check_eq(copy.pressure_distance(copy.athletes[seat]), INF, "(also for an online player)")
		other.action = AthleteState.Action.STUN
		check_eq(sim.pressure_distance(me), INF, "nor a stunned one")
	for hold in range(10, 32):
		var sim := _live(hold)
		sim.athletes[0].pos = Vector2(400, 0)
		sim.athletes[1].pos = Vector2(480, 0)
		for tick in hold:
			_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW), 1: Intent.make(Vector2.LEFT)})
		var green := VersusHud.green_of(sim, 0)
		var off := absf(sim.athletes[0].action_tick + 1.0 - VersusHud.sweet_of(sim, 0)) - green
		_step(sim, {1: Intent.make(Vector2.LEFT)})
		check_eq(_last(&"shot")[3], roundi(clampf(1.0 - off / PARAMS.falloff_ticks, 0.0, 1.0) * 100.0), "Released at tick %d it is worth what the meter showed" % hold)


## A shot of `team` in the air over its rim, `out` px on the court's side of the rim's centre, off the rim or not.
func _over_rim(team: int, out: float, height: float, touched: bool) -> MatchSim:
	var sim := _live()
	var side := MatchRules.attack_side(team)
	sim.holder = -1
	sim.shooter = team
	sim.shot_points = 2
	sim.athletes[team].pos = Vector2(CENTRE, 0)
	var other := sim.athletes[1 - team]
	other.pos = Vector2(PARAMS.rim_x(side) - side * out, 0)
	other.z = 70.0
	other.vz = 0.0
	other.action = AthleteState.Action.JUMP
	sim._set_ball_world(Vector3(PARAMS.rim_x(side) - side * out, 0.0, PARAMS.ball.rim_z + height), Vector3(0, 0, -60))
	sim.ball.touched_rim = touched
	sim.ball_mode = MatchSim.BallMode.SHOT
	return sim


## A ball off the rim or the board: inside the ring nobody takes it; outside it is a rebound at once, not a block (09).
func _test_rebounds() -> void:
	for team in 2:
		var dropping := _over_rim(team, 0.0, 16.0, true)
		_step(dropping, {}, 20)
		check(dropping.rules.score[team] == 2 and _kinds().count(&"score") == 1 and not _kinds().has(&"pickup"), "Team %d: a ball off the rim that drops in scores, a hand under it or not" % team)
		var out := _over_rim(team, 34.0, 0.0, true)
		_step(out, {}, 3)
		check(out.holder == 1 - team and out.rules.possession == 1 - team and _kinds().count(&"pickup") == 1, "one that bounced out is taken at once")
		check(not _kinds().has(&"block") and out.athletes[1 - team].energy < PARAMS.energy_start + PARAMS.energy_block, "as a rebound, not a block")
		check(not _kinds().has(&"score"), "and nothing scores")
		var clean := _over_rim(team, 0.0, 16.0, false)
		_step(clean, {}, 20)
		check(clean.rules.score[team] == 2 and _kinds().count(&"score") == 1, "A clean shot scores")
		var early := _over_rim(team, 100.0, 0.0, false)
		_step(early, {}, 3)
		check(_kinds().count(&"block") == 1 and not _kinds().has(&"score"), "A fresh shot away from the rim is still blocked, once")


## 0:00 waits for a shot already begun, and the period ends exactly once (12).
func _test_last_shot() -> void:
	# [what, ticks left when J goes down, defender's x from the shooter, its jump tick, hold, winner after 400 ticks]
	for case: Array in [["pressed on the last tick, it goes in", 1, -400.0, -1, PARAMS.sweet_tick, 0],
			["pressed on the last tick, it misses", 1, -400.0, -1, 4, -1],
			["blocked after the clock ran out", 1, 28.0, 6, PARAMS.sweet_tick, -1]]:
		var sim := _live(3)
		sim.athletes[0].pos = Vector2(HOOP.x - 120.0, 0)
		sim.athletes[1].pos = Vector2(HOOP.x - 120.0 + float(case[2]), 0)
		sim.rules.ticks_left = int(case[1])
		var waited := false
		for tick in 200:
			var shoot := Intent.make(Vector2.ZERO, Intent.THROW if tick <= int(case[4]) else 0)
			_step(sim, {0: shoot, 1: Intent.make(Vector2.ZERO, Intent.JUMP if tick == int(case[3]) else 0)})
			waited = waited or sim.is_last_shot()
			if sim.rules.is_over() or sim.rules.overtime > 0:
				break
		var ends := _kinds().count(&"over") + _kinds().count(&"overtime")
		check(waited and ends == 1, "Last shot, %s: the clock waits, then the period ends once" % case[0])
		check_eq(sim.rules.winner, case[5], "(%s)" % ("it wins" if int(case[5]) == 0 else "still a tie: an overtime"))
		check(not sim.is_last_shot(), "and it is the last shot no more")
	var late := _live()
	late.athletes[0].pos = Vector2(HOOP.x - 120.0, 0)
	late.rules.score[1] = 2
	late.rules.ticks_left = 1
	_step(late, {})
	_step(late, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, 30)
	check(late.rules.is_over() and late.rules.winner == 1 and not _kinds().has(&"shot") and _kinds().count(&"over") == 1, "J after 0:00 shoots nothing")
