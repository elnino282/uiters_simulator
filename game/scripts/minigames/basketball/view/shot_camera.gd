class_name ShotCamera
extends RefCounted
## The first-person camera of Ném bóng (G6, like Basketball FRVR): it stands `camera_back` behind the ball at height
## `camera_z` and looks level along a direction between straight up the court and the hoop (`camera_follow`), so the
## ball sits at the bottom centre of the screen and the hoop moves aside and grows or shrinks from spot to spot.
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
	var flat := Vector2(ball.x, ball.y)
	var to_hoop := -flat.normalized() if not flat.is_zero_approx() else Vector2.UP
	forward = Vector2.UP.lerp(to_hoop, params.camera_follow).normalized()
	right = Vector2(-forward.y, forward.x)
	var eye := flat - forward * params.camera_back
	position = Vector3(eye.x, eye.y, params.camera_z)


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
## ball held at `ball`: a swipe straight at the hoop on screen throws straight at it.
func swipe_to_aim(ball: Vector3, swipe: Vector2) -> Vector2:
	var to_hoop := project(Vector3(0, 0, params.rim_z)) - project(ball)
	var side := to_hoop.angle_to(swipe) * params.swipe_side_gain if not swipe.is_zero_approx() else 0.0
	return Vector2(ShotSolver.power_of(swipe, params), side)


## The swipe that throws from `ball` onto the rim's centre (tests and the hint).
func swipe_for_rim(ball: Vector3) -> Vector2:
	var to_hoop := (project(Vector3(0, 0, params.rim_z)) - project(ball)).normalized()
	return to_hoop * ShotSolver.power_for_rim(ball, params) * params.max_drag
