extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/football_fair_play_test.gd
## Head football holds up against players who try to break it (PD-066): the ball never stays jammed, mashing the keys is
## no way to win, and every ball over the line is a goal credited to the right player.

const Mode = FootballMatch.VariantMode
const Setup = FootballMatch.Scenario
const Keys = FootballPlayer.Action
const Phase = FootballMatch.Phase
const FLOOR := FootballMatch.FLOOR
const WIDTH := FootballMatch.WIDTH
const PARAMS: FootballParams = FootballMatch.PARAMS
const VERSUS := "res://scenes/minigames/head_football/football_versus.tscn"
## A scripted player sees the ball this many ticks late, as a person does.
const REACTION := 12
## The ball may stay this long (ticks) within a column of DEADLOCK_DISTANCE while both go for it.
const LONGEST_CONTEST := 450


func run_tests() -> void:
	_miss_recovery()
	_strike_buffer()
	_tired_hops()
	_classic_untouched()
	_one_stomp_per_jump()
	_serve_after_goal()
	_over_the_line()
	_random_goal_mouth()
	_deflected_shot()
	_contest_rules()
	_no_deadlock()
	_blocked_computer()
	_spam_does_not_pay()
	await _on_screen()


func _far_ball(mode: FootballMatch.VariantMode = Mode.HYBRID) -> FootballMatch:
	var sim := FootballMatch.new(mode)
	sim.ball = Vector2(600, FLOOR - FootballMatch.BALL)
	sim.players[0].feet.x = 100
	sim.players[1].feet.x = 560
	return sim


## Steps once with the ball held where it is, so nothing meets it.
func _hold_ball(sim: FootballMatch, keys: int) -> void:
	var at := sim.ball
	sim.step(keys, 0)
	sim.ball = at
	sim.velocity = Vector2.ZERO


## Each miss in a row costs more, up to a limit; a rest or a kick that meets the ball wipes the count out.
func _miss_recovery() -> void:
	var sim := _far_ball()
	var me := sim.players[0]
	var waits: Array[int] = []
	for miss in 8:
		_hold_ball(sim, Keys.KICK)
		while me.swing > 0:
			_hold_ball(sim, 0)
		waits.append(me.stun)
		while me.stun > 0:
			_hold_ball(sim, 0)
	var expected: Array[int] = []
	for miss in range(1, 9):
		expected.append(mini(PARAMS.whiff_recovery * miss, PARAMS.whiff_most))
	check_eq(waits, expected, "Every further miss in a row takes longer to recover from")
	_hold_ball(sim, Keys.KICK)
	while me.swing > 0:
		_hold_ball(sim, 0)
	for tick in 5:
		_hold_ball(sim, Keys.RIGHT)
	check(me.off_balance() and me.velocity.x <= PARAMS.run_speed * PARAMS.whiff_pace + 0.1, "Slow while recovering (%.0f)" % me.velocity.x)
	for tick in PARAMS.whiff_forget + 1:
		_hold_ball(sim, Keys.RIGHT)
	check(me.whiffs == 0 and is_equal_approx(me.velocity.x, PARAMS.run_speed), "A moment without kicking wipes the misses out")
	_hold_ball(sim, Keys.KICK)
	while me.swing > 0:
		_hold_ball(sim, 0)
	check_eq(me.stun, PARAMS.whiff_recovery, "and the next miss is a first one again")
	while me.stun > 0:
		_hold_ball(sim, 0)
	sim.ball = me.feet + Vector2(40, -FootballMatch.BALL)
	for tick in 12:
		sim.step(Keys.KICK if tick == 0 else 0, 0)
	check(me.whiffs == 0 and me.stun <= PARAMS.kick_recovery, "A kick that meets the ball counts no miss")


## A kick or a Super pressed in the last ticks of a recovery begins when it ends; one pressed earlier is lost.
func _strike_buffer() -> void:
	const LAST := FootballPlayer.STRIKE_BUFFER_TICKS
	for action: int in [Keys.KICK, Keys.SUPER]:
		for early: Array in [[1, true], [LAST, true], [LAST + 1, false]]:
			var sim := _far_ball(Mode.WOW)
			var me := sim.players[0]
			me.super_available = true
			_hold_ball(sim, Keys.KICK)
			while me.swing > 0:
				_hold_ball(sim, 0)
			while me.stun > early[0] + 1:
				_hold_ball(sim, 0)
			_hold_ball(sim, action)
			check_eq(me.stun, early[0], "The key goes down while recovering")
			var began := me.swing > 0
			for tick in 12:
				_hold_ball(sim, 0)
				began = began or me.swing > 0
			check_eq(began, early[1], "%s pressed %d ticks before the recovery ends" % ["A Super" if action == Keys.SUPER else "A kick", early[0]])
			check_eq(me.super_available, not (action == Keys.SUPER and early[1]), "and the Super is only spent when it is struck")


