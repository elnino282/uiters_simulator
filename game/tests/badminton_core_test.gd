extends SceneTreeTest
## godot --headless --path game --script res://tests/badminton_core_test.gd
## The badminton core (PD-074): the shuttle's flight, the net and the lines, the swing's window and grades, the shots
## by where the racket meets the shuttle, what comes first within a tick (racket, net or floor), the assists, the stamina, the slide, the serve, the scoring, mirrored play
## and repeatability.

const Keys = BadmintonPlayer.Action
const Phase = BadmintonMatch.Phase
const Grade = BadmintonMatch.Grade
const FLOOR := BadmintonMatch.FLOOR
const NET_X := BadmintonMatch.NET_X


func run_tests() -> void:
	_flight()
	_drag()
	_no_tunnelling()
	_net_and_tape()
	_floor_first()
	_net_first()
	_tape_once()
	_centre_line()
	_lines()
	_swing_window()
	_grades()
	_shots()
	_touch()
	_block()
	_reach_limits()
	_body()
	_strokes_differ()
	_near_the_net()
	_footwork()
	_face_height()
	_assists()
	_stamina()
	_slide()
	_slide_phase()
	_worn_swing()
	_whiff_reasons()
	_serve()
	_serve_edges()
	_held_through_serve()
	_awaited_verdict()
	_scoring()
	_possible_scores()
	_countdown()
	_mirror()
	_repeatable()
	check(true, "Ran to the end")


## A match in a rally with the shuttle held still at `rel` from seat 0's chest (facing right).
func _held(rel: Vector2, feet_x: float = 150.0, tuning: BadmintonParams = null) -> BadmintonMatch:
	var sim := BadmintonMatch.new(tuning if tuning != null else BadmintonMatch.PARAMS)
	sim.players[0].feet = Vector2(feet_x, FLOOR)
	sim.put_in_play(sim.players[0].chest() + rel, Vector2.ZERO, 1)
	return sim


## Steps up to `count` ticks with `keys` for seat 0, the shuttle pinned at `rel` from its chest, and stops on the tick
## seat 0 strikes it (or carries on with `through`).
func _swing_at(sim: BadmintonMatch, rel: Vector2, keys: int, count: int = 24, through: bool = false) -> Array:
	var seen := record(sim.event)
	for i in count:
		if sim.last_hitter != 0 and sim.phase == Phase.RALLY:
			sim.shuttle = sim.players[0].chest() + rel
			sim.velocity = Vector2.ZERO
		sim.step(keys if i == 0 else keys & ~Keys.SWING, 0)
		if sim.last_hitter == 0 and not through:
			break
	return seen


func _kinds(seen: Array, kind: StringName) -> int:
	return seen.filter(func(e: Array) -> bool: return e[0] == kind).size()


func _flight() -> void:
	var p := BadmintonMatch.PARAMS
	var at := Vector2(100, -4000)
	var speed := Vector2(960, 0)
	for i in 300:
		var next := BadmintonFlight.tick(at, speed, p)
		at = next[0]
		speed = next[1]
	check(absf(speed.y - p.shuttle_terminal) < 3.0, "The shuttle falls at its terminal speed (%.1f)" % speed.y)
	check(absf(speed.x) < 1.0 and at.x > 390.0 and at.x < 440.0, "The air stops a hard flat shot after some 315 px (%.1f)" % (at.x - 100))
	# The match flies the shuttle exactly as the predictions do.
	var sim := BadmintonMatch.new()
	sim.put_in_play(Vector2(120, 200), Vector2(900, -700), 0)
	var guess := BadmintonFlight.landing(sim.shuttle, sim.velocity, p, FLOOR)
	var path := BadmintonFlight.path(sim.shuttle, sim.velocity, p, FLOOR, 5)
	sim.step(0, 0)
	check_eq(sim.shuttle, path[0], "One tick of the match is one tick of BadmintonFlight")
	var steps := 1
	while sim.phase == Phase.RALLY and steps < 600:
		sim.step(0, 0)
		steps += 1
	check(absf(sim.landed_at.x - guess.x) < 0.5 and steps == int(guess.y), "landing() tells where and when the shuttle comes down")
	var row := BadmintonFlight.height_at(Vector2(120, 200), Vector2(900, -700), p, NET_X, FLOOR)
	check(row < BadmintonMatch.NET_TOP and row > 0.0, "height_at() gives the row at the net's line (%.1f)" % row)
	check(BadmintonFlight.height_at(Vector2(120, 200), Vector2(100, 0), p, NET_X, FLOOR) == INF, "A flight that comes down first never reaches the line")


## The air's drag grows with the square of the speed: a hard stroke loses most of its speed early, a harder one gains
## less and less length, the flight ends steeper than it began, and a tick is as good as many small steps.
func _drag() -> void:
	var p := BadmintonMatch.PARAMS
	var soft := Vector2(300, 0) - BadmintonFlight.tick(Vector2(100, 100), Vector2(300, 0), p)[1]
	var hard := Vector2(1200, 0) - BadmintonFlight.tick(Vector2(100, 100), Vector2(1200, 0), p)[1]
	check(hard.x > soft.x * 11.0, "Four times the speed meets some sixteen times the drag (%.1f against %.1f px/s a tick)" % [hard.x, soft.x])
	var speed := Vector2(2400, 0)
	var at := Vector2(0, -2000)
	var last := INF
	var slows := true
	for i in 30:
		var next := BadmintonFlight.tick(at, speed, p)
		at = next[0]
		speed = next[1]
		slows = slows and speed.x < last and speed.x > 0.0
		last = speed.x
		if i == 9:
			check(speed.x < 1200.0, "A 2400 px/s stroke has lost half its speed after 10 ticks (%.0f)" % speed.x)
	check(slows, "It slows on every tick and never turns back")
	var lengths := PackedFloat64Array()
	for power: float in [800.0, 1600.0, 3200.0]:
		lengths.append(BadmintonFlight.landing(Vector2(60, 200), Vector2(power, -power), p, FLOOR).x - 60.0)
	check(lengths[1] > lengths[0] and lengths[2] > lengths[1] and lengths[2] < lengths[0] * 2.5, "Four times the power is not even 2.5 times the length (%s)" % [lengths])
	for case: Array in [[Vector2(60, 200), Vector2(1900, -2300)], [Vector2(60, 200), Vector2(2200, -300)], [Vector2(230, 260), Vector2(300, -500)], [Vector2(200, 150), Vector2(2600, 500)]]:
		var from: Vector2 = case[0]
		var out: Vector2 = case[1]
		var here := from
		var v := out
		var tick := 0
		# A thousand steps a tick, plain Euler: the reference.
		var fine := 0.001 * BadmintonFlight.DT
		var worst := 0.0
		var x: float = from.x
		var y: float = from.y
		var vx: float = out.x
		var vy: float = out.y
		while here.y < FLOOR and tick < 200:
			var next := BadmintonFlight.tick(here, v, p)
			here = next[0]
			v = next[1]
			for i in 1000:
				var k := BadmintonFlight.drag(p) * sqrt(vx * vx + vy * vy)
				vx -= k * vx * fine
				vy += (p.shuttle_gravity - k * vy) * fine
				x += vx * fine
				y += vy * fine
			worst = maxf(worst, Vector2(x, y).distance_to(here))
			tick += 1
		check(worst < 6.0, "The flight from %s at %s stays with one of 1000 steps a tick (off by %.2f px in %d ticks)" % [from, out, worst, tick])
	var clear := BadmintonFlight.path(Vector2(80, 200), Vector2(1900, -2300), p, FLOOR, 400)
	var end := clear[clear.size() - 1] - clear[clear.size() - 3]
	check(rad_to_deg(atan2(end.y, end.x)) > 75.0, "A clear comes down almost straight (%.0f degrees)" % rad_to_deg(atan2(end.y, end.x)))


## Whatever its speed and angle, a shuttle meets the mesh, a racket and a body it flies through, and always comes down.
func _no_tunnelling() -> void:
	var p := BadmintonMatch.PARAMS
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var through := 0
	var missed := 0
	var lost := 0
	for i in 400:
		var sim := BadmintonMatch.new()
		var pace := rng.randf_range(300.0, 6000.0)
		# Through the mesh's middle, from somewhere near it.
		var from := Vector2(NET_X - rng.randf_range(2.0, 90.0), rng.randf_range(200.0, 300.0))
		sim.put_in_play(from, (Vector2(NET_X, rng.randf_range(254.0, 272.0)) - from).normalized() * pace, 0)
		if BadmintonFlight.trace(sim.shuttle, sim.velocity, p, FLOOR).z > BadmintonMatch.NET_TOP \
				and BadmintonFlight.trace(sim.shuttle, sim.velocity, p, FLOOR).z < BadmintonMatch.NET_TOP + BadmintonMatch.NET_DEPTH:
			for t in 300:
				sim.step(0, 0)
				if sim.phase != Phase.RALLY:
					break
			through += int(sim.landed_at.x > NET_X)
		lost += int(sim.phase == Phase.RALLY and sim.net_touched)
		# Through the middle of the racket's ring, in its window.
		var play := BadmintonMatch.new()
		play.players[0].feet = Vector2(170, FLOOR)
		_open_racket(play, 0)
		var aim := play.players[0].chest() + Vector2.from_angle(rng.randf_range(-1.8, 0.6)) * 45.0
		var way := Vector2.from_angle(rng.randf_range(2.4, 3.5))
		play.put_in_play(aim - way * pace * BadmintonFlight.DT * 0.5, way * pace, 1)
		play.step(0, 0)
		missed += int(play.last_hitter != 0)
	check_eq(through, 0, "No shuttle up to 6000 px/s goes through the mesh")
	check_eq(missed, 0, "None goes through a racket in its window")
	check_eq(lost, 0, "None stays in the net")
	# Any rally ends by itself, in the court's picture.
	var stuck := 0
	for i in 200:
		var sim := BadmintonMatch.new()
		sim.put_in_play(Vector2(rng.randf_range(30.0, 610.0), rng.randf_range(20.0, 315.0)), Vector2.from_angle(rng.randf_range(-PI, PI)) * rng.randf_range(0.0, 5000.0), i % 2)
		var t := 0
		while sim.phase == Phase.RALLY and t < 400:
			sim.step(0, 0)
			t += 1
		stuck += int(sim.phase == Phase.RALLY or not is_finite(sim.landed_at.x) or sim.landed_at.y != FLOOR)
	check_eq(stuck, 0, "Every shuttle comes down within 400 ticks")


