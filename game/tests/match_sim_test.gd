extends SceneTreeTest
## godot --headless --path game --script res://tests/match_sim_test.gd
## G8, side view G8R (PD-059): MatchSim without nodes. The same seed and Intents give the same match byte for byte, a
## snapshot restores it, another seed differs. An inbound at the centre holds everyone until the ball is live.
## Running along x only (y stays 0), the slower dribble, the floor's ends, the dash (through the other athlete) and
## its cooldown, the jump (over the other athlete). A jump shot released on the sweet tick scores, 2 or 3 by the
## distance along x to the rim, with a high arc; a late one misses more; a tap is a pump fake; a jump with the ball
## near the rim is a dunk. The super shot needs a full bar, empties it and has no error. Energy grows by itself and
## with good plays. A steal takes the ball only in reach and in front of a holder who has not started a shot, a
## miss leaves the stealer standing, and it has a cooldown. A block needs the hand at the ball inside the window;
## both are judged by what an online player saw (lag compensation). A missed shot can be picked up. The 60-second
## clock, a basket on the buzzer, repeating 15-second overtimes. The pose names for the view.

const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")
const HOOP := Vector2(582, 0)
const CENTRE := 320.0

var events: Array = []


func run_tests() -> void:
	_test_setup_and_inbound()
	_test_determinism()
	_test_movement()
	_test_jump()
	_test_jump_shot()
	_test_fake()
	_test_dunk()
	_test_super()
	_test_energy()
	_test_steal()
	_test_lag_compensation()
	_test_block()
	_test_pickup()
	_test_clock()
	_test_overtime()
	_test_poses()


## A live 1v1 with seat 0 (team 0, attacking the rim at x 582) holding the ball at the centre and seat 1 between it
## and that rim; athletes are then placed by the test.
func _live(rng_seed: int = 1) -> MatchSim:
	var sim := MatchSim.new(PARAMS, 1, rng_seed)
	events = record(sim.event)
	sim.rules.possession = 0
	sim._setup_inbound(-1)
	for tick in PARAMS.inbound_ticks:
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


func _test_setup_and_inbound() -> void:
	var sim := MatchSim.new(PARAMS, 1, 5)
	check_eq(sim.athletes.size(), 2, "1v1 has two seats")
	check(sim.team_of(0) == 0 and sim.team_of(1) == 1, "Seat 0 is team 0, seat 1 team 1")
	var team := sim.rules.possession
	var side := MatchRules.attack_side(team)
	check(sim.holder == team and sim.ball_mode == MatchSim.BallMode.HELD, "The side with the ball holds it")
	var holder := sim.athletes[sim.holder]
	var other := sim.athletes[1 - sim.holder]
	check(holder.pos == Vector2(CENTRE, 0) and holder.facing == Vector2(side, 0), "at the centre, facing the rim it attacks")
	check(other.pos == Vector2(CENTRE + side * PARAMS.inbound_gap, 0) and other.facing == Vector2(-side, 0), "The other stands between it and that rim")
	check(sim.athletes.all(func(athlete: AthleteState) -> bool: return athlete.z == 0.0 and athlete.energy == PARAMS.energy_start), "Both start on the floor with %d energy" % PARAMS.energy_start)
	var live := record(sim.event)
	var start := holder.pos
	_step(sim, {sim.holder: Intent.make(Vector2.RIGHT, Intent.THROW)}, PARAMS.inbound_ticks - 1)
	check(sim.rules.phase == MatchRules.Phase.INBOUND and holder.pos == start, "Nobody moves during the inbound")
	check_eq(sim.rules.ticks_left, PARAMS.match_seconds * 60, "and the clock waits")
	_step(sim, {})
	check(sim.rules.phase == MatchRules.Phase.LIVE and live.size() == 1 and live[0][1] == &"live", "Then the ball is live")
	check(sim.ball_world().distance_to(sim.hand_of(holder)) < 0.01 and sim.ball_world().y == 0.0, "A held ball is in the holder's hand")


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
	check(first.snapshot().size() < 200, "A snapshot is small (%d bytes)" % first.snapshot().size())
	check_eq(a.history_at(a.tick).size(), 2 * MatchSim.STRIDE + 5, "A history row holds both athletes and the ball")
	check(a.history_at(a.tick - 10) != a.history_at(a.tick) or a.athletes.all(func(x: AthleteState) -> bool: return x.vel == Vector2.ZERO), "Older ticks are kept")
	check_eq(a.history_at(a.tick - 9999), a.history_at(a.tick - MatchSim.HISTORY + 1), "The oldest kept tick answers for anything older")
	var flat := true
	for tick in 300:
		a.step(rows[tick])
		flat = flat and a.ball_world().y == 0.0 and a.athletes.all(func(x: AthleteState) -> bool: return x.pos.y == 0.0 and x.z >= 0.0)
	check(flat, "Everything stays on the side-view plane (y = 0, z ≥ 0)")


