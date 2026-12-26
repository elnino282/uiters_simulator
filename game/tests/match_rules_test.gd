extends SceneTreeTest
## godot --headless --path game --script res://tests/match_rules_test.gd
## G8, side view G8R (PD-059): the rules of the versus match without nodes. Two or three points by the distance
## along x to the rim, a dunk two; the other team gets the ball after a basket; a 60-second clock that runs only
## while the ball is live; at zero the team ahead wins and a tie plays up to 3 15-second overtimes (draw if still tied); a team
## that leaves loses. Also the small data types: Intent bytes (with the jump, super and down bits), CourtFrame turns,
## ShotModel (G8T-2, PD-062): the timing meter, its green window narrower with a defender and with distance.

const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")


func run_tests() -> void:
	_test_points()
	_test_baskets()
	_test_clock()
	_test_overtime()
	_test_intent()
	_test_court_frame()
	_test_shot_model()


func _test_points() -> void:
	check_eq(PARAMS.rim_x(1), 582.0, "Team 0's rim is at the right edge (x 582)")
	check_eq(PARAMS.rim_x(-1), 58.0, "Team 1's at the left (x 58)")
	check(PARAMS.min_x() == 20.0 and PARAMS.max_x() == 620.0, "The floor runs from x 20 to 620")
	check_eq(MatchRules.attack_side(0), 1, "Team 0 attacks +x")
	check_eq(MatchRules.attack_side(1), -1, "Team 1 attacks −x")
	for side: int in [1, -1]:
		var hoop := Vector2(PARAMS.rim_x(side), 0)
		var inside := hoop - Vector2(side * (PARAMS.three_point_distance - 1.0), 0)
		check_eq(MatchRules.points_for(inside, hoop, false, PARAMS), 2, "Side %d: closer than the line is 2" % side)
		check_eq(MatchRules.points_for(hoop - Vector2(side * PARAMS.three_point_distance, 0), hoop, false, PARAMS), 3, "Side %d: on the line and beyond is 3" % side)
		check_eq(MatchRules.points_for(inside + Vector2(0, 500), hoop, false, PARAMS), 2, "Side %d: only x counts" % side)
		check_eq(MatchRules.points_for(hoop - Vector2(side * 300.0, 0), hoop, true, PARAMS), 2, "Side %d: a dunk is always 2" % side)


func _test_baskets() -> void:
	var rules := MatchRules.new(PARAMS)
	check(rules.phase == MatchRules.Phase.INBOUND and rules.winner == -1 and rules.overtime == 0, "A match starts with an inbound")
	rules.resume_play()
	check(rules.is_live() and rules.phase == MatchRules.Phase.LIVE, "then the ball is live")
	rules.award(0, 2)
	check(rules.score[0] == 2 and rules.possession == 1 and rules.phase == MatchRules.Phase.INBOUND, "After a basket the other team gets the ball")
	rules.resume_play()
	rules.award(1, 3)
	check(rules.score[1] == 3 and rules.possession == 0 and not rules.is_over(), "and the other way round; no score ends a match")
	for basket in 10:
		rules.resume_play()
		rules.award(0, 3)
	check(rules.score[0] == 32 and not rules.is_over(), "There is no target score (no more first to 11)")
	var left := MatchRules.new(PARAMS)
	left.forfeit(0)
	check(left.is_over() and left.winner == 1, "A team that leaves loses")
	left.award(0, 3)
	check_eq(left.score[0], 0, "Nothing counts after the end")
	rules.overtime = 2
	rules.ticks_left = 345
	var buffer := StreamPeerBuffer.new()
	rules.write(buffer)
	var copy := MatchRules.new(PARAMS)
	buffer.seek(0)
	copy.read(buffer)
	check(copy.score == rules.score and copy.phase == rules.phase and copy.winner == rules.winner and copy.possession == rules.possession
			and copy.ticks_left == 345 and copy.overtime == 2, "Rules survive a snapshot (with the clock and the overtime)")


