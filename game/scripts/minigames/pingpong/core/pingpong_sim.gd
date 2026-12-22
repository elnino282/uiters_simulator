class_name PingpongSim
extends RefCounted
## The ball of the table-tennis match (PD-104): its flight, its bounce off the table, the net, the floor and its
## contact with the two paddles, at SUBSTEPS steps a 60 Hz tick. No node, no random number, no clock: the same
## inputs give the same ball. What happened in a tick is left in `events` (in order, for the rules) and in `hits`
## (for the sound).
## Flight is gravity, a quadratic drag and the push of spin (`magnus`). The table bounce loses more of a
## hard ball than of a soft one and rubs the ball along the table (friction up to the grip of a hollow ball, which
## also turns into spin); no bounce gives the ball energy. The table is a slab: its rim, sides and underside turn the
## ball away too, and only a ball whose middle is above the top counts as having bounced on it (an edge ball). The
## paddle meets the ball it covers as its seat sees it: the ball takes its forward speed
## and its direction from the paddle's swing (PingpongParams, Stroke) and its spin from it (Spin), and its lift is
## solved so that it clears the net, since a pointer moves a paddle along two axes and cannot lift it.

const DT := 1.0 / 60.0
const SUBSTEPS := 4
const H := DT / SUBSTEPS
## Positions and speeds stay on this grid (1/65536 m): positions rounded, speeds cut toward zero.
const GRID := 65536.0
## The grip of a hollow ball that stops sliding: 1 / (1 + m r^2 / I) with I = 2/3 m r^2.
const FULL_GRIP := 0.4
## An event of `events`: its kind, then the seat (PADDLE: who struck; TABLE: whose half).
enum Event { PADDLE, TABLE, NET, FLOOR, OUT }
const EVENT_SIZE := 2
## A sound of `hits`: kind (an Event), x, y, z, strength (m/s).
const HIT_SIZE := 5
## A bounce softer than this makes no sound and does not leave the table again.
const SOFT_BOUNCE := 0.35
## Tries of the lift solver, and of the serve's; no stroke lifts or drops the ball faster than LIFT_LIMIT.
const LIFT_TRIES := 5
const SERVE_TRIES := 14
const LIFT_LIMIT := 6.0
## How far over the end of the table a ball struck from beyond it passes.
const END_CLEAR := 0.02
## A ball seen nearer the paddle's middle than this share of its ellipse is struck at once.
const HIT_CORE := 0.45
const OFF_AWAY := 9.0
## A ball that moved further than this in a tick was put somewhere (a serve), not flown.
const JUMP := 0.5

var params: PingpongParams
var position := Vector3.ZERO
var velocity := Vector3.ZERO
## Rad/s.
var spin := Vector3.ZERO
## Who struck the ball last (-1: nobody yet); that seat cannot strike it again.
var hitter: int = -1
## The ball lies still on the floor: nothing moves any more.
var gone: bool = false
## How far from each seat's paddle middle the ball was last seen (OFF_AWAY: not near it).
var _off := PackedFloat32Array([OFF_AWAY, OFF_AWAY])
var events := PackedInt32Array()
var hits := PackedFloat32Array()


func _init(match_params: PingpongParams) -> void:
	params = match_params


## Puts the ball at `at`, at rest, struck by nobody.
func place(at: Vector3) -> void:
	position = at
	velocity = Vector3.ZERO
	spin = Vector3.ZERO
	hitter = -1
	gone = false
	_off.fill(OFF_AWAY)


## One tick. `paddles` may strike the ball (none when empty). `held`: the ball waits at its place and only the
## paddle of seat `held` can set it off (a serve); -1 when it flies.
func step(paddles: Array[PingpongPaddle], held: int = -1) -> void:
	events.clear()
	hits.clear()
	if gone:
		return
	for sub in SUBSTEPS:
		var from := position
		if held < 0:
			_fly()
			if not _table(from):
				_rim(from)
			_net(from)
			_floor()
		for paddle in paddles:
			if paddle.seat != hitter and (held < 0 or paddle.seat == held):
				if _paddle(paddle, float(sub + 1) / SUBSTEPS, held >= 0):
					held = -1
		if gone:
			return