func _test_movement() -> void:
	var sim := _live()
	var runner := sim.athletes[1]
	runner.pos = Vector2(100, 0)
	_step(sim, {1: Intent.make(Vector2.RIGHT)}, 60)
	check(is_equal_approx(runner.pos.x, 100.0 + PARAMS.run_speed) and runner.facing == Vector2.RIGHT, "An athlete runs %d px a second and faces where it goes" % PARAMS.run_speed)
	_step(sim, {1: Intent.make(Vector2.DOWN)}, 30)
	check(is_equal_approx(runner.pos.x, 100.0 + PARAMS.run_speed) and runner.pos.y == 0.0 and runner.z == 0.0, "Up and down move nothing: the court is a line")
	var dribbler := sim.athletes[0]
	runner.pos = Vector2(100, 0)
	_step(sim, {0: Intent.make(Vector2.RIGHT)}, 60)
	check(is_equal_approx(dribbler.pos.x, CENTRE + PARAMS.dribble_speed), "With the ball it is slower")
	check(sim.ball_world().distance_to(sim.hand_of(dribbler)) < 0.01, "and the ball goes with it")
	_step(sim, {0: Intent.make(Vector2.RIGHT), 1: Intent.make(Vector2.LEFT)}, 300)
	check(is_equal_approx(dribbler.pos.x, PARAMS.max_x() - PARAMS.athlete_radius) and is_equal_approx(runner.pos.x, PARAMS.min_x() + PARAMS.athlete_radius), "Nobody leaves the floor (x 20 to 620)")

	runner.pos = Vector2(300, 0)
	dribbler.pos = Vector2(400, 0)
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

	var apart := _live()
	apart.athletes[0].pos = Vector2(300, 0)
	apart.athletes[1].pos = Vector2(304, 0)
	_step(apart, {})
	check(absf(apart.athletes[1].pos.x - apart.athletes[0].pos.x) >= PARAMS.athlete_radius * 2.0 - 0.01, "Athletes on the floor do not stand inside each other")
	var wall := _live()
	_step(wall, {0: Intent.make(Vector2.RIGHT)}, 90)
	check(wall.athletes[0].pos.x <= wall.athletes[1].pos.x - PARAMS.athlete_radius * 2.0 + 0.01, "A runner cannot pass through the other athlete, only shove it")
	var dash := _live()
	dash.athletes[1].pos = Vector2(350, 0)
	_step(dash, {0: Intent.make(Vector2.RIGHT, Intent.DASH)}, PARAMS.dash_ticks + 1)
	check(dash.athletes[0].pos.x > dash.athletes[1].pos.x, "A dash goes through it")
	var hop := _live()
	hop.athletes[0].pos = Vector2(230, 0)
	hop.athletes[1].pos = Vector2(300, 0)
	_step(hop, {0: Intent.make(Vector2.RIGHT, Intent.JUMP)})
	check(hop.athletes[0].action == AthleteState.Action.JUMP and hop.holder == 0, "JUMP with the ball far from the rim is a plain jump, the ball in the hands")
	_step(hop, {0: Intent.make(Vector2.RIGHT)}, 80)
	check(hop.athletes[0].pos.x > hop.athletes[1].pos.x and hop.holder == 0, "and a jump goes over the other athlete (%.0f, %.0f)" % [hop.athletes[0].pos.x, hop.athletes[1].pos.x])


