extends SceneTreeTest
## godot --headless --path game --script res://tests/basketball_core_test.gd
## G6a, PD-045: the headless basketball core. BallSim (a solver shot scores clean, a weak shot misses, the rim
## bounces a ball off, a bank shot off the backboard goes in, the floor ends a shot, the same shot always ends the
## same), ShotSolver (power and angle to a throw onto the rim from every spot, prediction matching the flight), the shot grades (Hoàn hảo,
## Bóng sạch, Đập bảng, lăn vành, chạm vành, trượt), ShootoutRules (2 and 3 points, grade and streak bonuses, the
## Arcade clock from the first throw, the spots) and Luyện tập (no clock, the player picks the spot). The friendly
## aim: a near-straight swipe snaps straight, a steady release drops the lift jitter, a miss gets a coaching word,
## and the landing ring shows in Luyện tập and the Arcade warm-up. The throws the clock can hold (SEC-02: no throw of
## any power, angle or spot is decided sooner than min_throw_gap allows). The server's replay of an Arcade round's
## throws (SEC-H2): an honest round replays to its own summary, the same every time and whatever the frame rate; forged
## numbers are recounted, and a record no round makes (no throws, too many, too close, out of range, a skipped spot,
## after the end) is refused. The moving hoop of an Arcade round: where it is at every clock, the lead a throw needs, its
## bonus point, and the replay of throws at it. The solid backboard (no ball passes through it), the net that keeps a
## scored ball, a full pull that never scores and spam that earns little.

## The first spots of 22 December 2025: the day alone decides them.
const PINNED_SPOTS: Array = [Vector2(-4, 159), Vector2(77, 150), Vector2(-1, 170)]
const PARAMS := preload("res://data/minigames/basketball/shootout.tres")
const VERSUS_PARAMS := preload("res://data/minigames/basketball/versus_ball.tres")


func run_tests() -> void:
	_test_ball()
	_test_solver()
	_test_assists()
	_test_friendly_aim()
	_test_coach()
	_test_grades()
	_test_rules()
	_test_buzzer()
	_test_weak_spot()
	_test_practice()
	_test_daily_set()
	_test_daily_rules()
	_test_throw_limits()
	_test_board_and_net()
	_test_moving_hoop()
	_test_spam()
	_test_replay()
	_test_replay_refusals()


func _fly(from: Vector3, velocity: Vector3) -> BallSim:
	var ball := BallSim.new(PARAMS)
	ball.hold(from)
	ball.launch(velocity)
	for i in 600:
		if ball.is_resolved():
			break
		ball.step()
	return ball


func _test_ball() -> void:
	var rim := Vector3(0, 0, PARAMS.rim_z)
	for i in PARAMS.spots.size():
		var from := PARAMS.spot_point(i)
		var apex := PARAMS.rim_z + PARAMS.arc_height
		var ball := _fly(from, ShotSolver.velocity_for(from, rim, apex, PARAMS.gravity))
		check(ball.phase == BallSim.Phase.SCORED and not ball.touched_rim, "A solved shot from spot %d scores clean" % i)
	var spot := PARAMS.spot_point(2)
	var short := _fly(spot, ShotSolver.velocity_for(spot, Vector3(0, 80, PARAMS.rim_z), 120.0, PARAMS.gravity))
	check_eq(short.phase, BallSim.Phase.MISSED, "A shot that lands short misses")
	check(short.position.z <= PARAMS.ball_radius + 0.01, "and the floor ends it")
	var front_rim := Vector3(0, PARAMS.rim_radius, PARAMS.rim_z)
	var clank := _fly(spot, ShotSolver.velocity_for(spot, front_rim, 130.0, PARAMS.gravity))
	check(clank.touched_rim, "A shot at the front of the rim touches it")
	check(clank.phase != BallSim.Phase.SCORED or clank.touched_rim, "and is never counted clean")
	var bank_target := Vector3(0, PARAMS.board_y + PARAMS.ball_radius, PARAMS.rim_z + 20.0)
	var bank := _fly(spot, ShotSolver.velocity_for(spot, bank_target, 110.0, PARAMS.gravity))
	check(bank.touched_board, "A shot at the backboard hits it")
	check_eq(bank.phase, BallSim.Phase.SCORED, "and this bank shot drops in")
	var a := _fly(spot, Vector3(10, -150, 260))
	var b := _fly(spot, Vector3(10, -150, 260))
	check(a.phase == b.phase and a.position == b.position and a.flight_time == b.flight_time, "The same shot always ends the same")
	var held := BallSim.new(PARAMS)
	held.hold(spot)
	held.advance(1.0)
	check(held.position == spot and held.phase == BallSim.Phase.HELD, "A held ball does not move")
	var stepped := BallSim.new(PARAMS)
	stepped.hold(spot)
	stepped.launch(Vector3(0, -100, 200))
	stepped.advance(0.5)
	var manual := BallSim.new(PARAMS)
	manual.hold(spot)
	manual.launch(Vector3(0, -100, 200))
	for i in 30:
		manual.step()
	check(stepped.position.is_equal_approx(manual.position), "advance() runs whole 60 Hz steps")


func _test_solver() -> void:
	var from := PARAMS.spot_point(2)
	for i in PARAMS.spots.size():
		var spot := PARAMS.spot_point(i)
		var power := ShotSolver.power_for_rim(spot, PARAMS)
		check(power > 0.0 and power < 1.0, "Spot %d needs some, not all, power (%.2f)" % [i, power])
		var target := ShotSolver.target_of(spot, power, 0.0, PARAMS)
		check(Vector2(target.x, target.y).length() < 0.5, "The rim power from spot %d aims at the rim's centre" % i)
		check_eq(_fly(spot, ShotSolver.aim(spot, power, 0.0, PARAMS)).phase, BallSim.Phase.SCORED, "and the throw from spot %d goes in" % i)
	var near := ShotSolver.target_of(from, 0.3, 0.0, PARAMS)
	var far := ShotSolver.target_of(from, 0.8, 0.0, PARAMS)
	check(Vector2(near.x - from.x, near.y - from.y).length() < Vector2(far.x - from.x, far.y - from.y).length(), "More power throws farther")
	check(ShotSolver.target_of(from, 0.5, 0.3, PARAMS).x > 0.0 and ShotSolver.target_of(from, 0.5, -0.3, PARAMS).x < 0.0, "A positive angle turns the throw to +x, a negative one to -x")
	check_eq(ShotSolver.power_of(Vector2(0, -PARAMS.max_drag * 3.0), PARAMS), 1.0, "Power stops at 100 %")
	var velocity := ShotSolver.aim(from, ShotSolver.power_for_rim(from, PARAMS), 0.0, PARAMS)
	var points := ShotSolver.predict(from, velocity, 0.5, PARAMS)
	var ball := BallSim.new(PARAMS)
	ball.hold(from)
	ball.launch(velocity)
	for i in 4:
		ball.step()
	check(not points.is_empty() and points[0].is_equal_approx(ball.position), "The first predicted dot is where the ball will be")
	check_eq(points.size(), int(0.5 / BallSim.STEP) / 4, "One dot every 4 steps")
	var flight := ShotSolver.flight_time(from, velocity, PARAMS)
	var timed := BallSim.new(PARAMS)
	timed.hold(from)
	timed.launch(velocity)
	timed.advance(flight)
	check(absf(timed.position.z - PARAMS.rim_z) < 6.0 and timed.velocity.z < 0.0, "flight_time() ends at the rim's height, falling")


