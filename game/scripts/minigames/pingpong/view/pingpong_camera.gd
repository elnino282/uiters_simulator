class_name PingpongCamera
extends RefCounted
## The camera of the table-tennis court as pure maths (PD-104): where it stands, what it looks at, its field of
## view, and the two mappings the screen needs: a point of the court to a canvas pixel (project) and a canvas pixel
## to the paddle's place on its surface (to_seat). The Camera3D of the scene is set from transform() each frame; the
## pointer never goes through a node, so the mapping is the same headless, on the Web and on a server-less test.

var view: PingpongViewParams
## The canvas the camera fills (pixels).
var size := Vector2(640.0, 360.0)
var eye := Vector3.ZERO
var look_at := Vector3.ZERO
var _sway: float = 0.0


func _init(view_params: PingpongViewParams, canvas: Vector2 = Vector2(640.0, 360.0)) -> void:
	view = view_params
	size = canvas
	set_sway(0.0)


## Moves the camera a step toward the sway the ball at `ball_x` asks for (`frames`: 60ths of a second passed).
func follow(ball_x: float, frames: float = 1.0) -> void:
	set_sway(lerpf(_sway, ball_x, 1.0 - pow(1.0 - view.sway_follow, frames)))


func set_sway(ball_x: float) -> void:
	_sway = ball_x
	eye = view.eye + Vector3(ball_x * view.sway, 0.0, 0.0)
	look_at = view.look_at + Vector3(ball_x * view.sway_look, 0.0, 0.0)


func transform() -> Transform3D:
	return Transform3D(Basis.looking_at(look_at - eye, Vector3.UP), eye)


## Half the canvas's height at one metre in front of the camera.
func _half_height() -> float:
	return tan(deg_to_rad(view.fov) * 0.5)


## The canvas pixel of a court point (only meaningful in front of the camera).
func project(point: Vector3) -> Vector2:
	var local := transform().affine_inverse() * point
	var depth := maxf(-local.z, 0.01)
	var half := _half_height()
	var half_px := size.y * 0.5
	return Vector2(size.x * 0.5 + local.x / (depth * half) * half_px, half_px - local.y / (depth * half) * half_px)


## Canvas pixels a metre covers at `point`.
func scale_at(point: Vector3) -> float:
	var local := transform().affine_inverse() * point
	return size.y * 0.5 / (maxf(-local.z, 0.01) * _half_height())


## The direction of the ray through canvas pixel `at`.
func ray(at: Vector2) -> Vector3:
	var half := _half_height()
	var half_px := size.y * 0.5
	var local := Vector3((at.x - size.x * 0.5) / half_px * half, (half_px - at.y) / half_px * half, -1.0)
	return (transform().basis * local).normalized()


## Where the ray through canvas pixel `at` meets the paddle's surface of seat 0, as that seat's (x, depth from the
## net), kept inside the paddle's reach. A ray that never comes down onto the surface gives the nearest depth to
## the net.
func to_seat(at: Vector2, params: PingpongParams) -> Vector2:
	var direction := ray(at)
	# The surface: y = plane_height + plane_slope * z.
	var normal := Vector3(0.0, 1.0, -params.plane_slope)
	var falling := direction.dot(normal)
	var x := 0.0
	var depth := params.near_depth
	if falling < -0.0001:
		var along := (Vector3(0.0, params.plane_height, 0.0) - eye).dot(normal) / falling
		var point := eye + direction * along
		x = point.x
		depth = point.z
	else:
		# Above the surface's horizon: as far as the paddle goes, on the pointer's side.
		x = signf(direction.x) * params.reach_x
	return Vector2(clampf(x, -params.reach_x, params.reach_x), clampf(depth, params.near_depth, params.far_depth))
