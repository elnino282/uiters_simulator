extends SceneTreeTest
## godot --headless --path game --script res://tests/match_sim_test.gd
## G8, PD-045: MatchSim without nodes. The same seed and Intents give the same match byte for byte, a snapshot
## restores it, another seed differs. An inbound holds everyone until the ball is live. Running, the slower dribble,
## the court's edge, the dash and its cooldown. A jump shot released on the sweet tick scores (2 inside the line,
## 3 beyond) and a late one misses more; a very short press is a pump fake; THROW while dashing near the hoop is a
## dunk. A steal takes the ball only in reach and in front, and a miss leaves the stealer standing. A block needs
## the hand at the ball inside the window. A pass reaches the teammate, in the air at the hoop it is an alley-oop.
## A missed shot can be picked up. The match
## ends at 11 and then stands still. The history keeps older ticks.

const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")
const HOOP := Vector2(440, 0)

var events: Array = []


func run_tests() -> void:
	_test_setup_and_inbound()
	_test_determinism()
	_test_movement()
	_test_jump_shot()
	_test_fake_and_dunk()
	_test_steal()
	_test_lag_compensation()
	_test_block()
	_test_pass_and_pickup()
	_test_end()


## A live 1v1 (or 2v2) with team 0 holding the ball; athletes are then placed by the test.
func _live(team_size: int = 1, rng_seed: int = 1) -> MatchSim:
	var sim := MatchSim.new(PARAMS, team_size, rng_seed)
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
	var sim := MatchSim.new(PARAMS, 2, 5)
	check_eq(sim.athletes.size(), 4, "2v2 has four seats")
	check(sim.team_of(0) == 0 and sim.team_of(1) == 0 and sim.team_of(2) == 1 and sim.team_of(3) == 1, "The first half is team 0")
	var team := sim.rules.possession
	var side := MatchRules.attack_side(team)
	check(sim.holder == team * 2 and sim.ball_mode == MatchSim.BallMode.HELD, "The first seat of the team with the ball holds it")
	check(sim.athletes[sim.holder].pos.x * side < 0.0, "at its own end")
	for athlete in sim.athletes:
		if athlete.team != team:
			check(athlete.pos.x * side > 0.0, "Seat %d defends between the ball and its hoop" % athlete.seat)
	var live := record(sim.event)
	var start := sim.athletes[sim.holder].pos
	_step(sim, {sim.holder: Intent.make(Vector2.RIGHT, Intent.THROW)}, PARAMS.inbound_ticks - 1)
	check(sim.rules.phase == MatchRules.Phase.INBOUND and sim.athletes[sim.holder].pos == start, "Nobody moves during the inbound")
	_step(sim, {})
	check(sim.rules.phase == MatchRules.Phase.LIVE and live.size() == 1 and live[0][1] == &"live", "Then the ball is live")
	check(sim.ball_world().distance_to(sim.hand_of(sim.athletes[sim.holder])) < 0.01, "A held ball is in the holder's hand")