func _test_jump() -> void:
	var sim := _live()
	var jumper := sim.athletes[1]
	_step(sim, {1: Intent.make(Vector2.ZERO, Intent.JUMP)})
	check(jumper.action == AthleteState.Action.JUMP and jumper.vz == PARAMS.jump_velocity, "JUMP without the ball jumps")
	var top := 0.0
	var air := 0
	for tick in 120:
		_step(sim, {1: Intent.make(Vector2.ZERO, Intent.JUMP)})
		top = maxf(top, jumper.z)
		if jumper.action == AthleteState.Action.FREE:
			break
		air += 1
	var height := PARAMS.jump_velocity * PARAMS.jump_velocity / (2.0 * PARAMS.jump_gravity)
	check(absf(top - height) < 3.0, "It rises about %d px (%.1f)" % [roundi(height), top])
	var expected := roundi(2.0 * PARAMS.jump_velocity / PARAMS.jump_gravity * 60.0)
	check(absf(air - expected) <= 2 and jumper.z == 0.0, "and lands after about %d ticks (%d)" % [expected, air])
	_step(sim, {1: Intent.make(Vector2.ZERO, Intent.JUMP)}, 5)
	check_eq(jumper.action, AthleteState.Action.FREE, "Holding JUMP does not jump again: it needs a new press")
	_step(sim, {1: Intent.make(Vector2.LEFT)})
	_step(sim, {1: Intent.make(Vector2.LEFT, Intent.JUMP)}, 10)
	check(jumper.action == AthleteState.Action.JUMP and jumper.pos.x < CENTRE + PARAMS.inbound_gap - 10.0, "In the air it still drifts where its keys say")


## One jump shot by the holder of `team` from `x`, THROW held for `hold` ticks, the other athlete far away. Returns
## the points scored.
func _shoot(rng_seed: int, x: float, hold: int, team: int = 0) -> int:
	var sim := _live(rng_seed)
	if team == 1:
		sim.rules.possession = 1
		sim._setup_inbound(-1)
		_step(sim, {}, PARAMS.inbound_ticks)
	sim.athletes[team].pos = Vector2(x, 0)
	sim.athletes[1 - team].pos = Vector2(PARAMS.rim_x(-MatchRules.attack_side(team)), 0)
	_step(sim, {team: Intent.make(Vector2.ZERO, Intent.THROW)}, hold + 1)
	_step(sim, {}, 240)
	for entry: Array in events:
		if entry[1] == &"score":
			return int(entry[3])
	return 0


