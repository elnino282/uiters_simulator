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
	_touch_phases()
	_overhead_off_the_wall()
	_frames_and_goals()
	_decisive_cases()
	_rolling_and_bounce()
	_ball_physics()
	_contested()
	_football_moves()
	_moments()
	_chaos()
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
	check(high.velocity.y < low.velocity.y - 35 and low.velocity.x > 0,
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


## However long the ball stays with a player it is one header; once it has got away, the next one is another.
func _touch_phases() -> void:
	for seat in 2:
		var sim := FootballMatch.new(Mode.WOW)
		var physical := record(sim.contact)
		var counted := record(sim.touched)
		var p := sim.players[seat]
		# The ball comes down on the head again and again, at most two ticks apart.
		for tick in 12:
			if tick % 3 == 0:
				sim.ball = p.head() + Vector2(3, -FootballMatch.HEAD - FootballMatch.BALL + 1)
				sim.velocity = Vector2(0, 120)
			sim.step(0, 0)
		check(physical.filter(func(e: Array) -> bool: return e[0] == &"head").size() >= 4,
				"The head meets the ball on many steps (seat %d, %s)" % [seat, physical])
		check_eq(counted, [[&"head", seat]], "A ball that stays on the head is one header (seat %d)" % seat)
		# Up and away, then down on it again.
		for tick in 20:
			sim.ball = Vector2(320, 60)
			sim.velocity = Vector2.ZERO
			sim.step(0, 0)
		sim.ball = p.head() + Vector2(3, -FootballMatch.HEAD - FootballMatch.BALL + 1)
		sim.velocity = Vector2(0, 120)
		sim.step(0, 0)
		check_eq(counted, [[&"head", seat], [&"head", seat]], "Gone and back is a second header (seat %d)" % seat)
		# Headed, then straight into the body: each once.
		for tick in 4:
			sim.ball = p.feet + Vector2(p.side * (FootballMatch.BODY + FootballMatch.BALL - 1), -30)
			sim.velocity = Vector2(-p.side * 300, 0)
			sim.step(0, 0)
		check_eq(counted.slice(2), [[&"body", seat]], "Against the body it is one more touch (seat %d)" % seat)
	# A kick and a new serve each start afresh.
	var sim := FootballMatch.new(Mode.WOW)
	sim._tell(3, FootballMatch.TOUCH_HEAD)
	check(not sim._tell(2, FootballMatch.TOUCH_HEAD), "Credited once")
	sim._serve()
	check(sim._tell(2, FootballMatch.TOUCH_HEAD), "A new serve starts afresh")
	for tick in 12:
		sim.ball = sim.players[0].boot()
		sim.velocity = Vector2.ZERO
		sim.step(Keys.KICK, 0)
		if sim.players[0].hit:
			break
	check(sim._tell(2, FootballMatch.TOUCH_HEAD), "So does a kick")


## An overhead kick that flies into the wall above the goal it attacks comes off it softly; nothing else does.
func _overhead_off_the_wall() -> void:
	var params := FootballMatch.PARAMS
	check(params.bicycle_wall_rebound < params.rebound, "The wall takes more out of an overhead kick")
	# [rules, the kicker, what it was, which wall (1: the right one), the ball's height, the share of the speed kept].
	var cases := []
	for seat in 2:
		var ahead := 1 if seat == 0 else -1
		cases.append([Mode.WOW, seat, &"bicycle", ahead, 120.0, params.bicycle_wall_rebound, "off the wall above their goal"])
		cases.append([Mode.HYBRID, seat, &"bicycle", ahead, 120.0, params.bicycle_wall_rebound, "in rules B"])
		cases.append([Mode.WOW, seat, &"bicycle", -ahead, 120.0, params.rebound, "off the wall above the own goal"])
		cases.append([Mode.WOW, -1, &"bicycle", ahead, 120.0, params.rebound, "that nobody kicked"])
		cases.append([Mode.CLASSIC, seat, &"bicycle", ahead, 120.0, params.rebound, "in Classic"])
		for style: StringName in [&"volley", &"super", &"head"]:
			cases.append([Mode.WOW, seat, style, ahead, 120.0, params.rebound, "that is a %s" % style])
	for case: Array in cases:
		var sim := FootballMatch.new(case[0], Setup.MATCH, false, true)
		sim.ball = Vector2(320 + case[3] * 300, case[4])
		sim.velocity = Vector2(case[3] * 400, 0)
		sim.last_touch = case[1]
		sim.touch_style = case[2]
		for tick in 6:
			sim.step(0, 0)
		var kept: float = -sim.velocity.x * case[3] / 400.0
		check(absf(kept - case[5]) < 0.02, "Off the wall, the ball of seat %d %s keeps %.2f (%.2f)" % [case[1], case[6], case[5], kept])
	for seat in 2:
		# In mid-pitch the overhead kick is as strong as ever.
		var sim := FootballMatch.new(Mode.WOW)
		var p := sim.players[seat]
		sim.ball = p.head() + Vector2(0, -30)
		p.move = &"bicycle"
		var speed := sim._kick_velocity(p).length()
		check(speed >= params.kick_speed * params.bicycle_power, "An overhead kick keeps its power (seat %d, %.0f)" % [seat, speed])
		# It can still go into the kicker's own goal.
		sim.ball = Vector2(40 if seat == 0 else 600, 250)
		sim.velocity = Vector2(-300 if seat == 0 else 300, 0)
		p.feet.x = 320
		sim.last_touch = seat
		sim.touch_style = &"bicycle"
		for tick in 10:
			if sim.phase == Phase.LIVE:
				sim.step(0, 0)
		check(sim.own_goal and sim.score[1 - seat] == 1, "A real own goal still counts (seat %d)" % seat)
		# The look-ahead knows the softer wall.
		var ahead := 1 if seat == 0 else -1
		var seen := []
		for style: StringName in [&"bicycle", &"volley"]:
			var shot := FootballMatch.new(Mode.WOW)
			shot.ball = Vector2(320 + ahead * 280, 80)
			shot.velocity = Vector2(ahead * 640, 0)
			shot.last_touch = seat
			shot.touch_style = style
			var told := shot.goal_ahead(240)
			var took := -1
			for tick in 240:
				shot._advance_ball(false)
				if shot.phase == Phase.GOAL:
					took = tick
					break
			check_eq(told, took, "goal_ahead matches the flight of a %s (seat %d)" % [style, seat])
			seen.append(took)
		check(seen[0] != seen[1], "and the two balls fly differently (seat %d, %s)" % [seat, seen])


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


func _still_air() -> FootballParams:
	var tuning := FootballMatch.PARAMS.duplicate() as FootballParams
	tuning.air_drag = 0.0
	return tuning


## What decides a match: off the bar and out, off the bar and in, a goal after both touched.
func _decisive_cases() -> void:
	var out := FootballMatch.new(Mode.WOW)
	var touched := record(out.contact)
	out.ball = Vector2(90, FootballMatch.BAR_Y - 2)
	out.velocity = Vector2(-420, 0)
	for tick in 40:
		out.step(0, 0)
	check([&"bar", -1] in touched and out.score == PackedInt32Array([0, 0]) and out.ball.x > FootballMatch.LINE,
			"Off the bar and out is no goal (%s)" % out.ball)
	var off_bar_in := 0
	for drop in range(10, 60, 2):
		for rise in range(80, 460, 20):
			var sim := FootballMatch.new(Mode.WOW)
			var seen := record(sim.contact)
			sim.ball = Vector2(70, FootballMatch.BAR_Y + drop)
			sim.velocity = Vector2(-380, -rise)
			for tick in 30:
				sim.step(0, 0)
				if sim.phase == Phase.GOAL:
					break
			if [&"bar", -1] in seen and sim.phase == Phase.GOAL:
				off_bar_in += 1
				if seen.count([&"goal", 1]) != 1 or sim.score != PackedInt32Array([0, 1]):
					check(false, "Off the bar and in counts once (drop %d, rise %d)" % [drop, rise])
	check(off_bar_in > 0, "A ball off the underside of the bar goes in and counts once (%d shots)" % off_bar_in)
	# Both players touch it in the same instant: a goal is the attacker's, nobody's own goal.
	var both := FootballMatch.new(Mode.WOW)
	both.players[0].feet.x = 298
	both.players[1].feet.x = 342
	both.ball = Vector2(320, 232)
	both.velocity = Vector2(0, 160)
	both.step(0, 0)
	check_eq(both.last_touch, -1, "A ball both players touch is nobody's")
	both.ball = Vector2(600, FootballMatch.FLOOR - 40)
	both.velocity = Vector2(400, 0)
	for tick in 10:
		both.step(0, 0)
	check(both.score == PackedInt32Array([1, 0]) and not both.own_goal and both.goal_style == &"",
			"and a goal from it is not an own goal, with no move to name")


func _rolling_and_bounce() -> void:
	var rolling := FootballMatch.new(Mode.CLASSIC, Setup.MATCH, false, false, _still_air())
	rolling.ball = Vector2(320, FootballMatch.FLOOR - FootballMatch.BALL)
	rolling.velocity.x = 42
	for tick in 60:
		rolling.step(0, 0)
	check(absf(rolling.velocity.x - (42.0 - rolling.params.rolling_drag)) < 0.5 and rolling.velocity.y == 0,
			"Grass drag is speed per second and settling does not bounce")
	var bouncing := FootballMatch.new(Mode.CLASSIC, Setup.MATCH, false, false, _still_air())
	bouncing.ball = Vector2(320, FootballMatch.FLOOR - FootballMatch.BALL - 1)
	bouncing.velocity = Vector2(100, 135)
	bouncing.step(0, 0)
	var expected := -(135.0 + bouncing.params.ball_gravity * FootballMatch.DT) * bouncing.params.ground_rebound
	check(absf(bouncing.velocity.y - expected) < 0.01 and bouncing._impact == FootballMatch.Impact.GRASS,
			"Grass impact applies its own restitution")
	check(absf(bouncing.velocity.x - 100.0 * bouncing.params.grass_grip) < 0.01,
			"A bounce on the grass keeps only the grass grip of the ball's run")


## The ball's own clock and the touches that keep it believable.
func _ball_physics() -> void:
	var weightless := FootballMatch.PARAMS.duplicate() as FootballParams
	weightless.ball_gravity = 0.0
	var flying := FootballMatch.new(Mode.HYBRID, Setup.MATCH, false, false, weightless)
	flying.ball = Vector2(320, 120)
	flying.velocity = Vector2(200, 0)
	for tick in 60:
		flying.step(0, 0)
	check(absf(flying.velocity.x - 200.0 * exp(-flying.params.air_drag)) < 1.0,
			"Air drag takes its share of the speed each second (%.1f)" % flying.velocity.x)

	var slow := FootballMatch.new(Mode.HYBRID)
	slow.ball = slow.players[0].feet + Vector2(30, -FootballMatch.BALL)
	var peak_ticks := 0
	slow.step(Keys.KICK, 0)
	while slow.velocity.y <= 0 or not slow.players[0].hit:
		slow.step(0, 0)
		peak_ticks += 1
		if peak_ticks > 200:
			break
	check(peak_ticks > 30, "A rising shot takes over half a second to reach its peak (%d ticks)" % peak_ticks)

	for hybrid: FootballMatch.VariantMode in [Mode.CLASSIC, Mode.HYBRID]:
		var squeeze := FootballMatch.new(hybrid)
		squeeze.players[0].velocity = Vector2(240, -400)
		squeeze.ball = squeeze.players[0].head() + Vector2(0, -(FootballMatch.HEAD + FootballMatch.BALL) + 2)
		squeeze.velocity = Vector2(0, 700)
		squeeze.step(0, 0)
		check(squeeze.velocity.length() <= squeeze.params.touch_max_speed + 0.01,
				"A header never sends the ball faster than the touch cap (mode %d)" % hybrid)

	for seat in 2:
		var crown := FootballMatch.new(Mode.HYBRID)
		var head := crown.players[seat]
		crown.ball = head.head() + Vector2(0, -(FootballMatch.HEAD + FootballMatch.BALL) + 0.5)
		crown.velocity = Vector2(0, 20)
		var rolled := false
		for tick in 240:
			crown.step(0, 0)
			if absf(crown.ball.x - head.feet.x) > FootballMatch.HEAD + FootballMatch.BALL:
				rolled = true
				break
		check(rolled and (crown.ball.x - head.feet.x) * head.side > 0,
				"A ball resting on a head rolls off toward the goal that player attacks (seat %d)" % seat)

	var kickoff := FootballMatch.new(Mode.HYBRID, Setup.MATCH, false, false, FootballMatch.PARAMS, true)
	var clock := kickoff.ticks_left
	var start := kickoff.players[0].feet
	for tick in kickoff.params.countdown_ticks - 1:
		kickoff.step(Keys.RIGHT | Keys.KICK, 0)
	check(kickoff.phase == Phase.KICKOFF and kickoff.ticks_left == clock and kickoff.players[0].feet == start,
			"The kick-off countdown holds the clock and the players")
	kickoff.step(Keys.RIGHT | Keys.KICK, 0)
	kickoff.step(Keys.RIGHT | Keys.KICK, 0)
	check(kickoff.phase == Phase.LIVE and kickoff.players[0].feet.x > start.x and kickoff.players[0].swing == 0,
			"Play starts after the countdown and a key held through it does not kick")
	check(FootballMatch.new().phase == Phase.LIVE, "The prototype starts without a countdown")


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
	check(duel.players[0].hit and duel.players[1].hit and not is_zero_approx(duel.velocity.x),
			"Simultaneous opposite kicks do not cancel out (see _kick_clash)")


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
		for ahead: float in [22.0, 46.0]:
			var sim := FootballMatch.new(mode)
			var p := sim.players[seat]
			sim.ball = p.feet + Vector2(side * ahead, -FootballMatch.BALL)
			var guide := sim.preview_kick(seat, 0, 0)
			rises.append(-guide.direction.y if guide != null else 0.0)
		check(rises[0] > rises[1] + 0.1, "A closer grass ball leaves steeper %s: %s" % [label, rises])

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
	for tick in 60:
		standing.step(0, 0)
		jumping.step(Keys.JUMP if tick == 18 else 0, 0)
		apex = minf(apex, jumping.players[0].feet.y)
		headed = headed or jumping.last_touch == 0
	check(standing.score[1] == 1 and jumping.score[1] == 0 and headed, "The raised shot needs a timed jump to save")
	check(FootballMatch.FLOOR - apex >= 95 and FootballMatch.FLOOR - apex <= 101, "Jump peaks near 98 px")


func _bindings() -> void:
	var left := InputMap.action_get_events(&"hf_p1_kick")[0] as InputEventKey
	var right := InputMap.action_get_events(&"hf_p2_kick")[0] as InputEventKey
	check_eq(left.physical_keycode, KEY_J, "P1 kicks with J")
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
	screen.opponent.select(2)
	screen.drill.select(Setup.MATCH)
	screen.get_node("%Start").pressed.emit()
	var rival := screen.sim.players[1].feet.x
	await ticks(60)
	check(screen.ai != null and screen.ai.params.level_id == &"normal" and not is_equal_approx(screen.sim.players[1].feet.x, rival),
			"P2: máy Vừa puts the computer on seat 2 of the playtest")
	check(screen.sim.params == FootballMatch.PARAMS, "The playtest plays the campus tuning")
	screen.show_setup()
	screen.old_wall.button_pressed = true
	screen.start()
	check(screen.sim.params.bicycle_wall_rebound == FootballMatch.PARAMS.rebound
			and FootballMatch.PARAMS.bicycle_wall_rebound < FootballMatch.PARAMS.rebound,
			"Móc bóng bật biên: như cũ tries the old wall and leaves the tuning alone")
	screen.free()


## Two players and one ball: nothing jams, and every trap lets the ball go.
func _contested() -> void:
	for mode: FootballMatch.VariantMode in [Mode.CLASSIC, Mode.HYBRID]:
		var squeeze := FootballMatch.new(mode)
		var kinds := record(squeeze.contact)
		squeeze.players[0].feet.x = 290
		squeeze.players[1].feet.x = 350
		squeeze.ball = Vector2(320, FootballMatch.FLOOR - FootballMatch.BALL)
		var top := squeeze.ball.y
		for tick in 10:
			squeeze.step(Keys.RIGHT, Keys.LEFT)
			top = minf(top, squeeze.ball.y)
		check(FootballMatch.FLOOR - top > 30 and kinds.any(func(e: Array) -> bool: return e[0] == &"scramble"),
				"A ball squeezed by two players running in squirts up (mode %d)" % mode)
		check(absf(squeeze.ball.x - 320.0) < 0.01, "The squeeze favours neither side (mode %d)" % mode)
		for seat in 2:
			var under := FootballMatch.new(mode)
			var p := under.players[seat]
			under.ball = p.feet + Vector2(0, -FootballMatch.BALL)
			for tick in 15:
				under.step(0, 0)
			check(absf(under.ball.x - p.feet.x) >= FootballMatch.BODY + FootballMatch.BALL - 0.5
					and (under.ball.x - p.feet.x) * p.side > 0, "A ball under the feet slips out forward (mode %d seat %d)" % [mode, seat])
			var landing := FootballMatch.new(mode)
			var jumper := landing.players[seat]
			jumper.feet.y = 230
			jumper.velocity.y = 200
			landing.ball = Vector2(jumper.feet.x + jumper.side * 2, FootballMatch.FLOOR - FootballMatch.BALL)
			var fastest := 0.0
			for tick in 30:
				landing.step(0, 0)
				fastest = maxf(fastest, landing.velocity.length())
			check(absf(landing.ball.x - jumper.feet.x) >= FootballMatch.BODY + FootballMatch.BALL - 0.5 and fastest < 100,
					"Landing on the ball pushes it aside, not away like a shot (mode %d seat %d)" % [mode, seat])
		var bridge := FootballMatch.new(mode)
		bridge.players[0].feet.x = 300
		bridge.players[1].feet.x = 340
		bridge.ball = Vector2(320, bridge.players[0].head().y - 19.6)
		for tick in bridge.params.stuck_ticks + 5:
			bridge.step(0, 0)
		check(absf(bridge.ball.x - 320.0) > FootballMatch.HEAD, "A ball lying across two heads rolls off (mode %d)" % mode)
		var wall := FootballMatch.new(mode)
		var drops := record(wall.contact)
		wall.players[0].feet = Vector2(38, 160)
		wall.players[0].velocity = Vector2.ZERO
		wall.ball = Vector2(FootballMatch.BALL, FootballMatch.BAR_Y - FootballMatch.BALL - 3.0)
		for tick in wall.params.stuck_ticks + 40:
			wall.players[0].feet.y = 160
			wall.players[0].velocity = Vector2(-240, 0)
			wall.step(Keys.LEFT, 0)
		check(wall.ball.x > 40 or drops.any(func(e: Array) -> bool: return e[0] == &"drop_ball"),
				"A ball pinned on the bar by a player is set free (mode %d)" % mode)
		var dribble := FootballMatch.new(mode)
		dribble.ball = dribble.players[0].feet + Vector2(22, -FootballMatch.BALL)
		var quickest := 0.0
		for tick in 60:
			dribble.step(Keys.RIGHT, 0)
			quickest = maxf(quickest, dribble.velocity.length())
		var lead := dribble.ball.x - dribble.players[0].feet.x
		check(lead > 0 and lead < 80 and quickest <= dribble.params.run_speed * 1.2,
				"Running into a grass ball dribbles it (lead %.0f, top %.0f, mode %d)" % [lead, quickest, mode])
		var stomp := FootballMatch.new(mode)
		stomp.players[0].feet = Vector2(300, 250)
		stomp.players[0].velocity.y = 250
		stomp.players[1].feet.x = 304
		var bounced := false
		var shove := 0.0
		for tick in 12:
			var before := [stomp.players[0].feet.x, stomp.players[1].feet.x]
			stomp.step(0, 0)
			bounced = bounced or stomp.players[0].velocity.y < 0
			shove = maxf(shove, maxf(absf(stomp.players[0].feet.x - before[0]), absf(stomp.players[1].feet.x - before[1])))
		check(bounced and shove <= FootballMatch.CLASH_PUSH + 0.01,
				"Landing on a head bounces off it and nobody is shoved more than a few px (mode %d)" % mode)
	var duel := FootballMatch.new(Mode.WOW, Setup.MATCH, false, true)
	duel.players[0].feet.x = 290
	duel.players[1].feet.x = 350
	duel.ball = Vector2(320, FootballMatch.FLOOR - FootballMatch.BALL)
	duel.step(Keys.SUPER, 0)
	while duel.players[0].swing > 9:
		duel.step(0, 0)
	duel.step(0, Keys.KICK)
	for tick in 4:
		if duel.players[0].hit:
			break
		duel.step(0, 0)
	check(duel.players[0].hit and duel.velocity.x > duel.params.kick_speed and duel.last_kick_style == &"super",
			"A Super beats a plain kick in the same instant")
	_super_credit()
	_kick_clash()
	_jammed_kicks()
	_after_a_clash()


## A Super that meets the ball in the very same instant as the other's plain kick is that player's touch, and the next
## one to touch the ball takes over as usual.
func _super_credit() -> void:
	for seat in 2:
		var side := 1 if seat == 0 else -1
		var duel := _facing(Mode.WOW, 320.0, true)
		var events := record(duel.contact)
		_step_seat(duel, seat, Keys.SUPER)
		while duel.players[seat].swing > 12:
			duel.step(0, 0)
		_step_seat(duel, 1 - seat, Keys.KICK)
		while events.is_empty():
			duel.step(0, 0)
		check(duel.players[0].hit and duel.players[1].hit, "Both boots meet the ball in one instant (seat %d)" % seat)
		check_eq(events[0], [&"kick", seat], "The Super's kick is credited to seat %d" % seat)
		# The beaten player is free to touch it afterwards.
		events.clear()
		duel.velocity = Vector2(side * 300, 0)
		duel.ball = duel.players[1 - seat].head() - Vector2(side * 40, 0)
		for tick in 10:
			duel.step(0, 0)
			if not events.is_empty():
				break
		check(events.has([&"head", 1 - seat]) and duel.last_touch == 1 - seat,
				"and the beaten player's next touch is their own (seat %d: %s)" % [seat, events])


## Running into each other and mashing kick a few ticks out of step: a ball kicked into the other player's body does not
## rattle between the two (each rattle used to count as a save), it gets away.
func _jammed_kicks() -> void:
	for mode: FootballMatch.VariantMode in [Mode.CLASSIC, Mode.HYBRID]:
		for seat in 2:
			for lag in range(1, 5):
				for period: int in [12, 15, 18]:
					var label := "mode %d, seat %d first by %d, every %d" % [mode, seat, lag, period]
					var sim := _facing(mode, 320.0)
					var events := record(sim.contact)
					var moved := 0.0
					var pinned := 0
					var longest := 0
					for tick in 240:
						var first := Keys.KICK if tick % period == 0 else 0
						var second := Keys.KICK if tick % period == lag else 0
						sim.step(Keys.RIGHT | (first if seat == 0 else second), Keys.LEFT | (second if seat == 0 else first))
						pinned = pinned + 1 if sim._contacts & 3 == 3 else 0
						longest = maxi(longest, pinned)
						moved = maxf(moved, absf(sim.ball.x - 320.0))
						if sim.phase == Phase.GOAL:
							break
					var saves := events.filter(func(e: Array) -> bool: return e[0] == &"save").size()
					check(moved > 60.0, "A jammed ball gets away (%s: %.0f px)" % [label, moved])
					check(longest <= 5, "A jammed ball does not rattle between the players (%s: %d ticks)" % [label, longest])
					check(saves <= 4, "A jam is not a string of saves (%s: %d)" % [label, saves])


## Thrown back from a clash, nobody's boot meets the ball unless they press again. A kick under way is never cut short,
## and a kick that comes off a body and gets away is no clash.
func _after_a_clash() -> void:
	var clashes := 0
	var unpressed := PackedStringArray()
	var cut := PackedStringArray()
	for mode: FootballMatch.VariantMode in [Mode.CLASSIC, Mode.HYBRID, Mode.WOW]:
		for seat in 2:
			for gap: float in [44.0, 56.0, 80.0]:
				for height: float in [8.0, 24.0, 40.0]:
					# The other player: no kick, a kick, or a Super wound up before.
					for other: Array in [[0, 0], [Keys.KICK, 2], [Keys.KICK, 5], [Keys.SUPER, -20], [Keys.SUPER, -12], [Keys.SUPER, -5]]:
						var sim := FootballMatch.new(mode, Setup.MATCH, false, mode == Mode.WOW)
						sim.players[0].feet.x = 120.0 - gap / 2.0
						sim.players[1].feet.x = 120.0 + gap / 2.0
						sim.ball = Vector2(120, FootballMatch.FLOOR - height)
						var events := record(sim.contact)
						var label := "mode %d seat %d gap %d height %d other %s" % [mode, seat, gap, height, other]
						var clashed := false
						for tick in 80:
							var keys := PackedInt32Array([0, 0])
							if tick >= 24:
								keys[0] |= Keys.RIGHT
								keys[1] |= Keys.LEFT
							if tick == 24:
								keys[seat] |= Keys.KICK
							if tick == 24 + int(other[1]):
								keys[1 - seat] |= int(other[0])
							var pending := [sim.players[0].kick_pending(), sim.players[1].kick_pending()]
							events.clear()
							sim.step(keys[0], keys[1])
							if clashed and events.any(func(e: Array) -> bool: return e[0] == &"kick"):
								unpressed.append(label)
							if not clashed and events.has([&"scramble", -1]) and sim.players[0].stun == FootballMatch.KICK_CLASH_RECOVERY:
								clashed = true
								clashes += 1
								# A kick that was still to meet the ball met it on this tick, or there was none.
								if sim._ball_strikes == 0 and (pending[0] or pending[1]):
									cut.append(label)
	check(clashes > 100, "Kicks run into each other clash (%d)" % clashes)
	check(unpressed.is_empty(), "After a clash no boot meets the ball without a press: %s" % [unpressed.slice(0, 3)])
	check(cut.is_empty(), "A kick under way is not cut short by a clash: %s" % [cut.slice(0, 3)])
	for mode: FootballMatch.VariantMode in [Mode.CLASSIC, Mode.HYBRID]:
		for seat in 2:
			var side := 1 if seat == 0 else -1
			for gap: float in [70.0, 90.0, 130.0]:
				var sim := FootballMatch.new(mode)
				var me := sim.players[seat]
				me.feet.x = 320.0 - side * gap / 2.0
				sim.players[1 - seat].feet.x = 320.0 + side * gap / 2.0
				sim.ball = Vector2(me.feet.x + side * 24.0, FootballMatch.FLOOR - 24)
				var events := record(sim.contact)
				for tick in 60:
					var press := Keys.KICK if tick == 0 else 0
					sim.step(press if seat == 0 else 0, press if seat == 1 else 0)
				check(events.any(func(e: Array) -> bool: return e[0] == &"kick") and not events.has([&"scramble", -1])
						and sim.players[0].stun == 0, "A kick off a body that gets away is no clash (mode %d seat %d gap %d)" % [mode, seat, gap])


## Two players 60 px apart on the grass with the ball between them at `x`.
func _facing(mode: FootballMatch.VariantMode, x: float, super_shot: bool = false) -> FootballMatch:
	var sim := FootballMatch.new(mode, Setup.MATCH, false, super_shot)
	sim.players[0].feet.x = x - 30.0
	sim.players[1].feet.x = x + 30.0
	sim.ball = Vector2(x, FootballMatch.FLOOR - FootballMatch.BALL)
	return sim


## Both players mash kick in step, standing or running in: the kicks throw them apart and the ball gets out of both
## players' reach, instead of hopping on the spot; it does not go in by itself and favours neither seat.
func _kick_clash() -> void:
	for mode: FootballMatch.VariantMode in [Mode.CLASSIC, Mode.HYBRID, Mode.WOW]:
		for run: bool in [false, true]:
			for x: float in [70.0, 200.0, 320.0, 440.0, 570.0]:
				var label := "mode %d, run %s, x %d" % [mode, run, x]
				var sim := _facing(mode, x)
				var events := record(sim.contact)
				var clashes := func() -> int:
					return events.filter(func(e: Array) -> bool: return e[0] == &"scramble").size()
				var clashed_at := -1
				var reached := false
				var apart := 0.0
				var moved := 0.0
				for tick in 240:
					var mash := Keys.KICK if tick % 12 == 0 else 0
					sim.step(mash | (Keys.RIGHT if run else 0), mash | (Keys.LEFT if run else 0))
					if clashed_at < 0 and clashes.call() > 0:
						clashed_at = tick
						check(sim.last_touch == -1, "Nobody is credited with a kick clash (%s)" % label)
						apart = sim.players[0].feet.x - sim.players[1].feet.x
					if clashed_at >= 0 and tick == clashed_at + 10:
						apart += sim.players[1].feet.x - sim.players[0].feet.x
					if clashed_at >= 0 and tick > clashed_at and sim.players.any(func(p: FootballPlayer) -> bool: return p.stun == 0):
						reached = reached or sim._in_kick_reach(sim.players[0]) or sim._in_kick_reach(sim.players[1])
					moved = maxf(moved, absf(sim.ball.x - x))
				check(clashed_at >= 0 and clashes.call() == 1, "Kicks in step clash once (%s: %d)" % [label, clashes.call()])
				check(apart > 25.0, "The clash throws the players apart (%s: %.0f px)" % [label, apart])
				check(not reached, "The ball is out of both players' reach when they can kick again (%s)" % label)
				check(moved > 100.0, "The ball gets away sideways (%s: %.0f px)" % [label, moved])
				check(sim.score == PackedInt32Array([0, 0]), "The clash scores no goal (%s)" % label)
	# Off the halfway line the two halves mirror each other; on it the sides take turns.
	var left := _facing(Mode.HYBRID, 200.0)
	var right := _facing(Mode.HYBRID, 440.0)
	for tick in 60:
		left.step(Keys.KICK, Keys.KICK)
		right.step(Keys.KICK, Keys.KICK)
	check(left.ball.x > 220.0 and absf(left.ball.x + right.ball.x - FootballMatch.WIDTH) < 0.2
			and absf(left.ball.y - right.ball.y) < 0.2, "A clash in one half mirrors one in the other")
	var middle := _facing(Mode.HYBRID, 320.0)
	var ways: Array[float] = []
	for round_number in 4:
		middle.step(0, 0)
		for seat in 2:
			middle.players[seat].reset(Vector2(290 + 60 * seat, FootballMatch.FLOOR))
		middle.ball = Vector2(320, FootballMatch.FLOOR - FootballMatch.BALL)
		middle.velocity = Vector2.ZERO
		for tick in 12:
			middle.step(Keys.KICK, Keys.KICK)
		ways.append(signf(middle.ball.x - 320.0))
	check(ways[0] != 0.0 and ways == [ways[0], -ways[0], ways[0], -ways[0]], "On the halfway line the sides alternate: %s" % [ways])
	# Two Supers meeting are a clash as well, and a kick that only one player makes keeps its power.
	var supers := _facing(Mode.WOW, 320.0, true)
	var calls := record(supers.contact)
	supers.step(Keys.SUPER, Keys.SUPER)
	for tick in 24:
		supers.step(0, 0)
	check(calls.has([&"scramble", -1]) and absf(supers.ball.x - 320.0) > 1.0, "Two Supers in step clash")
	var alone := _facing(Mode.HYBRID, 320.0)
	alone.players[1].feet.x = 600
	alone.step(Keys.KICK, 0)
	while not alone.players[0].hit:
		alone.step(0, 0)
	check(alone.velocity.length() > alone.params.kick_speed, "A kick on its own keeps its power")


## What the match reports for the show: saves, kick styles, the projection and goals after the whistle.
func _moments() -> void:
	for seat in 2:
		var side := 1 if seat == 0 else -1
		var shot := FootballMatch.new(Mode.HYBRID)
		shot.players[0].feet.x = 100 if seat == 1 else 540
		shot.players[1].feet.x = shot.players[0].feet.x
		shot.players[seat].feet.x = 320
		shot.ball = Vector2(320 - side * 150, FootballMatch.FLOOR - 60)
		shot.velocity = Vector2(-side * 330, -40)
		var ahead := shot.goal_ahead(120)
		check(ahead > 0 and shot._ahead_defender == seat, "The projection sees a shot heading for seat %d's goal" % seat)
		var free := FootballMatch.new(Mode.HYBRID)
		free.players[0].feet.x = 320
		free.players[1].feet.x = 330
		free.ball = shot.ball
		free.velocity = shot.velocity
		var scored_at := -1
		for tick in 120:
			free.step(0, 0)
			if free.phase == Phase.GOAL:
				scored_at = tick
				break
		check(scored_at == ahead, "The projection matches the real goal tick (%d vs %d)" % [ahead, scored_at])

		var save := FootballMatch.new(Mode.HYBRID)
		var keeper := save.players[seat]
		keeper.feet.x = 70 if seat == 0 else FootballMatch.WIDTH - 70
		save.players[1 - seat].feet.x = FootballMatch.WIDTH * 0.5
		save.ball = keeper.head() + Vector2(side * 90, -6)
		save.velocity = Vector2(-side * 300, 0)
		var saves := record(save.contact)
		for tick in 30:
			save.step(0, 0)
		check(saves.any(func(e: Array) -> bool: return e[0] == &"save" and e[1] == seat) and save.score == PackedInt32Array([0, 0]),
				"A header that keeps out a goal-bound shot is a save (seat %d)" % seat)
		var wide := FootballMatch.new(Mode.HYBRID)
		var blocker := wide.players[seat]
		blocker.feet.x = 300
		wide.players[1 - seat].feet.x = 600 if seat == 0 else 40
		wide.ball = blocker.head() + Vector2(-side * 60, -6)
		wide.velocity = Vector2(side * 200, -150)
		var none := record(wide.contact)
		for tick in 30:
			wide.step(0, 0)
		check(not none.any(func(e: Array) -> bool: return e[0] == &"save"), "Blocking a ball that was going nowhere is not a save (seat %d)" % seat)

	for style_case in [[Vector2(30, -50), &"volley"], [Vector2(20, -FootballMatch.BALL), &"chip"], [Vector2(46, -FootballMatch.BALL), &"drive"]]:
		var styled := FootballMatch.new(Mode.HYBRID)
		styled.ball = styled.players[0].feet + style_case[0]
		styled.step(Keys.KICK, 0)
		for tick in 6:
			if styled.players[0].hit:
				break
			styled.step(0, 0)
		check(styled.last_kick_style == style_case[1], "A kick reads as %s (%s)" % [style_case[1], styled.last_kick_style])

	# Time is up the tick the clock reaches zero, even for a ball a moment away from the goal.
	for seat in 2:
		var side := 1 if seat == 0 else -1
		var late := FootballMatch.new(Mode.HYBRID)
		late.players[0].feet.x = 320
		late.players[1].feet.x = 330
		late.ball = Vector2(320 + side * 285, FootballMatch.FLOOR - 60)
		late.velocity = Vector2(side * 330, 0)
		late.ticks_left = 2
		var in_time := FootballMatch.new(Mode.HYBRID)
		in_time.players[0].feet.x = 320
		in_time.players[1].feet.x = 330
		in_time.ball = late.ball
		in_time.velocity = late.velocity
		in_time.ticks_left = late.goal_ahead(60) + 1
		check(in_time.ticks_left > 2, "The late shot is still on its way at the whistle (seat %d)" % seat)
		for tick in 60:
			late.step(0, 0)
			in_time.step(0, 0)
			if tick == 1:
				check(late.phase == Phase.FINISHED, "The match ends on time with a shot flying in (seat %d)" % seat)
		check(late.score == PackedInt32Array([0, 0]), "A ball still flying when time runs out does not count (seat %d)" % seat)
		check(in_time.phase == Phase.FINISHED and in_time.score[seat] == 1, "A goal on the last tick counts (seat %d)" % seat)
	var miss := FootballMatch.new(Mode.HYBRID)
	miss.ball = Vector2(450, 120)
	miss.velocity = Vector2(-50, 0)
	miss.ticks_left = 1
	miss.step(0, 0)
	check(miss.phase == Phase.FINISHED, "With nothing flying in, the match ends on time")


## Random keys for both seats, many matches: the ball never escapes, jams or breaks the rules.
func _chaos() -> void:
	var rng := RandomNumberGenerator.new()
	var broken := PackedStringArray()
	for mode: FootballMatch.VariantMode in [Mode.CLASSIC, Mode.HYBRID, Mode.WOW]:
		for rng_seed in range(1, 8):
			rng.seed = rng_seed * 31 + mode
			var sim := FootballMatch.new(mode, Setup.MATCH, false, mode == Mode.WOW)
			var goals: Array[int] = [0]
			sim.contact.connect(func(kind: StringName, _seat: int) -> void:
				if kind == &"goal":
					goals[0] += 1)
			var keys := [0, 0]
			var still := 0
			var anchor := sim.ball
			for tick in 3600:
				if tick % 6 == 0:
					keys = [rng.randi() & 31, rng.randi() & 31]
				sim.step(keys[0], keys[1])
				var b := sim.ball
				if not (is_finite(b.x) and is_finite(b.y) and is_finite(sim.velocity.x) and is_finite(sim.velocity.y)):
					broken.append("NaN m%d s%d t%d" % [mode, rng_seed, tick])
					break
				if b.x < FootballMatch.BALL - 0.01 or b.x > FootballMatch.WIDTH - FootballMatch.BALL + 0.01 \
						or b.y < FootballMatch.CEILING + FootballMatch.BALL - 0.01 or b.y > FootballMatch.FLOOR - FootballMatch.BALL + 0.01:
					broken.append("out m%d s%d t%d %s" % [mode, rng_seed, tick, b])
				if sim.velocity.length() > sim.params.max_ball_speed + 0.5:
					broken.append("speed m%d s%d t%d" % [mode, rng_seed, tick])
				for p in sim.players:
					if p.feet.x < 37.9 or p.feet.x > FootballMatch.WIDTH - 37.9 or p.feet.y > FootballMatch.FLOOR + 0.01:
						broken.append("player m%d s%d t%d" % [mode, rng_seed, tick])
				var near := sim.players.any(func(p: FootballPlayer) -> bool: return b.distance_to(p.feet) < 90.0)
				if near and sim.velocity.length() < FootballMatch.STILL_SPEED and b.distance_to(anchor) < FootballMatch.STILL_DISTANCE \
						and b.y < FootballMatch.FLOOR - FootballMatch.BALL - 2.0:
					still += 1
				else:
					still = 0
					anchor = b
				if still > sim.params.stuck_ticks + 10:
					broken.append("stuck m%d s%d t%d %s" % [mode, rng_seed, tick, b])
					still = 0
				if sim.phase == Phase.FINISHED:
					break
			if goals[0] != sim.score[0] + sim.score[1]:
				broken.append("goals m%d s%d" % [mode, rng_seed])
	check(broken.is_empty(), "Random play keeps every rule over 21 matches: %s" % ", ".join(broken.slice(0, 6)))


## Real football moves: the kick a press makes, the overhead kick and chest or thigh control.
func _football_moves() -> void:
	for seat in 2:
		var side := 1 if seat == 0 else -1
		for case in [[Vector2(46, -FootballMatch.BALL), 0.0, &"kick_drive"], [Vector2(22, -FootballMatch.BALL), 0.0, &"kick_chip"],
				[Vector2(30, -50), 0.0, &"volley"]]:
			var sim := FootballMatch.new(Mode.HYBRID)
			var p := sim.players[seat]
			sim.ball = p.feet + Vector2(side * case[0].x, case[0].y)
			_step_seat(sim, seat, Keys.KICK)
			check(p.move == case[2], "A press at a ball %s makes a %s for seat %d (%s)" % [case[0], case[2], seat, p.move])
		for mode: FootballMatch.VariantMode in [Mode.CLASSIC, Mode.HYBRID]:
			var bike := FootballMatch.new(mode)
			var p := bike.players[seat]
			p.feet.y = FootballMatch.FLOOR - 40
			p.velocity.y = -200
			bike.ball = p.head() + Vector2(side * 4, -30)
			bike.velocity = Vector2(0, 60)
			_step_seat(bike, seat, Keys.KICK)
			var started := p.move
			for tick in 8:
				if p.hit:
					break
				_step_seat(bike, seat, 0)
			check(started == &"bicycle" and p.hit and bike.velocity.x * side > bike.params.kick_speed * 0.8
					and bike.last_kick_style == &"bicycle",
					"Up in the air under a ball above the head, S is an overhead kick toward the attacked goal (mode %d seat %d)" % [mode, seat])
			var grounded := FootballMatch.new(mode)
			var g := grounded.players[seat]
			grounded.ball = g.head() + Vector2(side * 4, -30)
			_step_seat(grounded, seat, Keys.KICK)
			check(g.move != &"bicycle", "On the grass there is no overhead kick (mode %d seat %d)" % [mode, seat])
		var chest := FootballMatch.new(Mode.HYBRID)
		var keeper := chest.players[seat]
		chest.players[1 - seat].feet.x = 320 - side * 250
		chest.ball = keeper.feet + Vector2(side * 40, -38)
		chest.velocity = Vector2(-side * 150, 0)
		var traps: Array[StringName] = []
		var bounce := 0.0
		for tick in 20:
			_step_seat(chest, seat, 0)
			if keeper.move in [&"trap_chest", &"trap_thigh"]:
				traps.append(keeper.move)
			if traps.size() == 1 and bounce == 0.0:
				bounce = absf(chest.velocity.x)
		check(traps.has(&"trap_chest") and bounce < 40 and (chest.ball.x - keeper.feet.x) * side > 0
				and absf(chest.ball.x - keeper.feet.x) < 40,
				"A slow ball at the chest is cushioned and drops in front (seat %d, rebound %.0f)" % [seat, bounce])
		var thigh := FootballMatch.new(Mode.HYBRID)
		var t := thigh.players[seat]
		thigh.ball = t.feet + Vector2(side * 40, -22)
		thigh.velocity = Vector2(-side * 150, 0)
		var thigh_seen := false
		for tick in 20:
			_step_seat(thigh, seat, 0)
			thigh_seen = thigh_seen or t.move == &"trap_thigh"
		check(thigh_seen, "A slow ball at the thigh is a thigh trap (seat %d)" % seat)
		var hard := FootballMatch.new(Mode.HYBRID)
		var h := hard.players[seat]
		hard.ball = h.feet + Vector2(side * 40, -38)
		hard.velocity = Vector2(-side * 340, 0)
		var trapped := false
		for tick in 10:
			_step_seat(hard, seat, 0)
			trapped = trapped or h.move in [&"trap_chest", &"trap_thigh"]
		check(not trapped and hard.velocity.x * side > 100, "A hard shot at the body still bounces off (seat %d)" % seat)
		var behind := FootballMatch.new(Mode.HYBRID)
		var b := behind.players[seat]
		behind.ball = b.feet + Vector2(-side * 40, -38)
		behind.velocity = Vector2(side * 150, 0)
		var back_trap := false
		for tick in 10:
			_step_seat(behind, seat, 0)
			back_trap = back_trap or b.move in [&"trap_chest", &"trap_thigh"]
		check(not back_trap, "A ball from behind is not trapped (seat %d)" % seat)
		var nod := FootballMatch.new(Mode.HYBRID)
		var n := nod.players[seat]
		nod.ball = n.head() + Vector2(side * 10, -30)
		nod.velocity = Vector2(0, 150)
		var nodded := false
		for tick in 10:
			_step_seat(nod, seat, 0)
			nodded = nodded or n.move == &"header"
		check(nodded, "A ball off the head shows a header (seat %d)" % seat)