## The Intents of a whole match played by four computer players (each with its own seed), tick by tick: a lively
## script to replay.
func _script(rng_seed: int, seats: int, ticks: int) -> Array:
	var sim := MatchSim.new(PARAMS, seats / 2, rng_seed)
	var level: AIParams = load("res://data/minigames/basketball/ai_normal.tres")
	var players: Array[BasketballAI] = []
	for seat in seats:
		players.append(BasketballAI.new(level, seat, rng_seed * 10 + seat))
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
	var rows := _script(1234, 4, 3000)
	var a := MatchSim.new(PARAMS, 2, 1234)
	var b := MatchSim.new(PARAMS, 2, 1234)
	var kinds := record(a.event)
	_play(a, rows)
	_play(b, rows)
	check(a.snapshot() == b.snapshot(), "The same seed and Intents give the same match, byte for byte")
	check(kinds.size() > 5, "(the script makes things happen: %d events)" % kinds.size())
	var other := MatchSim.new(PARAMS, 2, 1235)
	_play(other, rows)
	check(other.snapshot() != a.snapshot(), "Another seed gives another match")

	var first := MatchSim.new(PARAMS, 2, 1234)
	_play(first, rows.slice(0, 1500))
	var copy := MatchSim.new(PARAMS, 2, 77)
	copy.restore(first.snapshot())
	check(copy.snapshot() == first.snapshot(), "A snapshot restores into another MatchSim")
	_play(first, rows.slice(1500))
	_play(copy, rows.slice(1500))
	check(copy.snapshot() == first.snapshot() and first.snapshot() == a.snapshot(), "and the match goes on exactly the same")
	check(first.snapshot().size() < 300, "A snapshot is small (%d bytes)" % first.snapshot().size())
	check_eq(a.history_at(a.tick).size(), 4 * 4 + 5, "A history row holds every athlete and the ball")
	check(a.history_at(a.tick - 10) != a.history_at(a.tick) or a.athletes.all(func(x: AthleteState) -> bool: return x.vel == Vector2.ZERO), "Older ticks are kept")
	check_eq(a.history_at(a.tick - 9999), a.history_at(a.tick - MatchSim.HISTORY + 1), "The oldest kept tick answers for anything older")


func _test_movement() -> void:
	var sim := _live()
	var runner := sim.athletes[1]
	runner.pos = Vector2(0, 50)
	_step(sim, {1: Intent.make(Vector2.RIGHT)}, 60)
	check(is_equal_approx(runner.pos.x, PARAMS.run_speed) and runner.facing == Vector2.RIGHT, "An athlete runs %d px a second and faces where it goes" % PARAMS.run_speed)
	var dribbler := sim.athletes[0]
	dribbler.pos = Vector2(0, -50)
	_step(sim, {0: Intent.make(Vector2.RIGHT)}, 60)
	check(is_equal_approx(dribbler.pos.x, PARAMS.dribble_speed), "With the ball it is slower")
	check(sim.ball_world().distance_to(sim.hand_of(dribbler)) < 0.01, "and the ball goes with it")
	runner.pos = Vector2(470, 95)
	_step(sim, {1: Intent.make(Vector2(1, 1))}, 120)
	check(is_equal_approx(runner.pos.x, PARAMS.half_length + MatchSim.APRON) and is_equal_approx(runner.pos.y, PARAMS.half_width + MatchSim.APRON), "Nobody leaves the court's apron")
	runner.pos = Vector2(0, 50)
	_step(sim, {1: Intent.make(Vector2.LEFT, Intent.DASH)})
	check_eq(runner.action, AthleteState.Action.DASH, "DASH with a direction dashes")
	_step(sim, {1: Intent.make(Vector2.LEFT, Intent.DASH)}, PARAMS.dash_ticks)
	check(runner.action == AthleteState.Action.FREE and runner.pos.x < -PARAMS.dash_speed * PARAMS.dash_ticks / 60.0 + 1.0, "for a burst, then runs on")
	_step(sim, {1: Intent.make(Vector2.LEFT)})
	_step(sim, {1: Intent.make(Vector2.LEFT, Intent.DASH)})
	check_eq(runner.action, AthleteState.Action.FREE, "It cannot dash again at once")
	_step(sim, {1: Intent.make(Vector2.LEFT)}, PARAMS.dash_cooldown_ticks)
	_step(sim, {1: Intent.make(Vector2.LEFT, Intent.DASH)})
	check_eq(runner.action, AthleteState.Action.DASH, "After the cooldown it can")
	var apart := _live()
	apart.athletes[0].pos = Vector2(0, 0)
	apart.athletes[1].pos = Vector2(4, 0)
	_step(apart, {})
	check(apart.athletes[0].pos.distance_to(apart.athletes[1].pos) >= PARAMS.athlete_radius * 2.0 - 0.01, "Athletes do not stand inside each other")


