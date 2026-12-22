class_name ShotCamera
extends RefCounted
## The first-person camera of Ném bóng (G6, like Basketball FRVR): it stands `camera_back` behind the ball at height
## `camera_z` and looks level and straight up the court (it only moves, never turns), so the ball sits at the bottom
## centre of the screen, the hoop moves aside and grows or shrinks from spot to spot, and every line parallel to the
## building stays level (the flat backdrop only slides, which is exact for a camera that does not turn).
## project() maps court points to screen pixels with a pinhole of focal length `focal`; points closer than `near`
## are behind the eye. Pure maths, no nodes.

var params: ShootoutParams
var position := Vector3.ZERO
## Unit view direction on the ground, and the screen's right on the ground.
var forward := Vector2.UP
var right := Vector2.RIGHT
var centre_x: float = 320.0


func _init(shootout_params: ShootoutParams, screen_width: float = 640.0) -> void:
	params = shootout_params
	centre_x = screen_width / 2.0


## Puts the camera behind a ball held at `ball`.
func look_from(ball: Vector3) -> void:
	position = Vector3(ball.x, ball.y + params.camera_back, params.camera_z)


## Distance of `point` in front of the camera.
func depth(point: Vector3) -> float:
	return (point.x - position.x) * forward.x + (point.y - position.y) * forward.y


func is_visible(point: Vector3) -> bool:
	return depth(point) > params.near


## The screen pixel of a court point (only meaningful when is_visible()).
func project(point: Vector3) -> Vector2:
	var d := maxf(depth(point), params.near)
	var side := (point.x - position.x) * right.x + (point.y - position.y) * right.y
	return Vector2(centre_x + params.focal * side / d, params.horizon_y - params.focal * (point.z - position.z) / d)


## Screen pixels per court unit at `point`.
func scale_at(point: Vector3) -> float:
	return params.focal / maxf(depth(point), params.near)


## The power and the angle off the hoop of a swipe of `swipe` screen pixels (up the screen towards the hoop) by a
## ball held at `ball`: a swipe straight at the hoop on screen throws straight at it, and so does one within
## `straight_snap_degrees` of it (past that band the angle counts from its edge). The hoop has slid to `hoop_x`.
func swipe_to_aim(ball: Vector3, swipe: Vector2, hoop_x: float = 0.0) -> Vector2:
	var to_hoop := project(Vector3(hoop_x, 0, params.rim_z)) - project(ball)
	var side := 0.0
	if not swipe.is_zero_approx():
		var raw := to_hoop.angle_to(swipe)
		side = signf(raw) * maxf(absf(raw) - deg_to_rad(params.straight_snap_degrees), 0.0) * params.swipe_side_gain
	return Vector2(ShotSolver.power_of(swipe, params), side)


## The swipe that throws from `ball` onto the centre of the rim slid to `hoop_x` (tests and the hint).
func swipe_for_rim(ball: Vector3, hoop_x: float = 0.0) -> Vector2:
	var to_hoop := (project(Vector3(hoop_x, 0, params.rim_z)) - project(ball)).normalized()
	return to_hoop * ShotSolver.power_for_rim(ball, params, hoop_x) * params.max_drag