func _test_clock() -> void:
	var rules := MatchRules.new(PARAMS)
	check_eq(PARAMS.match_seconds, 60, "A match is 60 seconds")
	check_eq(rules.ticks_left, 60 * 60, "counted in ticks")
	rules.tick_clock()
	check_eq(rules.ticks_left, 3600, "The clock waits while the ball is not live")
	rules.resume_play()
	rules.tick_clock()
	check_eq(rules.ticks_left, 3599, "and runs while it is")
	rules.award(1, 2)
	rules.tick_clock()
	check_eq(rules.ticks_left, 3599, "It stops for the inbound after a basket")
	rules.resume_play()
	for tick in 4000:
		rules.tick_clock()
	check(rules.ticks_left == 0 and rules.period_over() and not rules.is_over(), "At zero it stops; the match decides when the period ends")
	check(not rules.end_period(0), "Ending the period with a team ahead")
	check(rules.is_over() and rules.winner == 1, "that team wins")
	check(not rules.period_over(), "and nothing is left to end")


func _test_overtime() -> void:
	var rules := MatchRules.new(PARAMS)
	rules.resume_play()
	rules.award(0, 2)
	rules.resume_play()
	rules.award(1, 2)
	rules.resume_play()
	rules.ticks_left = 0
	check(rules.end_period(1), "A tie at zero starts an overtime")
	check(rules.overtime == 1 and rules.ticks_left == PARAMS.overtime_seconds * 60 and PARAMS.overtime_seconds == 15, "of 15 seconds")
	check(rules.phase == MatchRules.Phase.INBOUND and rules.possession == 1 and not rules.is_over(), "from an inbound by the side drawn")
	rules.resume_play()
	check(rules.phase == MatchRules.Phase.OVERTIME and rules.is_live(), "The ball is live in the overtime")
	rules.award(0, 3)
	rules.resume_play()
	check_eq(rules.phase, MatchRules.Phase.OVERTIME, "and stays an overtime after a basket")
	rules.award(1, 3)
	rules.resume_play()
	for tick in PARAMS.overtime_seconds * 60:
		rules.tick_clock()
	check(rules.period_over() and rules.end_period(0), "Still tied: another overtime")
	check(rules.overtime == 2 and rules.ticks_left == 900 and rules.possession == 0, "again 15 seconds")
	rules.resume_play()
	rules.award(1, 2)
	rules.resume_play()
	for tick in 900:
		rules.tick_clock()
	check(not rules.end_period(1) and rules.is_over() and rules.winner == 1, "A lead at the end of an overtime wins")

	var draw := MatchRules.new(PARAMS)
	draw.resume_play()
	for i in MatchRules.MAX_OVERTIMES:
		draw.ticks_left = 0
		check(draw.end_period(i % 2) and draw.overtime == i + 1 and not draw.is_over(), "Tie starts overtime %d" % (i + 1))
		draw.resume_play()
	draw.ticks_left = 0
	check(not draw.end_period(0) and draw.is_over() and draw.winner == -1 and draw.overtime == MatchRules.MAX_OVERTIMES,
			"Still tied after MAX_OVERTIMES ends in a draw")


func _test_intent() -> void:
	var intent := Intent.make(Vector2(-1.0, 0.5), Intent.THROW | Intent.DASH)
	var back := Intent.decode(7, intent.encode())
	check(back.seq == 7 and back.buttons == intent.buttons and back.move.distance_to(intent.move) < 0.01, "An Intent survives 24 bits")
	check(back.has(Intent.THROW) and back.has(Intent.DASH) and not back.has(Intent.STEAL), "with its buttons")
	var all := Intent.THROW | Intent.STEAL | Intent.JUMP | Intent.DASH | Intent.SUPER | Intent.DOWN
	check_eq(Intent.decode(1, Intent.make(Vector2.LEFT, all).encode()).buttons, all, "The jump, super and down bits fit the byte too")
	check_eq([Intent.THROW, Intent.STEAL, Intent.JUMP, Intent.DASH, Intent.SUPER, Intent.DOWN], [1, 2, 4, 8, 16, 32], "Each button has its own bit")
	check(Intent.make(Vector2(3, 4)).move.is_equal_approx(Vector2(0.6, 0.8)), "A move is at most 1 long")
	check_eq(Intent.decode(0, Intent.make(Vector2.ZERO).encode()).move, Vector2.ZERO, "Standing still stays still")


