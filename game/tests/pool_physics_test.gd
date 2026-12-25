extends SceneTreeTest
## godot --headless --path game --script res://tests/pool_physics_test.gd
## The pool table's physics (PD-102): the table and the rack, a shot as whole numbers, energy, a thousand breaks
## without a ball passing through another or leaving the table, repeatability and the snapshot, follow, stop and
## draw, side spin off a cushion, the pockets and their jaws, and the aiming geometry against the simulation.
## It prints PoolSimHash's fingerprint of a hundred breaks, to compare with the Linux server's and the browser's
## (QA-03); `-- --hash` runs only that.

const TABLE: PoolTable = preload("res://data/minigames/pool/table.tres")
const PARAMS: PoolParams = preload("res://data/minigames/pool/match.tres")
const CUE := PoolSim.CUE
## Ticks by which every shot has come to rest.
const REST_TICKS := 900


func run_tests() -> void:
	if OS.get_cmdline_user_args().has("--hash"):
		_sim_hash()
		return
	_table()
	_rack()
	_shot_numbers()
	_placing()
	_energy()
	_breaks()
	_repeatable()
	_snapshot()
	_follow_stop_draw()
	_side_spin()
	_rolling()
	_pockets()
	_jaws()
	_aim()
	_copy()
	_sim_hash()
	check(true, "Ran to the end")


func _sim() -> PoolSim:
	return PoolSim.new(TABLE, PARAMS)


## A table with only the balls of `balls` (ball → place).
func _only(balls: Dictionary) -> PoolSim:
	var sim := _sim()
	for ball in PoolSim.BALLS:
		sim.remove(ball)
	for ball: int in balls:
		sim.potted[ball] = 0
		check(sim.place(ball, balls[ball]), "Ball %d can be placed at %s" % [ball, balls[ball]])
	return sim


## Steps until the table rests; the ticks it took (`limit` when it did not).
func _run(sim: PoolSim, limit: int = REST_TICKS, seen: Array = []) -> int:
	for tick in limit:
		if sim.is_at_rest():
			return tick
		sim.step()
		for at in range(0, sim.hits.size(), PoolSim.HIT_SIZE):
			seen.append(sim.hits.slice(at, at + PoolSim.HIT_SIZE))
	return limit


func _table() -> void:
	var table := TABLE.build()
	check_eq(table.rail_count, 6, "Six rails")
	check_eq(table.seg_a.size(), 18, "Six rails and twelve jaws")
	check_eq(table.knuckles.size(), 12, "A knuckle at each end of a rail")
	check_eq(table.pockets.size(), 6, "Six pockets")
	check_eq(table.pocket_mouths.size(), 6, "A mouth for each pocket")
	for s in table.seg_a.size():
		check(is_equal_approx(table.seg_n[s].length(), 1.0) and absf(table.seg_n[s].dot(table.seg_d[s])) < 0.0001,
				"Cushion %d has a unit normal square to it" % s)
		var middle := table.seg_a[s] + table.seg_d[s] * (table.seg_len[s] * 0.5)
		if s < table.rail_count:
			check(table.seg_n[s].dot(table.centre() - middle) > 0.0, "Rail %d faces the table" % s)
	for pocket in 6:
		check(not table.holds(table.pockets[pocket]), "Pocket %d lies outside the playing surface" % pocket)
		# Mirror images: the table is the same seen from either end and either side.
		var mirrored := Vector2(table.width - table.pockets[pocket].x, table.pockets[pocket].y)
		check(table.pockets.has(mirrored), "Pocket %d has its mirror image" % pocket)
	check(table.holds(table.foot_spot()) and table.holds(Vector2(table.head_x(), table.height * 0.5)), "The spots are on the table")