## The acceleration of a ball flying at `at_speed` with `at_spin`.
func acceleration(at_speed: Vector3, at_spin: Vector3) -> Vector3:
	var a := Vector3(0.0, -params.gravity, 0.0) - at_speed * (params.drag * at_speed.length())
	if params.magnus != 0.0:
		a += at_spin.cross(at_speed) * params.magnus
	return a


static func snap_position(value: Vector3) -> Vector3:
	return (value * GRID).round() / GRID


static func snap_speed(value: Vector3) -> Vector3:
	return (value * GRID).abs().floor() * value.sign() / GRID


func _fly() -> void:
	velocity = snap_speed((velocity + acceleration(velocity, spin) * H).limit_length(params.ball_speed_cap))
	position = snap_position(position + velocity * H)


## The bounce off the table's top; whether there was one.
func _table(from: Vector3) -> bool:
	var r := params.ball_radius
	if velocity.y >= 0.0 or position.y >= r or from.y < r:
		return false
	var share := (from.y - r) / (from.y - position.y)
	var x := lerpf(from.x, position.x, share)
	var z := lerpf(from.z, position.z, share)
	if absf(x) > params.half_width() or absf(z) > params.half_length():
		return false
	var down := -velocity.y
	var after := rebound(velocity, spin)
	spin = after[1]
	if down < SOFT_BOUNCE:
		velocity = Vector3(after[0].x, 0.0, after[0].z)
		position.y = r
	else:
		velocity = after[0]
		position.y = r + (r - position.y) * velocity.y / down
		_hit(Event.TABLE, Vector3(x, 0.0, z), down)
	velocity = snap_speed(velocity)
	position = snap_position(position)
	_event(Event.TABLE, PingpongParams.side_of(z))
	return true


## The ball against the slab anywhere else: it bounces off the slab's nearest point, met on the way from `from` in
## steps no ball can jump the slab with. Above the top's plane that is an edge ball, a bounce on that half; the side
## and the underside only turn it away.
func _rim(from: Vector3) -> void:
	var r := params.ball_radius
	var half := Vector3(params.half_width(), params.table_thickness, params.half_length())
	if minf(from.y, position.y) >= r or maxf(from.y, position.y) <= -half.y - r \
			or minf(absf(from.x), absf(position.x)) >= half.x + r or minf(absf(from.z), absf(position.z)) >= half.z + r:
		return
	var parts := maxi(ceili(from.distance_to(position) / (r * 0.5)), 1)
	for part in parts:
		var at := from.lerp(position, float(part + 1) / parts)
		var near := Vector3(clampf(at.x, -half.x, half.x), clampf(at.y, -half.y, 0.0), clampf(at.z, -half.z, half.z))
		var gap := at.distance_to(near)
		if gap >= r:
			continue
		var away := (at - near) / gap if gap > 0.0 else Vector3.UP
		var onto := -velocity.dot(away)
		if onto <= 0.0:
			return
		# rebound() knows a table that faces up: turn the ball into the frame of the point it met, and back.
		var side := Vector3.RIGHT if absf(away.x) < 0.9 else Vector3.BACK
		side = (side - away * side.dot(away)).normalized()
		var frame := Basis(side, away, side.cross(away))
		var after := rebound(velocity * frame, spin * frame)
		velocity = snap_speed(frame * after[0])
		spin = frame * after[1]
		position = snap_position(near + away * r)
		if onto >= SOFT_BOUNCE:
			_hit(Event.TABLE, near, onto)
		if at.y > 0.0:
			_event(Event.TABLE, PingpongParams.side_of(near.z))
		return


