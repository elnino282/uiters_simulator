extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/head_football_test.gd

const Mode = FootballMatch.VariantMode
const Setup = FootballMatch.Scenario
const Keys = FootballPlayer.Action
const Phase = FootballMatch.Phase
const SCREEN := preload("res://scenes/minigames/head_football/prototype.tscn")


func run_tests() -> void:
	for mode: FootballMatch.VariantMode in [Mode.CLASSIC, Mode.HYBRID, Mode.WOW]:
		_kicks(mode)
		for setup: FootballMatch.Scenario in [Setup.MATCH, Setup.ROLL, Setup.HEADER, Setup.SAVE]:
			_mirror(mode, setup)
	_jump_and_shot_timing()
	_headers()
	_frames_and_goals()
	_rolling_and_bounce()
	_super()
	_aim()
	_shot_cases()
	for mode: FootballMatch.VariantMode in [Mode.CLASSIC, Mode.HYBRID, Mode.WOW]:
		for seat in 2:
			_volleys(mode, seat)
	_classic_angles()
	_high_save()
	_bindings()
	await _screen_flow()


func _kicks(mode: FootballMatch.VariantMode) -> void:
	var sim := FootballMatch.new(mode)
	var touched := record(sim.contact)
	for tick in 25:
		# Keep offering the same stationary ball to the boot for this whole key hold.
		sim.ball = sim.players[0].boot()
		sim.velocity = Vector2.ZERO
		sim.step(Keys.KICK, 0)
	var kicks := touched.filter(func(e: Array) -> bool: return e[0] == &"kick")
	check_eq(kicks.size(), 1, "One press produces one kick even with a continuous overlap")
	var passive := FootballMatch.new(mode)
	passive.ball = passive.players[0].boot()
	passive.step(0, 0)
	check(absf(passive.velocity.x) < 1, "The standing boot does not auto-shoot")


func _mirror(mode: FootballMatch.VariantMode, setup: FootballMatch.Scenario) -> void:
	var a := FootballMatch.new(mode, setup)
	var b := FootballMatch.new(mode, setup, true)
	var largest := 0.0
	var same_score := true
	for i in 300:
		var jump := Keys.JUMP if i % 50 == 0 else 0
		var kick := Keys.KICK if i % 19 == 0 else 0
		a.step(Keys.RIGHT | jump | kick, Keys.LEFT)
		b.step(Keys.RIGHT, Keys.LEFT | jump | kick)
		largest = maxf(largest, maxf(absf(a.ball.x + b.ball.x - FootballMatch.WIDTH), absf(a.ball.y - b.ball.y)))
		same_score = same_score and a.score[0] == b.score[1] and a.score[1] == b.score[0]
	check(largest < 0.2 and same_score, "Mirrored play %d/%d agrees (max %.3f px)" % [mode, setup, largest])


func _jump_and_shot_timing() -> void:
	var hybrid := FootballMatch.new(Mode.HYBRID)
	var classic := FootballMatch.new(Mode.CLASSIC)
	for sim: FootballMatch in [classic, hybrid]:
		sim.players[0].feet.y -= 2
		sim.players[0].velocity.y = 160
		sim.step(Keys.JUMP, 0)
		sim.step(0, 0)
	check(hybrid.players[0].velocity.y < 0 and classic.players[0].velocity.y == 0,
			"Only Hybrid buffers a jump tapped just before landing")
	var low := FootballMatch.new(Mode.HYBRID)
	var high := FootballMatch.new(Mode.HYBRID)
	for sim: FootballMatch in [low, high]:
		sim.step(Keys.KICK, 0)
		sim.step(0, 0)
		sim.step(0, 0)
		sim.ball = sim.players[0].boot() + Vector2(8, -10 if sim == high else 3)
		sim.velocity = Vector2.ZERO
		sim.step(0, 0)
	check(high.velocity.y < low.velocity.y - 50 and low.velocity.x > 0,
			"Contact above the boot lifts the shot more than contact near the grass")


func _headers() -> void:
	var sim := FootballMatch.new(Mode.HYBRID)
	sim.ball = sim.players[0].head() + Vector2(13, -24)
	sim.velocity = Vector2(0, 130)
	sim.step(0, 0)
	check(sim.velocity.x > 20 and sim.velocity.y < 0, "Glancing header changes the outgoing angle")
	sim.players[0].feet.x = 298
	sim.players[1].feet.x = 342
	sim.ball = Vector2(320, 232)
	sim.velocity = Vector2(0, 160)
	sim.step(0, 0)
	check(absf(sim.ball.x - 320) < 0.01 and sim.velocity.y < 0, "Simultaneous headers have no seat priority")