## A shuttle that touches a player whose racket is not on the way falls dead at its feet: the other seat's point.
func _body() -> void:
	for seat in 2:
		var side := 1.0 if seat == 0 else -1.0
		var flat := Vector2(-1500.0 * side, 0.0)
		# [what, height above the feet, what the player does, whether the body stops it]
		for case: Array in [["standing", 46.0, &"stand", true], ["standing, a shuttle over the head", 64.0, &"stand", false],
				["swinging on time", 46.0, &"swing", false], ["a spent swing", 46.0, &"spent", true]]:
			var sim := BadmintonMatch.new()
			var p := sim.players[seat]
			p.feet = _for_seat(seat, Vector2(150, FLOOR))
			sim.put_in_play(_for_seat(seat, Vector2(230, FLOOR - float(case[1]))), flat, 1 - seat)
			var seen := record(sim.event)
			if case[2] == &"spent":
				_open_racket(sim, seat)
				p.swing_tick = sim.params.windup_ticks + sim.params.active_ticks + 1
			for i in 90:
				var keys := Keys.SWING if case[2] == &"swing" and i == 0 else 0
				sim.step(keys if seat == 0 else 0, keys if seat == 1 else 0)
				if sim.phase != Phase.RALLY:
					break
			check_eq(_kinds(seen, &"body"), int(case[3]), "Seat %d %s: the shuttle %s the body" % [seat, case[0], "touches" if case[3] else "does not touch"])
			if case[3]:
				check(sim.point_reason == &"body" and sim.point_winner == 1 - seat and sim.score[1 - seat] == 1 and sim.stats[1 - seat][&"winners"] == 1,
						"Seat %d %s: the point is the other's (%s)" % [seat, case[0], sim.point_reason])
				check(absf(sim.landed_at.x - p.feet.x) < 40.0, "It falls at the feet (%.0f px away)" % absf(sim.landed_at.x - p.feet.x))
	# Dead is dead: neither player strikes it before it is down. And the striker's own body is never in the way.
	var dead := BadmintonMatch.new()
	dead.put_in_play(Vector2(200, FLOOR - 46), Vector2(-1500, 0), 1)
	var told := record(dead.event)
	for i in 90:
		dead.step(Keys.SWING if dead.touched_body >= 0 and i % 2 == 0 else 0, 0)
		if dead.phase != Phase.RALLY:
			break
	check(_kinds(told, &"body") == 1 and _kinds(told, &"hit") == 0 and dead.point_winner == 1, "After the touch nobody strikes it")
	check(dead.is_dead() and dead.forecast().dead, "The rally is told dead")
	var own := BadmintonMatch.new()
	own.put_in_play(Vector2(240, FLOOR - 50), Vector2(-1500, 0), 0)
	var own_seen := record(own.event)
	for i in 60:
		own.step(0, 0)
	check_eq(_kinds(own_seen, &"body"), 0, "Its own shuttle does not touch the striker")


## Each stroke has a speed, a height and a length of its own.
func _strokes_differ() -> void:
	var p := BadmintonMatch.PARAMS
	var flown := {}
	# [name, from the chest, keys, in the air]
	for case: Array in [[&"clear", Vector2(-37, -37), 0, false], [&"high", Vector2(0, -53), Keys.LEFT, false], [&"drive", Vector2(0, -53), 0, false],
			[&"drop", Vector2(0, -53), Keys.RIGHT, false], [&"lift", Vector2(36, 39), 0, false], [&"net_shot", Vector2(36, 39), Keys.RIGHT, false],
			[&"jump_smash", Vector2(38, -38), 0, true]]:
		var sim := BadmintonMatch.new()
		var feet := Vector2(230.0 if case[0] == &"net_shot" else 150.0, FLOOR - (50.0 if case[3] else 0.0))
		sim.players[0].feet = feet
		sim.players[0].previous = case[2]
		var at := sim.players[0].chest() + (case[1] as Vector2)
		sim.put_in_play(at, Vector2.ZERO, 1)
		sim._hit(0, at, case[1], false)
		var end := BadmintonFlight.trace(sim.shuttle, sim.velocity, p, FLOOR)
		var top := at.y
		for point: Vector2 in BadmintonFlight.path(sim.shuttle, sim.velocity, p, FLOOR, 400):
			top = minf(top, point.y)
		flown[case[0]] = {"speed": sim.hit_speed, "ticks": end.y, "past": end.x - NET_X, "top": top, "tape": BadmintonMatch.NET_TOP - end.z, "shot": sim.last_shot}
		check(is_equal_approx(sim.hit_speed, sim.velocity.length()), "The %s's speed is told (%.0f px/s, %.0f km/h)" % [case[0], sim.hit_speed, sim.hit_speed * BadmintonParams.KMH_PER_PX])
	check_eq([flown[&"clear"].shot, flown[&"high"].shot, flown[&"drive"].shot, flown[&"drop"].shot, flown[&"lift"].shot, flown[&"net_shot"].shot, flown[&"jump_smash"].shot],
			[&"clear", &"clear", &"drive", &"drop", &"lift", &"net_shot", &"jump_smash"], "Each is named for what it is")
	check(flown[&"jump_smash"].ticks < flown[&"drive"].ticks * 0.6 and flown[&"jump_smash"].ticks <= 26.0, "The smash is down first (%d ticks)" % flown[&"jump_smash"].ticks)
	check(flown[&"jump_smash"].speed > flown[&"drop"].speed * 3.0, "And many times faster than a drop")
	check(flown[&"drop"].past < 60.0 and flown[&"net_shot"].past < 60.0 and flown[&"net_shot"].tape < 20.0, "A drop and a net shot die just past the net, the net shot tight over the tape (%.0f px)" % flown[&"net_shot"].tape)
	check(flown[&"clear"].past > 180.0 and flown[&"clear"].top < 100.0 and flown[&"clear"].ticks > 70.0, "A clear is high, long and slow to come down (%s)" % [flown[&"clear"]])
	check(flown[&"high"].top < flown[&"drive"].top - 80.0 and flown[&"high"].past > 200.0, "Holding away from the net sends the same contact high and deep")
	check(flown[&"drive"].top > 150.0 and flown[&"drive"].ticks < flown[&"clear"].ticks * 0.7, "A drive stays low and quick (top row %.0f)" % flown[&"drive"].top)
	check(flown[&"lift"].top < 130.0 and flown[&"lift"].past > 180.0, "A lift goes up and to the back (%s)" % [flown[&"lift"]])


## However low and close to the net the contact, a stroke that is not Late goes over it, in ordinary speeds.
func _near_the_net() -> void:
	var p := BadmintonMatch.PARAMS
	var sim := BadmintonMatch.new()
	var into := 0
	var wild := 0
	var count := 0
	for x in range(240, 320, 6):
		for y in range(200, 315, 9):
			var at := Vector2(x, y)
			var under := y > 270
			# On the tip without the depth assist: it may fly out, but over the net.
			var early := sim._assisted(at, Vector2(p.lift_speed.x, -p.lift_speed.y), false)
			count += 1
			into += int(BadmintonFlight.trace(at, early, p, FLOOR).z > BadmintonMatch.NET_TOP)
			var speeds: Array[Vector2] = [sim._touch(at, under, Grade.EARLY), sim._touch(at, under, Grade.GOOD), sim._touch(at, under, Grade.PERFECT),
					sim._assisted(at, Vector2(p.lift_speed.x, -p.lift_speed.y), true), sim._placed(at, NET_X + p.block_depth, p.block_rise, p.net_clearance)]
			for speed in speeds:
				var flown := BadmintonFlight.trace(at, speed, p, FLOOR)
				count += 1
				into += int(flown.z > BadmintonMatch.NET_TOP or flown.x <= NET_X or flown.x > BadmintonMatch.LINE_RIGHT)
				wild += int(speed.length() > 4000.0)
	check(count > 800 and into == 0 and wild == 0, "From %d contacts at the net every one goes over and stays in (%d do not, %d too fast)" % [count, into, wild])


## Setting off, stopping and turning round; a player never leaves its side of the net.
func _footwork() -> void:
	var p := BadmintonMatch.PARAMS
	for seat in 2:
		var side := 1 if seat == 0 else -1
		var ahead := Keys.RIGHT if seat == 0 else Keys.LEFT
		var back := Keys.LEFT if seat == 0 else Keys.RIGHT
		var sim := BadmintonMatch.new()
		var p0 := sim.players[seat]
		var go := func(keys: int, count: int) -> void:
			for i in count:
				sim.put_in_play(_for_seat(seat, Vector2(500, 60)), Vector2.ZERO, seat)
				sim.step(keys if seat == 0 else 0, keys if seat == 1 else 0)
		go.call(ahead, 6)
		check_eq(p0.velocity.x * side, p.run_speed, "Seat %d is at full speed within 6 ticks" % seat)
		var at := p0.feet.x
		go.call(0, 4)
		check(p0.velocity.x == 0.0 and absf(p0.feet.x - at) < 10.0, "Seat %d stops within 4 ticks and 10 px (%.1f)" % [seat, absf(p0.feet.x - at)])
		go.call(ahead, 6)
		go.call(back, 7)
		check(p0.velocity.x * side < -p.run_speed * 0.5, "Seat %d turns round within 7 ticks (%.0f px/s)" % [seat, p0.velocity.x * side])
		go.call(ahead | Keys.JUMP, 90)
		check_eq(absf(p0.feet.x - NET_X), BadmintonMatch.NET_GAP, "Seat %d stops short of the net" % seat)


