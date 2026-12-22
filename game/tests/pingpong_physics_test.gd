extends SceneTreeTest
## godot --headless --path game --script res://tests/pingpong_physics_test.gd
## The table-tennis ball and paddle (PD-104): the input as a whole number, a dropped ball, energy, the net, the
## table's rim, sides and underside, the floor, the wall, a stroke from beyond the table's end, a serve by a swing (over the net, onto the far half, deeper when harder), no ball passing through a fast
## paddle, the ball going the way the swing is seen to go, the same swing at 30 and at 60 pointer samples a second, repeatability, the snapshot, mirrored play and
## the time of a tick.

const PARAMS: PingpongParams = preload("res://data/minigames/pingpong/match.tres")
const DT := PingpongSim.DT
## A paddle parked out of the way.
var _idle := PingpongInput.pack(0.0, 2.2)


func run_tests() -> void:
	_input()
	_drop()
	_energy()
	_net()
	_rim()
	_solid()
	_floor()
	_beyond()
	_serve()
	_cover()
	_spin()
	_direction()
	_fast_swing()
	_frame_rates()
	_repeatable()
	_snapshot()
	_between()
	_mirror()
	_tick_time()
	check(true, "Ran to the end")


## The input of a paddle that waits at `from` (depth) for `wait` ticks and then swings toward the net at `speed`
## m/s, `side` m/s to its right, sampled every `every` ticks.
func _swing(tick: int, speed: float, side: float = 0.0, x: float = 0.0, wait: int = 6, every: int = 1,
		from: float = 1.7) -> int:
	var sampled := tick - posmod(tick, every)
	var moving := maxf(sampled - wait, 0.0) * DT
	return PingpongInput.pack(x + side * moving, maxf(from - speed * moving, 0.3), tick == 0)


## Plays a serve of seat 0 with that swing; the match after `ticks` ticks, or at the first point.
func _served(speed: float, side: float = 0.0, x: float = 0.0, every: int = 1, ticks: int = 400) -> PingpongMatch:
	var game := PingpongMatch.new(PARAMS)
	for tick in ticks:
		game.step(_swing(tick, speed, side, x, 6, every), _idle if tick > 0 else _idle | PingpongInput.FRESH)
		if game.phase == PingpongMatch.Phase.POINT:
			break
	return game


## The first bounce on the far half of a serve with that swing: [x, z], its ball speed just off the paddle in [2]
## and its bounces on the server's half before that in [3].
func _first_bounce(speed: float, side: float = 0.0, every: int = 1, from: float = 1.7) -> Array:
	var game := PingpongMatch.new(PARAMS)
	var off_paddle := 0.0
	var own := 0
	for tick in 400:
		game.step(_swing(tick, speed, side, 0.0, 6, every, from), _idle if tick > 0 else _idle | PingpongInput.FRESH)
		var events := game.sim.events
		for at in range(0, events.size(), PingpongSim.EVENT_SIZE):
			if events[at] == PingpongSim.Event.PADDLE:
				off_paddle = Vector2(game.sim.velocity.x, game.sim.velocity.z).length()
			if events[at] == PingpongSim.Event.TABLE and events[at + 1] == 0:
				own += 1
			elif events[at] == PingpongSim.Event.TABLE:
				return [game.sim.position.x, game.sim.position.z, off_paddle, own]
		if game.phase == PingpongMatch.Phase.POINT:
			break
	return [0.0, 99.0, off_paddle, own]


func _input() -> void:
	for point: Vector2 in [Vector2(0, 0.15), Vector2(-1.2, 2.2), Vector2(0.762, 1.37), Vector2(1.234, 0.001)]:
		var packed := PingpongInput.pack(point.x, point.y)
		check(is_equal_approx(PingpongInput.x_of(packed), point.x) and is_equal_approx(PingpongInput.depth_of(packed), point.y)
				and not PingpongInput.is_fresh(packed), "Input %s comes back on its millimetre" % point)
	check(PingpongInput.is_fresh(PingpongInput.pack(0.1, 1.0, true)), "The fresh bit is kept")
	check(PingpongInput.pack(9.0, 9.0) >> 25 == 0 and PingpongInput.pack(-9.0, -9.0) >= 0, "An input fits its 25 bits")
	var paddle := PingpongPaddle.new(1, PARAMS)
	paddle.apply(PingpongInput.pack(0.3, 1.0, true))
	check(paddle.position.is_equal_approx(Vector3(-0.3, PARAMS.plane_y(1.0), -1.0)), "Seat 1 is seat 0 turned half a turn")
	paddle.apply(PingpongInput.pack(0.3, 1.0, true))
	check(paddle.velocity == Vector3.ZERO, "A fresh pointer is not a swing")