func _test_jump_shot() -> void:
	var sim := _live()
	var shooter := sim.athletes[0]
	shooter.pos = Vector2(HOOP.x - 100.0, 0)
	shooter.facing = Vector2.LEFT
	sim.athletes[1].pos = Vector2(60, 0)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW)})
	check(shooter.action == AthleteState.Action.JUMP_SHOT and shooter.vz > 0.0, "THROW with the ball starts a jump shot")
	check_eq(shooter.facing, Vector2.RIGHT, "facing the rim")
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, PARAMS.sweet_tick)
	check(sim.holder == 0 and shooter.z > 20.0, "The ball stays in the hands while THROW is held, up in the air")
	check(sim.ball_world().z >= shooter.z + PARAMS.release_height - 0.01 and sim.ball_world().x > shooter.pos.x, "raised high and forward")
	var energy := shooter.energy
	_step(sim, {})
	check(sim.ball_mode == MatchSim.BallMode.SHOT and sim.holder == -1 and sim.shooter == 0, "Letting go shoots")
	check(events.back()[1] == &"shot" and events.back()[3] == 100, "A release on the sweet tick is a full-quality shot")
	check(shooter.action == AthleteState.Action.SHOOT and shooter.energy >= energy + PARAMS.energy_shot, "The shooter comes down after it, %d energy richer" % PARAMS.energy_shot)
	check_eq(sim.shot_points, 2, "From inside the line it is worth 2")
	var apex := 0.0
	for tick in 200:
		if _kinds().has(&"score"):
			break
		_step(sim, {})
		apex = maxf(apex, sim.ball_world().z)
	check(apex >= PARAMS.ball.rim_z + 40.0, "The arc peaks at least 40 px above the rim (%.0f)" % apex)
	check(_kinds().has(&"score") and sim.rules.score[0] == 2, "It scores")
	check(sim.rules.phase == MatchRules.Phase.INBOUND and sim.rules.possession == 1 and sim.holder == 1, "and the other side gets the ball")
	check(sim.athletes[1].pos.x == CENTRE and shooter.pos.x == CENTRE - PARAMS.inbound_gap, "at the centre, the scorer between it and the rim it attacks")
	check_eq(shooter.action, AthleteState.Action.CELEBRATE, "The scorer celebrates")
	_step(sim, {}, PARAMS.inbound_ticks)
	check_eq(shooter.action, AthleteState.Action.FREE, "until the ball is live")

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
	for rng_seed in 30:
		perfect += 1 if _shoot(rng_seed, HOOP.x - 100.0, PARAMS.sweet_tick) == 2 else 0
		late += 1 if _shoot(rng_seed, HOOP.x - 100.0, PARAMS.max_hold_ticks + 5) > 0 else 0
		threes += 1 if _shoot(rng_seed, HOOP.x - line - 20.0, PARAMS.sweet_tick) == 3 else 0
		mirrored += 1 if _shoot(rng_seed, PARAMS.rim_x(-1) + 100.0, PARAMS.sweet_tick, 1) == 2 else 0
	check_eq(perfect, 30, "A sweet release from mid range always scores 2")
	check_eq(mirrored, 30, "and so does team 1's at the left rim")
	check(late < 20, "Holding too long scores much less often (%d of 30)" % late)
	check(threes >= 24, "A sweet release from beyond the line scores 3 nearly always (%d of 30)" % threes)

	var held := _live()
	held.athletes[0].pos = Vector2(HOOP.x - 100.0, 0)
	held.athletes[1].pos = Vector2(60, 0)
	_step(held, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, PARAMS.max_hold_ticks + 2)
	check(held.ball_mode == MatchSim.BallMode.SHOT and events.back()[3] < 100, "The ball leaves by itself at the end of the jump, as a poor shot")
	var pressed := _live()
	pressed.athletes[0].pos = Vector2(HOOP.x - 100.0, 0)
	pressed.athletes[1].pos = Vector2(HOOP.x - 100.0 + PARAMS.athlete_radius * 2.0, 0)
	_step(pressed, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, PARAMS.sweet_tick + PARAMS.green_ticks + 1)
	_step(pressed, {})
	check(events.back()[1] == &"shot" and events.back()[3] < 100, "The edge of the green window is not green with a defender on the shooter")


func _test_fake() -> void:
	var sim := _live()
	var shooter := sim.athletes[0]
	shooter.pos = Vector2(HOOP.x - 120.0, 0)
	sim.athletes[1].pos = Vector2(60, 0)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, 3)
	_step(sim, {})
	check(shooter.action == AthleteState.Action.FAKE and sim.holder == 0 and _kinds().has(&"fake"), "A tap of THROW is a pump fake: the ball stays")
	check(is_zero_approx(shooter.z) and not _kinds().has(&"shot"), "the feet are back on the floor and nothing is thrown")
	check_eq(sim.pose_of(0), &"fake", "The view shows a fake")
	_step(sim, {}, PARAMS.fake_recover_ticks)
	check_eq(shooter.action, AthleteState.Action.FREE, "A moment later the athlete is free again")