func _net(from: Vector3) -> void:
	if from.z == position.z or from.z * position.z > 0.0 or (from.z == 0.0 and absf(position.z) > 0.0):
		return
	var share := from.z / (from.z - position.z)
	var y := lerpf(from.y, position.y, share)
	var x := lerpf(from.x, position.x, share)
	var r := params.ball_radius
	if y < 0.0 or y - r >= params.net_height or absf(x) > params.half_width() + params.net_overhang:
		return
	var through := absf(velocity.z)
	if y >= params.net_height:
		# It clips the tape and rolls over.
		velocity = Vector3(velocity.x * params.net_keep, absf(velocity.y) * params.net_keep, velocity.z * params.net_keep)
	else:
		velocity = Vector3(velocity.x * params.net_keep, velocity.y * params.net_keep, -velocity.z * params.net_rebound)
		position = Vector3(x, y, signf(from.z) * r if from.z != 0.0 else -signf(position.z) * r)
	velocity = snap_speed(velocity)
	position = snap_position(position)
	_hit(Event.NET, Vector3(x, y, 0.0), through)
	_event(Event.NET, -1)


func _floor() -> void:
	var r := params.ball_radius
	var floor_y := -params.table_height + r
	if position.y < floor_y and velocity.y < 0.0:
		var down := -velocity.y
		_event(Event.FLOOR, -1)
		if down < SOFT_BOUNCE:
			velocity = Vector3.ZERO
			position.y = floor_y
			gone = true
			return
		_hit(Event.FLOOR, Vector3(position.x, -params.table_height, position.z), down)
		velocity = snap_speed(Vector3(velocity.x * params.floor_bounce, down * params.floor_bounce,
				velocity.z * params.floor_bounce))
		position.y = floor_y
		spin = Vector3.ZERO
	var wall := Vector3(position.x, 0.0, position.z)
	if wall.length() > params.out_distance:
		wall = wall.normalized()
		var onto := velocity.dot(wall)
		if onto > 0.0:
			velocity = snap_speed(velocity - wall * onto * (1.0 + params.wall_bounce))
			_event(Event.OUT, -1)


## The contact of `paddle` with the ball at the part `t1` of this tick; true when it struck. The paddle meets a
## ball on its own half that it covers as its seat sees it (PingpongParams.sight): the ball, carried along the
## line from the eye onto the paddle's upright face, is inside the paddle's ellipse, and no further before or
## behind the paddle than `hit_reach`. The ball must be coming onto the paddle, or the paddle onto the ball.
func _paddle(paddle: PingpongPaddle, t1: float, serve: bool) -> bool:
	var seat := paddle.seat
	var turn := 1.0 if seat == 0 else -1.0
	var under := position.y < 0.0 and absf(position.x) < params.half_width() and absf(position.z) < params.half_length()
	if position.z * turn <= 0.0 or under:
		_off[seat] = OFF_AWAY
		return false
	var forward := PingpongParams.forward(seat)
	var pad := paddle.previous.lerp(paddle.position, t1)
	if absf((position - pad).dot(forward)) > params.hit_reach:
		_off[seat] = OFF_AWAY
		return false
	var eye := params.sight(seat)
	var gap := position.z - eye.z
	if absf(gap) < 0.05:
		return false
	var seen := eye + (position - eye) * ((pad.z - eye.z) / gap)
	# How far from the paddle's middle the ball is seen: 1 at the rim of the ellipse.
	var off := sqrt(((seen.x - pad.x) / params.hit_half_width) ** 2 + ((seen.y - pad.y) / params.hit_half_height) ** 2)
	var before := _off[seat]
	_off[seat] = off
	# Struck once it is well inside, or as near as it gets: a swing meets the ball in its stride, not at its start.
	if off > 1.0 or (off > HIT_CORE and off < before):
		return false
	# The paddle's speed is its measured speed (PingpongPaddle), not its step of this tick: a pointer sampled every
	# other tick steps twice as far in one of them.
	var swing := paddle.velocity
	var closing := swing.dot(forward) - velocity.dot(forward)
	if closing <= 0.0 or (serve and swing.dot(forward) < params.serve_min_speed):
		return false
	var out := stroke(seat, position, velocity, spin, swing, serve)
	velocity = snap_speed(out[0])
	spin = out[1]
	hitter = seat
	_off.fill(OFF_AWAY)
	_hit(Event.PADDLE, position, closing)
	_event(Event.PADDLE, seat)
	return true