func _drop() -> void:
	var sim := PingpongSim.new(PARAMS)
	sim.place(Vector3(0.2, 0.3 + PARAMS.ball_radius, 0.7))
	var bounced := false
	var top := 0.0
	for tick in 120:
		sim.step([])
		if not bounced:
			bounced = sim.events.size() > 0 and sim.events[0] == PingpongSim.Event.TABLE
			if bounced:
				check_eq(sim.events[1], 0, "A bounce at z > 0 is on seat 0's half")
				check(sim.hits.size() == PingpongSim.HIT_SIZE and sim.hits[4] > 1.5, "The bounce is heard, as hard as it fell")
		elif sim.events.size() > 0:
			break
		else:
			top = maxf(top, sim.position.y - PARAMS.ball_radius)
	check(bounced, "A dropped ball bounces on the table")
	# The standard: dropped from 30 cm, a ball comes back up 23 to 26 cm.
	check(top > 0.21 and top < 0.27, "Dropped from 30 cm it comes back up about 24 cm (got %.3f)" % top)
	check(is_equal_approx(sim.position.x, 0.2) and is_equal_approx(sim.position.z, 0.7), "A straight drop stays in place")


func _energy() -> void:
	var sim := PingpongSim.new(PARAMS)
	sim.place(Vector3(-0.5, 0.4, 1.2))
	sim.velocity = Vector3(1.5, 1.0, -4.0)
	var energy := sim.energy()
	var grew := 0.0
	for tick in 600:
		sim.step([])
		grew = maxf(grew, sim.energy() - energy)
		energy = sim.energy()
		if sim.gone:
			break
	check(grew < 0.0005, "The ball's energy never grows in flight or in a bounce (worst %.6f)" % grew)
	check(sim.gone, "A ball left alone comes to rest or leaves")
	# Nor does a bounce give a spinning ball more than it came with, however it turns.
	grew = 0.0
	for speed: float in [1.0, 4.0, 8.0]:
		for top: float in [-200.0, -80.0, 80.0, 200.0]:
			for side: float in [-200.0, 0.0, 200.0]:
				sim.velocity = Vector3(0.5, -1.5, -speed)
				sim.spin = Vector3(top, 0.0, side)
				energy = sim.energy()
				var after := sim.rebound(sim.velocity, sim.spin)
				sim.velocity = after[0]
				sim.spin = after[1]
				grew = maxf(grew, sim.energy() - energy)
	check(grew < 0.0005, "Spin gives a bounce no energy from nowhere (worst %.4f)" % grew)


func _net() -> void:
	var sim := PingpongSim.new(PARAMS)
	sim.place(Vector3(0.0, 0.08, 0.5))
	sim.velocity = Vector3(0.0, 0.0, -5.0)
	var met := false
	for tick in 60:
		sim.step([])
		for at in range(0, sim.events.size(), PingpongSim.EVENT_SIZE):
			met = met or sim.events[at] == PingpongSim.Event.NET
		check(sim.position.z > 0.0, "A ball into the net stays on its side (tick %d)" % tick)
	check(met, "The net is met and told")
	sim.place(Vector3(0.0, PARAMS.net_height + 0.1, 0.5))
	sim.velocity = Vector3(0.0, 1.0, -5.0)
	for tick in 20:
		sim.step([])
	check(sim.position.z < 0.0, "A ball over the net flies on")
	sim.place(Vector3(PARAMS.half_width() + PARAMS.net_overhang + 0.1, 0.05, 0.5))
	sim.velocity = Vector3(0.0, 1.0, -5.0)
	for tick in 20:
		sim.step([])
	check(sim.position.z < 0.0, "A ball round the net's post flies on")


## The events of a ball from `at` at `speed` for `ticks` ticks, and its places in `path`.
func _fly(at: Vector3, speed: Vector3, ticks: int, path: Array[Vector3] = [], turning := Vector3.ZERO) -> Array[int]:
	var sim := PingpongSim.new(PARAMS)
	sim.place(at)
	sim.velocity = speed
	sim.spin = turning
	var kinds: Array[int] = []
	for tick in ticks:
		sim.step([])
		path.append(sim.position)
		for event in range(0, sim.events.size(), PingpongSim.EVENT_SIZE):
			kinds.append(sim.events[event])
	return kinds


