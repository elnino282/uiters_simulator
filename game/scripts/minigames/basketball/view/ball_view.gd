class_name BallView
extends Control
## The ball of Ném bóng (G6, drawn in code) seen through the ShotCamera: big at the bottom of the screen, smaller as it
## flies away, with its shadow on the ground. While aiming: the swipe line from the ball, the power ring (it turns
## green near full power) and dots along the first `preview_fraction` of the flight, getting smaller. In flight the
## ball spins and leaves a short trail, orange while the streak is hot. The court's front rim and net are drawn over
## the ball when it drops through.

const INK := Color("222034")
const LINE := Color("eee5cf")
const SHADOW := Color("222034")
const BALL := Color("c46c56")
const BALL_SHADE := Color("914b4b")
const BALL_LIGHT := Color("e5ac69")
const RING_BACK := Color("dfbf8a")
const RING := Color("674c3b")
const RING_FULL := Color("a4bb72")
const TRAIL := Color("eee5cf")
const TRAIL_HOT := Color("e5ac69")
const TRAIL_LENGTH := 5
## Power from which the ring shows full.
const FULL_POWER := 0.95

var params: ShootoutParams
var camera: ShotCamera
var ball: BallSim
var court: CourtView
var aiming: bool = false
## Screen pixels of the swipe while aiming.
var swipe := Vector2.ZERO
var preview_fraction: float = 0.25
## The streak is hot (3 or more): the trail glows.
var hot: bool = false
var _trail: Array[Vector3] = []
var _spin: float = 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func ball_screen() -> Vector2:
	return camera.project(ball.position).round()


## The ball's radius on screen now (whole pixels).
func ball_radius() -> float:
	return maxf(roundf(params.ball_radius * camera.scale_at(ball.position)), 2.0)


## Called every frame by the screen: spins the ball and records the trail while it flies.
func tick(delta: float) -> void:
	if ball.phase == BallSim.Phase.HELD:
		_trail.clear()
		_spin = 0.0
	else:
		_spin -= delta * TAU * 1.5
		_trail.push_front(ball.position)
		if _trail.size() > TRAIL_LENGTH:
			_trail.resize(TRAIL_LENGTH)
	queue_redraw()


func _draw() -> void:
	if not camera.is_visible(ball.position):
		return
	var ground := Vector3(ball.position.x, ball.position.y, 0)
	if camera.is_visible(ground):
		var spread := maxf(roundf(params.ball_radius * camera.scale_at(ground)), 2.0)
		draw_set_transform(camera.project(ground).round(), 0.0, Vector2(1.0, 0.3))
		draw_circle(Vector2.ZERO, spread, SHADOW)
		draw_set_transform(Vector2.ZERO)
	var at := ball_screen()
	var radius := ball_radius()
	if aiming:
		_draw_aim(at, radius)
	for i in range(_trail.size() - 1, 0, -1):
		if camera.is_visible(_trail[i]):
			var size := maxf(roundf(radius * (1.0 - 0.18 * i)) * 0.5, 1.0)
			var spot := camera.project(_trail[i]).round()
			draw_rect(Rect2(spot - Vector2(size, size) / 2.0, Vector2(size, size)).abs(), TRAIL_HOT if hot else TRAIL)
	draw_circle(at, radius, INK)
	draw_circle(at, radius - 1.0, BALL)
	draw_circle(at + Vector2(radius * 0.3, radius * 0.3).round(), maxf(radius * 0.55, 1.0), BALL_SHADE)
	draw_circle(at - Vector2(radius * 0.35, radius * 0.35).round(), maxf(radius * 0.18, 1.0), BALL_LIGHT)
	if radius >= 4.0:
		var seam := Vector2(0, radius - 1.0).rotated(_spin)
		draw_line(at - seam, at + seam, INK, 1.0)
		draw_line(at - seam.orthogonal(), at + seam.orthogonal(), INK, 1.0)
	if ball.phase == BallSim.Phase.SCORED and ball.position.z < params.rim_z and ball.position.z > params.rim_z - 24.0:
		court.draw_front(self)


func _draw_aim(at: Vector2, radius: float) -> void:
	var power := ShotSolver.power_of(swipe, params)
	if power >= params.min_power:
		var aim := camera.swipe_to_aim(ball.position, swipe)
		var velocity := ShotSolver.aim(ball.position, aim.x, aim.y, params)
		var dots := ShotSolver.predict(ball.position, velocity,
				ShotSolver.flight_time(ball.position, velocity, params) * preview_fraction, params, 3)
		for i in dots.size():
			if not camera.is_visible(dots[i]):
				continue
			var spot := camera.project(dots[i]).round()
			var size := clampf(roundf(camera.scale_at(dots[i]) * 2.0), 2.0, 6.0)
			draw_rect(Rect2(spot - Vector2(size, size) / 2.0, Vector2(size, size)), INK)
			if size > 2.0:
				draw_rect(Rect2(spot - Vector2(size - 2.0, size - 2.0) / 2.0, Vector2(size - 2.0, size - 2.0)), LINE)
	var pull := swipe.limit_length(params.max_drag)
	draw_dashed_line(at, at + pull.round(), INK, 2.0, 4.0)
	var ring := radius + 6.0
	draw_arc(at, ring, 0.0, TAU, 40, RING_BACK, 3.0)
	draw_arc(at, ring, -PI / 2.0, -PI / 2.0 + TAU * power, 40, RING_FULL if power >= FULL_POWER else RING, 3.0)
