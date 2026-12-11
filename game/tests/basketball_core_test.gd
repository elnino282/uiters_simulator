extends SceneTreeTest
## godot --headless --path game --script res://tests/basketball_core_test.gd
## G6a, PD-045: the headless basketball core. BallSim (a solver shot scores clean, a weak shot misses, the rim
## bounces a ball off, a bank shot off the backboard goes in, the floor ends a shot, the same shot always ends the
## same), ShotSolver (power and angle to a throw onto the rim from every spot, prediction matching the flight), the shot grades (Hoàn hảo,
## Bóng sạch, Đập bảng, lăn vành, chạm vành, trượt), ShootoutRules (2 and 3 points, grade and streak bonuses, the
## Arcade clock from the first throw, the spots) and Luyện tập (no clock, the player picks the spot). The friendly
## aim: a near-straight swipe snaps straight, a steady release drops the lift jitter, a miss gets a coaching word,
## and the landing ring shows in Luyện tập and the Arcade warm-up. The server's check of a summary (SEC-02): the throws
## the clock can hold (no throw of any power, angle or spot is decided sooner than min_throw_gap allows), the points
## the spots, grades and streaks add up to, and the streak's runs.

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
	_test_possible()
	_test_throw_limits()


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
			"bonus_points": 3, "clean_makes": 2, "perfect_makes": 1}, "The summary")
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


func _test_possible() -> void:
	var rules := ShootoutRules.new(PARAMS)
	rules.start()
	for grade: ShootoutRules.Grade in [ShootoutRules.Grade.PERFECT, ShootoutRules.Grade.PERFECT, ShootoutRules.Grade.MISS,
			ShootoutRules.Grade.SWISH, ShootoutRules.Grade.RIM_IN]:
		rules.record_attempt()
		rules.record_result(grade)
	var real := rules.summary()
	check(ShootoutRules.is_possible(real, PARAMS), "A real round's summary is possible")
	var most := _made(3, 3, 3)
	check_eq(int(most.points), ShootoutRules.base_points(3, PARAMS) + 3 * PARAMS.perfect_bonus + 3, "Three Hoàn hảo in a row from the first three spots")
	check(ShootoutRules.is_possible(most, PARAMS), "is the most three makes can score")
	for change: Array in [["points", int(most.points) + 1, "a point more than spots, grades and streak add up to"],
			["points", int(most.points) - 1, "a point less"], ["points", 5, "fewer than all twos"],
			["makes", 4, "more makes than attempts"], ["attempts", ShootoutRules.max_attempts(PARAMS, PARAMS.duration) + 1, "too many attempts"],
			["perfect_makes", 4, "more Hoàn hảo than makes"], ["best_streak", 0, "makes without a streak"],
			["accuracy", 0.5, "an accuracy that does not match"], ["mode", "practice", "Luyện tập"],
			["makes", 2.5, "a fraction"], ["points", "18", "text for a number"]]:
		var odd := most.duplicate()
		odd[change[0]] = change[1]
		check(not ShootoutRules.is_possible(odd, PARAMS), "Not possible: %s" % change[2])
	var missing := most.duplicate()
	missing.erase("points")
	check(not ShootoutRules.is_possible(missing, PARAMS), "Not possible: a missing number")
	# The streak's runs (SEC-02): 20 makes in runs of at most 5 need three misses between them, and their bonus lies
	# between one run of 5 and four.
	var runs := {"mode": "arcade", "makes": 20, "attempts": 23, "best_streak": 5, "bonus_points": 40, "clean_makes": 0,
			"perfect_makes": 0, "accuracy": 20.0 / 23.0}
	runs["points"] = ShootoutRules.base_points(20, PARAMS) + 40
	check(ShootoutRules.is_possible(runs, PARAMS), "20 makes in four runs of 5 with three misses between them")
	for change: Array in [["attempts", 22, "four runs with two misses"], ["bonus_points", 41, "more bonus than runs of 5 give"],
			["bonus_points", 9, "less bonus than one run of 5 gives"]]:
		var odd := runs.duplicate()
		odd[change[0]] = change[1]
		odd.accuracy = 20.0 / int(odd.attempts)
		odd.points = ShootoutRules.base_points(20, PARAMS) + int(odd.bonus_points)
		check(not ShootoutRules.is_possible(odd, PARAMS), "Not possible: %s" % change[2])


## An Arcade summary of `makes` Hoàn hảo in one run from the first spot, then misses, `attempts` throws in all.
func _made(makes: int, attempts: int, perfect: int) -> Dictionary:
	var bonus := makes * (makes - 1) / 2
	return {"mode": "arcade", "makes": makes, "attempts": attempts, "best_streak": makes, "bonus_points": bonus,
			"clean_makes": perfect, "perfect_makes": perfect, "accuracy": float(makes) / attempts if attempts > 0 else 0.0,
			"points": ShootoutRules.base_points(makes, PARAMS) + perfect * PARAMS.perfect_bonus + bonus}


## SEC-02 (audit 2026-12-11): no throw is decided sooner than the gap allows, whatever its spot, power and angle; a
## round holds at most one throw at the start of the clock and one per gap; 60/60 with about 2,000 points and 20 makes
## in less time than they take are refused; the most a full clock holds is taken.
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
	check(ShootoutRules.is_possible(_made(most, most, most), PARAMS), "%d Hoàn hảo of %d throws is the most a round holds" % [most, most])
	check(not ShootoutRules.is_possible(_made(most + 1, most + 1, most + 1), PARAMS), "one more throw is refused")
	var audit := _made(60, 60, 60)
	check(int(audit.points) > 1900 and not ShootoutRules.is_possible(audit, PARAMS), "60/60 with %d points is refused (audit SEC-02)" % int(audit.points))
	var twenty := _made(20, 20, 0)
	var needs := 19 * gap
	check(ShootoutRules.is_possible(twenty, PARAMS, needs), "20 makes fit %.1f s of clock" % needs)
	check(not ShootoutRules.is_possible(twenty, PARAMS, needs - 0.5), "but not half a second less")
	check(not ShootoutRules.is_possible(twenty, PARAMS, 15.0), "20 makes in 15 s are refused")
	var game := ShootoutScoreGame.new()
	check(game.fits_play(twenty, "", {"seconds": 58}), "The server takes 20 makes in a round it measured at 58 s")
	check(not game.fits_play(twenty, "", {"seconds": 20}), "but not in one it measured at 20 s")