func _test_dunk() -> void:
	var sim := _live()
	var dunker := sim.athletes[0]
	dunker.pos = Vector2(HOOP.x - PARAMS.dunk_range - 20.0, 0)
	sim.athletes[1].pos = Vector2(60, 0)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.JUMP)})
	check(dunker.action == AthleteState.Action.JUMP and sim.holder == 0, "A jump with the ball farther than %d px from the rim is a plain jump" % PARAMS.dunk_range)
	_step(sim, {}, 80)
	dunker.pos = Vector2(HOOP.x - PARAMS.dunk_range + 5.0, 0)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.JUMP)})
	check(dunker.action == AthleteState.Action.DUNK and dunker.facing == Vector2.RIGHT, "Closer, a jump with the ball is a dunk")
	_step(sim, {}, PARAMS.dunk_ticks - 1)
	check(dunker.z > 40.0 and sim.rules.score[0] == 0, "The dunker rises to the rim")
	check(absf(sim.ball_world().x - HOOP.x) < PARAMS.dunk_reach + PARAMS.hand_forward + 1.0 and sim.ball_world().z > PARAMS.ball.rim_z, "with the ball over it")
	_step(sim, {})
	check(_kinds().has(&"dunk") and sim.rules.score[0] == 2, "and scores 2")
	check_eq(events.filter(func(entry: Array) -> bool: return entry[1] == &"score").back()[3], 2, "A dunk is 2 points")

	var dash := _live()
	dash.athletes[0].pos = Vector2(HOOP.x - 110.0, 0)
	dash.athletes[1].pos = Vector2(60, 0)
	_step(dash, {0: Intent.make(Vector2.RIGHT, Intent.DASH)})
	_step(dash, {0: Intent.make(Vector2.RIGHT, Intent.DASH)}, 7)
	check_eq(dash.athletes[0].action, AthleteState.Action.DASH, "A dash with the ball towards the rim")
	_step(dash, {0: Intent.make(Vector2.RIGHT, Intent.DASH | Intent.JUMP)})
	check_eq(dash.athletes[0].action, AthleteState.Action.DUNK, "ends in a dunk when JUMP is pressed in range")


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
	check(sim.holder == 0, "The ball leaves after a fixed wind-up, no meter")
	_step(sim, {})
	check(sim.ball_mode == MatchSim.BallMode.SHOT and sim.shot_super and events.back()[1] == &"shot" and events.back()[3] == 100, "as a perfect shot marked super")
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
	for jump_at: int in [PARAMS.super_ticks / 2, PARAMS.super_ticks + 2]:
		var guarded := _live()
		guarded.athletes[0].pos = Vector2(HOOP.x - 120.0, 0)
		guarded.athletes[1].pos = Vector2(HOOP.x - 120.0 + PARAMS.athlete_radius * 2.0, 0)
		guarded.athletes[1].facing = Vector2.LEFT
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