func _test_assists() -> void:
	check(VERSUS_PARAMS.aim_assist_radius == 0.0 and VERSUS_PARAMS.aim_assist_strength == 0.0 \
			and VERSUS_PARAMS.rim_funnel_strength == 0.0 and VERSUS_PARAMS.board_bank_assist == 0.0,
			"versus_ball.tres keeps all shootout assists disabled")
	var spot := PARAMS.spot_point(0)
	var ideal := ShotSolver.power_for_rim(spot, PARAMS)
	check(ShotSolver.is_in_sweet_spot(spot, ideal, 0.0, PARAMS), "Rim power is in the sweet spot")
	# Slightly off-power shot within aim-assist range is pulled closer to the rim and scores.
	var slight_power := ideal + 0.06
	var raw_dist := absf(lerpf(PARAMS.min_range, PARAMS.max_range, slight_power) - Vector2(spot.x, spot.y).length())
	var assisted := ShotSolver.target_of(spot, slight_power, 0.0, PARAMS)
	check(Vector2(assisted.x, assisted.y).length() < raw_dist, "Aim assist pulls near-miss throws closer to the rim")
	check(ShotSolver.is_in_sweet_spot(spot, slight_power, 0.0, PARAMS), "Near-miss within tolerance stays in the sweet spot")
	check_eq(_fly(spot, ShotSolver.aim(spot, slight_power, 0.0, PARAMS)).phase, BallSim.Phase.SCORED, "and goes in")
	# Clearly bad shots still miss and stay outside the sweet spot.
	check(not ShotSolver.is_in_sweet_spot(spot, 0.15, 0.0, PARAMS), "A very weak throw is outside the sweet spot")
	check_eq(_fly(spot, ShotSolver.aim(spot, 0.15, 0.0, PARAMS)).phase, BallSim.Phase.MISSED, "and still misses")
	check_eq(_fly(spot, ShotSolver.aim(spot, 0.98, 0.0, PARAMS)).phase, BallSim.Phase.MISSED, "An overpowered throw still misses")
	# Backboard bank shot from a wing spot into the target square scores as BANK.
	var wing := PARAMS.spot_point(1)
	var bank_point := Vector3(-6.0, PARAMS.board_y + PARAMS.ball_radius, PARAMS.rim_z + 18.0)
	var bank := _fly(wing, ShotSolver.velocity_for(wing, bank_point, PARAMS.rim_z + PARAMS.arc_height, PARAMS.gravity))
	check(bank.touched_board and bank.phase == BallSim.Phase.SCORED, "Wing shot off the backboard target square drops in")


func _test_friendly_aim() -> void:
	check(VERSUS_PARAMS.straight_snap_degrees == 0.0 and VERSUS_PARAMS.release_smooth_seconds == 0.0,
			"versus_ball.tres keeps the snap and the release smoothing off")
	check(PARAMS.straight_snap_degrees > 0.0 and PARAMS.release_smooth_seconds > 0.0, "Ném bóng turns both on")
	var camera := ShotCamera.new(PARAMS)
	var spot := PARAMS.spot_point(0)
	camera.look_from(spot)
	var straight := camera.swipe_for_rim(spot)
	var snap := deg_to_rad(PARAMS.straight_snap_degrees)
	check_eq(camera.swipe_to_aim(spot, straight.rotated(snap * 0.8)).y, 0.0, "A swipe inside the snap band throws straight")
	check_eq(camera.swipe_to_aim(spot, straight.rotated(-snap * 0.8)).y, 0.0, "on both sides")
	var just_past := camera.swipe_to_aim(spot, straight.rotated(snap + 0.01)).y
	check(just_past > 0.0 and just_past < 0.01, "Past the band the angle starts from its edge, with no jump (%f)" % just_past)
	var right := camera.swipe_to_aim(spot, straight.rotated(snap + 0.3)).y
	var target := ShotSolver.target_of(spot, ShotSolver.power_for_rim(spot, PARAMS), right, PARAMS)
	check(camera.project(target).x > camera.project(Vector3(0, 0, PARAMS.rim_z)).x,
			"A swipe turned clockwise lands right of the hoop on screen")
	check(ShotSolver.aim_error(spot, target).x > 0.0, "and aim_error() calls it right")
	# Release smoothing: a steady hold ignores the lift jitter; a flick counts where it was released.
	var held := PackedVector3Array([Vector3(0, -80, 0.0), Vector3(0, -100, 0.5), Vector3(0, -100, 0.55),
			Vector3(1, -101, 0.6), Vector3(7, -94, 0.62)])
	check_eq(ShotSolver.settled_swipe(held, 0.62, 0.08, 12.0), Vector2(0, -100), "A steady hold drops the lift jitter")
	var flick := PackedVector3Array([Vector3(0, -10, 0.0), Vector3(0, -60, 0.03), Vector3(0, -130, 0.06)])
	check_eq(ShotSolver.settled_swipe(flick, 0.06, 0.08, 12.0), Vector2(0, -130), "A flick counts where it was released")
	check_eq(ShotSolver.settled_swipe(held, 0.62, 0.0, 12.0), Vector2(7, -94), "No window: the release point counts")
	check_eq(ShotSolver.settled_swipe(PackedVector3Array(), 0.0, 0.08, 12.0), Vector2.ZERO, "No samples: no swipe")