## The ball off the paddle of `seat`: [velocity, spin], for a ball at `at` flying at `incoming` with the spin
## `turning`, struck by a paddle moving at `swing`. Its forward speed comes from the swing and from its own speed
## onto the paddle; it goes the way the paddle swings; its lift is solved so that it passes the net (a serve:
## after a bounce on the server's half); the swing leaves its spin on it.
func stroke(seat: int, at: Vector3, incoming: Vector3, turning: Vector3, swing: Vector3, serve: bool = false) -> PackedVector3Array:
	var forward := PingpongParams.forward(seat)
	var right := PingpongParams.right(seat)
	var r := params.ball_radius
	var onward := swing.dot(forward)
	var across := seen_across(seat, at, swing)
	var onto := maxf(-incoming.dot(forward), 0.0)
	var ahead := params.stroke_swing * maxf(onward, 0.0) + params.stroke_rebound * onto
	ahead = clampf(ahead, params.serve_min, params.serve_max) if serve else clampf(ahead, params.stroke_min, params.stroke_max)
	var lean := clampf(across / maxf(onward, params.aim_floor), -params.aim_limit, params.aim_limit)
	var grip := lerpf(params.stroke_grip, 1.0, clampf(swing.length() / params.aim_floor, 0.0, 1.0))
	var aside := incoming.dot(right) * (1.0 - grip) + ahead * lean * params.stroke_aim \
			- turning.y * r * params.spin_react
	var flat := forward * ahead + right * aside
	# Sidespin about the upright axis; topspin (positive) or backspin about the axis across the table.
	var side_spin := clampf(params.spin_side * across / r, -params.spin_cap, params.spin_cap)
	var top_spin := clampf((params.spin_top * maxf(onward - params.top_from, 0.0) - params.spin_back * maxf(-onward, 0.0)) / r,
			-params.spin_cap, params.spin_cap)
	# (A serve takes sidespin only: its bounce on the server's half would turn any other into speed.)
	var left := Vector3(0.0, side_spin, 0.0) - right * (0.0 if serve else top_spin)
	var lift: float
	if serve:
		lift = serve_lift(at, flat, left, params.net_height + r + params.serve_clear)
	else:
		var soft := inverse_lerp(params.clear_hard_speed, params.stroke_min, ahead)
		var clearance := lerpf(params.clear_hard, params.clear_soft, clampf(soft, 0.0, 1.0))
		lift = lift_for(at, flat, left, params.net_height + r + clearance)
		# Struck beyond the end of the table and too low to come up over that end by itself, it is lifted more.
		var beyond := (absf(at.z) - params.half_length()) / ahead
		var fall := 0.5 * (params.gravity + params.magnus * top_spin * ahead) * beyond
		if beyond > 0.0 and at.y + (lift - fall) * beyond < r:
			lift = clampf((r + END_CLEAR - at.y) / beyond + fall, -LIFT_LIMIT, LIFT_LIMIT)
	return PackedVector3Array([Vector3(flat.x, lift, flat.z), left])


## The sideways speed of a paddle at `at` moving at `swing`, as the eye of `seat` sees it: a paddle going away from
## the eye on one side of it drifts toward the middle of the picture, so that much is taken off. A swing straight
## up the screen has none, wherever the paddle is.
func seen_across(seat: int, at: Vector3, swing: Vector3) -> float:
	var right := PingpongParams.right(seat)
	var line := at - params.sight(seat)
	var far := maxf(line.length(), 0.1)
	return swing.dot(right) - line.dot(right) * swing.dot(line / far) / far


