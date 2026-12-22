class_name BallSim
extends RefCounted
## One basketball in flight (G6, PD-045): deterministic fixed-step integration (no physics bodies), so the same shot
## always ends the same way and runs headless. Position and velocity are court units (ShootoutParams): x across,
## y along the court, z height. Collides with the rim (a ring at rim_z), the backboard and the floor. A shot SCORES
## when the ball falls through the rim's plane inside the ring; it MISSES when it reaches the floor first or flies too
## long. Shared by Ném bóng and, later, the versus match (G8).

enum Phase { HELD, FLYING, SCORED, MISSED }

const STEP := 1.0 / 60.0
## Bits of `contacts` (G8S, PD-060): what the ball hit in the last step, for sounds. Read only, never a rule.
const CONTACT_RIM := 1
const CONTACT_BOARD := 2
const CONTACT_FLOOR := 4
## A floor contact counts as a bounce only from this fall speed (a resting ball touches it every step).
const BOUNCE_SPEED := 60.0

var params: ShootoutParams
var phase: Phase = Phase.HELD
var position := Vector3.ZERO
var velocity := Vector3.ZERO
## The ball touched the rim (a scored shot without it is "bóng sạch") or the backboard during this shot.
var touched_rim: bool = false
var touched_board: bool = false
## How far from the rim's centre a scored ball fell through (Hoàn hảo near the centre); -1 until it scores.
var score_offset: float = -1.0
var flight_time: float = 0.0
## CONTACT_* bits of the last step(); not part of any snapshot because the next step overwrites it.
var contacts: int = 0
var _left_over: float = 0.0


func _init(shootout_params: ShootoutParams) -> void:
	params = shootout_params


## Puts the ball in the hands at `at`.
func hold(at: Vector3) -> void:
	phase = Phase.HELD
	position = at
	velocity = Vector3.ZERO
	touched_rim = false
	touched_board = false
	score_offset = -1.0
	flight_time = 0.0
	_left_over = 0.0


func launch(initial_velocity: Vector3) -> void:
	if phase != Phase.HELD:
		return
	velocity = initial_velocity
	phase = Phase.FLYING


func is_resolved() -> bool:
	return phase == Phase.SCORED or phase == Phase.MISSED


## Advances by `delta` seconds in whole fixed steps (the remainder carries over to the next call). With
## `until_resolved` a flying ball stops at the step that resolves it and the rest carries over, so what it touched is
## read at that step whatever the frame rate (Ném bóng grades it there, as the server's ShootoutRules.replay does).
func advance(delta: float, until_resolved: bool = false) -> void:
	_left_over += delta
	while _left_over >= STEP:
		_left_over -= STEP
		step()
		if until_resolved and is_resolved():
			return


## One fixed step. A resolved ball keeps falling and bouncing so the view can show it.
func step() -> void:
	contacts = 0
	if phase == Phase.HELD:
		return
	var before := position
	velocity.z -= params.gravity * STEP
	if params.wind != 0.0 and phase == Phase.FLYING:
		velocity.x += params.wind * STEP
	position += velocity * STEP
	if phase == Phase.FLYING:
		flight_time += STEP
	_collide_board(before)
	_collide_rim()
	if phase == Phase.FLYING:
		_check_score(before)
	_collide_floor()
	if phase == Phase.FLYING and flight_time > params.max_flight_seconds:
		phase = Phase.MISSED


func _collide_board(before: Vector3) -> void:
	var face := params.board_y + params.ball_radius
	if before.y >= face and position.y < face and velocity.y < 0.0 and absf(position.x) <= params.board_half_width \
			and position.z >= params.board_z_min and position.z <= params.board_z_max:
		position.y = face
		velocity.y = -velocity.y * params.board_restitution
		if params.board_bank_assist > 0.0 and absf(position.x) <= 18.0 \
				and position.z >= params.rim_z + 2.0 and position.z <= params.rim_z + 32.0:
			var apex := maxf(position.z + 4.0, params.rim_z + 8.0)
			var up := sqrt(2.0 * params.gravity * maxf(apex - position.z, 0.0))
			var flight := up / params.gravity + sqrt(2.0 * maxf(apex - params.rim_z, 0.0) / params.gravity)
			var ideal := Vector3(-position.x / flight, -position.y / flight, up)
			velocity = velocity.lerp(ideal, params.board_bank_assist)
		touched_board = true
		contacts |= CONTACT_BOARD


## The rim is a ring: the ball bounces off the ring's nearest point when it overlaps it.
func _collide_rim() -> void:
	var flat := Vector2(position.x, position.y)
	if flat.is_zero_approx():
		return
	var nearest := flat.normalized() * params.rim_radius
	var offset := position - Vector3(nearest.x, nearest.y, params.rim_z)
	var distance := offset.length()
	if distance >= params.ball_radius or distance == 0.0:
		return
	var normal := offset / distance
	var into := velocity.dot(normal)
	var falling := velocity.z < 0.0
	if into < 0.0:
		velocity -= normal * into * (1.0 + params.rim_restitution)
		contacts |= CONTACT_RIM
	position += normal * (params.ball_radius - distance)
	if params.rim_funnel_strength > 0.0 and falling and flat.length() < params.rim_radius + params.ball_radius * 0.25:
		var inward := -flat.normalized()
		var horiz := Vector2(velocity.x, velocity.y)
		var outward := horiz.dot(-inward)
		if outward > 0.0:
			horiz += inward * outward * (0.65 * params.rim_funnel_strength)
		horiz += inward * (28.0 * params.rim_funnel_strength)
		velocity.x = horiz.x
		velocity.y = horiz.y
		velocity.z = minf(velocity.z, 45.0 * (1.0 - params.rim_funnel_strength * 0.5))
	touched_rim = true


func _check_score(before: Vector3) -> void:
	if not (before.z >= params.rim_z and position.z < params.rim_z and velocity.z < 0.0):
		return
	var t := (before.z - params.rim_z) / (before.z - position.z)
	var crossing := before.lerp(position, t)
	var offset := Vector2(crossing.x, crossing.y).length()
	if offset < params.rim_radius - params.ball_radius * 0.5:
		phase = Phase.SCORED
		score_offset = offset


func _collide_floor() -> void:
	if position.z > params.ball_radius:
		return
	position.z = params.ball_radius
	if velocity.z < 0.0:
		if -velocity.z >= BOUNCE_SPEED:
			contacts |= CONTACT_FLOOR
		velocity.z = -velocity.z * params.floor_restitution
		velocity.x *= 0.8
		velocity.y *= 0.8
	if phase == Phase.FLYING:
		phase = Phase.MISSED