## Hopping on and on gets lower and slower; rested legs jump as high as ever.
func _tired_hops() -> void:
	var sim := _far_ball()
	var me := sim.players[0]
	var heights: Array[float] = []
	var top := 0.0
	for tick in 400:
		_hold_ball(sim, Keys.JUMP if tick % 2 == 0 else 0)
		top = maxf(top, FLOOR - me.feet.y)
		if me.feet.y >= FLOOR and top > 0.0:
			heights.append(top)
			top = 0.0
	check(heights.size() >= 5 and heights[1] < heights[0] * 0.75 and heights[3] < heights[0] * 0.3, "Hop after hop gets lower %s" % [heights.slice(0, 5)])
	check(is_equal_approx(heights[4], heights[3]), "but no lower than the third")
	while me.ground_ticks < PARAMS.hop_rest:
		_hold_ball(sim, 0)
	top = 0.0
	for tick in 60:
		_hold_ball(sim, Keys.JUMP if tick == 0 else 0)
		top = maxf(top, FLOOR - me.feet.y)
	check(is_equal_approx(top, heights[0]), "A rested jump is a full one (%.1f, %.1f)" % [top, heights[0]])
	check(heights[0] > 60.0, "and clears a standing opponent's shoulders (%.0f px)" % heights[0])


## Rules A, kept for comparison, know none of this.
func _classic_untouched() -> void:
	var sim := _far_ball(Mode.CLASSIC)
	var me := sim.players[0]
	var tops: Array[float] = []
	var top := 0.0
	var worst := 0
	for tick in 300:
		_hold_ball(sim, (Keys.JUMP | Keys.KICK) if tick % 2 == 0 else 0)
		worst = maxi(worst, me.stun)
		top = maxf(top, FLOOR - me.feet.y)
		if me.feet.y >= FLOOR and top > 0.0:
			tops.append(top)
			top = 0.0
	check(worst == 0 and tops.size() > 3 and is_equal_approx(tops[0], tops[-1]), "Classic has no recovery and no tired hops")
	sim = FootballMatch.new(Mode.CLASSIC)
	_goal_for(sim, 0)
	check_eq(sim.ball.x, WIDTH * 0.5, "Classic serves on the halfway line")
	sim = FootballMatch.new(Mode.CLASSIC)
	var events := record(sim.contact)
	for tick in 900:
		sim.step(Keys.RIGHT, Keys.LEFT)
	check_eq(sim._contest_x, -INF, "Classic never breaks a contest up")
	for dx: float in [-3.0, 3.0]:
		var still := FootballMatch.new(Mode.CLASSIC)
		still.players[0].feet.x = 140
		still.players[1].feet.x = 180
		still.ball = Vector2(160 + dx, FLOOR - 25)
		var out := [0.0]
		still.contact.connect(func(kind: StringName, _seat: int) -> void:
			if kind == &"drop_ball":
				out[0] = still.velocity.x)
		for tick in 200:
			still.step(0, 0)
		check_eq(signf(out[0]), signf(dx), "A ball stuck between two players leaves on the nearer side (%.0f px)" % dx)
	check(not events.any(func(e: Array) -> bool: return e[0] == &"scramble"), "nor throws the players apart for it")


## A player bounces off the other's head once, then slides off: no riding there for the rest of the match.
func _one_stomp_per_jump() -> void:
	for seat in 2:
		var sim := FootballMatch.new(Mode.HYBRID)
		sim.ball = Vector2(60, FLOOR - 100)
		var events := record(sim.contact)
		var lower := sim.players[1 - seat]
		lower.feet.x = 330
		sim.players[seat].feet = Vector2(330, FLOOR - 120)
		var landed := -1
		for tick in 180:
			var keys := [0, 0]
			# The lower one follows to stay underneath.
			var gap := sim.players[seat].feet.x - lower.feet.x
			keys[1 - seat] = 0 if absf(gap) < 2.0 else (Keys.RIGHT if gap > 0.0 else Keys.LEFT)
			sim.step(keys[0], keys[1])
			if landed < 0 and sim.players[seat].feet.y >= FLOOR:
				landed = tick
		check(events.filter(func(e: Array) -> bool: return e[0] == &"stomp").size() == 1 and landed >= 0,
				"One bounce on the head, then down (seat %d, landed at %d)" % [seat, landed])