func _frames_and_goals() -> void:
	var sim := FootballMatch.new()
	sim.ball = Vector2(FootballMatch.LINE, FootballMatch.BAR_Y - 15)
	sim.velocity = Vector2.DOWN * sim.params.max_ball_speed
	sim.step(0, 0)
	check(sim.velocity.y < 0 and sim.score[1] == 0, "Fast ball rebounds off bar")
	sim.ball = Vector2(12, FootballMatch.BAR_Y - 11)
	sim.velocity = Vector2.ZERO
	for i in 70:
		sim.step(0, 0)
	check(sim.ball.x > FootballMatch.LINE + FootballMatch.BALL, "Slow ball rolls off the bar into play")
	sim.ball = Vector2(FootballMatch.LINE - 4, FootballMatch.FLOOR - 20)
	sim.velocity = Vector2(-10, 0)
	sim.step(0, 0)
	check_eq(sim.score[1], 0, "Partial crossing is still live")
	sim.last_touch = 0
	sim.velocity.x = -500
	sim.step(0, 0)
	check(sim.score[1] == 1 and sim.own_goal, "A complete crossing counts an own goal")
	var clock := sim.ticks_left
	for i in 42:
		sim.step(0, 0)
	check(sim.phase == Phase.LIVE and sim.score[1] == 1 and sim.ticks_left == clock,
			"Celebration stops the match clock and one goal produces one reset")
	sim.ticks_left = 1
	sim.ball = Vector2(FootballMatch.WIDTH - FootballMatch.LINE + 7, FootballMatch.FLOOR - 25)
	sim.velocity = Vector2(400, 0)
	sim.step(0, 0)
	sim.step(0, 0)
	check(sim.phase == Phase.FINISHED and sim.score[0] == 1 and sim.ticks_left == 0,
			"A goal on the last live tick counts exactly once")
	for reverse in [false, true]:
		var lob := FootballMatch.new()
		lob.ball = Vector2(FootballMatch.WIDTH - 22 if reverse else 22, FootballMatch.BAR_Y - 40)
		lob.velocity = Vector2(240 if reverse else -240, 170)
		for i in 65:
			lob.step(0, 0)
		check_eq(lob.score, PackedInt32Array([0, 0]), "A ball crossing above the frame cannot score from behind")


func _rolling_and_bounce() -> void:
	var rolling := FootballMatch.new()
	rolling.ball = Vector2(320, FootballMatch.FLOOR - FootballMatch.BALL)
	rolling.velocity.x = 56
	for tick in 60:
		rolling.step(0, 0)
	check(absf(rolling.velocity.x - 8.0) < 0.5 and rolling.velocity.y == 0,
			"Grass drag is speed per second and settling does not bounce")
	var bouncing := FootballMatch.new()
	bouncing.ball = Vector2(320, FootballMatch.FLOOR - FootballMatch.BALL - 1)
	bouncing.velocity.y = 180
	bouncing.step(0, 0)
	var expected := -(180.0 + bouncing.params.ball_gravity * FootballMatch.DT) * bouncing.params.ground_rebound
	check(absf(bouncing.velocity.y - expected) < 0.01 and bouncing._impact == FootballMatch.Impact.GRASS,
			"Grass impact applies its own restitution")