## The sideways speed (in the table's frame) a paddle at `at` going forward at `onward` needs to be seen going
## sideways at `seen`: the other way round of seen_across, for the computer's swing.
func across_for(seat: int, at: Vector3, seen: float, onward: float) -> float:
	var right := PingpongParams.right(seat)
	var forward := PingpongParams.forward(seat)
	var line := at - params.sight(seat)
	var far := maxf(line.length(), 0.1)
	var side := line.dot(right) / (far * far)
	# seen = across - side * (across * line.right + onward * line.forward), the swing being level.
	return (seen + side * onward * line.dot(forward)) / maxf(1.0 - side * line.dot(right), 0.2)


## The upward speed with which a ball leaving `at` at the level speed `flat` with the spin `turning` crosses the
## net's line at height `over`. A first guess without drag or spin, then corrected by flying it.
func lift_for(at: Vector3, flat: Vector3, turning: Vector3, over: float) -> float:
	var time := maxf(absf(at.z) / maxf(absf(flat.z), 0.01), 0.05)
	var lift := (over - at.y + 0.5 * params.gravity * time * time) / time
	for attempt in LIFT_TRIES:
		var miss := over - height_at_net(at, Vector3(flat.x, lift, flat.z), turning)
		if absf(miss) < 0.002:
			break
		lift += clampf(miss, -0.5, 0.5) / time
	return clampf(lift, -LIFT_LIMIT, LIFT_LIMIT)


## The (downward) speed with which a serve leaving `at` at the level speed `flat` bounces once on the server's half
## and then crosses the net's line at height `over`: the harder it goes down, the nearer the server it bounces and
## the higher it comes to the net. Halving between a serve that falls short and one that goes down hard.
func serve_lift(at: Vector3, flat: Vector3, turning: Vector3, over: float) -> float:
	var low := -LIFT_LIMIT
	var high := 0.5
	for attempt in SERVE_TRIES:
		var middle := (low + high) * 0.5
		if height_at_net(at, Vector3(flat.x, middle, flat.z), turning, true) > over:
			low = middle
		else:
			high = middle
	return low


## The height at which a ball flying from `at` at `speed` with the spin `turning` crosses the net's line, or one
## far below the table when it comes down first. `bounce_first`: it may bounce once on its own half on the way.
func height_at_net(at: Vector3, speed: Vector3, turning: Vector3 = Vector3.ZERO, bounce_first: bool = false) -> float:
	var r := params.ball_radius
	for step_index in 2400:
		var from := at
		speed = snap_speed(speed + acceleration(speed, turning) * H)
		at = snap_position(at + speed * H)
		if from.z * at.z <= 0.0 and from.z != at.z:
			return lerpf(from.y, at.y, from.z / (from.z - at.z))
		if speed.y < 0.0 and at.y < r:
			if not bounce_first or absf(at.x) > params.half_width() or absf(at.z) > params.half_length():
				break
			bounce_first = false
			var after := rebound(speed, turning)
			speed = after[0]
			turning = after[1]
			at.y = r
	return -params.table_height


## Where and when a ball flying freely from `at` at `speed` with the spin `turning` next comes down on the table's
## level: [x, z, ticks]. It does not know the net; `limit` ticks at most.
func landing(at: Vector3, speed: Vector3, turning: Vector3 = Vector3.ZERO, limit: int = 240) -> Vector3:
	var r := params.ball_radius
	for step_index in limit * SUBSTEPS:
		var from := at
		speed = snap_speed(speed + acceleration(speed, turning) * H)
		at = snap_position(at + speed * H)
		if speed.y < 0.0 and at.y < r and from.y >= r:
			var share := (from.y - r) / (from.y - at.y)
			return Vector3(lerpf(from.x, at.x, share), lerpf(from.z, at.z, share), float(step_index + 1) / SUBSTEPS)
	return Vector3(at.x, at.z, limit)