func _net_and_tape() -> void:
	# A fast shuttle aimed into the mesh never gets through, whatever the angle.
	var through := 0
	var faults := 0
	for row in range(252, 271, 3):
		for speed: Vector2 in [Vector2(960, 0), Vector2(1440, 200), Vector2(700, -60), Vector2(-960, 0), Vector2(-1440, 200)]:
			var sim := BadmintonMatch.new()
			var hitter := 0 if speed.x > 0 else 1
			sim.put_in_play(Vector2(NET_X - signf(speed.x) * 30.0, row), speed, hitter)
			var seen := record(sim.event)
			var crossed := false
			for i in 200:
				sim.step(0, 0)
				crossed = crossed or (sim.shuttle.x - NET_X) * speed.x > 0.0
				if sim.phase != Phase.RALLY:
					break
			through += int(crossed)
			faults += int(_kinds(seen, &"net") == 1 and sim.point_winner == 1 - hitter and sim.point_reason == &"net")
	check_eq(through, 0, "No shuttle aimed into the mesh gets through the net")
	check_eq(faults, 35, "A shuttle in the net is a point for the other seat")
	# The net is open below the mesh: a shuttle that goes under it flies on, and is its striker's fault.
	var under := 0
	for row in range(290, 311, 4):
		for speed: Vector2 in [Vector2(960, 0), Vector2(1440, 200), Vector2(700, -60), Vector2(-960, 0), Vector2(-1440, 200)]:
			var sim := BadmintonMatch.new()
			var hitter := 0 if speed.x > 0 else 1
			sim.put_in_play(Vector2(NET_X - signf(speed.x) * 30.0, row), speed, hitter)
			var seen := record(sim.event)
			for i in 200:
				# The other seat swings at it all the way: a dead shuttle cannot be struck.
				var swing := Keys.SWING if i % 2 == 0 else 0
				sim.step(swing if hitter == 1 else 0, swing if hitter == 0 else 0)
				if sim.phase != Phase.RALLY:
					break
			var landed_past := (sim.landed_at.x - NET_X) * speed.x > 0.0
			under += int(_kinds(seen, &"under") == 1 and _kinds(seen, &"net") == 0 and _kinds(seen, &"hit") == 0
					and landed_past and sim.point_winner == 1 - hitter and sim.point_reason == &"under")
	check_eq(under, 30, "A shuttle under the net flies on untouched and is a point for the other seat")
	check_eq(BadmintonMatch.NET_TOP + BadmintonMatch.NET_DEPTH, 280.0, "The mesh ends 36 px above the floor")
	# Just over the top it clips the tape, slows and still goes over.
	var tape := BadmintonMatch.new()
	tape.put_in_play(Vector2(NET_X - 8.0, BadmintonMatch.NET_TOP - 1.5), Vector2(600, 0), 0)
	var seen_tape := record(tape.event)
	tape.step(0, 0)
	check(_kinds(seen_tape, &"tape") == 1 and tape.shuttle.x > NET_X and tape.velocity.x < 400.0, "A shuttle clipping the tape rolls over, slower")
	var clear := BadmintonMatch.new()
	clear.put_in_play(Vector2(NET_X - 8.0, BadmintonMatch.NET_TOP - 30.0), Vector2(600, 0), 0)
	var seen_clear := record(clear.event)
	clear.step(0, 0)
	check(seen_clear.is_empty() and clear.velocity.x > 500.0, "A shuttle well over the net is not touched")


## `seat`'s racket is out, with several ticks of its window left.
func _open_racket(sim: BadmintonMatch, seat: int) -> void:
	var p := sim.players[seat]
	p.swing_tick = sim.params.windup_ticks + 1
	p.swing_total = sim.params.windup_ticks + sim.params.active_ticks + sim.params.recover_ticks
	p.hit = false


## `point` of the left half, or its mirror image for seat 1.
func _for_seat(seat: int, point: Vector2) -> Vector2:
	return point if seat == 0 else Vector2(BadmintonMatch.WIDTH - point.x, point.y)


## The floor ends the rally at the moment the shuttle is down, though the racket would reach it later in the same tick.
func _floor_first() -> void:
	for seat in 2:
		var side := 1.0 if seat == 0 else -1.0
		# [what, start from the chest (facing right), speed, whether the racket is in time]
		for case: Array in [["a swing after it is down", Vector2(60, 45), Vector2(-900, 300), false],
				["a swing before it is down", Vector2(50, 41), Vector2(-300, 300), true],
				["a slide after it is down", Vector2(91, 45), Vector2(-900, 300), false],
				["a slide before it is down", Vector2(80, 41), Vector2(-300, 300), true]]:
			var sim := BadmintonMatch.new()
			var p := sim.players[seat]
			p.feet = _for_seat(seat, Vector2(150, FLOOR))
			if String(case[0]).contains("slide"):
				p.slide_tick = 5
				p.slide_total = sim.params.slide_ticks + sim.params.slide_recover_ticks
				p.slide_dir = p.side
			else:
				_open_racket(sim, seat)
			sim.put_in_play(_for_seat(seat, Vector2(150, FLOOR + BadmintonPlayer.CHEST.y) + case[1]), Vector2(case[2].x * side, case[2].y), 1 - seat)
			var seen := record(sim.event)
			sim.step(0, 0)
			var hits := _kinds(seen, &"hit")
			var points := _kinds(seen, &"point")
			check(hits == int(case[3]) and points == int(not case[3]), "Seat %d, %s: %d hits, %d points" % [seat, case[0], hits, points])
			if not case[3]:
				check(sim.point_winner == 1 - seat and sim.score[1 - seat] == 1 and sim.shuttle.y == FLOOR, "Seat %d, %s: the point is the other's" % [seat, case[0]])


## What the net does to the shuttle comes before the receiver's racket behind it: one verdict for each flight.
func _net_first() -> void:
	for seat in 2:
		var side := 1.0 if seat == 0 else -1.0
		# [row at the net, the net's verdict, whether the receiver may strike it]
		for case: Array in [[270.0, &"net", false], [290.0, &"under", false], [BadmintonMatch.NET_TOP - 1.5, &"tape", true], [225.0, &"", true]]:
			var sim := BadmintonMatch.new()
			sim.players[1 - seat].feet = _for_seat(seat, Vector2(360, FLOOR))
			_open_racket(sim, 1 - seat)
			sim.put_in_play(_for_seat(seat, Vector2(312, case[0])), Vector2(960 * side, 0), seat)
			var seen := record(sim.event)
			sim.step(0, 0)
			var verdicts := _kinds(seen, &"net") + _kinds(seen, &"under") + _kinds(seen, &"tape")
			check(verdicts == int(case[1] != &"") and (case[1] == &"" or _kinds(seen, case[1]) == 1), "Seat %d's shuttle at row %.1f: the net says %s once" % [seat, case[0], case[1]])
			check_eq(_kinds(seen, &"hit"), int(case[2]), "Seat %d's shuttle at row %.1f: the receiver %s it" % [seat, case[0], "strikes" if case[2] else "cannot strike"])
			if case[2]:
				continue
			for i in 200:
				if sim.phase != Phase.RALLY:
					break
				_open_racket(sim, 1 - seat)
				sim.step(0, 0)
			check(sim.point_winner == 1 - seat and sim.point_reason == case[1] and _kinds(seen, &"hit") == 0 and _kinds(seen, &"point") == 1,
					"Seat %d's dead shuttle stays dead (%s)" % [seat, sim.point_reason])
	# On the floor before it reaches the net: short, not under it.
	var short := BadmintonMatch.new()
	short.put_in_play(Vector2(312, FLOOR - 1), Vector2(960, 300), 0)
	var seen_short := record(short.event)
	short.step(0, 0)
	check(short.point_winner == 1 and short.point_reason == &"short" and _kinds(seen_short, &"under") == 0, "Down before the net is short, not under (%s)" % short.point_reason)


## A shuttle whose tick ends exactly on the net's line meets the tape once; one that comes back meets it again.
func _tape_once() -> void:
	for seat in 2:
		var speed := Vector2(600 if seat == 0 else -600, 0)
		var row := BadmintonMatch.NET_TOP - 1.0
		var probe := BadmintonFlight.tick(Vector2(NET_X, row), speed, BadmintonMatch.PARAMS)[0]
		var sim := BadmintonMatch.new()
		sim.put_in_play(Vector2(NET_X - (probe.x - NET_X), row - (probe.y - row)), speed, seat)
		var seen := record(sim.event)
		sim.step(0, 0)
		check_eq(sim.shuttle.x, NET_X, "The test's tick ends on the net's line")
		var slowed := absf(sim.velocity.x)
		sim.step(0, 0)
		sim.step(0, 0)
		check_eq(_kinds(seen, &"tape"), 1, "Seat %d's shuttle meets the tape once" % seat)
		check(absf(sim.velocity.x) > slowed * 0.85, "And is slowed once (%.0f, %.0f px/s)" % [slowed, absf(sim.velocity.x)])
		sim.put_in_play(Vector2(NET_X + signf(speed.x) * 4.0, row), -speed, 1 - seat)
		sim.step(0, 0)
		check_eq(_kinds(seen, &"tape"), 2, "Coming back over, it meets the tape again")


## Down exactly under the net: the half it came from, else its striker's fault. No seat is favoured.
func _centre_line() -> void:
	for seat in 2:
		var side := 1.0 if seat == 0 else -1.0
		# [where it comes down from the net, toward the far half; does the striker win]
		for case: Array in [[-1.0 / 256.0, false], [0.0, false], [1.0 / 256.0, true]]:
			var sim := BadmintonMatch.new()
			sim.put_in_play(Vector2(NET_X + float(case[0]) * side, FLOOR - 2.0), Vector2(0, 300), seat)
			sim.step(0, 0)
			check_eq(sim.point_winner, seat if case[1] else 1 - seat, "Seat %d's shuttle down %.3f px past the net" % [seat, case[0]])
		var dead := BadmintonMatch.new()
		dead.put_in_play(Vector2(NET_X, FLOOR - 2.0), Vector2(0, 300), seat)
		dead.under_net = true
		dead.step(0, 0)
		check(dead.point_winner == 1 - seat and dead.point_reason == &"under", "Under the net keeps its reason there")


func _lines() -> void:
	# [where it falls, who struck it, who wins the point, why]
	for case: Array in [[400.0, 0, 0, &"in"], [570.0, 0, 0, &"in"], [590.0, 0, 1, &"out"], [200.0, 0, 1, &"short"],
			[240.0, 1, 1, &"in"], [50.0, 1, 0, &"out"], [70.0, 1, 1, &"in"], [500.0, 1, 0, &"short"]]:
		var sim := BadmintonMatch.new()
		sim.put_in_play(Vector2(case[0], FLOOR - 20.0), Vector2(0, 100), case[1])
		var seen := record(sim.event)
		for i in 60:
			sim.step(0, 0)
		check(sim.point_winner == case[2] and sim.point_reason == case[3], "A shuttle down at x=%d struck by seat %d: seat %d, %s (got %d, %s)" % [
				case[0], case[1], case[2], case[3], sim.point_winner, sim.point_reason])
		check(_kinds(seen, &"point") == 1 and sim.score[case[2]] == 1 and sim.server == case[2], "One point, and its winner serves next")