func _super() -> void:
	var sim := FootballMatch.new(Mode.WOW, Setup.MATCH, false, true)
	sim.step(Keys.SUPER, 0)
	check(sim.players[0].charged and not sim.players[0].can_strike(), "Super is telegraphed before contact")
	for i in 28:
		sim.step(0, 0)
	sim.step(Keys.SUPER, 0)
	check(not sim.players[0].charged and sim.players[1].super_available, "A miss spends just that seat's use")
	var strike := FootballMatch.new(Mode.WOW, Setup.MATCH, false, true)
	strike.step(Keys.SUPER, 0)
	while strike.players[0].swing > 9:
		strike.step(0, 0)
	strike.ball = strike.players[0].boot() + Vector2(8, 0)
	strike.velocity = Vector2.ZERO
	strike.step(0, 0)
	check(strike.velocity.x > strike.params.kick_speed and strike.velocity.length() <= strike.params.max_ball_speed,
			"Super has a stronger bounded release after its wind-up")
	strike.ball = strike.players[1].head() + Vector2.LEFT * (FootballMatch.HEAD + FootballMatch.BALL)
	strike.step(0, 0)
	check(strike.velocity.x < 0, "A defender can head a Super back")
	var hybrid := FootballMatch.new(Mode.HYBRID)
	var wow := FootballMatch.new(Mode.WOW)
	var identical := true
	for i in 3600:
		var jump := Keys.JUMP if i % 37 == 0 else 0
		var kick := Keys.KICK if i % 23 == 0 else 0
		hybrid.step(Keys.RIGHT | kick, Keys.LEFT | jump)
		wow.step(Keys.RIGHT | kick, Keys.LEFT | jump)
		identical = identical and hybrid.ball == wow.ball and hybrid.velocity == wow.velocity and hybrid.score == wow.score
	check(identical, "B and C give identical simulation traces with Super disabled")


func _aim() -> void:
	for mode: FootballMatch.VariantMode in [Mode.CLASSIC, Mode.HYBRID, Mode.WOW]:
		var sim := FootballMatch.new(mode)
		var mirror := FootballMatch.new(mode)
		sim.ball = sim.players[0].boot() + Vector2(16, -7)
		mirror.ball = Vector2(FootballMatch.WIDTH - sim.ball.x, sim.ball.y)
		var events := record(sim.contact)
		var starting_ball := sim.ball
		var starting_ticks := sim.ticks_left
		var aim := sim.preview_kick(0, 0, 0)
		var reflected := mirror.preview_kick(1, 0, 0)
		check(aim != null and reflected != null, "Both seats get a preview")
		if aim == null or reflected == null:
			continue
		check(aim.points.size() <= 6 and aim.points.size() == reflected.points.size(), "Preview is bounded")
		check(sim.ball == starting_ball and sim.ticks_left == starting_ticks and sim.players[0].swing == 0
				and sim.score == PackedInt32Array([0, 0]) and events.is_empty(), "Preview never changes the live match or emits its signals")
		for i in aim.points.size():
			check(aim.points[i].is_equal_approx(Vector2(FootballMatch.WIDTH - reflected.points[i].x, reflected.points[i].y)),
					"Each sample reflects for the other seat")
		_take_shot(sim, 0)
		check(sim.players[0].hit and sim._kick_origin == aim.origin, "Preview contact matches actual shot")
		for tick in 3:
			sim.step(0, 0)
		if not aim.points.is_empty():
			check_eq(aim.points[0], sim.ball, "First sample matches live shot at three ticks")
		check(sim.preview_kick(0, 0, 0) == null, "No guide while following through on a kick")
	var turn := FootballMatch.new(Mode.CLASSIC)
	turn.ball = turn.players[0].feet + Vector2(30, -11)
	var retreat := turn.preview_kick(0, Keys.LEFT, 0)
	check(retreat != null and retreat.direction.x > 0, "Player can kick toward the ball while retreating")
	turn.ball.x = turn.players[0].feet.x - 25
	turn.step(Keys.RIGHT | Keys.KICK, 0)
	turn.step(Keys.RIGHT, 0)
	check(turn.players[0].facing == -1, "Boot locks to the side of the ball through the swing")
	var centered := FootballMatch.new()
	centered.ball.x = centered.players[1].feet.x + 4
	centered.step(0, Keys.RIGHT | Keys.KICK)
	check_eq(centered.players[1].facing, -1, "Centered ball uses the seat's attack side")
	turn.phase = Phase.GOAL
	check(turn.preview_kick(0, 0, 0) == null, "No guide during a goal stoppage")
	check(FootballMatch.new().preview_kick(0, 0, 0) == null, "No guide at range")


func _take_shot(sim: FootballMatch, seat: int) -> void:
	sim.step(Keys.KICK if seat == 0 else 0, Keys.KICK if seat == 1 else 0)
	for tick in 6:
		if sim.players[seat].hit:
			return
		sim.step(0, 0)