func _rack() -> void:
	var sim := _sim()
	var radius := TABLE.ball_radius
	for rack_seed in 20:
		sim.rack(rack_seed)
		var places := TABLE.rack_places()
		check(sim.pos[PoolSim.EIGHT].distance_to(places[4]) < 0.01, "The 8 is in the middle of the rack (seed %d)" % rack_seed)
		var corners: Array[int] = []
		for ball in range(1, PoolSim.BALLS):
			if sim.pos[ball].distance_to(places[10]) < 0.01 or sim.pos[ball].distance_to(places[14]) < 0.01:
				corners.append(ball)
		check(corners.size() == 2 and (corners[0] < 8) != (corners[1] < 8), "The back corners are one of each group (seed %d)" % rack_seed)
		var apart := true
		for a in PoolSim.BALLS:
			check(sim.on_table(a) and TABLE.holds(sim.pos[a]), "Ball %d is racked on the table" % a)
			for b in range(a + 1, PoolSim.BALLS):
				apart = apart and sim.pos[a].distance_to(sim.pos[b]) >= radius * 2.0
		check(apart, "No two racked balls overlap (seed %d)" % rack_seed)
		check(sim.pos[CUE].x <= TABLE.head_x() + 0.01, "The cue ball starts on the head string")
		check(sim.is_at_rest(), "A racked table is at rest")
	sim.rack(4)
	var first := sim.to_bytes()
	sim.rack(4)
	check(sim.to_bytes() == first, "The same seed racks the same table")
	sim.rack(5)
	check(sim.to_bytes() != first, "Another seed racks another table")


func _shot_numbers() -> void:
	var shot := PoolShot.make(Vector2(1, 1).normalized(), 0.5, Vector2(0.3, -0.4))
	check(shot.direction().distance_to(Vector2(1, 1).normalized()) < 0.00001, "A shot keeps its direction")
	check_eq(shot.power, 500, "Half power is 500")
	check_eq([shot.spin_x, shot.spin_y], [30, -40], "The spin is in hundredths")
	var again := PoolShot.from_numbers(shot.angle, shot.power, shot.spin_x, shot.spin_y)
	check_eq([again.angle, again.power, again.spin_x, again.spin_y], [shot.angle, shot.power, shot.spin_x, shot.spin_y],
			"A shot made from its numbers is the same shot")
	var wild := PoolShot.from_numbers(-5, 4000, 100, 100)
	check_eq(wild.angle, PoolShot.TURN - 5, "An angle wraps into one turn")
	check_eq(wild.power, PoolShot.POWER_MAX, "Power is capped")
	check(wild.spin_x * wild.spin_x + wild.spin_y * wild.spin_y <= PoolShot.SPIN_MAX * PoolShot.SPIN_MAX, "The tip stays inside the ball's circle")
	check(PoolShot.make(Vector2.LEFT, 2.0).power == PoolShot.POWER_MAX and PoolShot.make(Vector2.LEFT, -1.0).power == 0, "Strength is kept in 0…1")
	check(is_equal_approx(PARAMS.speed_for(0.0), PARAMS.min_speed) and is_equal_approx(PARAMS.speed_for(1.0), PARAMS.max_speed), "Power runs from the least speed to the most")


func _placing() -> void:
	var sim := _sim()
	sim.rack(1)
	check(not sim.can_place(CUE, sim.pos[1]), "A ball cannot be put on another")
	check(not sim.can_place(CUE, Vector2(2, 50)), "A ball cannot be put inside a cushion")
	check(not sim.place(CUE, Vector2(-40, -40)), "A ball cannot be put off the table")
	check(sim.place(CUE, Vector2(200, 60)) and sim.pos[CUE] == Vector2(200, 60), "A ball is put down where there is room")
	var spot := sim.free_spot(PoolSim.EIGHT, sim.pos[3])
	check(sim.can_place(PoolSim.EIGHT, spot), "The nearest free spot is free")
	check(absf(spot.y - sim.pos[3].y) < 0.01, "It is looked for along the table")