func _test_coach() -> void:
	var spot := PARAMS.spot_point(3)
	var forward := -Vector2(spot.x, spot.y).normalized()
	var right := Vector2(-forward.y, forward.x)
	var far := PARAMS.rim_radius * 2.0
	var cases := [
		[Vector2.ZERO, ShootoutRules.COACH_NEAR, "aimed at the rim's centre"],
		[forward * far, ShootoutRules.COACH_LONG, "past the rim"],
		[-forward * far, ShootoutRules.COACH_SHORT, "short of the rim"],
		[right * far, ShootoutRules.COACH_RIGHT, "right of the rim"],
		[-right * far, ShootoutRules.COACH_LEFT, "left of the rim"],
		[forward * far + right * far * 0.5, ShootoutRules.COACH_LONG, "long and a little right: the bigger error"],
	]
	for case: Array in cases:
		var at: Vector2 = case[0]
		var error := ShotSolver.aim_error(spot, Vector3(at.x, at.y, PARAMS.rim_z))
		check_eq(ShootoutRules.coach_word(error, PARAMS), case[1], "Coach after a throw %s" % case[2])
	var weak := ShotSolver.target_of(spot, 0.1, 0.0, PARAMS)
	check_eq(ShootoutRules.coach_word(ShotSolver.aim_error(spot, weak), PARAMS), ShootoutRules.COACH_SHORT,
			"A weak throw from a real spot is short")
	# The same miss twice in a row from one spot: how to fix it.
	var twice := ShootoutRules.new(PARAMS)
	twice.start(true)
	check_eq(twice.repeat_fix(ShootoutRules.COACH_LONG), "", "The first miss only has its word")
	check_eq(twice.repeat_fix(ShootoutRules.COACH_LONG), "Kéo ngắn hơn vạch vừa rồi", "The same miss again says how to fix it")
	check_eq(twice.repeat_fix(ShootoutRules.COACH_SHORT), "", "Another miss starts over")
	check_eq(twice.repeat_fix(ShootoutRules.COACH_SHORT), "Kéo dài hơn vạch vừa rồi", "Too short twice")
	twice.choose_spot(1)
	check_eq(twice.repeat_fix(ShootoutRules.COACH_SHORT), "", "A new spot starts over")
	twice.record_result(ShootoutRules.Grade.RIM_IN)
	check_eq(twice.repeat_fix(ShootoutRules.COACH_SHORT), "", "and so does a make")
	twice.repeat_fix(ShootoutRules.COACH_NEAR)
	check_eq(twice.repeat_fix(ShootoutRules.COACH_NEAR), "", "Suýt vào! was aimed right: it never says to change")
	twice.repeat_fix(ShootoutRules.COACH_LEFT)
	check_eq(twice.repeat_fix(ShootoutRules.COACH_LEFT), "Vuốt sang phải một chút", "Left twice: to the right")
	twice.repeat_fix(ShootoutRules.COACH_RIGHT)
	check_eq(twice.repeat_fix(ShootoutRules.COACH_RIGHT), "Vuốt sang trái một chút", "Right twice: to the left")
	# The landing ring: always in Luyện tập, only the warm-up throws of an Arcade round.
	var rules := ShootoutRules.new(PARAMS)
	rules.start()
	for i in PARAMS.warmup_marker_shots:
		check(rules.shows_landing_marker(), "Arcade warm-up throw %d shows the landing ring" % (i + 1))
		rules.record_attempt()
		rules.record_result(ShootoutRules.Grade.MISS)
	check(not rules.shows_landing_marker(), "After the warm-up Arcade hides it")
	rules.start(true)
	for i in PARAMS.warmup_marker_shots + 2:
		rules.record_attempt()
	check(rules.shows_landing_marker(), "Luyện tập always shows it")


func _graded(phase: BallSim.Phase, rim: bool, board: bool, offset: float) -> ShootoutRules.Grade:
	var ball := BallSim.new(PARAMS)
	ball.phase = phase
	ball.touched_rim = rim
	ball.touched_board = board
	ball.score_offset = offset
	return ShootoutRules.grade(ball, PARAMS)


func _test_grades() -> void:
	var g := ShootoutRules.Grade
	var near := PARAMS.rim_radius * PARAMS.perfect_ratio
	check_eq(_graded(BallSim.Phase.SCORED, false, false, near - 0.1), g.PERFECT, "Clean through the centre: Hoàn hảo")
	check_eq(_graded(BallSim.Phase.SCORED, false, false, near + 0.1), g.SWISH, "Clean off the centre: Bóng sạch")
	check_eq(_graded(BallSim.Phase.SCORED, false, true, 0.0), g.BANK, "Off the backboard and in: Đập bảng")
	check_eq(_graded(BallSim.Phase.SCORED, true, true, 0.0), g.RIM_IN, "Off the rim and in: lăn vành")
	check_eq(_graded(BallSim.Phase.MISSED, true, false, -1.0), g.RIM_OUT, "Off the rim and out: chạm vành")
	check_eq(_graded(BallSim.Phase.MISSED, false, false, -1.0), g.MISS, "Nothing touched: trượt")
	check(ShootoutRules.is_make(g.RIM_IN) and not ShootoutRules.is_make(g.RIM_OUT), "Makes are the first four grades")
	var spot := PARAMS.spot_point(2)
	var apex := PARAMS.rim_z + PARAMS.arc_height
	var centre := _fly(spot, ShotSolver.velocity_for(spot, Vector3(0, 0, PARAMS.rim_z), apex, PARAMS.gravity))
	check_eq(ShootoutRules.grade(centre, PARAMS), g.PERFECT, "A solved shot at the centre is Hoàn hảo (%.1f)" % centre.score_offset)
	var seen := {}
	for i in 35:
		var side := _fly(spot, ShotSolver.velocity_for(spot, Vector3(i * 0.5, 0, PARAMS.rim_z), apex, PARAMS.gravity))
		seen[ShootoutRules.grade(side, PARAMS)] = true
	check(seen.has(g.SWISH) and (seen.has(g.RIM_IN) or seen.has(g.RIM_OUT)), "Aiming off the centre gives Bóng sạch, then the rim (%s)" % [seen.keys()])
	var held := BallSim.new(PARAMS)
	held.hold(spot)
	check_eq(held.score_offset, -1.0, "A new ball has no crossing yet")