## One jump shot by seat 0 from `from`, THROW held for `hold` ticks, the defender far away. Returns the points scored.
func _shoot(rng_seed: int, from: Vector2, hold: int) -> int:
	var sim := _live(1, rng_seed)
	sim.athletes[0].pos = from
	sim.athletes[1].pos = Vector2(-400, 0)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, hold + 1)
	_step(sim, {}, 240)
	for entry: Array in events:
		if entry[1] == &"score":
			return int(entry[3])
	return 0


func _test_jump_shot() -> void:
	var sim := _live()
	var shooter := sim.athletes[0]
	shooter.pos = HOOP - Vector2(100, 30)
	sim.athletes[1].pos = Vector2(-400, 0)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW)})
	check(shooter.action == AthleteState.Action.JUMP_SHOT and shooter.vz > 0.0, "THROW with the ball starts a jump shot")
	check(shooter.facing.dot((HOOP - shooter.pos).normalized()) > 0.99, "facing the hoop")
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, PARAMS.sweet_tick)
	check(sim.holder == 0 and shooter.z > 10.0, "The ball stays in the hands while THROW is held, up in the air")
	_step(sim, {})
	check(sim.ball_mode == MatchSim.BallMode.SHOT and sim.holder == -1 and sim.shooter == 0, "Letting go shoots")
	check(events.back()[1] == &"shot" and events.back()[3] == 100, "A release on the sweet tick is a full-quality shot")
	check_eq(sim.shot_points, 2, "From inside the line it is worth 2")
	for tick in 200:
		if _kinds().has(&"score"):
			break
		_step(sim, {})
	check(_kinds().has(&"score") and sim.rules.score[0] == 2, "It scores")
	check(sim.rules.phase == MatchRules.Phase.INBOUND and sim.rules.possession == 1 and sim.holder == 1, "and the other team gets the ball at its end")
	check(sim.athletes[1].pos.x > 0.0 and shooter.action == AthleteState.Action.CELEBRATE, "while the scorer celebrates")

	var perfect := 0
	var late := 0
	var threes := 0
	for rng_seed in 30:
		perfect += 1 if _shoot(rng_seed, HOOP - Vector2(100, 30), PARAMS.sweet_tick) == 2 else 0
		late += 1 if _shoot(rng_seed, HOOP - Vector2(100, 30), PARAMS.max_hold_ticks + 5) > 0 else 0
		threes += 1 if _shoot(rng_seed, HOOP - Vector2(160, 20), PARAMS.sweet_tick) == 3 else 0
	check_eq(perfect, 30, "A sweet release from mid range always scores 2")
	check(late < 20, "Holding too long scores much less often (%d of 30)" % late)
	check(threes >= 18 and threes < 30, "A sweet release from beyond the line scores 3 most of the time, not always (%d of 30)" % threes)

	var held := _live()
	held.athletes[0].pos = HOOP - Vector2(100, 0)
	held.athletes[1].pos = Vector2(-400, 0)
	_step(held, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, PARAMS.max_hold_ticks + 2)
	check(held.ball_mode == MatchSim.BallMode.SHOT and events.back()[3] < 100, "The ball leaves by itself at the end of the jump, as a poor shot")
	var pressed := _live()
	pressed.athletes[0].pos = HOOP - Vector2(100, 0)
	pressed.athletes[1].pos = HOOP - Vector2(100 - PARAMS.athlete_radius * 2.0, 0)
	_step(pressed, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, PARAMS.sweet_tick + PARAMS.green_ticks + 1)
	_step(pressed, {})
	check(events.back()[1] == &"shot" and events.back()[3] < 100, "The edge of the green window is not green with a defender on the shooter")