func _shot_cases() -> void:
	const Impact = FootballMatch.Impact
	for seat in 2:
		var side := 1 if seat == 0 else -1
		var low := FootballMatch.new(Mode.HYBRID)
		var high := FootballMatch.new(Mode.HYBRID)
		var down := FootballMatch.new(Mode.HYBRID)
		var block := FootballMatch.new(Mode.HYBRID)
		var bar := FootballMatch.new(Mode.CLASSIC)
		down.players[seat].feet.y = 272
		bar.players[seat].feet = Vector2(74 if seat == 0 else 566, 190)
		block.players[1 - seat].feet.x = block.players[seat].feet.x + side * 80
		low.ball = low.players[seat].boot() + Vector2(side * 18, 3)
		low.velocity.x = -side * 85
		high.ball = high.players[seat].boot() + Vector2(side * 18, -15)
		down.ball = down.players[seat].boot() + Vector2(side * 16, 16)
		block.ball = block.players[seat].boot() + Vector2(side * 16, 3)
		bar.ball = bar.players[seat].feet + Vector2(-side * 25, -9)
		var low_guide := low.preview_kick(seat, 0, 0)
		var high_guide := high.preview_kick(seat, 0, 0)
		var down_guide := down.preview_kick(seat, 0, 0)
		check(low_guide != null and high_guide != null and high_guide.direction.y < low_guide.direction.y - 0.12,
				"Height changes the shot angle in both directions")
		check(down_guide != null and down_guide.direction.y > 0 and down_guide.impact == Impact.GRASS,
				"Air shot can drive down to the grass")
		check(low_guide != null and low_guide.direction.y < -0.3 and low_guide.direction.x * side > 0,
				"A grass-level shot rises in the preview")
		_check_impact(down, seat, Impact.GRASS)
		_check_impact(block, seat, Impact.PLAYER)
		_check_impact(bar, seat, Impact.FRAME)
	var duel := FootballMatch.new()
	duel.players[0].feet.x = 282
	duel.players[1].feet.x = 358
	duel.ball = Vector2(320, FootballMatch.FLOOR - FootballMatch.BALL)
	check(duel.preview_kick(0, 0, 0) != null and duel.preview_kick(1, 0, 0) != null,
			"Both players can preview individual kicks on a contested ball")
	duel.step(Keys.KICK, Keys.KICK)
	check(duel.players[0].hit and duel.players[1].hit and is_zero_approx(duel.velocity.x),
			"Simultaneous opposite kicks cancel horizontally")


func _step_seat(sim: FootballMatch, seat: int, keys: int) -> void:
	sim.step(keys if seat == 0 else 0, keys if seat == 1 else 0)