## An edge ball counts as a bounce and is thrown outward; the side and the underside only turn the ball away.
func _rim() -> void:
	var r := PARAMS.ball_radius
	var end := PARAMS.half_length()
	var path: Array[Vector3] = []
	var kinds := _fly(Vector3(0.2, 0.3, end + r * 0.6), Vector3.ZERO, 40, path)
	check(kinds.size() > 0 and kinds[0] == PingpongSim.Event.TABLE, "A ball falling on the end's rim bounces on the table (%s)" % [kinds])
	check(path[-1].z > end + 0.05, "Which throws it outward (%.3f)" % path[-1].z)
	kinds = _fly(Vector3(-PARAMS.half_width() - r * 0.5, 0.3, -0.6), Vector3.ZERO, 40, path)
	check(kinds.size() > 0 and kinds[0] == PingpongSim.Event.TABLE and path[-1].x < -PARAMS.half_width() - 0.05, "So does the side's")
	kinds = _fly(Vector3(0.0, 0.3, end + r * 1.3), Vector3.ZERO, 30, path)
	check(not PingpongSim.Event.TABLE in kinds, "A ball a hair beside the table falls past it")
	path.clear()
	kinds = _fly(Vector3(0.0, -0.04, end + 0.3), Vector3(0.0, 0.3, -4.0), 30, path)
	check(not PingpongSim.Event.TABLE in kinds, "A ball into the end of the table has not bounced on it")
	check(path.all(func(at: Vector3) -> bool: return at.z > end), "And comes back off it")
	path.clear()
	kinds = _fly(Vector3(0.0, -0.5, 0.7), Vector3(0.0, 4.0, 0.0), 30, path)
	check(not PingpongSim.Event.TABLE in kinds and path.all(func(at: Vector3) -> bool: return at.y < -PARAMS.table_thickness),
			"A ball from under the table does not come up through it")


## No ball gets into the table or through the net, wherever and however fast it flies.
func _solid() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var half := Vector3(PARAMS.half_width(), PARAMS.table_thickness, PARAMS.half_length())
	var inside := 0
	var through := 0
	var restless := 0
	for shot in 1500:
		var from := Vector3(rng.randf_range(-1.3, 1.3), rng.randf_range(-0.5, 0.8), rng.randf_range(-2.2, 2.2))
		if from.y < 0.03 and absf(from.x) < half.x + 0.03 and absf(from.z) < half.z + 0.03:
			continue
		var sim := PingpongSim.new(PARAMS)
		sim.place(from)
		sim.velocity = Vector3(rng.randf_range(-4.0, 4.0), rng.randf_range(-7.0, 7.0), rng.randf_range(-9.0, 9.0))
		sim.spin = Vector3(rng.randf_range(-200.0, 200.0), rng.randf_range(-200.0, 200.0), 0.0)
		for tick in 240:
			var before := sim.position
			sim.step([])
			var now := sim.position
			if absf(now.x) < half.x and absf(now.z) < half.z and now.y < 0.0 and now.y > -half.y:
				inside += 1
			for level: float in [0.0, -half.y]:
				if (before.y - level) * (now.y - level) < 0.0:
					var at := before.lerp(now, (before.y - level) / (before.y - now.y))
					inside += int(absf(at.x) < half.x and absf(at.z) < half.z)
			if before.z * now.z < 0.0:
				var at := before.lerp(now, before.z / (before.z - now.z))
				through += int(at.y > 0.0 and at.y < PARAMS.net_height - 0.01 and absf(at.x) < half.x + PARAMS.net_overhang)
			restless += int(not now.is_finite() or now.length() > 8.0)
	check_eq(inside, 0, "No ball gets into the table or through its top")
	check_eq(through, 0, "Nor through the net")
	check_eq(restless, 0, "And none flies off for good")


## A ball struck low from beyond the end of the table goes up over that end, not through it.
func _beyond() -> void:
	var sim := PingpongSim.new(PARAMS)
	for at: Vector3 in [Vector3(0.0, 0.05, 1.7), Vector3(0.2, -0.05, 1.8), Vector3(0.0, -0.2, 1.7), Vector3(0.0, -0.2, 2.0)]:
		for swing: float in [1.0, 2.0, 4.0, 8.0]:
			var off := sim.stroke(0, at, Vector3(0.0, -1.0, 2.5), Vector3.ZERO, Vector3(0.0, 0.0, -swing))
			var path: Array[Vector3] = []
			_fly(at, off[0], 40, path, off[1])
			check(path.any(func(place: Vector3) -> bool: return place.z < PARAMS.half_length() - 0.1 and place.y > 0.0),
					"Struck at %s with %.0f m/s it comes over the end of the table" % [at, swing])
	# High enough already, it is not lifted over the other end.
	var hard := sim.stroke(0, Vector3(0.0, 0.0, 1.45), Vector3(0.0, -1.0, 2.5), Vector3.ZERO, Vector3(0.0, 0.0, -9.0))
	var low := sim.stroke(0, Vector3(0.0, 0.0, 1.36), Vector3(0.0, -1.0, 2.5), Vector3.ZERO, Vector3(0.0, 0.0, -9.0))
	check(absf(hard[0].y - low[0].y) < 0.3, "A drive from just behind the table is lifted as one from over it (%.1f and %.1f m/s)"
			% [hard[0].y, low[0].y])