## Scores for `seat` and runs to the next serve.
func _goal_for(sim: FootballMatch, seat: int, clock: int = 3000) -> void:
	sim.phase = Phase.LIVE
	sim.ticks_left = clock
	sim.ball = Vector2(WIDTH - 40.0 if seat == 0 else 40.0, FLOOR - 40.0)
	sim.velocity = Vector2(500.0 if seat == 0 else -500.0, 0)
	sim.last_touch = seat
	for tick in 200:
		sim.step(0, 0)
		if sim.phase == Phase.LIVE and tick > 20:
			return


## The one who conceded gets to the serve first, wherever the clock puts it, and the two sides mirror each other.
func _serve_after_goal() -> void:
	var first := FootballMatch.new(Mode.WOW)
	check(first.ball == Vector2(WIDTH * 0.5, 130), "The first ball drops on the halfway line")
	var places := {}
	var unfair := 0
	var crooked := 0
	for clock in range(2000, 2061):
		var left := FootballMatch.new(Mode.WOW)
		_goal_for(left, 1, clock)
		var right := FootballMatch.new(Mode.WOW)
		_goal_for(right, 0, clock)
		places[left.ball] = true
		if (absf(left.ball.x - left.players[0].feet.x) + 40.0 > absf(left.ball.x - left.players[1].feet.x)
				or left.ball.x < left.players[0].feet.x + 20.0):
			unfair += 1
		if absf(left.ball.x + right.ball.x - WIDTH) > 0.01 or not is_equal_approx(left.ball.y, right.ball.y):
			crooked += 1
	check_eq(unfair, 0, "Every serve drops in front of the player who conceded, clearly nearer to them")
	check_eq(crooked, 0, "Both sides get the same serve")
	check(places.size() > 40, "The serve varies, so one learnt rush does not fit them all (%d places)" % places.size())


## The whole ball past the line under the bar is a goal, also one a body pushes over while it was on its way out.
func _over_the_line() -> void:
	for seat in 2:
		var line := FootballMatch.LINE - FootballMatch.BALL
		var at := func(x: float) -> float: return x if seat == 0 else WIDTH - x
		var sim := FootballMatch.new(Mode.HYBRID)
		sim.players[0].feet.x = 320.0
		sim.players[1].feet.x = 360.0
		sim.ball = Vector2(at.call(line - 0.5), FLOOR - 40)
		sim.velocity = Vector2(30.0 if seat == 0 else -30.0, 0)
		sim.step(0, 0)
		check(sim.score[1 - seat] == 1 and sim.phase == Phase.GOAL, "Over the line is a goal, whichever way it moves (side %d)" % seat)
		var on := FootballMatch.new(Mode.HYBRID)
		on.players[0].feet.x = 320.0
		on.players[1].feet.x = 360.0
		on.ball = Vector2(at.call(line + 2.0), FLOOR - 40)
		on.velocity = Vector2(30.0 if seat == 0 else -30.0, 0)
		on.step(0, 0)
		check(on.score == PackedInt32Array([0, 0]), "On the line is none (side %d)" % seat)
		var above := FootballMatch.new(Mode.HYBRID)
		above.players[0].feet.x = 320.0
		above.players[1].feet.x = 360.0
		above.ball = Vector2(at.call(10.0), FootballMatch.BAR_Y - 40)
		for tick in 120:
			above.step(0, 0)
		check(above.score == PackedInt32Array([0, 0]), "A ball that drops on the bar from above is none (side %d)" % seat)