func _test_fake_and_dunk() -> void:
	var sim := _live()
	var shooter := sim.athletes[0]
	shooter.pos = HOOP - Vector2(120, 0)
	sim.athletes[1].pos = Vector2(-400, 0)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, 3)
	_step(sim, {})
	check(shooter.action == AthleteState.Action.FAKE and sim.holder == 0 and _kinds().has(&"fake"), "A very short press is a pump fake: the ball stays")
	check(is_zero_approx(shooter.z), "and the feet are back on the floor")
	_step(sim, {}, PARAMS.fake_recover_ticks)
	check_eq(shooter.action, AthleteState.Action.FREE, "A moment later the athlete is free again")

	shooter.pos = HOOP - Vector2(PARAMS.dunk_range + 20.0, 0)
	_step(sim, {0: Intent.make(Vector2.RIGHT, Intent.DASH)})
	check_eq(shooter.action, AthleteState.Action.DASH, "A dash with the ball")
	_step(sim, {0: Intent.make(Vector2.RIGHT, Intent.DASH | Intent.THROW)})
	check_eq(shooter.action, AthleteState.Action.DASH, "THROW too far from the hoop does not dunk")
	_step(sim, {0: Intent.make(Vector2.RIGHT, Intent.DASH)}, 3)
	_step(sim, {0: Intent.make(Vector2.RIGHT, Intent.DASH | Intent.THROW)})
	check_eq(shooter.action, AthleteState.Action.DUNK, "THROW while dashing near the hoop starts a dunk")
	_step(sim, {}, PARAMS.dunk_ticks - 1)
	check(shooter.z > 20.0 and sim.rules.score[0] == 0, "The dunker rises to the rim")
	_step(sim, {})
	check(_kinds().has(&"dunk") and sim.rules.score[0] == 2, "and scores 2")

	var standing := _live()
	standing.athletes[0].pos = HOOP - Vector2(40, 0)
	standing.athletes[1].pos = Vector2(-400, 0)
	_step(standing, {0: Intent.make(Vector2.ZERO, Intent.DASH)})
	_step(standing, {0: Intent.make(Vector2.ZERO, Intent.DASH | Intent.THROW)})
	check_eq(standing.athletes[0].action, AthleteState.Action.DUNK, "Holding DASH and pressing THROW under the hoop dunks too")