func _floor() -> void:
	var sim := PingpongSim.new(PARAMS)
	sim.place(Vector3(1.5, 0.2, 0.5))
	var kinds: Array[int] = []
	for tick in 600:
		sim.step([])
		for at in range(0, sim.events.size(), PingpongSim.EVENT_SIZE):
			kinds.append(sim.events[at])
	check(kinds.size() > 1 and kinds[0] == PingpongSim.Event.FLOOR, "A ball beside the table falls to the floor")
	check(sim.gone and is_equal_approx(sim.position.y, -PARAMS.table_height + PARAMS.ball_radius), "And comes to rest on it")
	sim.place(Vector3(0.0, 0.3, 0.5))
	sim.velocity = Vector3(0.0, 6.0, 12.0)
	var out := 0
	var farthest := 0.0
	for tick in 900:
		sim.step([])
		farthest = maxf(farthest, Vector2(sim.position.x, sim.position.z).length())
		for at in range(0, sim.events.size(), PingpongSim.EVENT_SIZE):
			out += int(sim.events[at] == PingpongSim.Event.OUT)
	check(out > 0 and farthest < PARAMS.out_distance + 0.2, "A ball hit out of the hall meets its wall (%.2f m)" % farthest)
	check(sim.gone and is_equal_approx(sim.position.y, -PARAMS.table_height + PARAMS.ball_radius),
			"And drops to rest on the floor, not in the air")


func _serve() -> void:
	var waiting := PingpongMatch.new(PARAMS)
	for tick in 30:
		waiting.step(PingpongInput.pack(0.4, 1.8, tick == 0), _idle)
	check_eq(waiting.phase, PingpongMatch.Phase.SERVE, "The ball waits for the serve")
	check(is_equal_approx(waiting.sim.position.x, 0.4) and is_equal_approx(waiting.sim.position.z, PARAMS.serve_depth)
			and is_equal_approx(waiting.sim.position.y, PARAMS.serve_height), "Over the server's half, beside the paddle")
	for tick in 30:
		waiting.step(PingpongInput.pack(-1.1, 1.8), _idle)
	check(is_equal_approx(waiting.sim.position.x, -PARAMS.serve_reach_x), "It follows the paddle no further than its reach")
	for tick in 60:
		waiting.step(PingpongInput.pack(0.0, 1.8 - 0.0005 * tick), PingpongInput.pack(0.0, PARAMS.serve_depth - 0.3))
	check_eq(waiting.phase, PingpongMatch.Phase.SERVE, "A paddle creeping, and the other seat's paddle, do not serve")

	var depths: Array[float] = []
	for speed: float in [2.0, 4.0, 6.0, 8.0]:
		var crossing := PingpongMatch.new(PARAMS)
		var over := -1.0
		for tick in 200:
			var before := crossing.sim.position
			crossing.step(_swing(tick, speed), _idle if tick > 0 else _idle | PingpongInput.FRESH)
			if before.z > 0.0 and crossing.sim.position.z <= 0.0:
				over = crossing.sim.position.y - PARAMS.ball_radius - PARAMS.net_height
				break
		check(over > 0.02 and over < 0.3, "A serve swung at %.1f m/s clears the net (by %.3f m)" % [speed, over])
		var bounce := _first_bounce(speed)
		depths.append(-float(bounce[1]))
		check_eq(bounce[3], 1, "After one bounce on the server's half")
		check(float(bounce[1]) < 0.0 and absf(float(bounce[0])) < 0.05, "And comes down straight on the far half (%s)" % [bounce])
	check(depths[0] < depths[1] and depths[1] < depths[2] and depths[1] < depths[3],
			"The harder the swing, the deeper the ball lands (%s)" % [depths])
	check(depths[3] < PARAMS.half_length(), "Every serve lands on the table")
	var right := _first_bounce(3.0, 0.5)
	var left := _first_bounce(3.0, -0.5)
	check(float(right[0]) > 0.15 and float(left[0]) < -0.15, "A swing to the side sends the ball to that side (%s, %s)" % [right, left])
	check(is_equal_approx(float(right[0]), -float(left[0])), "And as far to the left as to the right")

	var served := _served(2.0)
	check_eq(served.phase, PingpongMatch.Phase.POINT, "A serve nobody returns ends the rally")
	check(served.score == [1, 0] and served.stats[0].winners == 1 and served.stats[0].strokes == 1, "For the server")