## Players, ball and keys at random round both goals: no ball lies behind the line without a goal, none hangs in the air.
func _random_goal_mouth() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261222
	var missed := 0
	var hanging := 0
	for n in 1500:
		var left := n % 2 == 0
		var at := func(x: float) -> float: return x if left else WIDTH - x
		var sim := FootballMatch.new(Mode.WOW, Setup.MATCH, false, true)
		sim.projections = false
		sim.ball = Vector2(at.call(rng.randf_range(19, 90)), rng.randf_range(120, 307))
		sim.velocity = Vector2(rng.randf_range(-705, 705), rng.randf_range(-500, 500))
		for p in sim.players:
			p.feet = Vector2(at.call(rng.randf_range(38, 110)), FLOOR - (rng.randf_range(0, 100) if rng.randf() < 0.6 else 0.0))
			p.velocity = Vector2(rng.randf_range(-240, 240), rng.randf_range(-470, 470))
		var keys := [0, 0]
		var still := 0
		var anchor := sim.ball
		for tick in 200:
			if tick % 9 == 0:
				keys = [rng.randi() & 31, rng.randi() & 31]
			sim.step(keys[0], keys[1])
			if sim.phase != Phase.LIVE:
				break
			var gone := minf(sim.ball.x, WIDTH - sim.ball.x) < FootballMatch.LINE - FootballMatch.BALL - 0.01
			if gone and sim.ball.y >= FootballMatch.BAR_Y + FootballMatch.BALL + 3.0:
				missed += 1
				break
			if sim.ball.distance_to(anchor) > 14.0:
				anchor = sim.ball
				still = 0
			elif sim.ball.y < FLOOR - 10.0:
				still += 1
				if still == 90:
					hanging += 1
	check_eq(missed, 0, "No ball lies behind the line without a goal")
	check_eq(hanging, 0, "No ball hangs in one place for 1.5 s")


## A shot on its way in that only grazes the defender is the shooter's goal, not an own goal; a ball the defender puts in
## without one stays an own goal.
func _deflected_shot() -> void:
	for seat in 2:
		var side := 1.0 if seat == 0 else -1.0
		var goal_x := WIDTH if seat == 0 else 0.0
		var sim := FootballMatch.new(Mode.WOW)
		var keeper := sim.players[1 - seat]
		sim.players[seat].feet.x = 320
		# The ball skims the top of the head on its way in.
		keeper.feet = Vector2(goal_x - side * 90.0, FLOOR)
		sim.ball = Vector2(goal_x - side * 140.0, keeper.head().y - 25.0)
		sim.velocity = Vector2(side * 640.0, 0)
		sim.last_touch = seat
		sim.touch_style = &"volley"
		var deflected := false
		for tick in 40:
			sim.step(0, 0)
			deflected = deflected or sim.last_touch == 1 - seat
			if sim.phase == Phase.GOAL:
				break
		check(deflected and sim.phase == Phase.GOAL, "The shot grazes the defender and goes in (seat %d)" % seat)
		check(sim.score[seat] == 1 and not sim.own_goal and sim.goal_style == &"volley", "It is the shooter's goal (seat %d)" % seat)
		var own := FootballMatch.new(Mode.WOW)
		own.players[seat].feet.x = 320
		own.players[1 - seat].feet = Vector2(goal_x - side * 90.0, FLOOR)
		own.ball = Vector2(goal_x - side * 20.0, FLOOR - 60)
		own.velocity = Vector2(side * 200.0, 0)
		own.last_touch = 1 - seat
		own.touch_style = &"head"
		for tick in 20:
			own.step(0, 0)
		check(own.score[seat] == 1 and own.own_goal, "A ball the defender put in is an own goal (seat %d)" % seat)


## The keys of a scripted player who runs at a ball seen `REACTION` ticks late and presses the way `kind` says.
func _mash(kind: StringName, sim: FootballMatch, seat: int, seen: Array[Vector2], tick: int) -> int:
	if sim.phase != Phase.LIVE:
		seen.clear()
	seen.append(sim.ball)
	if seen.size() > REACTION:
		seen.remove_at(0)
	var side := 1 if seat == 0 else -1
	var me := sim.players[seat]
	var target := WIDTH * 0.5 - side * 270.0 if kind == &"park" else seen[0].x - side * 14.0
	var keys := 0
	if absf(target - me.feet.x) >= 3.0:
		keys = Keys.RIGHT if target > me.feet.x else Keys.LEFT
	if kind != &"run" and tick % 2 == 0:
		keys |= Keys.JUMP
	if kind in [&"mash", &"park"] and tick % 2 == 0:
		keys |= Keys.KICK
	return keys