func _test_rules() -> void:
	var g := ShootoutRules.Grade
	var rules := ShootoutRules.new(PARAMS)
	var ends := record(rules.finished)
	rules.record_attempt()
	check_eq(rules.attempts, 0, "Nothing counts before the start")
	rules.start()
	check(rules.running and rules.time_left == PARAMS.duration and not rules.practice, "An Arcade round runs %d seconds" % PARAMS.duration)
	rules.tick(5.0)
	check(rules.time_left == PARAMS.duration and not rules.clock_started, "The clock waits for the first throw")
	check(not PARAMS.is_three(0) and not PARAMS.is_three(1) and not PARAMS.is_three(2) \
			and PARAMS.is_three(3) and PARAMS.is_three(4) and PARAMS.is_three(5),
			"First three spots are twos (centre, wings), last three are threes (top, corners)")
	rules.record_attempt()
	check(rules.clock_started, "The first throw starts the clock")
	check_eq(rules.record_result(g.PERFECT), {"gained": 2 + 2, "extra": 2, "bonus": 0, "streak": 1, "buzzer": false}, "Opening centre Hoàn hảo: 2 and 2")
	check_eq(rules.spot_index, 1, "A make advances to the next spot")
	rules.record_attempt()
	check_eq(int(rules.record_result(g.SWISH).gained), 2 + 1 + 1, "Left wing Bóng sạch second in a row: 2, 1 and a streak bonus of 1")
	check_eq(rules.current_bonus(), 1, "The next make would add a streak bonus of 1")
	rules.record_attempt()
	check_eq(rules.record_result(g.RIM_IN), {"gained": 2 + 2, "extra": 0, "bonus": 2, "streak": 3, "buzzer": false}, "Right wing off the rim: 2 and a streak bonus of 2")
	check_eq(rules.spot_index, 3, "Now at the top three-point spot")
	rules.record_attempt()
	check_eq(int(rules.record_result(g.RIM_OUT).gained), 0, "A miss off the rim scores nothing")
	check(rules.streak == 0 and rules.best_streak == 3, "and ends the streak")
	check_eq(rules.spot_index, 3, "A miss stays on the same spot so the player can adjust")
	rules.record_attempt()
	check_eq(int(rules.record_result(g.BANK).gained), 3, "Top three bank shot scores 3 with no grade bonus")
	check_eq(rules.spot_index, 4, "and advances after the make")
	check_eq(rules.summary(), {"mode": "arcade", "makes": 4, "attempts": 5, "points": 15, "accuracy": 0.8, "best_streak": 3,
			"bonus_points": 3, "clean_makes": 2, "perfect_makes": 1, "throws": PackedFloat32Array([0, 0, 0, 0, 0, 1, 0, 0,
			0, 2, 0, 0, 0, 3, 0, 0, 0, 3, 0, 0])}, "The summary, with each throw's clock, spot, power and angle")
	rules.tick(PARAMS.duration - 1.0)
	check(rules.running and ends.is_empty(), "The clock runs")
	rules.tick(2.0)
	check(not rules.running and rules.time_left == 0.0 and ends.size() == 1, "At zero without a flying ball the round ends once")
	check_eq(int(rules.record_result(g.PERFECT).gained), 0, "A ball after the buzzer does not count")
	rules.start()
	check(rules.makes == 0 and rules.points == 0 and rules.running and not rules.clock_started and not rules.buzzer_pending, "start() begins a fresh round")


## The spot worth practising after a round.
func _test_weak_spot() -> void:
	var g := ShootoutRules.Grade
	var rules := ShootoutRules.new(PARAMS)
	check_eq(PARAMS.spot_names.size(), PARAMS.spots.size(), "Every spot has a name")
	for i in PARAMS.spots.size():
		check(PARAMS.spot_name(i).ends_with("3 điểm" if PARAMS.is_three(i) else "2 điểm"), "Spot %d's name says its points (%s)" % [i, PARAMS.spot_name(i)])
		var x := PARAMS.spots[i].x
		check(PARAMS.spot_name(i).contains("trái") == (x < 0.0) and PARAMS.spot_name(i).contains("phải") == (x > 0.0), "and its side")
	rules.start()
	check_eq(rules.weak_spot(), {}, "No throws, no weak spot")
	var shoot := func(shots: Array) -> void:
		for shot: ShootoutRules.Grade in shots:
			rules.record_attempt()
			rules.record_result(shot)
	shoot.call([g.MISS, g.MISS])
	check_eq(rules.weak_spot(), {}, "Two throws from a spot are too few to say")
	shoot.call([g.SWISH])
	check_eq(rules.weak_spot(), {"spot": 0, "makes": 1, "tries": 3}, "The make counts where it was thrown, not at the next spot")
	shoot.call([g.SWISH, g.RIM_OUT, g.MISS, g.MISS, g.BANK])
	check_eq(rules.weak_spot(), {"spot": 2, "makes": 1, "tries": 4}, "The lowest share wins")
	shoot.call([g.MISS, g.MISS, g.MISS, g.MISS, g.MISS])
	check_eq(rules.weak_spot(), {"spot": 3, "makes": 0, "tries": 5}, "also at the last spot of the round")
	check(not rules.summary().has("spot_tries"), "The summary the server gets is the same as before")
	rules.start()
	check_eq(rules.weak_spot(), {}, "A new round starts over")
	for i in 4:
		shoot.call([g.SWISH])
	check_eq(rules.weak_spot(), {}, "A round without misses has none")


func _test_buzzer() -> void:
	var rules := ShootoutRules.new(PARAMS)
	var ends := record(rules.finished)
	rules.start()
	rules.record_attempt()
	rules.tick(PARAMS.duration + 1.0, true)
	check(rules.running and rules.buzzer_pending and rules.time_left == 0.0 and ends.is_empty(),
			"At zero with a ball in flight, the round waits for the buzzer-beater")
	rules.record_attempt()
	check_eq(rules.attempts, 1, "No new attempt is counted while buzzer_pending")
	var res := rules.record_result(ShootoutRules.Grade.SWISH)
	check(bool(res.buzzer) and int(res.gained) == 3 and rules.makes == 1, "A buzzer-beater make counts and marks buzzer = true")
	check(not rules.running and not rules.buzzer_pending and ends.size() == 1, "and ends the round once it resolves")


func _test_practice() -> void:
	var rules := ShootoutRules.new(PARAMS)
	var ends := record(rules.finished)
	rules.start(true)
	rules.record_attempt()
	rules.tick(PARAMS.duration * 3.0)
	check(rules.running and rules.practice and ends.is_empty() and rules.time_left == PARAMS.duration, "Luyện tập has no clock and no end")
	rules.choose_spot(2)
	rules.record_result(ShootoutRules.Grade.SWISH)
	check_eq(rules.spot_index, 2, "In Luyện tập the player stays on the chosen spot")
	check(rules.makes == 1 and rules.attempts == 1 and rules.summary().mode == "practice", "and the tally still counts")
	rules.start()
	rules.choose_spot(3)
	check_eq(rules.spot_index, 0, "Arcade ignores a chosen spot")