func _swing_window() -> void:
	var p := BadmintonMatch.PARAMS
	var rel := Vector2(0, -52)
	var held := _held(rel)
	var seen := record(held.event)
	for i in 40:
		if held.last_hitter != 0:
			held.shuttle = held.players[0].chest() + rel
			held.velocity = Vector2.ZERO
		held.step(Keys.SWING, 0)
	check(_kinds(seen, &"swing") == 1 and _kinds(seen, &"hit") == 1, "A held key swings once")
	# The racket meets the shuttle on the first tick after the wind-up.
	var timed := _held(rel)
	var contact := -1
	for i in 20:
		if timed.last_hitter != 0:
			timed.shuttle = timed.players[0].chest() + rel
			timed.velocity = Vector2.ZERO
		timed.step(Keys.SWING if i == 0 else 0, 0)
		if contact < 0 and timed.last_hitter == 0:
			contact = i
	check_eq(contact, p.windup_ticks, "Contact comes right after the wind-up")
	# A swing at nothing costs the whole swing; a press during it is kept for a few ticks.
	var miss := BadmintonMatch.new()
	miss.put_in_play(Vector2(500, 100), Vector2.ZERO, 1)
	var swings := record(miss.event)
	var total := p.windup_ticks + p.active_ticks + p.recover_ticks + p.whiff_recover_ticks
	for i in total + 6:
		miss.step(Keys.SWING if i == 0 or i == total - 3 else 0, 0)
	check_eq(_kinds(swings, &"swing"), 2, "A press late in a swing starts the next one when it ends")
	var early := BadmintonMatch.new()
	early.put_in_play(Vector2(500, 100), Vector2.ZERO, 1)
	var early_swings := record(early.event)
	for i in total + 6:
		early.step(Keys.SWING if i == 0 or i == 3 else 0, 0)
	check_eq(_kinds(early_swings, &"swing"), 1, "A press early in a swing is forgotten: no spamming")
	# Nobody strikes twice in a row.
	var twice := _held(rel)
	_swing_at(twice, rel, Keys.SWING, 30, true)
	twice.shuttle = twice.players[0].chest() + rel
	twice.velocity = Vector2.ZERO
	var again := record(twice.event)
	for i in 12:
		twice.shuttle = twice.players[0].chest() + rel
		twice.velocity = Vector2.ZERO
		twice.step(Keys.SWING if i == 0 else 0, 0)
	check_eq(_kinds(again, &"hit"), 0, "The seat that struck last cannot strike again")


func _grades() -> void:
	var p := BadmintonMatch.PARAMS
	var back := Vector2(-1, -1).normalized()
	var speeds := {}
	for case: Array in [[25.0, Grade.LATE], [38.0, Grade.GOOD], [53.0, Grade.PERFECT], [66.0, Grade.EARLY]]:
		var sim := _held(back * case[0], 60.0)
		_swing_at(sim, back * case[0], Keys.SWING, 4)
		check(sim.last_hitter == 0 and sim.last_grade == case[1], "Contact %d px from the chest is grade %d (got %d)" % [case[0], case[1], sim.last_grade])
		speeds[case[1]] = sim.velocity.length()
	check(absf(speeds[Grade.PERFECT] / speeds[Grade.GOOD] - p.perfect_power) < 0.01, "A Perfect contact leaves faster")
	check(absf(speeds[Grade.LATE] / speeds[Grade.GOOD] - p.late_power) < 0.01, "A Late contact leaves slower")
	var perfect := _held(back * 53.0, 60.0)
	_swing_at(perfect, back * 53.0, Keys.SWING, 4)
	check_eq(perfect.stats[0][&"perfects"], 1, "Perfect contacts are counted")


func _shots() -> void:
	# Where the shuttle is around the chest decides the shot.
	for case: Array in [[Vector2(-38, -38), &"clear"], [Vector2(0, -52), &"drive"], [Vector2(25, 20), &"lift"]]:
		var sim := _held(case[0], 100.0)
		_swing_at(sim, case[0], Keys.SWING, 4)
		check_eq(sim.last_shot, case[1], "A shuttle at %s from the chest" % case[0])
	var clear := _held(Vector2(-38, -38), 100.0)
	_swing_at(clear, Vector2(-38, -38), Keys.SWING, 4)
	check(clear.velocity.x > 0.0 and clear.velocity.y < -900.0, "A shuttle behind the head goes high and deep")
	# Down from above only in the air: a jump smash.
	var front := Vector2(38, -38)
	var jump := _held(front, 150.0)
	var seen := record(jump.event)
	for i in 40:
		if jump.last_hitter != 0:
			jump.shuttle = jump.players[0].chest() + front
			jump.velocity = Vector2.ZERO
		jump.step((Keys.JUMP if i == 0 else 0) | (Keys.SWING if i == 9 else 0), 0)
		if jump.last_hitter == 0:
			break
	check(jump.last_shot == &"jump_smash" and jump.velocity.y > 0.0 and _kinds(seen, &"hit") == 1, "In front and above in the air: a jump smash (%s)" % jump.last_shot)
	check_eq(jump.stats[0][&"smashes"], 1, "Smashes are counted")
	var land := BadmintonFlight.landing(jump.shuttle, jump.velocity, jump.params, FLOOR)
	check(land.x > NET_X and land.x <= BadmintonMatch.LINE_RIGHT and land.y < 40.0, "The smash comes down in the far half within 40 ticks (%d)" % land.y)
	var standing := _held(front, 150.0)
	_swing_at(standing, front, Keys.SWING, 4)
	check_eq(standing.last_shot, &"drive", "From the floor the same contact is flat, not a smash")


## Holding toward the net at contact plays a touch: a drop that dies just past the net, nearer the better the contact.
func _touch() -> void:
	var p := BadmintonMatch.PARAMS
	var back := Vector2(-1, -1).normalized()
	var past := {}
	for case: Array in [[38.0, Grade.GOOD], [53.0, Grade.PERFECT], [66.0, Grade.EARLY]]:
		for feet_x: float in [60.0, 150.0, 260.0]:
			var sim := _held(back * case[0], feet_x)
			_swing_at(sim, back * case[0], Keys.SWING | Keys.RIGHT, 4)
			var land := BadmintonFlight.landing(sim.shuttle, sim.velocity, p, FLOOR)
			var row := BadmintonFlight.height_at(sim.shuttle, sim.velocity, p, NET_X, FLOOR)
			past[case[1]] = land.x - NET_X
			var want: float = {Grade.GOOD: p.touch_good, Grade.PERFECT: p.touch_perfect, Grade.EARLY: p.touch_early}[case[1]]
			check(sim.last_shot == &"drop" and absf(land.x - NET_X - want) < 8.0 and row <= BadmintonMatch.NET_TOP - p.touch_clearance + 1.0,
					"A touch of grade %d from x=%d lands %d px past the net (%.1f, tape row %.1f)" % [case[1], feet_x, want, land.x - NET_X, row])
	check(past[Grade.PERFECT] < past[Grade.GOOD] and past[Grade.GOOD] < past[Grade.EARLY], "The better the contact, the tighter the drop")
	var under := _held(Vector2(25, 20), 250.0)
	_swing_at(under, Vector2(25, 20), Keys.SWING | Keys.RIGHT, 4)
	check(under.last_shot == &"net_shot" and BadmintonFlight.landing(under.shuttle, under.velocity, p, FLOOR).x - NET_X < p.touch_good + 8.0,
			"Below the chest the touch is a net shot")
	var late := _held(Vector2(10, -24), 150.0)
	_swing_at(late, Vector2(10, -24), Keys.SWING | Keys.RIGHT, 4)
	check(late.last_grade == Grade.LATE and BadmintonFlight.height_at(late.shuttle, late.velocity, p, NET_X, FLOOR) > BadmintonMatch.NET_TOP, "A Late touch does not get over the net")
	var plain := _held(back * 53.0, 150.0)
	_swing_at(plain, back * 53.0, Keys.SWING | Keys.LEFT, 4)
	check_eq(plain.last_shot, &"clear", "Holding away from the net plays a clear")
	var off := p.duplicate() as BadmintonParams
	off.touch_enabled = false
	var none := _held(back * 53.0, 150.0, off)
	_swing_at(none, back * 53.0, Keys.SWING | Keys.RIGHT, 4)
	check_eq(none.last_shot, &"clear", "touch_enabled switches the touch off")
	# In the air the same key is a smash, never a touch.
	var front := Vector2(38, -38)
	var jump := _held(front, 150.0)
	for i in 40:
		if jump.last_hitter != 0:
			jump.shuttle = jump.players[0].chest() + front
			jump.velocity = Vector2.ZERO
		jump.step(Keys.RIGHT | (Keys.JUMP if i == 0 else 0) | (Keys.SWING if i == 9 else 0), 0)
		if jump.last_hitter == 0:
			break
	check_eq(jump.last_shot, &"jump_smash", "In the air, holding toward the net still smashes")


## A smash met below the chest is only blocked short, unless the contact is Perfect.
func _block() -> void:
	var p := BadmintonMatch.PARAMS
	var past := {}
	for case: Array in [[Vector2(24, 26), Grade.GOOD], [Vector2(36, 39), Grade.PERFECT]]:
		for smashed: bool in [false, true]:
			var sim := _held(case[0], 150.0)
			sim.last_shot = &"jump_smash" if smashed else &"clear"
			_swing_at(sim, case[0], Keys.SWING, 4)
			check(sim.last_hitter == 0 and sim.last_grade == case[1], "The contact below the chest is grade %d" % case[1])
			past[[case[1], smashed]] = BadmintonFlight.landing(sim.shuttle, sim.velocity, p, FLOOR).x - NET_X
	check(absf(past[[Grade.GOOD, true]] - p.block_depth) < 8.0, "A smash is only blocked: it comes down short (%.1f px past the net)" % past[[Grade.GOOD, true]])
	check(past[[Grade.GOOD, false]] > 180.0, "Any other shuttle is lifted deep (%.1f)" % past[[Grade.GOOD, false]])
	check(past[[Grade.PERFECT, true]] > 200.0, "A Perfect contact lifts a smash back deep (%.1f)" % past[[Grade.PERFECT, true]])


func _reach_limits() -> void:
	for case: Array in [[Vector2(-50, 0), "in the wedge behind the back"], [Vector2(0, -90), "beyond the racket"], [Vector2(4, -8), "against the body"]]:
		var sim := _held(case[0])
		_swing_at(sim, case[0], Keys.SWING, 12)
		check(sim.last_hitter != 0, "No contact %s" % case[1])
	# A shuttle past the net is the other seat's.
	var over := BadmintonMatch.new()
	over.players[0].feet = Vector2(NET_X - BadmintonMatch.NET_GAP, FLOOR)
	var rel := Vector2(30, -40)
	over.put_in_play(over.players[0].chest() + rel, Vector2.ZERO, 1)
	_swing_at(over, rel, Keys.SWING, 12)
	check(over.last_hitter != 0, "No reaching over the net")
	# Low, in front and just out of reach: the swing key does not save it any more (that is the slide's work).
	var low := Vector2(74, 30)
	var out_of_reach := _held(low)
	_swing_at(out_of_reach, low, Keys.SWING, 12)
	check(out_of_reach.last_hitter != 0 and out_of_reach.stats[0][&"saves"] == 0, "A swing does not lunge for a shuttle out of reach")