## The energy of the balls never grows from one tick to the next, whatever the shot.
func _energy() -> void:
	var sim := _sim()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261209
	var grew := 0
	var slowest := 0
	for shot in 200:
		sim.rack(shot)
		sim.place(CUE, Vector2(rng.randf_range(20, 110), rng.randf_range(20, 212)))
		var aim := Vector2.from_angle(rng.randf_range(-0.6, 0.6))
		sim.strike(PoolShot.make(aim, rng.randf_range(0.2, 1.0), Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))))
		var before := sim.energy()
		var ticks := 0
		while not sim.is_at_rest() and ticks < REST_TICKS:
			sim.step()
			var now := sim.energy()
			if now > before * 1.000001 + 0.01:
				grew += 1
			before = now
			ticks += 1
		slowest = maxi(slowest, ticks)
	check_eq(grew, 0, "No tick of 200 shots adds energy")
	check(slowest < REST_TICKS, "Every one of them comes to rest (slowest: %d ticks)" % slowest)


## A thousand breaks at full power from all over the kitchen: no ball goes through another, ends on another, or
## leaves the table without a pocket.
func _breaks() -> void:
	var sim := _sim()
	var radius := TABLE.ball_radius
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var deepest := 0.0
	var overlapping := 0
	var outside := 0
	var unfinished := 0
	var slowest := 0
	var potted := 0
	var lost := 0
	for shot in 1000:
		sim.rack(shot)
		sim.place(CUE, Vector2(rng.randf_range(12, TABLE.head_x()), rng.randf_range(12, TABLE.height - 12)))
		var target := TABLE.foot_spot() + Vector2(rng.randf_range(-3, 30), rng.randf_range(-20, 20))
		var spin := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) if shot % 2 == 0 else Vector2.ZERO
		sim.strike(PoolShot.make((target - sim.pos[CUE]).normalized(), 1.0, spin))
		var ticks := 0
		while not sim.is_at_rest() and ticks < REST_TICKS:
			sim.step()
			ticks += 1
			for at in range(0, sim.hits.size(), PoolSim.HIT_SIZE):
				if sim.hits[at] == PoolSim.HIT_POCKET:
					potted += 1
					# A ball that left without reaching a pocket's circle was caught by the guard.
					var pocket := sim.hits[at + 2]
					if sim.pos[sim.hits[at + 1]].distance_to(TABLE.pockets[pocket]) > TABLE.pocket_radii[pocket] + 0.01:
						lost += 1
			# Every tick of the first hundred breaks, and the resting table of them all.
			if shot < 100 or sim.is_at_rest():
				for a in PoolSim.BALLS:
					if not sim.on_table(a):
						continue
					var at := sim.pos[a]
					if at.x < -radius or at.x > TABLE.width + radius or at.y < -radius or at.y > TABLE.height + radius:
						outside += 1
					for b in range(a + 1, PoolSim.BALLS):
						if sim.on_table(b):
							deepest = maxf(deepest, radius * 2.0 - at.distance_to(sim.pos[b]))
		if ticks >= REST_TICKS:
			unfinished += 1
		slowest = maxi(slowest, ticks)
		for a in PoolSim.BALLS:
			for b in range(a + 1, PoolSim.BALLS):
				if sim.on_table(a) and sim.on_table(b) and sim.pos[a].distance_to(sim.pos[b]) < radius * 2.0 - 0.05:
					overlapping += 1
			if sim.on_table(a) and not TABLE.holds(sim.pos[a]):
				# Hanging in a pocket's mouth is allowed: the centre is past the rail's line but short of the pocket.
				var near := INF
				for pocket in 6:
					near = minf(near, sim.pos[a].distance_to(TABLE.pockets[pocket]))
				if near > 30.0:
					outside += 1
	check(deepest < 0.05, "No two balls are ever inside each other (deepest: %.4f px)" % deepest)
	check_eq(overlapping, 0, "No break ends with a ball on another")
	check_eq(outside, 0, "No ball is ever outside the table")
	check_eq(lost, 0, "No ball leaves the table except through a pocket")
	check_eq(unfinished, 0, "Every break comes to rest (slowest: %d ticks)" % slowest)
	check(potted > 100, "Breaks pot balls now and then (%d in 1000)" % potted)