## A ball's [velocity, spin] after a bounce off the table that it meets at `speed` with the spin `turning`: it
## loses more of a hard fall than of a soft one, the table rubs its underside (up to the grip of a hollow ball that
## stops sliding), which changes both its speed along the table and its spin, and it bites on the spin (`spin_bite`),
## giving the ball at most the energy the bounce took from it.
func rebound(speed: Vector3, turning: Vector3) -> PackedVector3Array:
	var r := params.ball_radius
	var down := -speed.y
	var before := _motion(speed, turning)
	var e := clampf(params.bounce - params.bounce_loss * down, params.bounce_min, 1.0)
	# The speed of the ball's underside along the table: its own and that of its spin.
	var slip := Vector2(speed.x + r * turning.z, speed.z - r * turning.x)
	var slip_speed := slip.length()
	if slip_speed > 0.0:
		var grip := minf(FULL_GRIP, params.table_friction * (1.0 + e) * down / slip_speed)
		var change := -slip * grip
		speed.x += change.x
		speed.z += change.y
		turning.x -= 1.5 * change.y / r
		turning.z += 1.5 * change.x / r
	speed.y = down * e
	# The table also bites on the spin itself: a share of its surface's speed goes into the ball (topspin shoots
	# it forward, backspin holds it back), and that share of the spin is gone.
	var push := Vector3(-r * turning.z, 0.0, r * turning.x)
	var surface := push.length_squared()
	if surface > 0.0:
		# The share at which the ball would have all the energy back that it came with: the root of
		# 5/6 surface s^2 + (speed . push - 2/3 surface) s = what the bounce took.
		var square := surface * 5.0 / 6.0
		var line := speed.dot(push) - surface * 2.0 / 3.0
		var spare := maxf(before - _motion(speed, turning), 0.0)
		var bite := minf(params.spin_bite, (sqrt(line * line + 4.0 * square * spare) - line) / (2.0 * square))
		speed += push * bite
		turning.x *= 1.0 - bite
		turning.z *= 1.0 - bite
	return PackedVector3Array([speed, turning])


## The energy of a unit of mass of a hollow ball in its flight and in its spin about the level axes.
func _motion(speed: Vector3, turning: Vector3) -> float:
	return 0.5 * speed.length_squared() + (turning.x * turning.x + turning.z * turning.z) * params.ball_radius ** 2 / 3.0


## The ball `share` of the way through a tick that took it `from` one place `to` another: straight, or through the
## last thing it met in that tick (`met`, as in `hits`), so a bounce is drawn on the table and not cut short above it.
## A ball that was put somewhere (further than JUMP) is not drawn in between.
func between(from: Vector3, to: Vector3, met: PackedFloat32Array, share: float) -> Vector3:
	if from.distance_to(to) > JUMP:
		return to
	if met.is_empty():
		return from.lerp(to, share)
	var at := met.size() - HIT_SIZE
	var bend := Vector3(met[at + 1], met[at + 2], met[at + 3])
	if int(met[at]) == Event.TABLE or int(met[at]) == Event.FLOOR:
		bend.y += params.ball_radius
	var first := from.distance_to(bend)
	var second := bend.distance_to(to)
	var gone_by := share * (first + second)
	if gone_by <= first:
		return from.lerp(bend, gone_by / maxf(first, 0.0001))
	return bend.lerp(to, (gone_by - first) / maxf(second, 0.0001))


## The ball's energy for a unit of mass (tests): motion, spin and height.
func energy() -> float:
	return 0.5 * velocity.length_squared() + spin.length_squared() * params.ball_radius ** 2 / 3.0 + params.gravity * position.y


func snapshot() -> Array:
	return [position, velocity, spin, hitter, gone, _off.duplicate()]


func restore(state: Array) -> void:
	position = state[0]
	velocity = state[1]
	spin = state[2]
	hitter = state[3]
	gone = state[4]
	_off = (state[5] as PackedFloat32Array).duplicate()


func _event(kind: Event, seat: int) -> void:
	events.append(kind)
	events.append(seat)


func _hit(kind: Event, at: Vector3, strength: float) -> void:
	hits.append_array(PackedFloat32Array([kind, at.x, at.y, at.z, strength]))