func _assists() -> void:
	var p := BadmintonMatch.PARAMS
	var good := 0
	var total := 0
	for feet_x in range(40, 290, 25):
		for rel: Vector2 in [Vector2(-28, -28), Vector2(0, -40), Vector2(28, -28), Vector2(40, -8), Vector2(20, 26), Vector2(-37, -37),
				Vector2(0, -53), Vector2(37, -37)]:
			var sim := _held(rel, feet_x)
			_swing_at(sim, rel, Keys.SWING, 4)
			if sim.last_hitter != 0:
				continue
			total += 1
			var land := BadmintonFlight.landing(sim.shuttle, sim.velocity, p, FLOOR)
			var row := BadmintonFlight.height_at(sim.shuttle, sim.velocity, p, NET_X, FLOOR)
			if land.x > NET_X and land.x <= BadmintonMatch.LINE_RIGHT - p.depth_margin + 1.0 and row < BadmintonMatch.NET_TOP - p.net_clearance + 1.0:
				good += 1
			else:
				push_error("Assist: feet %d rel %s lands %.1f, net row %.1f" % [feet_x, rel, land.x, row])
	check(total >= 70 and good == total, "A Good or Perfect contact clears the tape and lands inside the far line (%d of %d)" % [good, total])
	# On the tip (Early) the shot flies its full length: from the middle of the half it goes out.
	var tip := Vector2(0, -66)
	var long := _held(tip, 200.0)
	_swing_at(long, tip, Keys.SWING, 4)
	check(long.last_grade == Grade.EARLY and BadmintonFlight.landing(long.shuttle, long.velocity, p, FLOOR).x > BadmintonMatch.LINE_RIGHT,
			"An Early contact from mid-court flies long")
	var deep := _held(tip, 40.0)
	_swing_at(deep, tip, Keys.SWING, 4)
	check(BadmintonFlight.landing(deep.shuttle, deep.velocity, p, FLOOR).x <= BadmintonMatch.LINE_RIGHT, "The same contact from the back line stays in")
	var kind := p.duplicate() as BadmintonParams
	kind.early_depth_assist = true
	var helped := _held(tip, 200.0, kind)
	_swing_at(helped, tip, Keys.SWING, 4)
	check(BadmintonFlight.landing(helped.shuttle, helped.velocity, kind, FLOOR).x <= BadmintonMatch.LINE_RIGHT, "early_depth_assist keeps it in")
	# Jammed (Late) from the back it falls short.
	var jam := Vector2(10, -24)
	var late := _held(jam, 60.0)
	_swing_at(late, jam, Keys.SWING, 4)
	var weak := BadmintonFlight.landing(late.shuttle, late.velocity, p, FLOOR).x - NET_X
	check(late.last_grade == Grade.LATE and weak < 110.0, "A Late contact from the back comes down short, there to be attacked (%.1f px past the net)" % weak)


## Seat 0 swings once at a shuttle pinned at `rel` from its chest (jumping first with `jump`), starting with
## `breath`; the match on the tick of contact.
func _stroke(rel: Vector2, breath: float, jump: bool = false) -> BadmintonMatch:
	var sim := _held(rel)
	if jump:
		for i in 12:
			sim.put_in_play(Vector2(500, 60), Vector2.ZERO, 1)
			sim.step(Keys.JUMP if i == 0 else 0, 0)
		sim.put_in_play(sim.players[0].chest() + rel, Vector2.ZERO, 1)
	sim.players[0].stamina = breath
	sim.players[0].stamina_idle = 0
	_swing_at(sim, rel, Keys.SWING, 6)
	return sim


func _stamina() -> void:
	var p := BadmintonMatch.PARAMS
	var fresh := BadmintonMatch.new()
	check_eq([fresh.players[0].stamina, fresh.players[1].stamina], [p.stamina_max, p.stamina_max], "Both start with all their breath")
	# A stroke that meets the shuttle costs the swing; a smash in the air costs more.
	var drive := _stroke(Vector2(0, -52), p.stamina_max)
	check(drive.last_hitter == 0 and is_equal_approx(drive.players[0].stamina, p.stamina_max - p.swing_cost), "A stroke costs %.0f (%.1f left)" % [p.swing_cost, drive.players[0].stamina])
	var smash := _stroke(Vector2(40, -30), p.stamina_max, true)
	check(smash.last_shot == &"jump_smash" and is_equal_approx(smash.players[0].stamina, p.stamina_max - p.swing_cost - p.smash_cost),
			"A smash in the air costs %.0f more (%.1f left)" % [p.smash_cost, smash.players[0].stamina])
	# A swing through the air costs more and takes longer.
	var miss := BadmintonMatch.new()
	miss.put_in_play(Vector2(500, 100), Vector2.ZERO, 1)
	var seen := record(miss.event)
	var busy := 0
	miss.step(Keys.SWING, 0)
	while miss.players[0].swing_tick > 0 and busy < 100:
		miss.step(0, 0)
		busy += 1
	check(_kinds(seen, &"whiff") == 1 and miss.stats[0][&"whiffs"] == 1 and miss.stats[0][&"swings"] == 1, "A swing at nothing is a whiff")
	check_eq(busy, p.windup_ticks + p.active_ticks + p.recover_ticks + p.whiff_recover_ticks, "A whiff takes longer to recover from")
	check(miss.players[0].stamina < p.stamina_max - p.swing_cost - p.whiff_cost + 1.0, "A whiff costs %.0f more (%.1f left)" % [p.whiff_cost, miss.players[0].stamina])
	check_eq(_kinds(record(drive.event), &"whiff") + drive.stats[0][&"whiffs"], 0, "A stroke that meets the shuttle is no whiff")
	# Rest gives it back, after a moment.
	var rest := BadmintonMatch.new()
	rest.put_in_play(Vector2(500, 100), Vector2.ZERO, 1)
	rest.players[0].spend(60.0)
	for i in p.stamina_delay_ticks - 1:
		rest.step(0, 0)
	check_eq(rest.players[0].stamina, p.stamina_max - 60.0, "No breath comes back for %d ticks" % p.stamina_delay_ticks)
	for i in 61:
		rest.put_in_play(Vector2(500, 100), Vector2.ZERO, 1)
		rest.step(0, 0)
	check(absf(rest.players[0].stamina - (p.stamina_max - 60.0 + p.stamina_per_second)) < 1.0, "Then %.0f a second (%.1f)" % [p.stamina_per_second, rest.players[0].stamina])
	for i in 600:
		rest.put_in_play(Vector2(500, 100), Vector2.ZERO, 1)
		rest.step(0, 0)
	check_eq(rest.players[0].stamina, p.stamina_max, "It fills to the top and no further")
	# Pressing the swing key blindly runs a player out of breath; swinging on the beat of a rally does not.
	var mash := BadmintonMatch.new()
	var mashed := record(mash.event)
	for i in 240:
		mash.put_in_play(Vector2(500, 100), Vector2.ZERO, 1)
		mash.step(Keys.SWING if i % 2 == 0 else 0, 0)
	check(mash.players[0].tired(p) and _kinds(mashed, &"tired") >= 1 and mash.stats[0][&"tired"] == 1, "Four seconds of blind swinging leave a player tired (%.1f left)" % mash.players[0].stamina)
	var beat := BadmintonMatch.new()
	var lowest := p.stamina_max
	for i in 1200:
		var rel := Vector2(0, -52)
		if beat.last_hitter != 0 or beat.phase != Phase.RALLY:
			beat.put_in_play(beat.players[0].chest() + rel, Vector2.ZERO, 1)
		beat.step(Keys.SWING if i % 80 == 0 else 0, 0)
		lowest = minf(lowest, beat.players[0].stamina)
	check(beat.stats[0][&"hits"] >= 14 and lowest > p.stamina_max - 2.0 * p.swing_cost, "A stroke every 80 ticks never tires (lowest %.1f)" % lowest)
	# Tired: a slower racket, weaker strokes, no jump-smash power.
	var worn := BadmintonMatch.new()
	worn.put_in_play(Vector2(500, 100), Vector2.ZERO, 1)
	worn.players[0].stamina = p.tired_below - 1.0
	var slow := 0
	worn.step(Keys.SWING, 0)
	while worn.players[0].swing_tick > 0 and slow < 100:
		worn.put_in_play(Vector2(500, 100), Vector2.ZERO, 1)
		worn.players[0].stamina_idle = 0
		worn.step(0, 0)
		slow += 1
	check_eq(slow, busy + p.tired_recover_ticks, "A tired swing recovers more slowly still")
	var strong := _stroke(Vector2(40, -30), p.stamina_max, true)
	var weak := _stroke(Vector2(40, -30), p.tired_below - 1.0, true)
	check(weak.last_hitter == 0 and weak.velocity.length() < strong.velocity.length() * 0.8, "A tired smash has no power (%.0f against %.0f px/s)" % [weak.velocity.length(), strong.velocity.length()])
	# With no breath at all the racket stays down, and the match says so.
	var empty := BadmintonMatch.new()
	empty.put_in_play(Vector2(500, 100), Vector2.ZERO, 1)
	empty.players[0].stamina = p.swing_cost - 1.0
	empty.players[0].stamina_idle = 0
	var told := record(empty.event)
	empty.step(Keys.SWING, 0)
	check(_kinds(told, &"swing") == 0 and _kinds(told, &"tired") == 1 and empty.players[0].swing_tick == 0, "Without the breath for it there is no swing")
	var copy := BadmintonMatch.new()
	copy.copy_state_from(mash)
	check(copy.players[0].stamina == mash.players[0].stamina and copy.players[0].stamina_idle == mash.players[0].stamina_idle, "A copied match keeps the breath")