func _repeatable() -> void:
	var a := _sim()
	var b := _sim()
	for sim: PoolSim in [a, b]:
		sim.rack(11)
		sim.strike(PoolShot.make(Vector2(1, 0.03).normalized(), 0.9, Vector2(0.4, -0.5)))
	var racked := a.pos.duplicate()
	var same := true
	for tick in 400:
		a.step()
		b.step()
		same = same and a.to_bytes() == b.to_bytes() and a.hits == b.hits
	check(same, "The same shot on the same table is the same, tick for tick")
	var moved := range(PoolSim.BALLS).filter(func(ball: int) -> bool: return not a.pos[ball].is_equal_approx(racked[ball])).size()
	check(moved > PoolSim.BALLS / 2, "It ran: the shot moved %d balls" % moved)


## A table read back from its snapshot in the middle of a shot carries on exactly as the first one.
func _snapshot() -> void:
	var first := _sim()
	first.rack(3)
	first.strike(PoolShot.make(Vector2.RIGHT, 1.0, Vector2(0.2, 0.6)))
	var second := _sim()
	var same := true
	var sizes := PackedInt32Array()
	for tick in 500:
		first.step()
		if tick % 3 == 0:
			var buffer := StreamPeerBuffer.new()
			buffer.data_array = first.to_bytes()
			sizes.append(buffer.data_array.size())
			second.read(buffer)
		else:
			second.step()
		same = same and first.to_bytes() == second.to_bytes()
	check(same, "A table restored from a snapshot steps as the table it came from")
	check(first.is_at_rest(), "The shot came to rest")
	var largest := 0
	for size in sizes:
		largest = maxi(largest, size)
	check(largest <= PoolSim.BALLS * 30, "A snapshot of the balls is at most 30 bytes a ball (%d)" % largest)
	check(first.to_bytes().size() <= PoolSim.BALLS * 10, "A resting table is at most 10 bytes a ball")


## Where the cue ball stops after a full hit on a ball close by, on the line into a corner pocket (the struck ball
## drops, so it cannot come back): struck high it follows, in the middle it stops near the place they met, low it
## comes back.
func _follow_stop_draw() -> void:
	var table := TABLE.build()
	var mouth := table.pocket_mouths[5]
	# Not the diagonal: a cue ball drawn back along it would drop in the opposite corner.
	var line := (mouth - Vector2(140, 40)).normalized()
	var object := mouth - line * 130.0
	var start := object - line * 40.0
	var meeting := (object - line * (TABLE.ball_radius * 2.0) - start).dot(line)
	var ends: Dictionary[String, float] = {}
	for stroke: Array in [["follow", 1.0], ["stop", 0.0], ["draw", -1.0]]:
		var sim := _only({CUE: start, 1: object})
		sim.strike(PoolShot.make(line, 0.45, Vector2(0.0, stroke[1])))
		var seen: Array = []
		check(_run(sim, REST_TICKS, seen) < REST_TICKS, "The %s shot comes to rest" % stroke[0])
		check(seen.size() > 0 and seen[0][0] == PoolSim.HIT_BALL and seen[0][1] == CUE and seen[0][2] == 1, "The cue ball meets ball 1 first (%s)" % stroke[0])
		check(not sim.on_table(1), "A full hit on the line to the pocket pots the ball (%s)" % stroke[0])
		# A cue ball that followed all the way into the pocket ran on as far as it could.
		ends[stroke[0]] = (sim.pos[CUE] - start).dot(line) - meeting if sim.on_table(CUE) else 1000.0
		if stroke[0] == "stop":
			var off := sim.pos[CUE] - start
			check(absf(off.dot(Vector2(-line.y, line.x))) < 1.0, "A full hit stays on its line (%s)" % stroke[0])
	check(ends["follow"] > 30.0, "Struck high, the cue ball runs on (%.1f px past the meeting)" % ends["follow"])
	check(absf(ends["stop"]) < 12.0, "Struck in the middle from close by, it stops near the meeting (%.1f px)" % ends["stop"])
	check(ends["draw"] < -30.0, "Struck low, it comes back (%.1f px)" % ends["draw"])
	# From far away and slowly the low hit has turned into a roll before it arrives, so the cue ball follows after all.
	var far := _only({CUE: object - line * 300.0, 1: object})
	far.strike(PoolShot.make(line, 0.3, Vector2(0.0, -1.0)))
	_run(far)
	check(not far.on_table(CUE) or (far.pos[CUE] - object).dot(line) > -TABLE.ball_radius * 2.0, "A slow draw from far away has become a roll and follows")