func _test_court_frame() -> void:
	for side: int in [1, -1]:
		var rim := CourtFrame.to_local(Vector3(side * PARAMS.rim_offset_x, 0, 60), side, PARAMS.rim_offset_x)
		check(rim.is_equal_approx(Vector3(0, 0, 60)), "The rim of side %d is the frame's origin" % side)
		var middle := CourtFrame.to_local(Vector3(0, 0, 0), side, PARAMS.rim_offset_x)
		check(is_equal_approx(middle.y, PARAMS.rim_offset_x), "The middle of the court is in front of it")
		var point := Vector3(123, -45, 6)
		check(CourtFrame.to_world(CourtFrame.to_local(point, side, PARAMS.rim_offset_x), side, PARAMS.rim_offset_x).is_equal_approx(point), "Points turn back exactly")
		var speed := Vector3(-70, 20, 5)
		check(CourtFrame.velocity_to_world(CourtFrame.velocity_to_local(speed, side), side).is_equal_approx(speed), "and velocities")
		var step := CourtFrame.to_local(point + speed, side, PARAMS.rim_offset_x) - CourtFrame.to_local(point, side, PARAMS.rim_offset_x)
		check(step.is_equal_approx(CourtFrame.velocity_to_local(speed, side)), "A velocity turns like a step")


func _test_shot_model() -> void:
	var near := PARAMS.easy_range
	check(is_equal_approx(ShotModel.quality(PARAMS.sweet_tick, 999.0, near, PARAMS), 1.0), "The sweet tick is a full-quality shot")
	check(is_equal_approx(ShotModel.quality(PARAMS.sweet_tick + int(PARAMS.green_ticks), 999.0, near, PARAMS), 1.0), "and so is the edge of the green window near the rim")
	check(ShotModel.quality(PARAMS.sweet_tick + int(PARAMS.green_ticks) + 3, 999.0, near, PARAMS) < 1.0, "Outside it the quality falls")
	check(is_equal_approx(ShotModel.quality(PARAMS.sweet_tick + int(PARAMS.green_ticks) + PARAMS.falloff_ticks, 999.0, near, PARAMS), 0.0), "to nothing")
	check(ShotModel.green_window(0.0, near, PARAMS) < ShotModel.green_window(PARAMS.pressure_range, near, PARAMS), "A close defender narrows the window")
	check(is_equal_approx(ShotModel.green_window(999.0, PARAMS.hard_range, PARAMS), PARAMS.green_ticks * PARAMS.far_green_min), "Far out the window is %d %% as wide (G8T-2)" % roundi(PARAMS.far_green_min * 100.0))
	check(ShotModel.green_window(999.0, 200.0, PARAMS) < ShotModel.green_window(999.0, near, PARAMS), "and it narrows on the way there")
	check(ShotModel.quality(PARAMS.sweet_tick + 3, 999.0, 290.0, PARAMS) < ShotModel.quality(PARAMS.sweet_tick + 3, 999.0, near, PARAMS), "so the same release is worse from far")
	check(ShotModel.error_radius(1.0, 100.0, PARAMS) < ShotModel.error_radius(0.0, 100.0, PARAMS), "A better shot lands nearer the centre")
	check(ShotModel.error_radius(1.0, 300.0, PARAMS) > ShotModel.error_radius(1.0, 100.0, PARAMS), "A longer one farther from it")
	check(ShotModel.error_radius(1.0, 300.0, PARAMS) < PARAMS.ball.rim_radius - PARAMS.ball.ball_radius * 0.5, "A full-quality shot even from 300 px falls inside the rim (ball radius %d)" % roundi(PARAMS.ball.ball_radius))