func _slide() -> void:
	var p := BadmintonMatch.PARAMS
	# The dash key throws the player along the floor the way it holds, then it gets up slowly.
	for case: Array in [[Keys.RIGHT, 1, "the way it holds"], [Keys.LEFT, -1, "the other way"], [0, 1, "toward the net when it holds neither"]]:
		var sim := BadmintonMatch.new()
		sim.put_in_play(Vector2(500, 60), Vector2.ZERO, 0)
		sim.players[0].feet = Vector2(150, FLOOR)
		var seen := record(sim.event)
		sim.step(Keys.DASH | int(case[0]), 0)
		check(_kinds(seen, &"slide") == 1 and sim.players[0].sliding(p) and sim.players[0].slide_dir == int(case[1]), "It slides %s" % case[2])
		check_eq(sim.players[0].stamina, p.stamina_max - p.slide_cost, "A slide costs %.0f" % p.slide_cost)
		for i in p.slide_ticks - 1:
			sim.put_in_play(Vector2(500, 60), Vector2.ZERO, 0)
			sim.step(Keys.JUMP | Keys.SWING if i == 3 else 0, 0)
		var travelled := (sim.players[0].feet.x - 150.0) * int(case[1])
		check(absf(travelled - p.slide_speed * BadmintonFlight.DT * p.slide_ticks) < 1.0 and sim.players[0].feet.y == FLOOR, "It travels %.0f px along the floor" % travelled)
		check_eq([_kinds(seen, &"swing"), sim.players[0].swing_tick], [0, 0], "No swing and no jump in a slide")
		var down := 0
		while sim.players[0].slide_tick > 0 and down < 100:
			sim.put_in_play(Vector2(500, 60), Vector2.ZERO, 0)
			sim.step(int(case[0]), 0)
			down += 1
		check_eq(down - 1, p.slide_recover_ticks, "Then it gets up for %d ticks" % p.slide_recover_ticks)
		check_eq(sim.stats[0][&"slides"], 1, "The slide is counted")
	# A slide comes under a low shuttle ahead and lifts it back over the net, into the court.
	var save := BadmintonMatch.new()
	save.players[0].feet = Vector2(150, FLOOR)
	var spot := Vector2(290, FLOOR - 12)
	save.put_in_play(spot, Vector2.ZERO, 1)
	var seen_save := record(save.event)
	for i in p.slide_ticks:
		if save.last_hitter != 0:
			save.put_in_play(spot, Vector2.ZERO, 1)
		save.step((Keys.DASH | Keys.RIGHT) if i == 0 else 0, 0)
	var land := BadmintonFlight.landing(save.shuttle, save.velocity, p, FLOOR)
	check(save.last_hitter == 0 and save.last_shot == &"save" and save.stats[0][&"saves"] == 1 and _kinds(seen_save, &"hit") == 1, "A slide saves a low shuttle it could not have run to")
	check(save.players[0].move == &"save" and save.players[0].saved, "The player shows the save")
	check(land.x > NET_X and land.x <= BadmintonMatch.LINE_RIGHT, "The save goes back over the net, into the court (%.1f)" % land.x)
	# Not a high one, not one behind the slide, and only once.
	for case: Array in [[Vector2(250, FLOOR - 80), Keys.RIGHT, "a shuttle above the chest"], [Vector2(60, FLOOR - 12), Keys.RIGHT, "a shuttle behind the slide"]]:
		var sim := BadmintonMatch.new()
		sim.players[0].feet = Vector2(150, FLOOR)
		for i in p.slide_ticks:
			if sim.last_hitter != 0:
				sim.put_in_play(case[0], Vector2.ZERO, 1)
			sim.step((Keys.DASH | int(case[1])) if i == 0 else 0, 0)
		check(sim.last_hitter != 0 and sim.stats[0][&"saves"] == 0, "A slide does not save %s" % case[2])
	# No breath, no slide; none in the air, in a swing or while a serve waits.
	var spent := BadmintonMatch.new()
	spent.put_in_play(Vector2(500, 60), Vector2.ZERO, 0)
	spent.players[0].stamina = p.slide_cost - 1.0
	var refused := record(spent.event)
	spent.step(Keys.DASH, 0)
	check(_kinds(refused, &"slide") == 0 and _kinds(refused, &"tired") == 1 and spent.players[0].slide_tick == 0, "Without the breath a slide is refused, and told")
	var air := BadmintonMatch.new()
	air.put_in_play(Vector2(500, 60), Vector2.ZERO, 0)
	air.step(Keys.JUMP, 0)
	for i in 6:
		air.put_in_play(Vector2(500, 60), Vector2.ZERO, 0)
		air.step(0, 0)
	air.step(Keys.DASH, 0)
	check_eq(air.players[0].slide_tick, 0, "No slide in the air")
	var swinging := BadmintonMatch.new()
	swinging.put_in_play(Vector2(500, 60), Vector2.ZERO, 0)
	swinging.step(Keys.SWING, 0)
	swinging.step(Keys.SWING | Keys.DASH, 0)
	check_eq(swinging.players[0].slide_tick, 0, "No slide in a swing")
	var serving := BadmintonMatch.new(p, 1)
	serving.step(Keys.DASH, Keys.DASH)
	check_eq([serving.players[0].slide_tick, serving.players[1].slide_tick, serving.players[0].stamina], [0, 0, p.stamina_max], "No slide while a serve waits")


## The run along the floor and the power to save end on the same tick.
func _slide_phase() -> void:
	var p := BadmintonMatch.PARAMS
	for seat in 2:
		var toward := Keys.RIGHT if seat == 0 else Keys.LEFT
		for tick: int in [p.slide_ticks, p.slide_ticks + 1]:
			var sim := BadmintonMatch.new()
			sim.players[seat].feet = _for_seat(seat, Vector2(120, FLOOR))
			var saves := record(sim.event)
			var before := 0.0
			for i in tick:
				var ahead := sim.players[seat].feet + Vector2(60 * sim.players[seat].side, -14) if i == tick - 1 else Vector2(_for_seat(seat, Vector2(500, 60)))
				sim.put_in_play(ahead, Vector2.ZERO, 1 - seat if i == tick - 1 else seat)
				before = sim.players[seat].feet.x
				var keys := (Keys.DASH | toward) if i == 0 else 0
				sim.step(keys if seat == 0 else 0, keys if seat == 1 else 0)
			var moved := absf(sim.players[seat].feet.x - before)
			var last := tick == p.slide_ticks
			check_eq(_kinds(saves, &"hit"), int(last), "Seat %d, slide tick %d %s" % [seat, tick, "saves" if last else "no longer saves"])
			check(is_equal_approx(moved, p.slide_speed * BadmintonFlight.DT) == last, "Seat %d, slide tick %d %s (%.1f px)" % [seat, tick, "still travels" if last else "is getting up", moved])
	# At the edge of the court it stops there.
	var wall := BadmintonMatch.new()
	wall.players[0].feet = Vector2(40, FLOOR)
	for i in p.slide_ticks + 2:
		wall.put_in_play(Vector2(500, 60), Vector2.ZERO, 0)
		wall.step((Keys.DASH | Keys.LEFT) if i == 0 else 0, 0)
	check_eq(wall.players[0].feet.x, BadmintonMatch.EDGE, "A slide stops at the edge")


## A swing is tired or not from the moment it starts, for its power and its recovery alike; a soft stroke keeps its
## placing but not a quicker recovery; and running out of breath on a smash is told.
func _worn_swing() -> void:
	var p := BadmintonMatch.PARAMS
	var usual := p.windup_ticks + p.active_ticks + p.recover_ticks
	var back := Vector2(-38, -38)
	var full := _stroke(back, p.stamina_max)
	# [breath at the start, tired]
	for case: Array in [[p.tired_below - 0.5, true], [p.tired_below, false], [p.tired_below + p.swing_cost - 1.0, false]]:
		var sim := _stroke(back, case[0])
		var share := sim.velocity.length() / full.velocity.length()
		check(absf(share - (p.tired_power if case[1] else 1.0)) < 0.01, "A swing begun with %.1f breath has %.2f of its power" % [case[0], share])
		check_eq(sim.players[0].swing_total, usual + (p.tired_recover_ticks if case[1] else 0), "And the recovery that goes with it")
	var soft := _held(back)
	soft.players[0].stamina = p.tired_below - 1.0
	soft.players[0].stamina_idle = 0
	_swing_at(soft, back, Keys.SWING | Keys.RIGHT, 6)
	var land := BadmintonFlight.landing(soft.shuttle, soft.velocity, p, FLOOR)
	check(soft.last_shot == &"drop" and absf(land.x - NET_X - p.touch_perfect) < 8.0, "A tired drop is placed as well as ever (%.1f)" % (land.x - NET_X))
	check_eq(soft.players[0].swing_total, usual + p.tired_recover_ticks, "But the racket comes back as slowly")
	# The smash itself takes the last of it: full power, and the match says so once.
	var sim := _held(Vector2(40, -30))
	var seen := record(sim.event)
	for i in 12:
		sim.put_in_play(Vector2(500, 60), Vector2.ZERO, 1)
		sim.step(Keys.JUMP if i == 0 else 0, 0)
	sim.players[0].stamina = p.tired_below + p.swing_cost + p.smash_cost - 1.0
	sim.players[0].stamina_idle = 0
	sim.put_in_play(sim.players[0].chest() + Vector2(40, -30), Vector2.ZERO, 1)
	_swing_at(sim, Vector2(40, -30), Keys.SWING, 6, true)
	check(sim.last_shot == &"jump_smash" and sim.players[0].tired(p), "The smash spent the last breath (%s, %.1f)" % [sim.last_shot, sim.players[0].stamina])
	check(_kinds(seen, &"tired") == 1 and sim.stats[0][&"tired"] == 1, "And that is told, once (%d)" % _kinds(seen, &"tired"))


## The serve's edges: keys held through the countdown and from one point to the next, the timeout's own tick, the lines
## to the grid, who serves, and nine all.
func _serve_edges() -> void:
	var p := BadmintonMatch.PARAMS
	var unit := 1.0 / 256.0
	for server in 2:
		var toward := Keys.RIGHT if server == 0 else Keys.LEFT
		# Held from the countdown on: nothing until it is let go and pressed again.
		var held := BadmintonMatch.new(p, server, true)
		var seen := record(held.event)
		for i in p.countdown_ticks + 40:
			held.step(Keys.SWING if server == 0 else 0, Keys.SWING if server == 1 else 0)
		check_eq(_kinds(seen, &"serve"), 0, "Seat %d: a key held through the countdown does not serve" % server)
		held.step(0, 0)
		held.step(Keys.SWING if server == 0 else 0, Keys.SWING if server == 1 else 0)
		check(_kinds(seen, &"serve") == 1 and seen.any(func(e: Array) -> bool: return e[0] == &"serve" and e[1] == server), "Pressed again, it does")
		# Held from the last rally into the next serve.
		var next := BadmintonMatch.new(p, 1 - server)
		next.put_in_play(_for_seat(server, Vector2(450, FLOOR - 4)), Vector2(0, 200), server)
		var seen_next := record(next.event)
		for i in p.point_pause_ticks + 40:
			next.step(Keys.SWING if server == 0 else 0, Keys.SWING if server == 1 else 0)
		check(next.phase == Phase.SERVE and next.server == server and _kinds(seen_next, &"serve") == 0 and _kinds(seen_next, &"point") == 1,
				"Seat %d won the point and serves; the held key does not" % server)
		# The timeout: not a tick before, once with the key on the same tick, and always the high serve.
		for press: bool in [false, true]:
			var wait := BadmintonMatch.new(p, server)
			var seen_wait := record(wait.event)
			for i in p.serve_timeout_ticks - 1:
				wait.step(0, 0)
			check_eq(wait.phase, Phase.SERVE, "Seat %d still holds the shuttle a tick before the timeout" % server)
			var keys := (Keys.SWING | toward) if press else toward
			wait.step(keys if server == 0 else 0, keys if server == 1 else 0)
			check(_kinds(seen_wait, &"serve") == 1 and wait.phase == Phase.RALLY, "One serve on the timeout's tick")
			var past := absf(BadmintonFlight.landing(wait.shuttle, wait.velocity, p, FLOOR).x - NET_X)
			check((past < 150.0) == press, "A press serves short as held, the timeout high (%.0f)" % past)
		# The far service line and back line, to the grid.
		for case: Array in [[BadmintonMatch.SERVICE_LINE - unit, &"fault"], [BadmintonMatch.SERVICE_LINE, &"in"],
				[BadmintonMatch.LINE_RIGHT - NET_X, &"in"], [BadmintonMatch.LINE_RIGHT - NET_X + unit, &"out"]]:
			var fall := BadmintonMatch.new(p, server)
			fall.put_in_play(_for_seat(server, Vector2(NET_X + float(case[0]), FLOOR - 2)), Vector2(0, 300), server)
			fall.serve_live = true
			var told := record(fall.event)
			fall.step(0, 0)
			var won := server if case[1] == &"in" else 1 - server
			check(fall.point_reason == case[1] and fall.point_winner == won and _kinds(told, &"point") == 1 and fall.score[won] == 1 and fall.server == won,
					"Seat %d's serve down %.3f px past the net: %s (%s)" % [server, case[0], case[1], fall.point_reason])
		# Nine all: one more point, one result.
		var last := BadmintonMatch.new(p, server)
		last.score = PackedInt32Array([p.points_cap - 1, p.points_cap - 1])
		last.put_in_play(_for_seat(server, Vector2(450, FLOOR - 4)), Vector2(0, 200), server)
		var ended := record(last.event)
		for i in 60:
			last.step(Keys.SWING, Keys.SWING)
		check(last.phase == Phase.FINISHED and last.winner == server and _kinds(ended, &"match") == 1 and _kinds(ended, &"point") == 1 and _kinds(ended, &"serve") == 0,
				"Seat %d takes nine all with one point" % server)


