class_name PoolAim
extends RefCounted
## The geometry of a shot before it is played (PD-102): what the cue ball meets first on a straight line, and where
## the two balls go from there. The aiming guide draws it and the computer player lists its shots with it. It is
## plain geometry: no friction, no spin.

enum Kind { NOTHING, BALL, CUSHION, POCKET }


## What a ball leaving `from` along `direction` (a unit vector) meets first. Returns `kind`, `at` (the centre of the
## moving ball at that moment), `distance`, and for a ball: `ball`, `normal` (the line the struck ball leaves on),
## `cut` (the angle between the shot and that line, 0 for a full hit) and `glance` (the line the moving ball leaves
## on, zero for a full hit).
static func first_contact(sim: PoolSim, from: Vector2, direction: Vector2, moving: int = PoolSim.CUE) -> Dictionary:
	var table := sim.table
	var radius := table.ball_radius
	var best := INF
	var result := {"kind": Kind.NOTHING, "at": from, "distance": 0.0}
	var reach := 4.0 * radius * radius
	for ball in PoolSim.BALLS:
		if ball == moving or sim.potted[ball] != 0:
			continue
		var gap := sim.pos[ball] - from
		var along := gap.dot(direction)
		if along <= 0.0:
			continue
		var off := gap.length_squared() - along * along
		if off >= reach:
			continue
		var distance := along - sqrt(reach - off)
		if distance < best and distance >= 0.0:
			best = distance
			var at := from + direction * distance
			var normal := (sim.pos[ball] - at).normalized()
			var glance := direction - normal * direction.dot(normal)
			result = {"kind": Kind.BALL, "ball": ball, "at": at, "distance": distance, "normal": normal,
					"cut": absf(direction.angle_to(normal)),
					"glance": glance.normalized() if glance.length() > 0.001 else Vector2.ZERO}
	# The rails, as the box a ball's centre stays in; where a rail is open the ball is on its way into a pocket.
	var low := Vector2(radius, radius)
	var high := Vector2(table.width - radius, table.height - radius)
	for axis in 2:
		if direction[axis] == 0.0:
			continue
		var wall: float = high[axis] if direction[axis] > 0.0 else low[axis]
		var distance: float = (wall - from[axis]) / direction[axis]
		if distance < 0.0 or distance >= best:
			continue
		best = distance
		var at := from + direction * distance
		var normal := Vector2.ZERO
		normal[axis] = -signf(direction[axis])
		result = {"kind": Kind.POCKET if _open(table, at, axis) else Kind.CUSHION, "at": at, "distance": distance,
				"normal": normal}
	return result


## Whether the rail a ball's centre reaches at `at` (travelling along `axis`) is open there: a pocket's mouth.
static func _open(table: PoolTable, at: Vector2, axis: int) -> bool:
	var slack := table.ball_radius * 0.5
	if axis == 0:
		return at.y < table.corner_gap - slack or at.y > table.height - table.corner_gap + slack
	if at.x < table.corner_gap - slack or at.x > table.width - table.corner_gap + slack:
		return true
	return absf(at.x - table.width * 0.5) < table.side_gap - slack


## Where the cue ball's centre must be to send `ball` towards `target`.
static func ghost(sim: PoolSim, ball: int, target: Vector2) -> Vector2:
	return sim.pos[ball] - (target - sim.pos[ball]).normalized() * (sim.table.ball_radius * 2.0)


## Whether a ball can travel from `from` to `to` without touching another ball; `ignore` lists balls that do not
## count (the one that travels, the one it is sent to).
static func path_clear(sim: PoolSim, from: Vector2, to: Vector2, ignore: PackedInt32Array) -> bool:
	var reach := sim.table.ball_radius * 2.0
	var line := to - from
	var length := line.length()
	if length < 0.001:
		return true
	var along := line / length
	for ball in PoolSim.BALLS:
		if sim.potted[ball] != 0 or ignore.has(ball):
			continue
		var gap := sim.pos[ball] - from
		var travelled := clampf(gap.dot(along), 0.0, length)
		if gap.distance_squared_to(along * travelled) < reach * reach:
			return false
	return true