## A falling or rising ball beside the body can be volleyed over a standing opponent.
func _volleys(mode: FootballMatch.VariantMode, seat: int) -> void:
	var side := 1 if seat == 0 else -1
	var label := "(mode %d, seat %d)" % [mode, seat]
	var lob := FootballMatch.new(mode)
	var kicker := lob.players[seat]
	var rival := lob.players[1 - seat]
	kicker.feet.x = 200.0 if seat == 0 else FootballMatch.WIDTH - 200.0
	rival.feet.x = kicker.feet.x + side * 100
	lob.ball = kicker.feet + Vector2(side * 32, -62)
	lob.velocity = Vector2(0, 250)
	var lowest_over_rival := 0.0
	var passed := false
	for tick in 60:
		_step_seat(lob, seat, Keys.KICK if tick == 0 else 0)
		if absf(lob.ball.x - rival.feet.x) < FootballMatch.HEAD + FootballMatch.BALL:
			lowest_over_rival = maxf(lowest_over_rival, lob.ball.y)
		if (lob.ball.x - rival.feet.x) * side > 30:
			passed = true
			break
	check(kicker.hit and passed and lob.last_touch == seat
			and lowest_over_rival < rival.head().y - FootballMatch.HEAD - FootballMatch.BALL,
			"A falling ball beside the head is volleyed over a rival 100 px away %s" % label)

	var bounce := FootballMatch.new(mode)
	var bouncer := bounce.players[seat]
	bounce.ball = bouncer.feet + Vector2(side * 30, -32)
	bounce.velocity = Vector2(0, -200)
	_step_seat(bounce, seat, Keys.KICK)
	for tick in 6:
		if bouncer.hit:
			break
		_step_seat(bounce, seat, 0)
	var rise := rad_to_deg(atan2(-bounce._kick_direction.y, absf(bounce._kick_direction.x)))
	check(bouncer.hit and bounce.velocity.y < 0 and bounce.velocity.x * side > 0 and rise > 30,
			"A ball rising off the grass is lofted at %.0f degrees %s" % [rise, label])

	var top := FootballMatch.new(mode)
	var header := top.players[seat]
	var touches := record(top.contact)
	top.ball = header.head() + Vector2(side * 4, -(FootballMatch.HEAD + FootballMatch.BALL) + 1)
	top.velocity = Vector2(0, 120)
	_step_seat(top, seat, Keys.KICK)
	check(not header.hit and top.velocity.y < 0 and touches.any(func(e: Array) -> bool: return e[0] == &"head"),
			"A ball landing on top of the head is a header, not a kick %s" % label)

	var drive := FootballMatch.new(mode)
	var driver := drive.players[seat]
	drive.ball = driver.feet + Vector2(side * 30, -FootballMatch.BALL)
	_step_seat(drive, seat, Keys.KICK)
	for tick in 6:
		if driver.hit:
			break
		_step_seat(drive, seat, 0)
	var launch := drive.velocity.length()
	var peak := drive.ball.y
	for tick in 30:
		_step_seat(drive, seat, 0)
		peak = minf(peak, drive.ball.y)
	var raised := rad_to_deg(atan2(-drive._kick_direction.y, absf(drive._kick_direction.x)))
	var shape_ok := FootballMatch.FLOOR - peak < 40 if mode == Mode.CLASSIC else raised > 25 and raised < 50
	check(driver.hit and launch > drive.params.kick_speed and drive._kick_direction.x * side > 0 and shape_ok,
			"A grass ball 30 px ahead is a fast rising shot (%.0f deg, peak %.0f px) %s"
			% [raised, FootballMatch.FLOOR - peak, label])

	var chip := FootballMatch.new(mode)
	var chipper := chip.players[seat]
	var defender := chip.players[1 - seat]
	chipper.feet.x = 150.0 if seat == 0 else FootballMatch.WIDTH - 150.0
	defender.feet.x = chipper.feet.x + side * 150
	chip.ball = chipper.feet + Vector2(side * 12, -FootballMatch.BALL)
	var over := 0.0
	var cleared := false
	for tick in 80:
		_step_seat(chip, seat, Keys.KICK if tick == 0 else 0)
		if absf(chip.ball.x - defender.feet.x) < FootballMatch.HEAD + FootballMatch.BALL:
			over = maxf(over, chip.ball.y)
		if (chip.ball.x - defender.feet.x) * side > 30:
			cleared = true
			break
	check(chipper.hit and cleared and chip.last_touch == seat
			and over < defender.head().y - FootballMatch.HEAD - FootballMatch.BALL,
			"A grass ball at the toe is chipped over a rival 150 px away %s" % label)

	if mode != Mode.CLASSIC:
		var rises := PackedFloat32Array()
		for ahead: float in [12.0, 40.0]:
			var sim := FootballMatch.new(mode)
			var p := sim.players[seat]
			sim.ball = p.feet + Vector2(side * ahead, -FootballMatch.BALL)
			var guide := sim.preview_kick(seat, 0, 0)
			rises.append(-guide.direction.y if guide != null else 0.0)
		check(rises[0] > rises[1] + 0.15, "A closer grass ball leaves steeper %s: %s" % [label, rises])

	var behind := FootballMatch.new(mode)
	var turner := behind.players[seat]
	behind.ball = turner.feet + Vector2(side * 200, -100)
	_step_seat(behind, seat, Keys.KICK)
	for tick in 8:
		behind.ball = turner.feet + Vector2(-side * 25, -20)
		behind.velocity = Vector2.ZERO
		_step_seat(behind, seat, 0)
	check(not turner.hit, "A ball behind the locked boot side is not struck %s" % label)


func _classic_angles() -> void:
	for seat in 2:
		var side := 1 if seat == 0 else -1
		var angles := PackedFloat32Array()
		for height: float in [8.0, 14.0, 20.0, 30.0, 45.0, 60.0]:
			var sim := FootballMatch.new(Mode.CLASSIC)
			var p := sim.players[seat]
			sim.ball = p.feet + Vector2(side * 30, -height)
			_step_seat(sim, seat, Keys.KICK)
			check(p.hit, "Classic strikes a ball %d px up for seat %d" % [height, seat])
			angles.append(rad_to_deg(atan2(-sim._kick_direction.y, absf(sim._kick_direction.x))))
		var toe := FootballMatch.new(Mode.CLASSIC)
		toe.ball = toe.players[seat].feet + Vector2(side * 14, -FootballMatch.BALL)
		_step_seat(toe, seat, Keys.KICK)
		angles.append(rad_to_deg(atan2(-toe._kick_direction.y, absf(toe._kick_direction.x))))
		var two := true
		for i in angles.size():
			var expected := rad_to_deg(atan(0.34)) if i < 3 else 55.0
			two = two and absf(angles[i] - expected) < 0.05
		check(two, "Classic uses one drive and one lob angle for seat %d: %s" % [seat, angles])