## Every final score play can reach, and no other, is one the server takes.
func _possible_scores() -> void:
	var p := BadmintonMatch.PARAMS
	var reached := {}
	var open: Array[Vector2i] = [Vector2i.ZERO]
	var seen := {Vector2i.ZERO: true}
	while not open.is_empty():
		var at: Vector2i = open.pop_back()
		for next: Vector2i in [at + Vector2i(1, 0), at + Vector2i(0, 1)]:
			if seen.has(next):
				continue
			seen[next] = true
			# The match itself says whether it is over.
			var sim := BadmintonMatch.new()
			sim.score = PackedInt32Array([at.x, at.y])
			sim.put_in_play(Vector2(450.0 if next.x > at.x else 190.0, FLOOR - 2.0), Vector2(0, 300), 0 if next.x > at.x else 1)
			sim.step(0, 0)
			if sim.phase == Phase.FINISHED:
				reached[next] = sim.winner
			else:
				open.append(next)
	var rules := BadmintonScoreGame.new()
	var wrong := PackedStringArray()
	for x in p.points_cap + 4:
		for y in p.points_cap + 4:
			for winner in [-1, 0, 1]:
				var want: bool = reached.get(Vector2i(x, y), -2) == winner
				for team in 2:
					if rules.is_possible({"score": [x, y], "my_team": team, "winner": winner, "difficulty": "easy"}, "easy") != want:
						wrong.append("%d-%d won by %d" % [x, y, winner])
	check(wrong.is_empty() and reached.size() == 30, "The server takes the final scores play can reach (%d) and no other: %s" % [reached.size(), ", ".join(wrong)])
	for broken: Variant in [null, [], "7-0", {}, {"score": [7], "my_team": 0, "winner": 0, "difficulty": "easy"}, {"score": ["7", 0], "my_team": 0, "winner": 0, "difficulty": "easy"},
			{"score": [7.5, 0], "my_team": 0, "winner": 0, "difficulty": "easy"}, {"score": [7, -1], "my_team": 0, "winner": 0, "difficulty": "easy"}, {"score": [7, 0], "winner": 0, "difficulty": "easy"}]:
		check(not rules.is_possible(broken, "easy"), "A broken report is refused (%s)" % [broken])


func _serve() -> void:
	var p := BadmintonMatch.PARAMS
	for server in 2:
		var side := 1 if server == 0 else -1
		var toward := Keys.RIGHT if server == 0 else Keys.LEFT
		for short: bool in [false, true]:
			var sim := BadmintonMatch.new(p, server)
			check(sim.phase == Phase.SERVE and sim.shuttle == sim.players[server].hand(), "The server holds the shuttle")
			var seen := record(sim.event)
			var hold := toward if short else 0
			for i in 20:
				var keys := hold | (Keys.SWING if i == 10 else 0)
				sim.step(keys if server == 0 else 0, keys if server == 1 else 0)
			check(_kinds(seen, &"serve") == 1 and sim.phase == Phase.RALLY and sim.last_shot == &"serve", "A press serves")
			check(sim.shuttle != sim.players[server].hand() and sim.rally_hits == 1, "The shuttle leaves the hand")
			var land := BadmintonFlight.landing(sim.shuttle, sim.velocity, p, FLOOR)
			var past_net := (land.x - NET_X) * side
			var want := p.serve_short if short else BadmintonMatch.LINE_RIGHT - NET_X - p.serve_deep
			check(absf(past_net - want) < 10.0, "Seat %d's %s serve lands %d px past the net (%.1f)" % [server, "short" if short else "high", want, past_net])
			check(past_net >= BadmintonMatch.SERVICE_LINE, "Seat %d's %s serve reaches the service line" % [server, "short" if short else "high"])
			var home_hand := Vector2(NET_X - side * (NET_X - BadmintonMatch.HOME - BadmintonPlayer.HAND.x), FLOOR + BadmintonPlayer.HAND.y)
			check_eq(sim.hit_at, home_hand, "Seat %d serves from where it stood, however it held the keys" % server)
	var waiting := BadmintonMatch.new()
	var seen_wait := record(waiting.event)
	for i in p.serve_timeout_ticks + 1:
		waiting.step(Keys.RIGHT if i < 30 else 0, 0)
	check(_kinds(seen_wait, &"serve") == 1 and waiting.phase == Phase.RALLY, "A server who waits too long serves anyway")
	check_eq(waiting.hit_at.x, BadmintonMatch.HOME + BadmintonPlayer.HAND.x, "The server stands still until it serves")
	# The receiver may shift, but waits behind its service line and is free again once the serve is struck.
	var received := BadmintonMatch.new(p, 1)
	for i in 60:
		received.step(Keys.RIGHT | Keys.JUMP, 0)
	check_eq(received.players[0].feet.x, NET_X - BadmintonMatch.SERVICE_LINE, "The receiver waits behind its service line")
	check_eq(received.players[1].feet, Vector2(BadmintonMatch.WIDTH - BadmintonMatch.HOME, FLOOR), "A server holding nothing stays put")
	received.step(Keys.RIGHT, Keys.SWING)
	for i in 30:
		received.step(Keys.RIGHT, 0)
	check(received.players[0].feet.x > NET_X - BadmintonMatch.SERVICE_LINE, "After the serve the receiver may come to the net")
	# A serve that falls before the far service line is the server's fault; one struck back is a rally like any other.
	var weak := p.duplicate() as BadmintonParams
	weak.serve_short = 40.0
	for server in 2:
		var toward := Keys.RIGHT if server == 0 else Keys.LEFT
		var fault := BadmintonMatch.new(weak, server)
		fault.step(0, 0)
		fault.step((toward | Keys.SWING) if server == 0 else 0, (toward | Keys.SWING) if server == 1 else 0)
		for i in 200:
			if fault.phase != Phase.RALLY:
				break
			fault.step(0, 0)
		check(fault.point_reason == &"fault" and fault.point_winner == 1 - server and fault.score[1 - server] == 1,
				"Seat %d's serve short of the service line is a fault (%s)" % [server, fault.point_reason])
	var struck := BadmintonMatch.new(weak, 1)
	struck.step(0, 0)
	struck.step(0, Keys.LEFT | Keys.SWING)
	check(struck.serve_live, "A serve is live until it is struck")
	struck.put_in_play(struck.players[0].chest() + Vector2(30, -40), Vector2.ZERO, 1)
	check(not struck.serve_live, "put_in_play() is no serve")
	var no_swing := BadmintonMatch.new()
	var seen_idle := record(no_swing.event)
	no_swing.step(0, Keys.SWING)
	check(_kinds(seen_idle, &"swing") == 0, "Nobody swings while a serve is waiting")


## Keys the server holds while it serves do not fire by themselves once the shuttle is on its way.
func _held_through_serve() -> void:
	for server in 2:
		for held: int in [Keys.JUMP, Keys.DASH, Keys.JUMP | Keys.DASH]:
			var sim := BadmintonMatch.new(BadmintonMatch.PARAMS, server)
			var seen := record(sim.event)
			for i in 20:
				var keys := held | (Keys.SWING if i >= 10 else 0)
				sim.step(keys if server == 0 else 0, keys if server == 1 else 0)
			var p := sim.players[server]
			check(_kinds(seen, &"serve") == 1 and p.feet.y == FLOOR and _kinds(seen, &"slide") == 0 and p.stamina == sim.params.stamina_max,
					"Seat %d's held keys (%d) do nothing after its serve" % [server, held])


## A copy that plays ahead of the server leaves the point to it: the shuttle rests, the players play on.
func _awaited_verdict() -> void:
	var sim := BadmintonMatch.new()
	sim.await_verdict = true
	sim.put_in_play(Vector2(450, FLOOR - 4), Vector2(0, 200), 0)
	var seen := record(sim.event)
	var from := sim.players[0].feet.x
	for i in 30:
		sim.step(Keys.RIGHT, 0)
	check(sim.grounded and sim.phase == Phase.RALLY and sim.score == PackedInt32Array([0, 0]) and _kinds(seen, &"point") + _kinds(seen, &"floor") == 0,
			"No point and no word of one before the verdict")
	check(sim.shuttle.y == FLOOR and sim.velocity == Vector2.ZERO, "The shuttle rests where it came down")
	check(sim.players[0].feet.x > from + 50.0, "The players play on")
	var plain := BadmintonMatch.new()
	plain.copy_state_from(sim)
	check(not plain.await_verdict, "It is the copy's own setting")
	# Whether a player whose keys are not here yet was touched is for the server to say.
	for unseen: int in [-1, 1]:
		var smash := BadmintonMatch.new()
		smash.unseen_seat = unseen
		smash.put_in_play(smash.players[1].chest() + Vector2(-60, 0), Vector2(1500, 0), 0)
		for i in 6:
			smash.step(0, 0)
		check_eq(smash.touched_body, 1 if unseen < 0 else -1, "A shuttle at the body of %s" % ["a player", "one whose keys are not known"][int(unseen >= 0)])


