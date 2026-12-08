class_name PoolSim
extends RefCounted
## Sixteen balls on the table at a fixed 60 Hz (PD-102). No node, no random number, no clock: the same shot on the
## same table gives the same result, so the computer player tries a shot on a copy and the server's snapshot puts a
## client's table back exactly (PD-103).
##
## A ball keeps its position, its velocity, its roll (the speed its turning would roll it along at: equal to the
## velocity when it rolls, and different while it slides) and its side spin (the speed of its edge, about the upright
## axis). The cloth acts on the slip `velocity − roll`: it slows the ball and turns the roll towards the velocity, so
## a ball struck low comes back after a full hit (draw), one struck high runs on (follow) and one struck in the middle
## stops. The equations are the textbook ones of a sliding and rolling sphere (as in pooltool's sources: Han 2005 and
## Alciatore's notes), written for a fixed step; the cushion is a restitution with a grip on side spin.
##
## step() cuts a tick so that no ball moves more than a share of its radius, and inside a cut finds each meeting of two
## balls, or of a ball and a cushion, at its own instant along the straight paths: a fast ball cannot pass through
## another, and the line two balls meet on is the true one.

const DT := 1.0 / 60.0
const BALLS := 16
const CUE := 0
const EIGHT := 8
## Positions, speeds and spins stay on this grid.
const GRID := 256.0
## What `hits` holds, four numbers each: the kind, the ball, the other ball, cushion or pocket, and the closing speed.
const HIT_BALL := 0
const HIT_CUSHION := 1
const HIT_POCKET := 2
const HIT_SIZE := 4
## Meetings worked out in one cut of a tick; past it the cut ends where it is (a packed rack settles over a few cuts).
const MAX_EVENTS := 48
const _KNUCKLE := 3
## Two balls this close (beyond touching) count as touching when a meeting is worked out.
const CONTACT_SLOP := 1.0 / 32.0
const SOLVER_ROUNDS := 16

var table: PoolTable
var params: PoolParams
var pos := PackedVector2Array()
var vel := PackedVector2Array()
var roll := PackedVector2Array()
var side := PackedFloat32Array()
## 0 on the table, otherwise the pocket's number plus one.
var potted := PackedByteArray()
## The meetings of the last step().
var hits := PackedInt32Array()
## Cuts and pair tests of the last step(): the work a tick cost, for the performance test.
var work_cuts: int = 0
var work_tests: int = 0


func _init(layout: PoolTable, tuning: PoolParams) -> void:
	table = layout.build()
	params = tuning
	pos.resize(BALLS)
	vel.resize(BALLS)
	roll.resize(BALLS)
	side.resize(BALLS)
	potted.resize(BALLS)
	rack(0)