## SEC-02 (audit 2026-12-11): no throw is decided sooner than the gap allows, whatever its spot, power and angle; a
## round holds at most one throw at the start of the clock and one per gap.
## The swipe that makes the throw from `spot`, as a player finds it: the rim's power (a little more or less) and an
## angle off the hoop. Vector2.ZERO when none does.
func _scoring_swipe(spot: Vector3, params: ShootoutParams) -> Vector2:
	var camera := ShotCamera.new(params)
	camera.look_from(spot)
	var straight := camera.swipe_for_rim(spot)
	for step in 41:
		var degrees := ceilf(step / 2.0) * (1.0 if step % 2 == 1 else -1.0) * 2.0
		for share: float in [1.0, 0.95, 1.05]:
			var swipe := straight.rotated(deg_to_rad(degrees)) * share
			var aim := camera.swipe_to_aim(spot, swipe)
			var ball := BallSim.new(params)
			ball.hold(spot)
			ball.launch(ShotSolver.aim(spot, aim.x, aim.y, params))
			while not ball.is_resolved():
				ball.step()
			if ball.phase == BallSim.Phase.SCORED and ShotSolver.is_in_sweet_spot(spot, aim.x, aim.y, params):
				return swipe
	return Vector2.ZERO


func _test_daily_set() -> void:
	var base := load("res://data/minigames/basketball/shootout.tres") as ShootoutParams
	var before := base.spots.duplicate()
	var impossible := []
	var outside := []
	var seen := {}
	for day in range(20444, 20444 + 120):
		var set_now := DailyShot.params_for(base, day)
		seen[set_now.spots] = true
		for index in set_now.spots.size():
			var spot := set_now.spots[index]
			if absf(spot.x) > 100.0 or spot.y < 140.0 or spot.y > 190.0:
				outside.append([day, spot])
			if _scoring_swipe(set_now.spot_point(index), set_now) == Vector2.ZERO:
				impossible.append([day, index, spot, set_now.wind])
	check(impossible.is_empty(), "Every throw of 120 days can go in (%s)" % [impossible])
	check(outside.is_empty(), "and every spot is on the court in front of the hoop (%s)" % [outside])
	check_eq(seen.size(), 120, "No two days have the same set")
	check(base.spots == before and base.wind == 0.0, "The shared tuning stays as it is")
	var a := DailyShot.params_for(base, 20444)
	check(a.spots.size() == DailyShot.SHOTS and a.spots == DailyShot.params_for(base, 20444).spots, "The same day gives the same ten spots")
	check_eq(Array(a.spots.slice(0, 3)), PINNED_SPOTS, "on every machine (a change here changes everyone's set)")
	check_eq(DailyShot.date_text(20444), "22/12", "The day's date")
	var twists := {}
	for day in range(20444, 20448):
		twists[DailyShot.twist_of(day)] = DailyShot.params_for(base, day)
	check(twists.size() == 4 and twists[DailyShot.Twist.WIND_LEFT].wind < 0.0 and twists[DailyShot.Twist.WIND_RIGHT].wind > 0.0,
			"The four twists take turns; two of them have wind")
	check(Array(twists[DailyShot.Twist.FAR].spots).all(func(spot: Vector2) -> bool: return spot.length() >= base.three_point_radius), "Toàn ném xa is all threes")
	var sides: Array = Array(twists[DailyShot.Twist.SIDES].spots).map(func(spot: Vector2) -> float: return signf(spot.x))
	check(range(1, 10).all(func(i: int) -> bool: return sides[i] == -sides[i - 1]), "Hai bên cánh goes from side to side")
	var windy: ShootoutParams = twists[DailyShot.Twist.WIND_RIGHT]
	var from := windy.spot_point(0)
	var ideal := ShotSolver.power_for_rim(from, windy)
	var fallen := ShotSolver.landing_of(from, ideal, 0.0, windy)
	var ball := BallSim.new(windy)
	ball.hold(from)
	ball.launch(ShotSolver.aim(from, ideal, 0.0, windy))
	while ball.velocity.z > 0.0 or ball.position.z > windy.rim_z + 12.0:
		ball.step()
	check(fallen.x > 10.0 and absf(ball.position.x - fallen.x) < 4.0, "The landing ring shows where the wind takes the ball (%s, %s)" % [fallen, ball.position])
	check(not ShotSolver.is_in_sweet_spot(from, ideal, 0.0, windy), "so a straight throw is not Đủ lực in the wind")
	var thrown: Array[bool] = [true, false, true]
	check_eq(DailyShot.share_text(20444, thrown, "https://example.test/"), "UITERS SIMULATOR 22/12 · Cú ném hôm nay 2/3\n🏀⬜🏀\nhttps://example.test/", "The text to pass on")
	check(not DailyShot.share_text(20444, thrown, "").ends_with("\n"), "without a page it has no link")


func _test_daily_rules() -> void:
	var rules := ShootoutRules.new(DailyShot.params_for(PARAMS, 20444))
	var ends := record(rules.finished)
	rules.start(false, true)
	for index in DailyShot.SHOTS:
		check_eq(rules.spot_index, index, "Throw %d from its own spot, after a miss too" % (index + 1))
		check_eq(rules.is_last_ball(), index == DailyShot.SHOTS - 1, "The last ball is known")
		rules.record_attempt(0.5, 0.0)
		rules.tick(30.0, true)
		check(rules.running, "No clock runs")
		rules.record_result(ShootoutRules.Grade.SWISH if index % 3 != 0 else ShootoutRules.Grade.MISS)
	check(ends.size() == 1 and not rules.running and rules.makes == 6 and rules.shots.count(true) == 6, "Ten throws end the set")
	check(rules.throws.is_empty(), "Nothing is kept for the server")