## Side spin changes the angle off a cushion: a tip to the right sends the ball to the shooter's right.
func _side_spin() -> void:
	var ends: Dictionary[int, float] = {}
	for side: int in [-1, 0, 1]:
		var sim := _only({CUE: Vector2(232, 150)})
		# Straight up the table into the top rail (between the corner and the side pocket).
		sim.place(CUE, Vector2(120, 150))
		sim.strike(PoolShot.make(Vector2.UP, 0.4, Vector2(side, 0.0)))
		var seen: Array = []
		var ticks := 0
		while seen.is_empty() and ticks < 200:
			sim.step()
			for at in range(0, sim.hits.size(), PoolSim.HIT_SIZE):
				seen.append(sim.hits.slice(at, at + PoolSim.HIT_SIZE))
			ticks += 1
		check(not seen.is_empty() and seen[0][0] == PoolSim.HIT_CUSHION, "The ball reaches the rail (tip %d)" % side)
		ends[side] = sim.vel[CUE].x
		check(sim.vel[CUE].y > 0.0, "It comes back off the rail (tip %d)" % side)
	check(absf(ends[0]) < 0.01, "With no side spin a square hit comes straight back")
	# Shooting up the screen, the shooter's right is +x.
	check(ends[1] > 5.0, "A tip to the right sends it to the right (%.1f px/s)" % ends[1])
	check(ends[-1] < -5.0, "A tip to the left sends it to the left (%.1f px/s)" % ends[-1])
	check(is_equal_approx(ends[1], -ends[-1]), "Left and right are mirror images")


## A ball sent off sliding ends up rolling at 5/7 of its speed, and a rolling ball stops.
func _rolling() -> void:
	var sim := _only({CUE: Vector2(40, 116)})
	sim.strike(PoolShot.make(Vector2.RIGHT, 0.3))
	var start := sim.vel[CUE].x
	check(sim.roll[CUE] == Vector2.ZERO, "A ball struck in the middle starts sliding")
	var rolled_at := -1.0
	for tick in 120:
		sim.step()
		if rolled_at < 0.0 and sim.roll[CUE] == sim.vel[CUE]:
			rolled_at = sim.vel[CUE].x
	check(rolled_at > 0.0, "It comes to roll")
	check(absf(rolled_at / start - 5.0 / 7.0) < 0.02, "A slide turns into a roll at 5/7 of the speed (%.3f)" % (rolled_at / start))
	check(_run(sim) < REST_TICKS and sim.vel[CUE] == Vector2.ZERO, "A rolling ball stops")
	var natural := _only({CUE: Vector2(40, 116)})
	natural.strike(PoolShot.make(Vector2.RIGHT, 0.3, Vector2(0.0, 0.4 / PARAMS.max_offset)))
	var struck := natural.vel[CUE].x
	natural.step()
	check(natural.vel[CUE].x > struck * 0.99, "A ball struck at 2/5 of its radius rolls from the start")