## The paddle meets the ball it covers as its seat sees it.
func _cover() -> void:
	for seat in 2:
		var turn := 1.0 if seat == 0 else -1.0
		for ball: Vector3 in [Vector3(0.3, 0.12, 1.2), Vector3(-0.5, 0.3, 0.9), Vector3(0.1, 0.05, 1.5)]:
			var at := Vector3(ball.x * turn, ball.y, ball.z * turn)
			var cover := PARAMS.cover_point(seat, at)
			var pad := PARAMS.seat_point(seat, cover.x, cover.y)
			var eye := PARAMS.sight(seat)
			var seen := eye + (at - eye) * ((pad.z - eye.z) / (at.z - eye.z))
			check(seen.distance_to(pad) < 0.01 or absf(absf(cover.y - ball.z) - PARAMS.hit_reach * 0.8) < 0.001,
					"Seat %d's paddle at its cover point has the ball %s in its middle (%s, %s)" % [seat, ball, seen, pad])
			check(absf(cover.y - ball.z) <= PARAMS.hit_reach, "No further from the ball than it reaches")
	# A ball flying at seat 0: a still paddle that covers it sends it back, one a paddle's width aside lets it by.
	for aside: float in [0.0, 0.06, 0.3]:
		var sim := PingpongSim.new(PARAMS)
		var paddle := PingpongPaddle.new(0, PARAMS)
		sim.place(Vector3(0.2, 0.25, 0.3))
		sim.velocity = Vector3(0.0, 0.3, 3.0)
		sim.hitter = 1
		var struck := false
		for tick in 60:
			var cover := PARAMS.cover_point(0, sim.position)
			paddle.apply(PingpongInput.pack(cover.x + aside, 1.3, tick == 0))
			sim.step([paddle])
			struck = struck or sim.hitter == 0
		check_eq(struck, aside < 0.1, "A paddle %.2f m beside the ball as seen %s" % [aside, "strikes it" if aside < 0.1 else "lets it by"])


## The swing leaves its spin on the ball, and the spin bends its flight and its bounce.
func _spin() -> void:
	var sim := PingpongSim.new(PARAMS)
	var at := Vector3(0.0, 0.2, 1.3)
	var coming := Vector3(0.0, -0.5, 3.0)
	var r := PARAMS.ball_radius
	var plain := sim.stroke(0, at, coming, Vector3.ZERO, Vector3(0.0, 0.0, -2.0))
	check(plain[1] == Vector3.ZERO and plain[0].z < 0.0, "A gentle straight swing leaves no spin")
	# Sidespin: the ball goes the way of the swing and curves back against it.
	var side := sim.stroke(0, at, coming, Vector3.ZERO, Vector3(2.0, 0.0, -4.0))
	check(side[0].x > 0.5 and side[1].y > 20.0, "A swing to the right sends the ball right, with sidespin (%s)" % [side])
	var curved := sim.landing(at, side[0], side[1])
	var straight := sim.landing(at, side[0])
	check(curved.x > 0.0 and curved.x < straight.x - 0.1, "Which curves it back in (%.2f, without spin %.2f)" % [curved.x, straight.x])
	var other := sim.stroke(1, -at * Vector3(1, -1, 1), -coming * Vector3(1, -1, 1), Vector3.ZERO, Vector3(-2.0, 0.0, 4.0))
	check(other[0].is_equal_approx(side[0] * Vector3(-1, 1, -1)) and other[1].is_equal_approx(side[1] * Vector3(-1, 1, -1)),
			"Seat 1's stroke is seat 0's turned half a turn (%s)" % [other])
	# Topspin: the ball dips, and shoots forward off the table.
	var hard := sim.stroke(0, at, coming, Vector3.ZERO, Vector3(0.0, 0.0, -7.0))
	check(hard[1].x < -20.0, "A hard forward swing leaves topspin (%s)" % hard[1])
	check(-sim.landing(at, hard[0], hard[1]).y < -sim.landing(at, hard[0]).y - 0.05, "Which brings the ball down sooner")
	var falling := Vector3(0.0, -1.5, -5.0)
	check(sim.rebound(falling, hard[1])[0].z < sim.rebound(falling, Vector3.ZERO)[0].z - 0.05, "And makes it shoot forward off the table")
	check(absf(sim.height_at_net(at, hard[0], hard[1]) - PARAMS.net_height - r - PARAMS.clear_hard) < 0.01, "The lift still takes it over the net")
	# Backspin: a paddle drawn back under a coming ball.
	var chop := sim.stroke(0, at, coming, Vector3.ZERO, Vector3(0.0, 0.0, 1.5))
	check(chop[1].x > 20.0, "A paddle drawn back leaves backspin (%s)" % chop[1])
	check(sim.rebound(Vector3(0.0, -1.5, -3.0), chop[1])[0].z > sim.rebound(Vector3(0.0, -1.5, -3.0), Vector3.ZERO)[0].z + 0.05,
			"Which holds the ball back off the table")
	var most := sim.stroke(0, at, coming, Vector3.ZERO, Vector3(9.0, 0.0, -9.0))
	check(absf(most[1].y) <= PARAMS.spin_cap and absf(most[1].x) <= PARAMS.spin_cap, "Spin is capped")
	# A ball that comes with sidespin leaves a still paddle sideways.
	var kicked := sim.stroke(0, at, coming, Vector3(0.0, 100.0, 0.0), Vector3.ZERO)
	check(kicked[0].x < -0.2, "Sidespin on the coming ball turns it off the paddle (%s)" % kicked[0])
	var flying := PingpongSim.new(PARAMS)
	flying.place(at)
	flying.velocity = side[0]
	flying.spin = side[1]
	var again := PingpongSim.new(PARAMS)
	again.restore(flying.snapshot())
	check(again.spin == side[1], "A snapshot keeps the spin")