func _test_throw_limits() -> void:
	var gap := ShootoutRules.min_throw_gap(PARAMS)
	var quickest := INF
	for spot_index in PARAMS.spots.size():
		var spot := PARAMS.spot_point(spot_index)
		for step in 47:
			for side in range(-6, 7):
				var ball := _fly(spot, ShotSolver.aim(spot, PARAMS.min_power + step * 0.02, side * 0.1, PARAMS))
				if ball.is_resolved():
					quickest = minf(quickest, ball.flight_time)
	check(quickest + PARAMS.next_ball_delay >= gap, "No throw is decided sooner than the gap allows (quickest %.3f s + %.2f s ≥ %.3f s)" % [quickest, PARAMS.next_ball_delay, gap])
	check(quickest + PARAMS.next_ball_delay - gap < 0.1, "and the gap is close to the quickest throw (%.3f s)" % quickest)
	var most := ShootoutRules.max_attempts(PARAMS, PARAMS.duration)
	check_eq(most, floori(PARAMS.duration / gap) + 1, "A %d-second round holds %d throws (one every %.3f s from the first)" % [int(PARAMS.duration), most, gap])
	check(most < ShootoutRules.MAX_ATTEMPTS, "fewer than the old cap of %d" % ShootoutRules.MAX_ATTEMPTS)
	check_eq(ShootoutRules.max_attempts(PARAMS, 1000.0), most, "A longer measured round (a pause) holds no more: the clock stops")


## No ball ever passes through the backboard, hangs in the air or leaves the net sideways, from any spot, at a still or a
## moving hoop; and a throw in the sweet spot goes in while a full pull never does.
func _test_board_and_net() -> void:
	var through := 0
	var longest := 0.0
	var makes := 0
	var popped := 0
	var untrue := 0
	var green := 0
	for spot in PARAMS.spots.size():
		var from := PARAMS.spot_point(spot)
		for step in 47:
			for turn in range(-12, 13):
				var aim := Vector2(PARAMS.min_power + step * 0.02, turn * 0.03)
				for clock: float in [0.0, 23.0, 47.0]:
					var ball := BallSim.new(PARAMS)
					ball.hold(from)
					ball.launch(ShotSolver.aim(from, aim.x, aim.y, PARAMS, clock), clock)
					while not ball.is_resolved():
						var before := ball.position
						ball.step()
						var across := absf(ball.position.x - PARAMS.hoop_x(ball.clock))
						if (before.y > PARAMS.board_y) != (ball.position.y > PARAMS.board_y) and across < PARAMS.board_half_width \
								and ball.position.z > PARAMS.board_z_min and ball.position.z < PARAMS.board_z_max:
							through += 1
					longest = maxf(longest, ball.flight_time)
					var scored := ball.phase == BallSim.Phase.SCORED
					if not scored:
						continue
					makes += 1
					while ball.position.z > PARAMS.rim_z - 14.0 and ball.position.z < PARAMS.rim_z + PARAMS.ball_radius:
						ball.step()
					var off := Vector2(ball.position.x - PARAMS.hoop_x(ball.clock), ball.position.y).length()
					if off > PARAMS.rim_radius + PARAMS.ball_radius or ball.position.z > PARAMS.rim_z:
						popped += 1
		# Fine steps: a corner throw can come out only in a sliver of power (0.4888 to 0.4895) near the straight line.
		for step in 1300:
			for turn in range(-4, 5):
				var aim := Vector2(PARAMS.min_power + step * 0.0007, turn * 0.005)
				if ShotSolver.is_in_sweet_spot(from, aim.x, aim.y, PARAMS):
					green += 1
					if ShootoutThrows.fly(PARAMS, from, aim, 0.0).phase != BallSim.Phase.SCORED:
						untrue += 1
		check_eq(_fly(from, ShotSolver.aim(from, 1.0, 0.0, PARAMS)).phase, BallSim.Phase.MISSED, "A full pull from spot %d is too long" % spot)
	check_eq(through, 0, "No ball passes through the backboard")
	check(longest < PARAMS.max_flight_seconds * 0.75, "No ball hangs on the hoop (longest flight %.2f s)" % longest)
	check(makes > 500 and popped == 0, "Every ball that scores drops through the net (%d of %d do not)" % [popped, makes])
	check(green > 500, "The guide shows green for %d of the throws tried" % green)
	check_eq(untrue, 0, "and every one of them goes in")


## The hoop stands still, then slides in stages; a throw at it must lead it, and the server replays it in its place.
func _test_moving_hoop() -> void:
	var g := ShootoutRules.Grade
	var first := PARAMS.hoop_stages[0].x
	check(PARAMS.hoop_stages.size() == 2 and first > PARAMS.max_flight_seconds, "Two stages, after a calm start")
	check(VERSUS_PARAMS.hoop_stages.is_empty() and not VERSUS_PARAMS.board_solid and VERSUS_PARAMS.net_drag == 0.0, "The versus match keeps its still hoop, board and net")
	var jump := 0.0
	var reach := PackedFloat32Array([0.0, 0.0, 0.0])
	for step in int(PARAMS.duration * 60.0) + 120:
		var clock := step / 60.0
		var x := PARAMS.hoop_x(clock)
		jump = maxf(jump, absf(PARAMS.hoop_x(clock + 1.0 / 60.0) - x))
		var stage := PARAMS.hoop_stage(clock)
		reach[stage] = maxf(reach[stage], absf(x))
	check(reach[0] == 0.0 and absf(reach[1] - PARAMS.hoop_stages[0].y) < 0.5 and absf(reach[2] - PARAMS.hoop_stages[1].y) < 0.5, "It slides as far as its stage says (%s)" % [reach])
	check(jump < 1.0, "and never jumps (at most %.2f a step)" % jump)
	check_eq(PARAMS.hoop_x(-1.0), 0.0, "Before the round it stands still")
	# At the middle of its way the hoop is fastest: a throw straight at it lands behind it.
	var from := PARAMS.spot_point(0)
	var clock := PARAMS.hoop_stages[1].x + PARAMS.hoop_stages[1].z * 1.9
	var now := PARAMS.hoop_x(clock)
	var landing := ShotSolver.landing_hoop_x(PARAMS, clock)
	var straight := Vector2(ShotSolver.power_for_rim(from, PARAMS, now), 0.0)
	check(landing - now > PARAMS.rim_radius, "The hoop slides more than its radius while the ball flies (%.1f)" % (landing - now))
	check_eq(ShootoutThrows.fly(PARAMS, from, straight, clock).phase, BallSim.Phase.MISSED, "A throw straight at it misses")
	var error := ShotSolver.aim_error(from, ShotSolver.target_of(from, straight.x, 0.0, PARAMS, clock), landing)
	check_eq(ShootoutRules.coach_word(error, PARAMS), ShootoutRules.COACH_LEFT, "and is told it was to the left")
	check(ShootoutRules.is_make(ShootoutRules.grade(ShootoutThrows.fly(PARAMS, from, ShootoutThrows.aim_for(PARAMS, 0, g.SWISH, clock), clock), PARAMS)), "A throw that leads it goes in")
	# Waiting for it to turn works as well: half a flight before the turn it comes back to where it was.
	var turn := PARAMS.hoop_stages[1].x + PARAMS.hoop_stages[1].z * 1.25 - ShotSolver.seconds_to_rim(PARAMS) / 2.0
	var at_turn := Vector2(ShotSolver.power_for_rim(from, PARAMS, PARAMS.hoop_x(turn)), 0.0)
	check_eq(ShootoutThrows.fly(PARAMS, from, at_turn, turn).phase, BallSim.Phase.SCORED, "and so does one straight at it just before it turns")
	# The bonus point of a make at the moving hoop.
	var rules := ShootoutRules.new(PARAMS)
	rules.start()
	rules.record_attempt()
	check_eq(int(rules.record_result(g.BANK).gained), 2, "A make at the still hoop: 2")
	rules.record_attempt()
	rules.record_result(g.MISS)
	rules.time_left = PARAMS.duration - first - 1.0
	rules.record_attempt()
	rules.time_left -= 1.0
	check_eq(rules.record_result(g.BANK), {"gained": 2 + PARAMS.moving_bonus, "extra": PARAMS.moving_bonus, "bonus": 0, "streak": 1, "buzzer": false},
			"At the moving hoop: %d more" % PARAMS.moving_bonus)
	rules.start(true)
	check_eq(rules.clock(), 0.0, "Luyện tập keeps its hoop still")
	# A whole round into the last stage replays to its own summary.
	var grades: Array = []
	for index in 36:
		grades.append([g.PERFECT, g.SWISH, g.MISS, g.RIM_IN][index % 4])
	var client := ShootoutThrows.summary_of(PARAMS, grades)
	var throws: PackedFloat32Array = client.throws
	var expected := client.duplicate()
	expected.erase("throws")
	expected["mismatches"] = 0
	check(throws[throws.size() - 4] > PARAMS.hoop_stages[1].x + 5.0, "A round of 36 throws ends at the faster hoop (%.1f s)" % throws[throws.size() - 4])
	check_eq(ShootoutRules.replay(throws, PARAMS), expected, "and the server's replay gives its summary (%d points)" % int(client.points))