## The opening table: the cue ball on the head string, the fifteen in the triangle. The 8 is in the middle, the two
## back corners are one of each group, and `rack_seed` orders the others.
func rack(rack_seed: int) -> void:
	var places := table.rack_places()
	var solids: Array[int] = [1, 2, 3, 4, 5, 6, 7]
	var stripes: Array[int] = [9, 10, 11, 12, 13, 14, 15]
	var rng := RandomNumberGenerator.new()
	rng.seed = rack_seed
	var corner_solid: int = solids.pop_at(rng.randi_range(0, solids.size() - 1))
	var corner_stripe: int = stripes.pop_at(rng.randi_range(0, stripes.size() - 1))
	var others: Array[int] = solids + stripes
	for i in range(others.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var kept := others[i]
		others[i] = others[j]
		others[j] = kept
	var swap := rng.randi_range(0, 1) == 1
	for place in places.size():
		var ball: int
		match place:
			4:
				ball = EIGHT
			10:
				ball = corner_stripe if swap else corner_solid
			14:
				ball = corner_solid if swap else corner_stripe
			_:
				ball = others.pop_back()
		_set_ball(ball, places[place])
	_set_ball(CUE, Vector2(table.head_x(), table.height * 0.5))


func _set_ball(ball: int, at: Vector2) -> void:
	pos[ball] = _on_grid(at)
	vel[ball] = Vector2.ZERO
	roll[ball] = Vector2.ZERO
	side[ball] = 0.0
	potted[ball] = 0


## Takes `ball` off the table without a pocket (tests and drills).
func remove(ball: int) -> void:
	_set_ball(ball, Vector2.ZERO)
	potted[ball] = 255


## Whether `ball` could be put down at `at`: on the surface and touching no other ball.
func can_place(ball: int, at: Vector2) -> bool:
	if not table.holds(at):
		return false
	var reach := table.ball_radius * 2.0
	for other in BALLS:
		if other != ball and potted[other] == 0 and pos[other].distance_squared_to(at) < reach * reach:
			return false
	return true


## Puts `ball` down at `at`, still; false (and nothing changes) when it cannot be there.
func place(ball: int, at: Vector2) -> bool:
	at = _on_grid(at)
	if not can_place(ball, at):
		return false
	_set_ball(ball, at)
	return true


## The free spot nearest to `at` for `ball`, looking along `along` and back (the 8 returning to the foot spot goes
## towards the foot rail first).
func free_spot(ball: int, at: Vector2, along: Vector2 = Vector2.RIGHT) -> Vector2:
	at = table.clamped(at)
	for step in 400:
		for direction: float in [1.0, -1.0]:
			var spot := at + along * (direction * step * 0.5)
			if can_place(ball, _on_grid(spot)):
				return _on_grid(spot)
	return at


## The cue strikes the cue ball, which must be on the table.
func strike(shot: PoolShot) -> void:
	var direction := shot.direction()
	var speed := params.speed_for(shot.strength())
	var tip := shot.spin() * params.max_offset
	vel[CUE] = _cut(direction * speed)
	# An impulse at height h above the centre turns the ball at 5/2 · v · h / R: the roll it would have rolling is v.
	roll[CUE] = _cut(direction * (speed * 2.5 * tip.y))
	# A tip to the right of centre spins the ball so that it leaves a cushion to the shooter's right.
	side[CUE] = _cut_number(-speed * 2.5 * tip.x)


func is_at_rest() -> bool:
	for ball in BALLS:
		if potted[ball] == 0 and (vel[ball] != Vector2.ZERO or roll[ball] != Vector2.ZERO):
			return false
	return true


## Stops every ball where it is (a shot that ran past its time).
func halt() -> void:
	for ball in BALLS:
		vel[ball] = Vector2.ZERO
		roll[ball] = Vector2.ZERO
		side[ball] = 0.0


func on_table(ball: int) -> bool:
	return potted[ball] == 0


## Twice the energy of the balls for a unit mass: speed² plus 2/5 of the turning speeds².
func energy() -> float:
	var total := 0.0
	for ball in BALLS:
		if potted[ball] == 0:
			total += vel[ball].length_squared() + 0.4 * (roll[ball].length_squared() + side[ball] * side[ball])
	return total


## One tick.
func step() -> void:
	hits.clear()
	work_cuts = 0
	work_tests = 0
	var fastest := 0.0
	var moving := false
	for ball in BALLS:
		if potted[ball] != 0:
			continue
		var speed := vel[ball].length_squared()
		if speed > 0.0 or roll[ball] != Vector2.ZERO:
			moving = true
			fastest = maxf(fastest, speed)
	if not moving:
		# The shot is over: a ball still spinning on the spot is stopped.
		side.fill(0.0)
		return
	var cuts := clampi(ceili(sqrt(fastest) * DT / (table.ball_radius * params.step_fraction)), 1, params.max_substeps)
	var h := DT / cuts
	work_cuts = cuts
	for cut in cuts:
		_friction(h)
		_advance(h)
	_snap()


## The cloth for `h` seconds.
func _friction(h: float) -> void:
	var slide := params.slide_decel() * h
	var rolling := params.roll_decel() * h
	var spinning := params.spin_decel() * h
	for ball in BALLS:
		if potted[ball] != 0:
			continue
		var v := vel[ball]
		var q := roll[ball]
		if side[ball] != 0.0:
			side[ball] = move_toward(side[ball], 0.0, spinning)
		if v == Vector2.ZERO and q == Vector2.ZERO:
			continue
		var slip := v - q
		var slipping := slip.length()
		var left := 1.0
		if slipping > 0.0:
			# The slip shrinks by 7/2 of the friction: 1 from the velocity, 5/2 from the roll.
			if slipping > 3.5 * slide:
				var along := slip / slipping
				vel[ball] = v - along * slide
				roll[ball] = q + along * (2.5 * slide)
				continue
			# It ends inside this cut: the ball rolls from there, at (5 v + 2 roll) / 7.
			left = 1.0 - slipping / (3.5 * slide)
			v = (v * 5.0 + q * 2.0) / 7.0
		var speed := v.length()
		var loss := rolling * left
		v = Vector2.ZERO if speed <= loss else v * ((speed - loss) / speed)
		vel[ball] = v
		roll[ball] = v


## Moves the balls for `h` seconds along straight paths, stopping at each meeting to work it out.
func _advance(h: float) -> void:
	var radius := table.ball_radius
	var reach := 4.0 * radius * radius
	var radius_squared := radius * radius
	var width := table.width
	var height := table.height
	var seg_a := table.seg_a
	var seg_d := table.seg_d
	var seg_len := table.seg_len
	var seg_n := table.seg_n
	var segments := seg_a.size()
	var knuckles := table.knuckles
	var remaining := h
	for event in MAX_EVENTS:
		var best := remaining
		var kind := -1
		var first := -1
		var second := -1
		for i in BALLS:
			if potted[i] != 0:
				continue
			var at := pos[i]
			var v := vel[i]
			var still := v == Vector2.ZERO
			for j in range(i + 1, BALLS):
				if potted[j] != 0:
					continue
				var other := vel[j]
				if still and other == Vector2.ZERO:
					continue
				work_tests += 1
				var gap := pos[j] - at
				var closing := other - v
				var approach := gap.dot(closing)
				if approach >= 0.0:
					continue
				var apart := gap.length_squared() - reach
				var when := 0.0
				if apart > 0.0:
					var rate := closing.length_squared()
					var root := approach * approach - rate * apart
					if root < 0.0:
						continue
					when = (-approach - sqrt(root)) / rate
				if when < best:
					best = when
					kind = HIT_BALL
					first = i
					second = j
			if still:
				continue
			var margin := radius + v.length() * remaining + 0.5
			if at.x > margin and at.x < width - margin and at.y > margin and at.y < height - margin:
				continue
			for s in segments:
				var normal := seg_n[s]
				var into := v.dot(normal)
				if into >= 0.0:
					continue
				var from := at - seg_a[s]
				var clear := from.dot(normal) - radius
				if clear < -radius:
					continue
				var when := 0.0 if clear <= 0.0 else clear / -into
				if when >= best:
					continue
				var along := (from + v * when).dot(seg_d[s])
				if along < 0.0 or along > seg_len[s]:
					continue
				best = when
				kind = HIT_CUSHION
				first = i
				second = s
			for k in knuckles.size():
				var from := at - knuckles[k]
				var approach := from.dot(v)
				if approach >= 0.0:
					continue
				var apart := from.length_squared() - radius_squared
				var when := 0.0
				if apart > 0.0:
					var rate := v.length_squared()
					var root := approach * approach - rate * apart
					if root < 0.0:
						continue
					when = (-approach - sqrt(root)) / rate
				if when < best:
					best = when
					kind = _KNUCKLE
					first = i
					second = k
		if best > 0.0:
			for ball in BALLS:
				if potted[ball] == 0 and vel[ball] != Vector2.ZERO:
					pos[ball] += vel[ball] * best
			_pot(width, height, radius)
		remaining -= best
		match kind:
			-1:
				return
			HIT_BALL:
				_collide(first, second, radius)
			HIT_CUSHION:
				_bounce(first, seg_n[second], second)
			_KNUCKLE:
				_bounce(first, (pos[first] - knuckles[second]).normalized(), -1)


## Balls `first` and `second` have just met. Every other pair that touches and closes at this instant is worked out
## with them, as one set: a ball that reaches two others together shares its speed between them whatever their
## numbers (taken one after the other, the first would take it all). Each pair must part at its closing speed times
## the restitution; the pushes are found by going round the set until they settle (projected Gauss-Seidel).
func _collide(first: int, second: int, radius: float) -> void:
	var touch := 2.0 * radius + CONTACT_SLOP
	touch *= touch
	var pair_a := PackedInt32Array([first])
	var pair_b := PackedInt32Array([second])
	for i in BALLS:
		if potted[i] != 0:
			continue
		for j in range(i + 1, BALLS):
			if potted[j] != 0 or (i == first and j == second):
				continue
			if vel[i] == Vector2.ZERO and vel[j] == Vector2.ZERO:
				continue
			var gap := pos[j] - pos[i]
			if gap.length_squared() <= touch and gap.dot(vel[j] - vel[i]) < 0.0:
				pair_a.append(i)
				pair_b.append(j)
	var count := pair_a.size()
	var normals := PackedVector2Array()
	var targets := PackedFloat32Array()
	var pushes := PackedFloat32Array()
	normals.resize(count)
	targets.resize(count)
	pushes.resize(count)
	for k in count:
		var normal := (pos[pair_b[k]] - pos[pair_a[k]]).normalized()
		var closing := (vel[pair_a[k]] - vel[pair_b[k]]).dot(normal)
		normals[k] = normal
		targets[k] = params.ball_restitution * closing
		hits.append_array(PackedInt32Array([HIT_BALL, pair_a[k], pair_b[k], int(closing)]))
	for round in (1 if count == 1 else SOLVER_ROUNDS):
		for k in count:
			var a := pair_a[k]
			var b := pair_b[k]
			var normal := normals[k]
			var parting := (vel[b] - vel[a]).dot(normal)
			var push := maxf(pushes[k] + (targets[k] - parting) * 0.5, 0.0)
			var change := normal * (push - pushes[k])
			pushes[k] = push
			vel[a] -= change
			vel[b] += change


## Ball `ball` leaves a cushion whose normal into the table is `normal`.
func _bounce(ball: int, normal: Vector2, cushion: int) -> void:
	var v := vel[ball]
	var into := v.dot(normal)
	var tangent := Vector2(-normal.y, normal.x)
	var along := v.dot(tangent)
	var push := -(1.0 + params.cushion_restitution) * into
	# The cushion grips the ball where they touch; that point moves at `along − side` along the cushion.
	var slip := along - side[ball]
	var grip := -signf(slip) * minf(params.cushion_friction * push, absf(slip) / 3.5)
	vel[ball] = normal * (-params.cushion_restitution * into) + tangent * (along + grip)
	side[ball] -= 2.5 * grip
	var q := roll[ball]
	roll[ball] = q - normal * (q.dot(normal) * (1.0 + params.cushion_roll_keep))
	hits.append_array(PackedInt32Array([HIT_CUSHION, ball, cushion, int(-into)]))


## Balls whose centre is inside a pocket (or, as a guard, off the table) leave the table.
func _pot(width: float, height: float, radius: float) -> void:
	var pockets := table.pockets
	var radii := table.pocket_radii
	var edge := radius + 1.0
	for ball in BALLS:
		if potted[ball] != 0:
			continue
		var at := pos[ball]
		if at.x > edge and at.x < width - edge and at.y > edge and at.y < height - edge:
			continue
		var nearest := -1
		var nearest_gap := INF
		var inside := false
		for pocket in pockets.size():
			var gap := at.distance_squared_to(pockets[pocket])
			if gap < nearest_gap:
				nearest_gap = gap
				nearest = pocket
			if gap <= radii[pocket] * radii[pocket]:
				inside = true
				nearest = pocket
				break
		var lost := at.x < -edge * 2.0 or at.x > width + edge * 2.0 or at.y < -edge * 2.0 or at.y > height + edge * 2.0
		if inside or lost:
			hits.append_array(PackedInt32Array([HIT_POCKET, ball, nearest, int(vel[ball].length())]))
			potted[ball] = nearest + 1
			vel[ball] = Vector2.ZERO
			roll[ball] = Vector2.ZERO
			side[ball] = 0.0


## Back onto the grid: speeds and spins towards zero (a tick never adds energy), positions to the nearest point.
func _snap() -> void:
	for ball in BALLS:
		if potted[ball] != 0:
			continue
		if vel[ball] == Vector2.ZERO and roll[ball] == Vector2.ZERO:
			continue
		pos[ball] = _on_grid(pos[ball])
		vel[ball] = _cut(vel[ball])
		roll[ball] = _cut(roll[ball])
		side[ball] = _cut_number(side[ball])


static func _on_grid(point: Vector2) -> Vector2:
	return (point * GRID).round() / GRID


static func _cut(value: Vector2) -> Vector2:
	return Vector2(int(value.x * GRID), int(value.y * GRID)) / GRID


static func _cut_number(value: float) -> float:
	return int(value * GRID) / GRID


func copy_state_from(source: PoolSim) -> void:
	pos = source.pos.duplicate()
	vel = source.vel.duplicate()
	roll = source.roll.duplicate()
	side = source.side.duplicate()
	potted = source.potted.duplicate()


## The whole state, bit for bit: a table read back from it steps exactly as this one does. A ball at rest costs
## 9 bytes, a moving one 29.
func write(buffer: StreamPeerBuffer) -> void:
	for ball in BALLS:
		buffer.put_u8(potted[ball])
		if potted[ball] != 0:
			continue
		buffer.put_float(pos[ball].x)
		buffer.put_float(pos[ball].y)
		var active := vel[ball] != Vector2.ZERO or roll[ball] != Vector2.ZERO or side[ball] != 0.0
		buffer.put_u8(int(active))
		if active:
			buffer.put_float(vel[ball].x)
			buffer.put_float(vel[ball].y)
			buffer.put_float(roll[ball].x)
			buffer.put_float(roll[ball].y)
			buffer.put_float(side[ball])


func read(buffer: StreamPeerBuffer) -> void:
	for ball in BALLS:
		potted[ball] = buffer.get_u8()
		pos[ball] = Vector2.ZERO
		vel[ball] = Vector2.ZERO
		roll[ball] = Vector2.ZERO
		side[ball] = 0.0
		if potted[ball] != 0:
			continue
		pos[ball] = Vector2(buffer.get_float(), buffer.get_float())
		if buffer.get_u8() != 0:
			vel[ball] = Vector2(buffer.get_float(), buffer.get_float())
			roll[ball] = Vector2(buffer.get_float(), buffer.get_float())
			side[ball] = buffer.get_float()


func to_bytes() -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	write(buffer)
	return buffer.data_array