## Drops the shuttle inside the other seat's half, struck by `seat`: a point for `seat`.
func _give_point(sim: BadmintonMatch, seat: int) -> void:
	sim.put_in_play(Vector2(450.0 if seat == 0 else 190.0, FLOOR - 4.0), Vector2(0, 200), seat)
	sim.step(0, 0)
	sim.step(0, 0)
	var waited := 0
	while sim.phase == Phase.POINT and waited < 600:
		sim.step(0, 0)
		waited += 1


func _scoring() -> void:
	var p := BadmintonMatch.PARAMS
	var sweep := BadmintonMatch.new()
	var seen := record(sweep.event)
	for i in p.points_to_win:
		check(sweep.phase != Phase.FINISHED, "Not over at %d-0" % i)
		check_eq(sweep.match_point(0), i == p.points_to_win - 1, "Match point is told at %d-0" % i)
		_give_point(sweep, 0)
	check(sweep.phase == Phase.FINISHED and sweep.winner == 0 and _kinds(seen, &"match") == 1, "First to %d wins" % p.points_to_win)
	sweep.step(Keys.SWING, Keys.SWING)
	check_eq(sweep.score[0], p.points_to_win, "A finished match stays as it is")
	var close := BadmintonMatch.new()
	for i in p.points_to_win - 1:
		_give_point(close, 0)
		_give_point(close, 1)
	_give_point(close, 0)
	check(close.phase == Phase.SERVE and close.server == 0, "%d-%d is not over: win by %d" % [close.score[0], close.score[1], p.win_by])
	_give_point(close, 0)
	check(close.phase == Phase.FINISHED and close.winner == 0, "Two clear wins it")
	var cap := BadmintonMatch.new()
	for i in p.points_cap - 1:
		_give_point(cap, 0)
		_give_point(cap, 1)
	check(cap.phase != Phase.FINISHED and cap.match_point(0) and cap.match_point(1), "%d-%d: the next point wins" % [cap.score[0], cap.score[1]])
	_give_point(cap, 1)
	check(cap.phase == Phase.FINISHED and cap.winner == 1 and cap.score[1] == p.points_cap, "The cap ends it at %d" % p.points_cap)
	# After a point: a pause, then the winner serves from its place.
	var pause := BadmintonMatch.new()
	pause.put_in_play(Vector2(190.0, FLOOR - 4.0), Vector2(0, 200), 1)
	pause.step(0, 0)
	pause.step(0, 0)
	check(pause.phase == Phase.POINT and pause.longest_rally == 0, "A pause follows the point")
	for i in p.point_pause_ticks:
		pause.step(0, 0)
	check(pause.phase == Phase.SERVE and pause.server == 1 and pause.players[1].feet.x == BadmintonMatch.WIDTH - BadmintonMatch.HOME,
			"Then its winner serves from its place")


func _countdown() -> void:
	var p := BadmintonMatch.PARAMS
	var sim := BadmintonMatch.new(p, 0, true)
	check_eq(sim.phase, Phase.COUNTDOWN, "A match may open with the 3-2-1")
	for i in p.countdown_ticks - 1:
		sim.step(Keys.RIGHT | Keys.SWING, 0)
	check(sim.phase == Phase.COUNTDOWN and sim.players[0].feet.x == BadmintonMatch.HOME, "Nobody moves during it")
	var seen := record(sim.event)
	sim.step(Keys.RIGHT | Keys.SWING, 0)
	sim.step(Keys.RIGHT | Keys.SWING, 0)
	check(sim.phase == Phase.SERVE and _kinds(seen, &"serve") == 0, "A key held through it does not serve")


func _mirrored(keys: int) -> int:
	var out := keys & ~(Keys.LEFT | Keys.RIGHT)
	if keys & Keys.LEFT:
		out |= Keys.RIGHT
	if keys & Keys.RIGHT:
		out |= Keys.LEFT
	return out


## The keys of a scripted player that chases the shuttle and swings, jumps and slides on a fixed beat.
func _script_keys(sim: BadmintonMatch, seat: int, tick: int) -> int:
	var me := sim.players[seat]
	var keys := 0
	var gap := sim.shuttle.x - me.side * 20.0 - me.feet.x
	if absf(gap) > 6.0:
		keys |= Keys.RIGHT if gap > 0.0 else Keys.LEFT
	# Every 131 ticks it stops swinging and jumping for a moment, then slides.
	var beat := (tick + seat * 17) % 131
	if beat == 130:
		return keys | Keys.DASH
	if beat > 90:
		return keys
	if (tick + seat * 7) % 11 == 0:
		keys |= Keys.SWING
	if (tick + seat * 13) % 37 == 0:
		keys |= Keys.JUMP
	return keys


func _mirror() -> void:
	var a := BadmintonMatch.new(BadmintonMatch.PARAMS, 0)
	var b := BadmintonMatch.new(BadmintonMatch.PARAMS, 1)
	var largest := 0.0
	var same := true
	var hits := 0
	for tick in 3000:
		var left := _script_keys(a, 0, tick)
		var right := _script_keys(a, 1, tick + 5)
		a.step(left, right)
		b.step(_mirrored(right), _mirrored(left))
		largest = maxf(largest, maxf(absf(a.shuttle.x + b.shuttle.x - BadmintonMatch.WIDTH), absf(a.shuttle.y - b.shuttle.y)))
		same = same and a.score[0] == b.score[1] and a.score[1] == b.score[0] and a.phase == b.phase
		same = same and a.players[0].stamina == b.players[1].stamina and a.players[1].slide_tick == b.players[0].slide_tick
		hits = a.stats[0][&"hits"] + a.stats[1][&"hits"]
		if a.phase == Phase.FINISHED:
			break
	check(largest < 0.01 and same, "Mirrored play agrees (max %.3f px)" % largest)
	check(hits >= 6 and a.score[0] + a.score[1] >= 3, "The mirrored match really played (%d hits, %d-%d)" % [hits, a.score[0], a.score[1]])
	check(a.stats[0][&"slides"] + a.stats[1][&"slides"] >= 2, "It slid too (%d slides)" % (a.stats[0][&"slides"] + a.stats[1][&"slides"]))


func _repeatable() -> void:
	var a := BadmintonMatch.new()
	var b := BadmintonMatch.new()
	for tick in 1500:
		a.step(_script_keys(a, 0, tick), _script_keys(a, 1, tick + 5))
		b.step(_script_keys(b, 0, tick), _script_keys(b, 1, tick + 5))
	check(a.shuttle == b.shuttle and a.velocity == b.velocity and a.score == b.score and a.players[1].feet == b.players[1].feet,
			"The same keys give the same match")
	var copy := BadmintonMatch.new()
	copy.copy_state_from(a)
	for tick in range(1500, 1800):
		var left := _script_keys(a, 0, tick)
		var right := _script_keys(a, 1, tick + 5)
		a.step(left, right)
		copy.step(left, right)
	check(copy.shuttle == a.shuttle and copy.score == a.score and copy.stats[0] == a.stats[0], "A copied match carries on the same")


## A shuttle at the height of the face (some 20 px above the chest, below the tape): jammed in front it still goes
## over from mid-court, and just past the head it is still met.
func _face_height() -> void:
	var p := BadmintonMatch.PARAMS
	for rel: Vector2 in [Vector2(25, -16), Vector2(20, -20), Vector2(10, -24)]:
		for feet_x: float in [180.0, 220.0, 250.0]:
			var sim := _held(rel, feet_x)
			_swing_at(sim, rel, Keys.SWING, 4)
			var row := BadmintonFlight.height_at(sim.shuttle, sim.velocity, p, NET_X, FLOOR)
			check(sim.last_grade == Grade.LATE and row <= BadmintonMatch.NET_TOP - p.net_clearance + 1.0,
					"A Late contact at the face %s from x=%d clears the tape (row %.0f)" % [rel, feet_x, row])
	var sim := BadmintonMatch.new()
	check(sim.in_reach(0, sim.players[0].chest() + Vector2(-22, -16)), "A shuttle just past the head is still within the racket's reach")
	check(not sim.in_reach(0, sim.players[0].chest() + Vector2(-22, 16)), "Not one behind the back below the chest")
	check(not sim.in_reach(0, sim.players[0].chest() + Vector2(-50, -36)), "Nor one well behind the head")
	# A flat drive at the face, swung at late: it has passed the head when the racket comes round.
	var drive := BadmintonMatch.new()
	drive.players[0].feet = Vector2(120.0, FLOOR)
	drive.put_in_play(drive.players[0].chest() + Vector2(110, -22), Vector2(-800, -120), 1)
	for i in 30:
		drive.step(Keys.SWING if i == 12 else 0, 0)
		if drive.last_hitter == 0:
			break
	check(drive.last_hitter == 0 and drive.last_grade == Grade.LATE and BadmintonFlight.landing(drive.shuttle, drive.velocity, p, FLOOR).x > NET_X,
			"A drive at the face swung at late is scrambled back over the net")


## A swing that meets nothing knows why: [the shuttle from the chest, its speed, the hitter, the reason] (seat 0's frame).
func _whiff_reasons() -> void:
	for case: Array in [[Vector2(10, -230), Vector2(0, 0), 1, &"early"], [Vector2(-20, -55), Vector2(-900, -200), 1, &"late"],
			[Vector2(-120, -150), Vector2(0, 0), 1, &"reach"], [Vector2(330, -200), Vector2(-100, -300), 1, &"miss"],
			[Vector2(150, -200), Vector2(400, -300), 0, &""], [Vector2(190, -10), Vector2(-500, 0), 1, &""]]:
		for seat in 2:
			var sim := BadmintonMatch.new()
			sim.players[seat].feet = _for_seat(seat, Vector2(180, BadmintonMatch.FLOOR))
			var flip := 1.0 if seat == 0 else -1.0
			var rel: Vector2 = case[0]
			var speed: Vector2 = case[1]
			sim.put_in_play(sim.players[seat].chest() + Vector2(rel.x * flip, rel.y), Vector2(speed.x * flip, speed.y), case[2] if seat == 0 else 1 - case[2])
			var seen := record(sim.event)
			for i in 12:
				var keys := Keys.SWING if i == 0 else 0
				sim.step(keys if seat == 0 else 0, keys if seat == 1 else 0)
			check_eq(_kinds(seen, &"whiff"), 1, "Seat %d swings at nothing (%s)" % [seat, rel])
			check_eq(sim.whiff_why, case[3], "And it is told why")
	var sim := BadmintonMatch.new()
	sim.whiff_why = &"late"
	sim.reach_ago = PackedInt32Array([3, 7])
	var copy := BadmintonMatch.new()
	copy.copy_state_from(sim)
	check(copy.whiff_why == &"late" and copy.reach_ago == sim.reach_ago, "A copy of the match knows it too")