func _test_steal() -> void:
	var sim := _live()
	var holder := sim.athletes[0]
	var thief := sim.athletes[1]
	holder.pos = Vector2(0, 0)
	thief.pos = Vector2(PARAMS.steal_range + 6.0, 0)
	thief.facing = Vector2.LEFT
	_step(sim, {1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	check_eq(thief.action, AthleteState.Action.STEAL, "STEAL without the ball lunges")
	_step(sim, {}, PARAMS.steal_active_tick)
	check(sim.holder == 1 and events.back()[1] == &"steal" and events.back()[2] == 1 and events.back()[3] == 0, "In reach and in front it takes the ball")
	check(holder.action == AthleteState.Action.STUN and sim.rules.possession == 1, "The victim stands a moment; possession changes")
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.STEAL)})
	_step(sim, {}, PARAMS.steal_active_tick)
	check_eq(sim.holder, 1, "A stunned athlete cannot steal back at once")

	var far := _live()
	far.athletes[0].pos = Vector2(0, 0)
	far.athletes[1].pos = Vector2(90, 0)
	far.athletes[1].facing = Vector2.LEFT
	_step(far, {1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	_step(far, {}, PARAMS.steal_active_tick)
	check(far.holder == 0 and far.athletes[1].action == AthleteState.Action.STUN, "Out of reach it misses and the stealer stands")
	_step(far, {}, PARAMS.whiff_stun_ticks)
	check_eq(far.athletes[1].action, AthleteState.Action.FREE, "for a short while")
	_step(far, {1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	check_eq(far.athletes[1].action, AthleteState.Action.FREE, "The steal has a cooldown")

	var behind := _live()
	behind.athletes[0].pos = Vector2(0, 0)
	behind.athletes[1].pos = Vector2(16, 0)
	behind.athletes[1].facing = Vector2.RIGHT
	_step(behind, {1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	_step(behind, {}, PARAMS.steal_active_tick)
	check_eq(behind.holder, 0, "A lunge away from the holder takes nothing")


## A stealer whose player saw the holder a few ticks ago (an online player): the lunge is judged by what it saw, but
## never further back than the limit.
func _test_lag_compensation() -> void:
	for case: Array in [[6, true, "150 ms back is honoured"], [20, false, "but no further back than the limit"]]:
		var sim := _live()
		var holder := sim.athletes[0]
		var thief := sim.athletes[1]
		holder.pos = Vector2(0, 0)
		thief.pos = Vector2(PARAMS.steal_range + 6.0, 0)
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
		check_eq(sim.holder == 1, case[1], "Lag compensation: %s" % case[2])
	var late := _live()
	late.athletes[0].pos = Vector2(0, 0)
	late.athletes[1].pos = Vector2(PARAMS.steal_range + 6.0, 0)
	late.athletes[1].facing = Vector2.LEFT
	_step(late, {0: Intent.make(Vector2.LEFT)}, 6 - PARAMS.steal_active_tick + 2)
	_step(late, {0: Intent.make(Vector2.LEFT), 1: Intent.make(Vector2.ZERO, Intent.STEAL)})
	_step(late, {0: Intent.make(Vector2.LEFT)}, PARAMS.steal_active_tick)
	check_eq(late.holder, 0, "Without it the same lunge reaches nothing")


func _test_block() -> void:
	# The blocker jumps a little after the shooter, right next to it: its hand meets the ball as it leaves.
	var sim := _live()
	sim.athletes[0].pos = HOOP - Vector2(120, 0)
	sim.athletes[1].pos = HOOP - Vector2(120 - PARAMS.athlete_radius * 2.0, 0)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, 8)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW), 1: Intent.make(Vector2.ZERO, Intent.BLOCK)})
	check(sim.athletes[1].action == AthleteState.Action.BLOCK and sim.athletes[1].vz > 0.0, "BLOCK without the ball jumps")
	for tick in 30:
		if _kinds().has(&"block"):
			break
		_step(sim, {0: Intent.make(Vector2.ZERO, Intent.THROW)})
	check(_kinds().has(&"block"), "A jump timed at a shooter next to it blocks")
	var block: Array = events.filter(func(entry: Array) -> bool: return entry[1] == &"block")[0]
	check(block[2] == 1 and block[3] == 0, "The event names the blocker and the shooter")
	check(sim.ball_mode == MatchSim.BallMode.LOOSE and not _kinds().has(&"score"), "The ball is loose and nothing scores")
	_step(sim, {}, 240)
	check_eq(sim.rules.score[0], 0, "even later")

	var far := _live()
	far.athletes[0].pos = HOOP - Vector2(120, 0)
	far.athletes[1].pos = HOOP - Vector2(60, 0)
	_step(far, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, 8)
	_step(far, {0: Intent.make(Vector2.ZERO, Intent.THROW), 1: Intent.make(Vector2.ZERO, Intent.BLOCK)})
	_step(far, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, 9)
	_step(far, {}, 240)
	check(not _kinds().has(&"block"), "A jump far from the shooter blocks nothing")
	check_eq(far.athletes[1].action, AthleteState.Action.FREE, "The blocker lands and is free")

	var dunk := _live()
	dunk.athletes[0].pos = HOOP - Vector2(60, 0)
	dunk.athletes[1].pos = HOOP - Vector2(24, 0)
	_step(dunk, {0: Intent.make(Vector2.ZERO, Intent.DASH)})
	_step(dunk, {0: Intent.make(Vector2.ZERO, Intent.DASH | Intent.THROW)})
	_step(dunk, {}, 6)
	_step(dunk, {1: Intent.make(Vector2.ZERO, Intent.BLOCK)})
	_step(dunk, {}, PARAMS.dunk_ticks + 30)
	check(_kinds().has(&"block") and dunk.rules.score[0] == 0, "A dunk can be blocked at the rim")


func _test_pass_and_pickup() -> void:
	var solo := _live()
	_step(solo, {0: Intent.make(Vector2.ZERO, Intent.PASS)})
	check_eq(solo.holder, 0, "1v1 has nobody to pass to")

	var sim := _live(2)
	sim.athletes[0].pos = Vector2(0, -40)
	sim.athletes[1].pos = Vector2(120, 40)
	sim.athletes[2].pos = Vector2(-400, 0)
	sim.athletes[3].pos = Vector2(-400, 60)
	_step(sim, {0: Intent.make(Vector2.ZERO, Intent.PASS)})
	check(sim.ball_mode == MatchSim.BallMode.PASS and events.back() == [sim.tick, &"pass", 0, 1], "PASS throws to the nearest teammate")
	_step(sim, {}, 120)
	check(sim.holder == 1 and _kinds().has(&"pickup"), "who catches it")
	var intercepted := _live(2)
	intercepted.athletes[0].pos = Vector2(0, 0)
	intercepted.athletes[1].pos = Vector2(160, 0)
	intercepted.athletes[2].pos = Vector2(80, 0)
	intercepted.athletes[3].pos = Vector2(-400, 60)
	_step(intercepted, {0: Intent.make(Vector2.ZERO, Intent.PASS)})
	_step(intercepted, {}, 120)
	check(intercepted.holder == 2 and intercepted.rules.possession == 1, "An opponent standing in the way takes the pass")

	var alley := _live(2)
	alley.athletes[0].pos = HOOP - Vector2(150, 0)
	alley.athletes[1].pos = HOOP - Vector2(40, 0)
	alley.athletes[2].pos = Vector2(-400, 0)
	alley.athletes[3].pos = Vector2(-400, 60)
	_step(alley, {0: Intent.make(Vector2.ZERO, Intent.PASS)})
	_step(alley, {}, 12)
	_step(alley, {1: Intent.make(Vector2.ZERO, Intent.BLOCK)})
	_step(alley, {}, 60)
	check(_kinds().has(&"alleyoop") and _kinds().has(&"dunk") and alley.rules.score[0] == 2, "A pass caught in the air next to the hoop is an alley-oop: 2 points")

	var miss := _live()
	miss.athletes[0].pos = HOOP - Vector2(100, 0)
	miss.athletes[1].pos = HOOP - Vector2(30, 40)
	_step(miss, {0: Intent.make(Vector2.ZERO, Intent.THROW)}, PARAMS.max_hold_ticks + 2)
	var scored := false
	for tick in 600:
		# The defender walks to wherever the ball is.
		var at := miss.ball_world()
		_step(miss, {1: Intent.make(Vector2(at.x, at.y) - miss.athletes[1].pos)})
		scored = scored or miss.rules.score[0] > 0
		if miss.holder >= 0:
			break
	check(scored or miss.holder == 1, "A missed shot stays in play and can be picked up (or it went in)")
	var at := miss.ball_world()
	check(absf(at.x) <= PARAMS.half_length + MatchSim.APRON + 1.0 and absf(at.y) <= PARAMS.half_width + MatchSim.APRON + 1.0, "The ball stays on the court")


func _test_end() -> void:
	var sim := _live()
	for basket in 5:
		sim._score(0, 2, 0)
	check(sim.rules.score[0] == 10 and not sim.rules.is_over(), "Ten points: the match goes on")
	sim._score(0, 3, 0)
	check(sim.rules.is_over() and sim.rules.winner == 0 and events.back() == [sim.tick, &"over", 0, 0], "The basket that reaches 11 ends it")
	var tick := sim.tick
	var bytes := sim.snapshot()
	_step(sim, {0: Intent.make(Vector2.RIGHT, Intent.THROW)}, 30)
	check(sim.tick == tick and sim.snapshot() == bytes, "A finished match stands still")
