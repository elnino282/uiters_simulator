class_name ShotSolver
extends RefCounted
## Shot maths for the basketball minigames (G6, PD-045), pure functions over ShootoutParams. Ném bóng turns a swipe
## into a power and an angle off the hoop and aim() into a velocity; the AI of the versus match (G8) will aim with
## velocity_for. predict() runs a BallSim copy, so the dots on screen are exactly the path the ball will take.


## The launch velocity that carries a ball from `from` to `target`, peaking at height `apex_z` on the way.
static func velocity_for(from: Vector3, target: Vector3, apex_z: float, gravity: float) -> Vector3:
	var apex := maxf(apex_z, maxf(from.z, target.z) + 1.0)
	var up_speed := sqrt(2.0 * gravity * (apex - from.z))
	var time := up_speed / gravity + sqrt(2.0 * (apex - target.z) / gravity)
	return Vector3((target.x - from.x) / time, (target.y - from.y) / time, up_speed)


## Power (0 to 1) of a swipe of `swipe` screen pixels.
static func power_of(swipe: Vector2, params: ShootoutParams) -> float:
	return clampf(swipe.length() / params.max_drag, 0.0, 1.0)


## Where on the rim's plane a throw from `from` lands: towards the hoop turned by `side_angle` (radians; positive
## turns from the hoop towards +x when facing it from the free-throw line), as far as the power says, with optional
## smooth aim assist toward the rim centre when enabled in `params`.
## The turn uses the double-precision sin and cos rather than Vector2.rotated (single-precision sinf and cosf, whose last
## bit may differ between the browser's and the Linux server's maths libraries), so the server's replay of a throw
## (ShootoutRules.replay, SEC-H2) lands where the player's did.
static func target_of(from: Vector3, power: float, side_angle: float, params: ShootoutParams) -> Vector3:
	var to_hoop := Vector2(-from.x, -from.y)
	var straight := to_hoop.normalized() if not to_hoop.is_zero_approx() else Vector2.UP
	var c := cos(side_angle)
	var s := sin(side_angle)
	var direction := Vector2(straight.x * c - straight.y * s, straight.x * s + straight.y * c)
	var flat := Vector2(from.x, from.y) + direction * lerpf(params.min_range, params.max_range, clampf(power, 0.0, 1.0))
	var err := flat.length()
	if params.aim_assist_radius > 0.0 and params.aim_assist_strength > 0.0 and err > 0.0 and err < params.aim_assist_radius:
		var closeness := 1.0 - err / params.aim_assist_radius
		var pull := params.aim_assist_strength * smoothstep(0.0, 1.0, closeness)
		flat *= 1.0 - pull
	return Vector3(flat.x, flat.y, params.rim_z)


## Where a throw really comes down on the rim's plane: target_of() and how far the wind carries it on the way.
static func landing_of(from: Vector3, power: float, side_angle: float, params: ShootoutParams) -> Vector3:
	var target := target_of(from, power, side_angle, params)
	if params.wind != 0.0:
		var time := flight_time(from, aim(from, power, side_angle, params), params)
		target.x += 0.5 * params.wind * time * time
	return target


## True when the throw's landing on the rim plane lies comfortably inside the hoop (reliably scores).
static func is_in_sweet_spot(from: Vector3, power: float, side_angle: float, params: ShootoutParams) -> bool:
	if power < params.min_power:
		return false
	var target := landing_of(from, power, side_angle, params)
	return Vector2(target.x, target.y).length() <= params.rim_radius * 0.75


## Where `target` (on the rim's plane) lies from the rim's centre as the shooter at `from` sees it: x across (positive:
## to the right when facing the hoop), y along the throw (positive: past the rim, too long; negative: short).
static func aim_error(from: Vector3, target: Vector3) -> Vector2:
	var forward := Vector2(-from.x, -from.y)
	forward = forward.normalized() if not forward.is_zero_approx() else Vector2.UP
	var right := Vector2(-forward.y, forward.x)
	var off := Vector2(target.x, target.y)
	return Vector2(off.dot(right), off.dot(forward))


## The swipe a release counts as. `samples` are (swipe.x, swipe.y, seconds) oldest first, the last one at the
## release; `now` is the release time. A swipe that stayed within `still_pixels` of the release point for the last
## `window` seconds was held steady: it counts as it was `window` before release, which drops the jitter of lifting
## the finger. Otherwise (a flick, or no window) the release point counts.
static func settled_swipe(samples: PackedVector3Array, now: float, window: float, still_pixels: float) -> Vector2:
	if samples.is_empty():
		return Vector2.ZERO
	var last := Vector2(samples[-1].x, samples[-1].y)
	var settled := last
	for i in range(samples.size() - 1, -1, -1):
		if now - samples[i].z > window:
			break
		var at := Vector2(samples[i].x, samples[i].y)
		if at.distance_to(last) > still_pixels:
			return last
		settled = at
	return settled


## The launch velocity of a throw from `from` with `power` (0 to 1) and `side_angle` off the hoop.
static func aim(from: Vector3, power: float, side_angle: float, params: ShootoutParams) -> Vector3:
	var apex := maxf(from.z, params.rim_z) + params.arc_height
	return velocity_for(from, target_of(from, power, side_angle, params), apex, params.gravity)


## The power that lands a throw from `from` on the rim's centre (used by tests and later by the AI).
static func power_for_rim(from: Vector3, params: ShootoutParams) -> float:
	var reach := Vector2(from.x, from.y).length()
	return clampf((reach - params.min_range) / (params.max_range - params.min_range), 0.0, 1.0)


## Seconds from release until a ball launched at `velocity` from `from` falls back to the rim's height (the screen
## shows the first half of that as dots: "quỹ đạo dự đoán nửa đầu").
static func flight_time(from: Vector3, velocity: Vector3, params: ShootoutParams) -> float:
	var apex := from.z + velocity.z * velocity.z / (2.0 * params.gravity)
	return velocity.z / params.gravity + sqrt(2.0 * maxf(apex - params.rim_z, 0.0) / params.gravity)


## Points along the flight of a ball launched at `velocity` from `from`, one every `every` steps, for `seconds`.
static func predict(from: Vector3, velocity: Vector3, seconds: float, params: ShootoutParams, every: int = 4) -> Array[Vector3]:
	var ball := BallSim.new(params)
	ball.hold(from)
	ball.launch(velocity)
	var points: Array[Vector3] = []
	var steps := int(seconds / BallSim.STEP)
	for i in steps:
		ball.step()
		if i % every == every - 1:
			points.append(ball.position)
	return points