func _fast_swing() -> void:
	for speed: float in [8.0, 15.0, 40.0]:
		var game := PingpongMatch.new(PARAMS)
		var struck := false
		for tick in 40:
			game.step(_swing(tick, speed), _idle)
			struck = struck or game.phase != PingpongMatch.Phase.SERVE
		check(struck, "A paddle swung at %.0f m/s does not pass through the ball" % speed)
		check(game.paddles[0].velocity.length() <= PARAMS.paddle_speed_cap + 0.001, "And its speed is capped")


func _frame_rates() -> void:
	# The swing starts well behind the ball, as a hand's does, so that it is in its stride at the ball.
	for speed: float in [3.5, 4.5]:
		var smooth := float(_first_bounce(speed, 0.0, 1, 2.2)[2])
		var coarse := float(_first_bounce(speed, 0.0, 2, 2.2)[2])
		check(smooth > 0.0 and absf(coarse - smooth) / smooth < 0.12,
				"A %.1f m/s swing sampled 30 times a second strikes as hard as at 60 (%.2f, %.2f)" % [speed, coarse, smooth])


## A rally of two scripted seats, as inputs for `ticks` ticks.
func _script(ticks: int) -> Array[PackedInt32Array]:
	var inputs: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
	for tick in ticks:
		var wave := sin(tick * 0.11)
		inputs[0].append(PingpongInput.pack(0.3 * wave, 1.3 - 0.5 * sin(tick * 0.23), tick == 0))
		inputs[1].append(PingpongInput.pack(0.2 * cos(tick * 0.07), 1.2 + 0.4 * sin(tick * 0.19), tick == 0))
	return inputs


func _repeatable() -> void:
	var inputs := _script(900)
	var first := PingpongMatch.new(PARAMS)
	var second := PingpongMatch.new(PARAMS)
	for tick in 900:
		first.step(inputs[0][tick], inputs[1][tick])
		second.step(inputs[0][tick], inputs[1][tick])
	check(first.snapshot() == second.snapshot(), "The same inputs give the same match")
	check(first.stats[0].strokes + first.stats[1].strokes > 2, "And the script does play (%s)" % [first.stats])