## Spam earns little: full pulls never score, and quick swipes of any length up the screen make far fewer points than a
## steady player does.
func _test_spam() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var blind := Vector3.ZERO
	for round_index in 12:
		blind += _swipe_round(func(_perfect: Vector2) -> Vector2:
			return Vector2(0.0, -rng.randf_range(40.0, 220.0)).rotated(rng.randfn(0.0, 0.2))) / 12.0
	check(blind.y / blind.z < 0.25, "Blind swipes go in %.1f of %.1f times" % [blind.y, blind.z])
	check(blind.x < 40.0, "and earn %.0f points a round" % blind.x)
	var same := Vector3.ZERO
	var aimed := Vector3.ZERO
	for tenth in range(4, 10):
		var length := PARAMS.max_drag * tenth * 0.1
		var up := _swipe_round(func(_perfect: Vector2) -> Vector2: return Vector2(0.0, -length))
		var turned := _swipe_round(func(perfect: Vector2) -> Vector2: return perfect.normalized() * length)
		same = up if up.x > same.x else same
		aimed = turned if turned.x > aimed.x else aimed
	check(same.x < aimed.x * 0.5, "The best swipe repeated straight up earns %.0f points, turned to the hoop %.0f" % [same.x, aimed.x])
	check(same.y < 20.0, "and its %.0f makes do not win the headband" % same.y)


## A whole Arcade round thrown as fast as the game allows, each swipe `swipe_of`(the swipe at the hoop's centre):
## (points, makes, throws).
func _swipe_round(swipe_of: Callable) -> Vector3:
	var rules := ShootoutRules.new(PARAMS)
	rules.start()
	var camera := ShotCamera.new(PARAMS)
	var clock := 0.0
	while clock < PARAMS.duration:
		var from := PARAMS.spot_point(rules.spot_index)
		var hoop_x := PARAMS.hoop_x(clock)
		camera.look_from(from)
		var aim := camera.swipe_to_aim(from, swipe_of.call(camera.swipe_for_rim(from, hoop_x)), hoop_x)
		var ball := ShootoutThrows.fly(PARAMS, from, aim, clock)
		rules.time_left = PARAMS.duration - clock
		rules.record_attempt(aim.x, aim.y)
		var grade := ShootoutRules.grade(ball, PARAMS)
		rules.record_result(grade)
		clock += ball.flight_time + PARAMS.next_ball_delay + 0.05 + (PARAMS.camera_move_seconds if ShootoutRules.is_make(grade) else 0.0)
	return Vector3(rules.points, rules.makes, rules.attempts)