func _pockets() -> void:
	var table := TABLE.build()
	for pocket in 6:
		var mouth := table.pocket_mouths[pocket]
		var start := mouth + (table.centre() - mouth).normalized() * 80.0
		if pocket == 1 or pocket == 4:
			start = Vector2(mouth.x, table.height * 0.5)
		var sim := _only({1: start})
		sim.vel[1] = (mouth - start).normalized() * 300.0
		sim.roll[1] = sim.vel[1]
		var seen: Array = []
		_run(sim, REST_TICKS, seen)
		check(not sim.on_table(1), "A ball rolled at the middle of pocket %d drops" % pocket)
		check(seen.size() == 1 and seen[0][0] == PoolSim.HIT_POCKET and seen[0][2] == pocket, "It drops in pocket %d and touches nothing on the way" % pocket)
		check_eq(sim.potted[1], pocket + 1, "The table remembers the pocket")
		check(sim.is_at_rest(), "A potted ball is at rest")
	# A slow ball too.
	var slow := _only({1: Vector2(60, 60)})
	slow.vel[1] = (table.pocket_mouths[0] - Vector2(60, 60)).normalized() * 140.0
	slow.roll[1] = slow.vel[1]
	_run(slow)
	check(not slow.on_table(1), "A slow ball drops as well")
	# And the fastest ball there is, straight in.
	var fast := _only({CUE: Vector2(232, 116)})
	fast.strike(PoolShot.make((table.pocket_mouths[5] - Vector2(232, 116)).normalized(), 1.0))
	_run(fast)
	check_eq(fast.potted[CUE], 6, "The fastest ball does not jump a pocket")


func _jaws() -> void:
	var table := TABLE.build()
	# Along the top rail, past the side pocket: the ball stays on the table.
	var along := _only({1: Vector2(160, TABLE.ball_radius)})
	along.vel[1] = Vector2(260, 0)
	along.roll[1] = along.vel[1]
	for tick in 60:
		along.step()
	check(along.on_table(1) and along.pos[1].x > table.width * 0.5 + table.side_gap, "A ball running along the rail passes the side pocket")
	# Square into the nose of a rail right beside a pocket: it comes back.
	var beside := _only({1: Vector2(table.corner_gap + 8.0, 60)})
	beside.vel[1] = Vector2(0, -300)
	beside.roll[1] = beside.vel[1]
	var seen: Array = []
	_run(beside, REST_TICKS, seen)
	check(beside.on_table(1), "A ball that meets the rail beside a pocket stays on the table")
	check(seen.size() > 0 and seen[0][0] == PoolSim.HIT_CUSHION, "It meets the cushion")
	# Aimed at a side pocket's knuckle from a shallow angle: it rattles and stays out.
	var knuckle := Vector2(table.width * 0.5 + table.side_gap, 0)
	var shallow := _only({1: knuckle + Vector2(-150, 40)})
	var sent := PoolSim._cut((Vector2(152, TABLE.ball_radius * 0.6 - 40)).normalized() * 400.0)
	shallow.vel[1] = sent
	shallow.roll[1] = sent
	seen = []
	_run(shallow, REST_TICKS, seen)
	check(seen.size() > 0 and seen[0][0] == PoolSim.HIT_CUSHION, "A ball sent at the far knuckle of a side pocket hits it")
	check(shallow.on_table(1), "It does not drop")
	# Symmetry: the same shot mirrored top to bottom ends mirrored.
	var mirrored := _only({1: Vector2(knuckle.x - 150, table.height - 40)})
	mirrored.vel[1] = Vector2(sent.x, -sent.y)
	mirrored.roll[1] = mirrored.vel[1]
	_run(mirrored)
	check(mirrored.pos[1].distance_to(Vector2(shallow.pos[1].x, table.height - shallow.pos[1].y)) < 0.5, "The table plays the same top and bottom")