func _check_impact(sim: FootballMatch, seat: int, expected: FootballMatch.Impact) -> void:
	var guide := sim.preview_kick(seat, 0, 0)
	check(guide != null and guide.impact == expected, "Preview identifies surface %d for seat %d" % [expected, seat])
	if guide == null:
		return
	_take_shot(sim, seat)
	for tick in 18:
		if sim._impact != FootballMatch.Impact.NONE:
			break
		sim.step(0, 0)
	check(sim._impact == expected and guide.end == sim._impact_at,
			"Preview stops on the same substep impact as the live shot")


func _high_save() -> void:
	var standing := FootballMatch.new(Mode.HYBRID, Setup.SAVE)
	var jumping := FootballMatch.new(Mode.HYBRID, Setup.SAVE)
	var apex := FootballMatch.FLOOR
	var headed := false
	for tick in 44:
		standing.step(0, 0)
		jumping.step(Keys.JUMP if tick == 13 else 0, 0)
		apex = minf(apex, jumping.players[0].feet.y)
		headed = headed or jumping.last_touch == 0
	check(standing.score[1] == 1 and jumping.score[1] == 0 and headed, "The raised shot needs a timed jump to save")
	check(FootballMatch.FLOOR - apex >= 95 and FootballMatch.FLOOR - apex <= 101, "Jump peaks near 98 px")


func _bindings() -> void:
	var left := InputMap.action_get_events(&"hf_p1_kick")[0] as InputEventKey
	var right := InputMap.action_get_events(&"hf_p2_kick")[0] as InputEventKey
	check_eq(left.physical_keycode, KEY_S, "P1 kicks with S")
	check_eq(right.physical_keycode, KEY_DOWN, "P2 kicks with Down")


func _screen_flow() -> void:
	var screen := SCREEN.instantiate() as FootballScreen
	root.add_child(screen)
	await process_frame
	var setup := screen.get_node("%Setup") as Control
	check(setup.is_visible_in_tree() and Rect2(0, 0, 640, 360).encloses(setup.get_global_rect()), "Setup fits the base viewport")
	screen.mode.select(Mode.WOW)
	screen.mode.item_selected.emit(Mode.WOW)
	screen.drill.select(Setup.ROLL)
	screen.get_node("%Start").pressed.emit()
	check_eq(screen.page, FootballScreen.Page.LIVE, "Start enters selected trial")
	Input.action_press(&"hf_p1_right")
	var before := screen.sim.players[0].feet.x
	await ticks(3)
	Input.action_release(&"hf_p1_right")
	check(screen.sim.players[0].feet.x > before, "P1 action drives seat one through the live screen")
	var tap := InputEventAction.new()
	tap.action = &"hf_p2_jump"
	tap.pressed = true
	screen.get_viewport().push_input(tap)
	tap.pressed = false
	screen.get_viewport().push_input(tap)
	await ticks(2)
	check(screen.sim.players[1].feet.y < FootballMatch.FLOOR, "A quick tap between physics ticks survives key-up")
	screen.get_node("%Pause").pressed.emit()
	var clock := screen.sim.ticks_left
	await ticks(3)
	check(screen.page == FootballScreen.Page.PAUSED and not paused and screen.sim.ticks_left == clock, "Pause is local")
	screen.get_node("%Continue").pressed.emit()
	screen.sim.ticks_left = 1
	await ticks(3)
	check_eq(screen.page, FootballScreen.Page.RESULT, "End of match opens result")
	screen.get_node("%Replay").pressed.emit()
	check(screen.page == FootballScreen.Page.LIVE and screen.sim.score[0] == 0 and screen.sim.ticks_left == 3600, "Replay resets full match")
	screen.get_node("%Pause").pressed.emit()
	screen.get_node("%SetupButton").pressed.emit()
	check(screen.page == FootballScreen.Page.SETUP and screen.mode.selected == Mode.WOW, "Can return to the comparison picker")
	screen.free()