## Both go for the ball in every way there is: it never stays in one place for long.
func _no_deadlock() -> void:
	var kinds: Array[StringName] = [&"run", &"hop", &"mash", &"park"]
	for a in kinds:
		for b in kinds:
			if a == &"park" and b == &"park":
				continue  # nobody goes for the ball
			var worst := 0
			for start in 3:
				var sim := FootballMatch.new(Mode.WOW, Setup.MATCH, false, true)
				sim.ball.x += (start - 1) * 23.0
				var seen: Array[Array] = [[] as Array[Vector2], [] as Array[Vector2]]
				var low := INF
				var high := -INF
				var ticks_there := 0
				var tick := 0
				while sim.phase != Phase.FINISHED:
					tick += 1
					sim.step(_mash(a, sim, 0, seen[0], tick), _mash(b, sim, 1, seen[1], tick))
					low = minf(low, sim.ball.x)
					high = maxf(high, sim.ball.x)
					ticks_there += 1
					if sim.phase != Phase.LIVE or high - low > FootballMatch.DEADLOCK_DISTANCE:
						low = INF
						high = -INF
						ticks_there = 0
					worst = maxi(worst, ticks_there)
			check(worst <= LONGEST_CONTEST, "%s against %s: the ball is never stuck between them (%d ticks at most)" % [a, b, worst])


## What ends a contest and what does not: the players are thrown apart by a second pinch or by a long time together at the
## ball, not by one header of both, a ball lying on two heads, or a player who left long ago.
func _contest_rules() -> void:
	# Both jump into the same header.
	var thrown := false
	for gap: float in [36.0, 40.0, 44.0]:
		for jump in range(8, 30):
			var sim := _pair(gap, 120.0)
			for tick in 60:
				sim.step(Keys.JUMP if tick == jump else 0, Keys.JUMP if tick == jump else 0)
				thrown = thrown or sim.players[0].stun > 0
	check(not thrown, "One header of both is no deadlock")
	# A ball dropped on two heads bounces out and hops off over one of them; nobody is thrown.
	for height: float in [60.0, 130.0, 180.0, 215.0]:
		var sim := _pair(40.0, height)
		var events := record(sim.contact)
		for tick in 400:
			sim.step(0, 0)
		check(not events.any(func(e: Array) -> bool: return e[0] == &"scramble") and is_equal_approx(sim.players[0].feet.x, 300.0)
				and absf(sim.ball.x - 320.0) > FootballMatch.HEAD, "A ball dropped on two heads from %.0f hops off by itself" % height)
	# One plays the ball and leaves; the other comes much later.
	var late := FootballMatch.new(Mode.WOW)
	late.players[0].feet.x = 106.0
	late.players[1].feet.x = 560.0
	late.ball = Vector2(305, FLOOR - FootballMatch.BALL)
	late.velocity = Vector2.ZERO
	late._apart_ticks[0] = 0
	var told := record(late.contact)
	for tick in 330:
		late.step(0, Keys.LEFT if tick > 230 and late.players[1].feet.x > 330.0 else 0)
	check(told.has([&"body", 1]) and not told.any(func(e: Array) -> bool: return e[0] == &"scramble"), "The first touch of a late comer throws nobody")
	# Two players who press against each other away from the ball are not contesting it.
	var apart := _pair(40.0, FLOOR - FootballMatch.BALL)
	apart.ball.x = 200.0
	apart._apart_ticks.fill(60)
	for tick in 300:
		apart.step(Keys.RIGHT, Keys.LEFT)
	check_eq(apart._contest_x, -INF, "No contest goes on far from the ball")
	# Pinched between two bodies running at each other, again and again in one place.
	var tight := _pair(36.0, FLOOR - 30)
	var pinches := record(tight.contact)
	var stuns: Array[int] = []
	for tick in 30:
		pinches.clear()
		tight.step(Keys.RIGHT, Keys.LEFT)
		if pinches.has([&"scramble", -1]):
			stuns.append(tight.players[0].stun)
	check(stuns.size() >= 2 and stuns[0] == 0 and stuns[1] > 0, "The first pinch only frees the ball, the second throws both apart %s" % [stuns])


## Two players standing head to head at `gap` around the halfway line, the ball above them at height `y`.
func _pair(gap: float, y: float) -> FootballMatch:
	var sim := FootballMatch.new(Mode.WOW)
	sim.players[0].feet.x = 320.0 - gap * 0.5
	sim.players[1].feet.x = 320.0 + gap * 0.5
	sim.ball = Vector2(320, y)
	sim.velocity = Vector2.ZERO
	return sim