## The aiming geometry says which ball is met, where, and the line the struck ball leaves on: the simulation agrees.
func _aim() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var worst := 0.0
	var tried := 0
	while tried < 60:
		var cue := Vector2(rng.randf_range(30, 200), rng.randf_range(30, 200))
		var object := Vector2(rng.randf_range(240, 430), rng.randf_range(30, 200))
		var sim := _only({CUE: cue, 1: object})
		# Aim off the centre of the ball by up to most of a ball: a cut.
		var offset := rng.randf_range(-0.85, 0.85) * TABLE.ball_radius * 2.0
		var line := (object - cue).normalized()
		var aim := (object + Vector2(-line.y, line.x) * offset - cue).normalized()
		var told: Dictionary = PoolAim.first_contact(sim, cue, aim)
		if told.kind != PoolAim.Kind.BALL:
			continue
		tried += 1
		check_eq(told.ball, 1, "The guide names the ball in the way")
		var shot := PoolShot.make(aim, 0.5)
		told = PoolAim.first_contact(sim, cue, shot.direction())
		sim.strike(shot)
		var met := false
		for tick in 200:
			sim.step()
			if sim.hits.size() > 0:
				met = sim.hits[0] == PoolSim.HIT_BALL
				break
		check(met, "The cue ball meets the ball the guide named")
		worst = maxf(worst, absf(sim.vel[1].angle_to(told.normal)))
	check(worst < deg_to_rad(0.3), "The struck ball leaves on the guide's line (worst: %.3f°)" % rad_to_deg(worst))
	var sim := _only({CUE: Vector2(100, 100), 1: Vector2(200, 100), 2: Vector2(300, 100)})
	var full: Dictionary = PoolAim.first_contact(sim, Vector2(100, 100), Vector2.RIGHT)
	check(full.kind == PoolAim.Kind.BALL and full.ball == 1, "The nearer of two balls on the line is met")
	check(is_equal_approx(full.distance, 100.0 - TABLE.ball_radius * 2.0) and full.glance == Vector2.ZERO and full.cut < 0.001, "A full hit has no cut and no glance")
	var rail: Dictionary = PoolAim.first_contact(sim, Vector2(100, 100), Vector2.UP)
	check(rail.kind == PoolAim.Kind.CUSHION and is_equal_approx(rail.at.y, TABLE.ball_radius), "A line up the table ends on the top rail")
	var pocket: Dictionary = PoolAim.first_contact(sim, Vector2(100, 100), (TABLE.build().pocket_mouths.get(0) - Vector2(100, 100)).normalized())
	check_eq(pocket.kind, PoolAim.Kind.POCKET, "A line into a corner ends in the pocket")
	var side: Dictionary = PoolAim.first_contact(sim, Vector2(232, 150), Vector2.UP)
	check_eq(side.kind, PoolAim.Kind.POCKET, "A line into a side pocket ends in the pocket")
	check(PoolAim.path_clear(sim, Vector2(100, 100), Vector2(190, 100), PackedInt32Array([CUE, 1])), "The way to the first ball is clear")
	check(not PoolAim.path_clear(sim, Vector2(100, 100), Vector2(290, 100), PackedInt32Array([CUE, 2])), "The first ball is in the way of the second")
	check(PoolAim.path_clear(sim, Vector2(100, 130), Vector2(290, 130), PackedInt32Array([CUE])), "A line well to the side is clear")
	var ghost := PoolAim.ghost(sim, 1, Vector2(400, 100))
	check(ghost.distance_to(Vector2(200 - TABLE.ball_radius * 2.0, 100)) < 0.001, "The ghost ball sits behind the ball, on the line to the target")


func _copy() -> void:
	var first := _sim()
	first.rack(2)
	first.strike(PoolShot.make(Vector2.RIGHT, 0.8))
	for tick in 30:
		first.step()
	var second := _sim()
	second.copy_state_from(first)
	check(second.to_bytes() == first.to_bytes(), "A copy holds the same table")
	var kept := first.to_bytes()
	for tick in 60:
		second.step()
	check(first.to_bytes() == kept, "Stepping the copy leaves the table it came from alone")
	for tick in 60:
		first.step()
	check(first.to_bytes() == second.to_bytes(), "Both end the same")


## The fingerprint of a hundred breaks: printed, and the same when worked out again.
func _sim_hash() -> void:
	var line := PoolSimHash.report()
	print(line)
	var value := line.get_slice(": ", 1).get_slice(" ", 0)
	check(value.length() == 64 and value.is_valid_hex_number(), "The hash is SHA-256 in hex (%s)" % value)
	check_eq(PoolSimHash.compute(3), PoolSimHash.compute(3), "The same breaks give the same hash")
	check(PoolSimHash.compute(3) != PoolSimHash.compute(4), "Another break changes it")