func _snapshot() -> void:
	var inputs := _script(900)
	var game := PingpongMatch.new(PARAMS)
	for tick in 300:
		game.step(inputs[0][tick], inputs[1][tick])
	var kept := game.snapshot()
	for tick in range(300, 900):
		game.step(inputs[0][tick], inputs[1][tick])
	var end := game.snapshot()
	check(kept != end, "The match moved on")
	var copy := PingpongMatch.new(PARAMS)
	copy.restore(kept)
	check(copy.snapshot() == kept, "A snapshot restores to itself")
	for tick in range(300, 900):
		copy.step(inputs[0][tick], inputs[1][tick])
	check(copy.snapshot() == end, "A restored match plays on as the first one did")
	# Also from the middle of a swing at the ball, and with nothing left of it once the ball is struck.
	var same := true
	var strokes := 0
	var clean := true
	game = PingpongMatch.new(PARAMS)
	for tick in 900:
		copy = PingpongMatch.new(PARAMS)
		copy.restore(game.snapshot())
		game.step(inputs[0][tick], inputs[1][tick])
		copy.step(inputs[0][tick], inputs[1][tick])
		same = same and copy.snapshot() == game.snapshot() and copy.sim.hits == game.sim.hits
		if not game.sim.hits.is_empty() and int(game.sim.hits[0]) == PingpongSim.Event.PADDLE:
			strokes += 1
			clean = clean and game.sim._off == PackedFloat32Array([PingpongSim.OFF_AWAY, PingpongSim.OFF_AWAY])
	end = game.snapshot()
	check(same and strokes > 2, "Restored at any tick it steps the same (%d strokes)" % strokes)
	check(clean, "A stroke forgets how near the paddles came")
	var twin := PingpongMatch.new(PARAMS)
	twin.copy_state_from(game)
	twin.step(_idle, _idle)
	check(twin.tick == game.tick + 1 and game.snapshot() == end, "A copy plays on without touching the match")


## The ball drawn within a tick goes through what it met, and is not drawn on its way to a new serve.
func _between() -> void:
	var sim := PingpongSim.new(PARAMS)
	var r := PARAMS.ball_radius
	var from := Vector3(0.0, 0.05, 1.0)
	var to := Vector3(0.0, 0.05, 0.9)
	for floor_y: float in [0.0, -PARAMS.table_height]:
		var kind := PingpongSim.Event.TABLE if floor_y == 0.0 else PingpongSim.Event.FLOOR
		var drop := Vector3(0.0, floor_y, 0.0)
		var met := PackedFloat32Array([kind, 0.0, floor_y, 0.95, 1.0])
		var middle := sim.between(from + drop, to + drop, met, 0.5) - drop
		check(middle.is_equal_approx(Vector3(0.0, r, 0.95)), "A bounce is drawn where the ball touches (%s)" % middle)
	check(sim.between(from, to, PackedFloat32Array(), 0.5).is_equal_approx((from + to) * 0.5), "Else straight on")
	check_eq(sim.between(from, from + Vector3.BACK, PackedFloat32Array(), 0.1), from + Vector3.BACK, "A ball put elsewhere is there at once")


func _mirror() -> void:
	var inputs := _script(900)
	var game := PingpongMatch.new(PARAMS, 0)
	var turned := PingpongMatch.new(PARAMS, 1)
	var same := true
	for tick in 900:
		game.step(inputs[0][tick], inputs[1][tick])
		turned.step(inputs[1][tick], inputs[0][tick])
		same = same and turned.sim.position == game.sim.position * Vector3(-1, 1, -1) \
				and turned.sim.velocity == game.sim.velocity * Vector3(-1, 1, -1)
	check(same, "With the seats swapped the ball flies the same match turned half a turn")
	check(turned.score == [game.score[1], game.score[0]], "And the score is swapped")


func _tick_time() -> void:
	var inputs := _script(900)
	var game := PingpongMatch.new(PARAMS)
	var worst := 0
	var start := Time.get_ticks_usec()
	for tick in 900:
		var before := Time.get_ticks_usec()
		game.step(inputs[0][tick], inputs[1][tick])
		worst = maxi(worst, Time.get_ticks_usec() - before)
	var mean := (Time.get_ticks_usec() - start) / 900.0
	print("pingpong tick: mean %.1f us, worst %d us" % [mean, worst])
	check(mean < 300.0, "A tick takes well under a millisecond on average (%.1f us)" % mean)
	check(worst < 8000, "And the slowest one, a stroke with its lift solved, stays under half a frame (%d us)" % worst)