func _test_steal() -> void:
	var sim := _live()
	var holder := sim.athletes[0]
	var thief := sim.athletes[1]
	holder.pos = Vector2(300, 0)
	thief.pos = Vector2(330, 0)
	thief.facing = Vector2.LEFT
	var energy := thief.energy
	_step(sim, {1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	check_eq(thief.action, AthleteState.Action.STEAL, "STEAL without the ball lunges")
	_step(sim, {}, PARAMS.steal_active_tick)
	check(sim.holder == 1 and events.back()[1] == &"steal" and events.back()[2] == 1 and events.back()[3] == 0, "In reach and in front it takes the ball")
	check(holder.action == AthleteState.Action.STUN and sim.rules.possession == 1, "The victim stands a moment; possession changes")
	check(thief.energy >= energy + PARAMS.energy_steal, "The stealer gains %d energy" % PARAMS.energy_steal)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.STEAL)})
	_step(sim, {}, PARAMS.steal_active_tick)
	check_eq(sim.holder, 1, "A stunned athlete cannot steal back at once")

	var far := _live()
	far.athletes[0].pos = Vector2(300, 0)
	far.athletes[1].pos = Vector2(300.0 + PARAMS.steal_range_x + 20.0, 0)
	far.athletes[1].facing = Vector2.LEFT
	_step(far, {1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	_step(far, {}, PARAMS.steal_active_tick)
	check(far.holder == 0 and far.athletes[1].action == AthleteState.Action.STUN, "Out of reach (%d px along x) it misses and the stealer stands" % PARAMS.steal_range_x)
	_step(far, {}, PARAMS.whiff_stun_ticks)
	check_eq(far.athletes[1].action, AthleteState.Action.FREE, "for a short while")
	_step(far, {1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	check_eq(far.athletes[1].action, AthleteState.Action.FREE, "The steal has a cooldown")
	_step(far, {}, PARAMS.steal_cooldown_ticks)
	_step(far, {1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	check_eq(far.athletes[1].action, AthleteState.Action.STEAL, "and works again after it")

	var behind := _live()
	behind.athletes[0].pos = Vector2(300, 0)
	behind.athletes[1].pos = Vector2(326, 0)
	behind.athletes[1].facing = Vector2.RIGHT
	_step(behind, {1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	_step(behind, {}, PARAMS.steal_active_tick)
	check_eq(behind.holder, 0, "A lunge facing away from the holder takes nothing")

	var shooting := _live()
	shooting.athletes[0].pos = Vector2(300, 0)
	shooting.athletes[1].pos = Vector2(326, 0)
	shooting.athletes[1].facing = Vector2.LEFT
	_step(shooting, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, 2)
	_step(shooting, {0: Intent.make(Vector2.ZERO, Intent.THROW), 1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	_step(shooting, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, PARAMS.steal_active_tick)
	check(shooting.holder == 0 and shooting.athletes[1].action == AthleteState.Action.STUN, "A holder who has started a shot cannot be stolen from")


## A stealer whose player saw the holder a few ticks ago (an online player): the lunge is judged by what it saw, but
## never further back than the limit.
func _test_lag_compensation() -> void:
	var start := 38.0
	for case: Array in [[8, true, "150 ms back is honoured"], [20, false, "but no further back than the limit"]]:
		var sim := _live()
		var holder := sim.athletes[0]
		var thief := sim.athletes[1]
		holder.pos = Vector2(300, 0)
		thief.pos = Vector2(300.0 + start, 0)
		thief.facing = Vector2.LEFT
		_step(sim, {}, 2)
		var seen_at := sim.tick
		# The holder runs away for `case[0]` ticks; the stealer still sees it where it stood.
		_step(sim, {0: Intent.make(Vector2.LEFT)}, int(case[0]) - PARAMS.steal_active_tick)
		var press := Intent.make(Vector2.ZERO, Intent.STEAL)
		press.view_tick = seen_at
		var hold := Intent.make(Vector2.ZERO, Intent.STEAL)
		hold.view_tick = seen_at
		_step(sim, {0: Intent.make(Vector2.LEFT), 1: press})
		_step(sim, {0: Intent.make(Vector2.LEFT), 1: hold}, PARAMS.steal_active_tick)
		check_eq(sim.holder == 1, case[1], "Lag compensation of a steal: %s" % case[2])
	var late := _live()
	late.athletes[0].pos = Vector2(300, 0)
	late.athletes[1].pos = Vector2(300.0 + start, 0)
	late.athletes[1].facing = Vector2.LEFT
	_step(late, {}, 2)
	_step(late, {0: Intent.make(Vector2.LEFT)}, 8 - PARAMS.steal_active_tick)
	_step(late, {0: Intent.make(Vector2.LEFT), 1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	_step(late, {0: Intent.make(Vector2.LEFT)}, PARAMS.steal_active_tick)
	check_eq(late.holder, 0, "Without it the same lunge reaches nothing")


## Seat 0 shoots from 120 px before the rim (THROW held to the sweet tick); seat 1 stands `gap` px in front of it
## and jumps `jump_at` ticks after the shot began, its player seeing the match `lag` ticks late (0: on time).
func _block_try(gap: float, jump_at: int, lag: int) -> MatchSim:
	var sim := _live()
	sim.athletes[0].pos = Vector2(HOOP.x - 120.0, 0)
	sim.athletes[1].pos = Vector2(HOOP.x - 120.0 + gap, 0)
	sim.athletes[1].facing = Vector2.LEFT
	for tick in 80:
		var shoot := Intent.make(Vector2.ZERO, Intent.THROW if tick < PARAMS.sweet_tick else 0)
		var jump := Intent.make(Vector2.ZERO, Intent.JUMP if tick >= jump_at and tick < jump_at + 2 else 0)
		jump.view_tick = sim.tick - lag if lag > 0 else -1
		_step(sim, {0: shoot, 1: jump})
	return sim


func _test_block() -> void:
	var sim := _block_try(PARAMS.athlete_radius * 2.0, 10, 0)
	var blocks: Array = events.filter(func(entry: Array) -> bool: return entry[1] == &"block")
	check(blocks.size() == 1, "A jump timed at a shooter next to it blocks")
	if blocks.size() == 1:
		check(blocks[0][2] == 1 and blocks[0][3] == 0, "The event names the blocker and the shooter")
	check(sim.ball_mode != MatchSim.BallMode.SHOT and not _kinds().has(&"score"), "The ball is loose and nothing scores")
	check(sim.athletes[1].energy >= PARAMS.energy_start + PARAMS.energy_block, "The blocker gains %d energy" % PARAMS.energy_block)
	_step(sim, {}, 240)
	check_eq(sim.rules.score[0], 0, "even later")

	_block_try(60.0, 8, 0)
	check(not _kinds().has(&"block"), "A jump 60 px from the shooter blocks nothing")
	_block_try(PARAMS.athlete_radius * 2.0, 30, 0)
	check(not _kinds().has(&"block"), "A jump after the window blocks nothing")
	_block_try(PARAMS.athlete_radius * 2.0, 20, 0)
	check(not _kinds().has(&"block"), "A jump just too late misses on time")
	_block_try(PARAMS.athlete_radius * 2.0, 20, 6)
	check(_kinds().has(&"block"), "but blocks for a player who saw the ball 100 ms late: judged by what it saw")

	var dunk := _live()
	dunk.athletes[0].pos = Vector2(HOOP.x - 60.0, 0)
	dunk.athletes[1].pos = Vector2(HOOP.x - 24.0, 0)
	_step(dunk, {0: Intent.make(Vector2.ZERO, Intent.JUMP)})
	check_eq(dunk.athletes[0].action, AthleteState.Action.DUNK, "(a dunk begins)")
	_step(dunk, {}, 4)
	_step(dunk, {1: Intent.make(Vector2.ZERO, Intent.JUMP)})
	_step(dunk, {}, PARAMS.dunk_ticks + 30)
	check(_kinds().has(&"block") and dunk.rules.score[0] == 0, "A dunk can be blocked at the rim")


func _test_pickup() -> void:
	var miss := _live()
	miss.athletes[0].pos = Vector2(HOOP.x - 100.0, 0)
	miss.athletes[1].pos = Vector2(HOOP.x - 30.0, 0)
	_step(miss, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, PARAMS.max_hold_ticks + 2)
	var scored := false
	var inside := true
	for tick in 600:
		# The defender walks to wherever the ball is.
		var at := miss.ball_world()
		inside = inside and at.x >= PARAMS.min_x() - 1.0 and at.x <= PARAMS.max_x() + 1.0
		_step(miss, {1: Intent.make(Vector2(signf(at.x - miss.athletes[1].pos.x), 0))})
		scored = scored or miss.rules.score[0] > 0
		if miss.holder >= 0:
			break
	check(scored or (miss.holder == 1 and _kinds().has(&"pickup")), "A missed shot stays in play and can be picked up (or it went in)")
	check(inside, "The ball stays on the court")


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
	check(sim.rules.phase == MatchRules.Phase.INBOUND and sim.rules.ticks_left == PARAMS.overtime_seconds * 60, "of %d seconds, from an inbound" % PARAMS.overtime_seconds)
	check(sim.athletes[sim.holder].pos.x == CENTRE and sim.holder == sim.rules.possession, "at the centre")
	_step(sim, {}, PARAMS.inbound_ticks)
	check_eq(sim.rules.phase, MatchRules.Phase.OVERTIME, "The ball is live in the overtime")
	_step(sim, {}, PARAMS.overtime_seconds * 60)
	check(sim.rules.overtime == 2 and not sim.rules.is_over(), "Still tied: another overtime")
	_step(sim, {}, PARAMS.inbound_ticks)
	sim._score(1, 3, 1)
	_step(sim, {}, PARAMS.inbound_ticks + PARAMS.overtime_seconds * 60)
	check(sim.rules.is_over() and sim.rules.winner == 1 and sim.rules.overtime == 2, "A lead at the end of an overtime wins")


func _test_poses() -> void:
	var sim := _live()
	check_eq([sim.pose_of(0), sim.pose_of(1)], [&"dribble", &"idle"], "The holder dribbles, the other stands")
	_step(sim, {1: Intent.make(Vector2.RIGHT)})
	check_eq(sim.pose_of(1), &"run", "A runner runs")
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW), 1: Intent.make(Vector2.ZERO, Intent.JUMP)})
	check_eq([sim.pose_of(0), sim.pose_of(1)], [&"shoot_charge", &"block"], "A shot's jump and a jump against it")
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, PARAMS.sweet_tick)
	_step(sim, {})
	check_eq(sim.pose_of(0), &"shoot", "After the release the shooter follows through")
	var other := _live()
	_step(other, {1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	check_eq(other.pose_of(1), &"steal", "A lunge")
	_step(other, {0: Intent.make(Vector2.LEFT, Intent.DASH)})
	check_eq(other.pose_of(0), &"dash", "A dash")
	var super_shot := _live()
	super_shot.athletes[0].energy = PARAMS.energy_max
	_step(super_shot, {0: Intent.make(Vector2.ZERO, Intent.SUPER)})
	check_eq(super_shot.pose_of(0), &"super", "A super shot")