## A person who only stands or runs into the computer, the ball lying behind them, cannot run the clock down: it goes over
## them, at every level and from both sides.
func _blocked_computer() -> void:
	for level: String in ["easy", "normal", "hard"]:
		var ai_params := load("res://data/minigames/head_football/ai_%s.tres" % level) as FootballAIParams
		for seat in 2:
			for push in [true, false]:
				var longest := 0
				var conceded := 0
				for n in 4:
					var sim := FootballMatch.new(Mode.WOW, Setup.MATCH, false, true)
					var ai := FootballAI.new(ai_params, 1 - seat, 900 + n)
					var side := 1 if seat == 0 else -1
					sim.ticks_left = 900
					sim.players[seat].feet.x = 320.0
					sim.players[1 - seat].feet.x = 320.0 + side * 41.0
					sim.ball = Vector2(320.0 - side * (50.0 + n * 40.0), FLOOR - FootballMatch.BALL)
					sim.velocity = Vector2.ZERO
					var hold := (Keys.RIGHT if seat == 0 else Keys.LEFT) if push else 0
					var last := sim.ball
					var still := 0
					while sim.phase != Phase.FINISHED:
						var its := ai.decide(sim)
						sim.step(hold if seat == 0 else its, its if seat == 0 else hold)
						still = still + 1 if sim.ball == last and sim.phase == Phase.LIVE else 0
						last = sim.ball
						longest = maxi(longest, still)
					conceded += sim.score[1 - seat]
				check(longest < 180 and conceded > 0, "%s goes over a person who %s in its way (seat %d, ball still for %d ticks at most)"
						% [level, "runs" if push else "stands", seat, longest])


## Keys mashed without looking win nothing: hardly a match against Khó, no more than half of them against Vừa.
func _spam_does_not_pay() -> void:
	for level: Array in [["hard", 1], ["normal", 5]]:
		var ai_params := load("res://data/minigames/head_football/ai_%s.tres" % level[0]) as FootballAIParams
		for kind: StringName in [&"hop", &"mash", &"park"]:
			var wins := 0
			var goals := PackedInt32Array([0, 0])
			for n in 10:
				var seat := n % 2
				var sim := FootballMatch.new(Mode.WOW, Setup.MATCH, false, true)
				var ai := FootballAI.new(ai_params, 1 - seat, 100 + n)
				var seen: Array[Vector2] = []
				var tick := 0
				while sim.phase != Phase.FINISHED:
					tick += 1
					var mine := _mash(kind, sim, seat, seen, tick)
					var its := ai.decide(sim)
					sim.step(mine if seat == 0 else its, its if seat == 0 else mine)
				goals[0] += sim.score[seat]
				goals[1] += sim.score[1 - seat]
				if sim.score[seat] > sim.score[1 - seat]:
					wins += 1
			check(wins <= int(level[1]) and goals[0] < goals[1], "%s v %s: %d of 10 won, goals %s" % [kind, level[0], wins, goals])


## The screen says so: a player who keeps missing staggers, and a deflected goal counts as a shot on target.
func _on_screen() -> void:
	var screen := (load(VERSUS) as PackedScene).instantiate() as FootballVersusScreen
	root.add_child(screen)
	await process_frame
	screen.start(&"easy", 1)
	screen.set_physics_process(false)
	var sim := screen.sim
	sim.phase = Phase.LIVE
	var me := sim.players[0]
	me.whiffs = 1
	me.stun = 5
	screen.pitch.advance()
	var once := screen.pitch.athletes[0].stance
	me.whiffs = 2
	screen.pitch.advance()
	check(once != &"stun" and screen.pitch.athletes[0].stance == &"stun", "From the second miss in a row the player staggers (%s, %s)" % [once, screen.pitch.athletes[0].stance])
	me.whiffs = 0
	me.stun = 0
	# The kick's look-ahead did not see the goal; the defender then got a touch to it.
	screen.stats[0].shots = 1
	screen.tally.kick_missed[0] = true
	sim.last_kick_style = &"drive"
	sim.touch_style = &"drive"
	sim.last_touch = 0
	sim.players[1].feet = Vector2(550, FLOOR)
	sim.ball = Vector2(500, sim.players[1].head().y - 25.0)
	sim.velocity = Vector2(640, 0)
	for tick in 40:
		sim.step(0, 0)
		if sim.phase == Phase.GOAL:
			break
	check(sim.score[0] == 1 and screen.stats[0].on_target == 1 and screen.stats[1].own_goals == 0,
			"A deflected goal is a shot on target and no own goal (%s)" % [screen.stats[0]])
	check(screen.goal_line().begins_with(FootballVersusScreen.YOU) and "phản lưới" not in screen.goal_line(), "The banner names the scorer: %s" % screen.goal_line())
	screen.queue_free()
	await process_frame