## The ball goes the way the swing goes as its seat sees it.
func _direction() -> void:
	var sim := PingpongSim.new(PARAMS)
	var coming := Vector3(0.0, -0.5, 3.0)
	var eye := PARAMS.sight(0)
	for x: float in [-0.6, 0.0, 0.6]:
		var at := Vector3(x, 0.25, 1.5)
		# Straight up the screen: away from the eye along its line to the paddle (PingpongCamera's own pointer is
		# checked in pingpong_view_test).
		var up := (at - eye).normalized() * 4.0
		check(absf(sim.seen_across(0, at, up)) < 0.15, "From x %.1f a swing up the screen is seen going straight (%.2f)" % [x, sim.seen_across(0, at, up)])
		var out := sim.stroke(0, at, coming, Vector3.ZERO, up)
		check(absf(out[0].x) < 0.15 and absf(out[1].y) < 5.0, "And sends the ball straight down the table, without sidespin (%s)" % [out])
		var left := sim.stroke(0, at, coming, Vector3.ZERO, up + Vector3(-2.0, 0.0, 0.0))
		var right := sim.stroke(0, at, coming, Vector3.ZERO, up + Vector3(2.0, 0.0, 0.0))
		var lands_left := sim.landing(at, left[0], left[1]).x
		var lands_right := sim.landing(at, right[0], right[1]).x
		check(left[0].x < -0.5 and lands_left < x - 0.2, "From x %.1f a swing from right to left sends the ball left (lands %.2f)" % [x, lands_left])
		check(right[0].x > 0.5 and lands_right > x + 0.2, "And one from left to right sends it right (lands %.2f)" % lands_right)
		var swing := Vector3(2.0, 0.0, -4.0)
		check(absf(sim.across_for(0, at, sim.seen_across(0, at, swing), -swing.z) - swing.x) < 0.001, "across_for is seen_across the other way round")
	# More lean, further to the side; sidespin bends the ball back a little, never across its line.
	var at := Vector3(0.0, 0.25, 1.5)
	var before := 0.0
	var steady := true
	for side: float in [0.5, 1.0, 2.0, 3.0]:
		var out := sim.stroke(0, at, coming, Vector3.ZERO, Vector3(side, 0.0, -4.0))
		var curved := sim.landing(at, out[0], out[1]).x
		var plain := sim.landing(at, out[0]).x
		steady = steady and curved > before + 0.05 and curved <= plain and plain - curved <= 0.25 * plain
		before = curved
	check(steady, "A swing that leans more lands further to the side, and its spin takes at most a quarter of that off")
	var across := sim.stroke(0, at, coming, Vector3.ZERO, Vector3(-3.0, 0.0, 0.0))
	check(across[0].x < -1.0 and across[0].z < 0.0, "A swing straight across still sends the ball over, to that side (%s)" % [across])
	var mirrored := sim.stroke(1, at * Vector3(-1, 1, -1), coming * Vector3(-1, 1, -1), Vector3.ZERO, Vector3(3.0, 0.0, 0.0))
	check(mirrored[0].is_equal_approx(across[0] * Vector3(-1, 1, -1)), "Seat 1 the same, turned half a turn")
	# A still paddle lets the ball keep some of its sideways speed; a swinging one does not.
	var slant := Vector3(1.0, -0.5, 3.0)
	var blocked := sim.stroke(0, at, slant, Vector3.ZERO, Vector3.ZERO)
	var struck := sim.stroke(0, at, slant, Vector3.ZERO, Vector3(0.0, 0.0, -3.0))
	check(blocked[0].x > 0.1 and absf(struck[0].x) < 0.01, "A block keeps some of the ball's own slant, a swing none (%.2f, %.2f)" % [blocked[0].x, struck[0].x])
	# The paddle's direction is that of its swing, whatever came before; its speed that of the swing.
	var paddle := PingpongPaddle.new(0, PARAMS)
	paddle.apply(PingpongInput.pack(0.0, 1.8, true))
	for tick in 8:
		paddle.apply(PingpongInput.pack(0.05 * (tick + 1), 1.8))
	check(paddle.velocity.x > 2.0, "A wind-up to the right is a paddle going right")
	for tick in PARAMS.speed_window + 1:
		paddle.apply(PingpongInput.pack(0.4 - 0.04 * (tick + 1), 1.8 - 0.05 * (tick + 1)))
	check(paddle.velocity.x < -1.5 and paddle.velocity.z < -2.0, "Then a swing to the left and forward is a paddle going left and forward (%s)" % paddle.velocity)
	paddle.apply(PingpongInput.pack(0.0, 2.0, true))
	for tick in 8:
		paddle.apply(PingpongInput.pack(0.12 * (tick + 1), 2.0))
	for tick in PARAMS.speed_window + 1:
		paddle.apply(PingpongInput.pack(0.96, 2.0 - 0.03 * (tick + 1)))
	check(absf(paddle.velocity.x) < 0.3 and paddle.velocity.length() < 3.2, "A move across at 7 m/s then a push at 1.8 is a push, not a smash (%s)" % paddle.velocity)