## SEC-H2 (audit 2026-12-12): an honest Arcade round, its throws recorded by ShootoutRules, replays on the server to its
## own summary, the same every time; each throw ends the same whatever the length of the frames the screen advances it
## by; numbers the client changed are recounted (the log says so) and the replay is what ShootoutScoreGame saves.
func _test_replay() -> void:
	var g := ShootoutRules.Grade
	var grades: Array = [g.PERFECT, g.PERFECT, g.MISS, g.SWISH, g.RIM_IN, g.MISS, g.MISS, g.PERFECT, g.SWISH, g.RIM_IN]
	var client := ShootoutThrows.summary_of(PARAMS, grades)
	var throws: PackedFloat32Array = client.throws
	check_eq(throws.size(), grades.size() * ShootoutRules.THROW_SIZE, "The round keeps %d numbers per throw" % ShootoutRules.THROW_SIZE)
	check(throws[0] == 0.0 and throws[1] == 0.0 and throws[5] == 1.0 and throws[9] == 2.0 and throws[13] == 2.0,
			"The first at 0:00 from the first spot, the next spot after a make, the same after a miss")
	var expected := client.duplicate()
	expected.erase("throws")
	expected["mismatches"] = 0
	var replayed := ShootoutRules.replay(throws, PARAMS)
	check_eq(replayed, expected, "The server's replay of an honest round gives its own summary (%d points)" % int(client.points))
	check_eq(ShootoutRules.replay(throws, PARAMS), replayed, "and the same again: the replay is deterministic")
	check_eq(ShootoutRules.replay(PackedFloat32Array(JSON.parse_string(JSON.stringify(throws))), PARAMS), replayed,
			"also after the record went through JSON, as it does on the wire")
	for index in grades.size():
		var from := PARAMS.spot_point(int(throws[index * 4 + 1]))
		var aim := Vector2(throws[index * 4 + 2], throws[index * 4 + 3])
		var stepped := ShootoutThrows.fly(PARAMS, from, aim)
		check_eq(ShootoutRules.grade(stepped, PARAMS), grades[index], "Throw %d ends as planned" % index)
		for frame: float in [1.0 / 30.0, 1.0 / 144.0, 0.05, 0.4]:
			var ball := BallSim.new(PARAMS)
			ball.hold(from)
			ball.advance(0.007)
			ball.launch(ShotSolver.aim(from, aim.x, aim.y, PARAMS))
			while not ball.is_resolved():
				ball.advance(frame, true)
			check(ball.position == stepped.position and ball.velocity == stepped.velocity and ball.flight_time == stepped.flight_time
					and ShootoutRules.grade(ball, PARAMS) == grades[index], "and in frames of %.3f s it stops at the same step" % frame)
	var game := ShootoutScoreGame.new()
	var logged: Array[String] = []
	game.log_line = func(line: String) -> void: logged.append(line)
	var sent: Dictionary = JSON.parse_string(JSON.stringify(client))
	check(game.is_possible(sent, ""), "The server takes the summary as sent")
	check_eq(game.recount(sent, "", {"seconds": 60}), replayed, "and saves its replay")
	check(logged.is_empty(), "with nothing to log when the client counted the same")
	# The audit's PoC: 51/51 Hoàn hảo, 1503 points.
	var forged := sent.merged({"makes": 51, "attempts": 51, "points": 1503, "best_streak": 51, "bonus_points": 1275,
			"clean_makes": 51, "perfect_makes": 51, "accuracy": 1.0}, true)
	var counted := game.recount(forged, "", {"seconds": 60})
	check(int(counted.points) == int(client.points) and int(counted.makes) == int(client.makes), "The PoC's 1503 points with the round's throws are recounted to %d" % int(counted.points))
	check(logged.size() == 1 and logged[0].contains("7 numbers") and logged[0].contains("1503"), "and the difference is logged (%s)" % [logged])
	check_eq(game.score(counted), int(client.points), "The score saved is the replay's")
	check((game.rewards(counted) as Array).is_empty(), "and so are the items: no headband for %d makes" % int(counted.makes))
	var no_throws := forged.duplicate()
	no_throws.erase("throws")
	check(not game.is_possible(no_throws, ""), "The PoC without throws is refused")
	check(not game.is_possible(forged.merged({"throws": ["0", 0, 0.5, 0]}, true), ""), "and so are throws that are not numbers")
	check(not game.is_possible(forged.merged({"mode": "practice"}, true), ""), "and a Luyện tập round")
	check(game.recount(sent, "", {"seconds": 10}).is_empty(), "A round the server measured at 10 s cannot hold these throws")


## A record of `rows`, each [clock, spot, power, angle].
func _throws(rows: Array) -> PackedFloat32Array:
	var throws := PackedFloat32Array()
	for row: Array in rows:
		throws.append_array(PackedFloat32Array(row))
	return throws


## SEC-H2: what the replay refuses ({}), and the moves it lets through.
func _test_replay_refusals() -> void:
	var g := ShootoutRules.Grade
	var honest := ShootoutThrows.round_of(PARAMS, [g.PERFECT, g.MISS, g.SWISH, g.MISS])
	check(not ShootoutRules.replay(honest, PARAMS).is_empty(), "An honest record is taken")
	var perfect := ShootoutThrows.aim_for(PARAMS, 0, g.PERFECT)
	var rows: Array = []
	for index in 51:
		rows.append([index * 1.0, index % PARAMS.spots.size(), perfect.x, perfect.y])
	check(ShootoutRules.replay(_throws(rows), PARAMS).is_empty(), "51 Hoàn hảo inputs one second apart are refused: too close")
	var gap := ShootoutRules.min_throw_gap(PARAMS)
	rows.clear()
	for index in ShootoutRules.max_attempts(PARAMS, PARAMS.duration) + 1:
		rows.append([index * gap, 0, PARAMS.min_power, 0.0])
	check(ShootoutRules.replay(_throws(rows), PARAMS).is_empty(), "%d throws are more than a round holds" % rows.size())
	check(ShootoutRules.replay(_throws(rows.slice(0, 20)), PARAMS, 15.0).is_empty(), "and 20 more than 15 s of clock hold")
	check(ShootoutRules.replay(PackedFloat32Array(), PARAMS).is_empty(), "A round without throws never started its clock")
	check(ShootoutRules.replay(honest.slice(0, 7), PARAMS).is_empty(), "A record cut inside a throw is refused")
	var cases := {
		"a throw too soon after the one before": [8, honest[8] - 0.1],
		"a first throw after 0:00": [0, 0.5],
		"a first throw from another spot": [1, 1.0],
		"a skipped spot": [5, 2.0],
		"a spot that does not exist": [13, 6.0],
		"half a spot": [13, 1.5],
		"a throw after the round's end": [12, PARAMS.duration + 0.5],
		"too little power": [2, PARAMS.min_power - 0.01],
		"more than full power": [2, 1.01],
		"an angle no swipe makes": [3, PI],
		"a number that is not finite": [6, INF],
	}
	for label: String in cases:
		var broken := honest.duplicate()
		broken[int(cases[label][0])] = float(cases[label][1])
		check(ShootoutRules.replay(broken, PARAMS).is_empty(), "Refused: %s" % label)
	# A make thrown as a miss (the spot stays): a float's last bit may differ between the player's build and the server's.
	var stayed := _throws([[0.0, 0, perfect.x, perfect.y], [2.0, 0, PARAMS.min_power, 0.0], [4.0, 0, PARAMS.min_power, 0.0]])
	var once := ShootoutRules.replay(stayed, PARAMS)
	check(int(once.get("mismatches", -1)) == 1 and int(once.get("makes", -1)) == 1, "One move the replay disagrees with is let through and counted (%s)" % [once])
	rows.clear()
	for index in ShootoutRules.MAX_SPOT_MISMATCHES + 2:
		rows.append([index * 2.0, 0, perfect.x, perfect.y])
	check(ShootoutRules.replay(_throws(rows), PARAMS).is_empty(), "but staying on a spot after %d makes is refused" % (rows.size() - 1))
