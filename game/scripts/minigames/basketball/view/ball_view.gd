class_name BallView
extends Control
## The ball of Ném bóng (G6, drawn in code) seen through the ShotCamera: big at the bottom of the screen, smaller as it
## flies away, with its shadow on the ground. While aiming: the swipe line from the ball, the power ring with the band of
## the right power, a faint tick at the last throw's power and dots along the first `preview_fraction` of the flight,
## getting smaller. With the guide (`show_target`) also a landing ring where the throw meets the rim's height, and in the
## sweet spot everything turns green with a ✓ and "Đủ lực" beside the ball (never colour alone). In flight the ball spins and leaves a short trail; while the streak is hot it also burns with flickering
## pixel flames (still ones when `reduced`), behind the ball and the aim so they cover neither. The court's front rim and net are drawn over the ball when it drops through.

const INK := Color("222034")
const LINE := Color("eee5cf")
const SHADOW := Color("222034")
const BALL := Color("c46c56")
const BALL_SHADE := Color("914b4b")
const BALL_LIGHT := Color("e5ac69")
const RING_BACK := Color("dfbf8a")
const RING_BAND := Color("527a49")
const RING := Color("674c3b")
const RING_FULL := Color("a4bb72")
const RING_OVER := Color("c46c56")
const TRAIL := Color("eee5cf")
const TRAIL_HOT := Color("e5ac69")
const TRAIL_EMBER := Color("c46c56")
const TRAIL_LENGTH := 5
const TRAIL_LENGTH_HOT := 7
const FLAMES := 5
## The word beside the ball in the sweet spot, and its gap from the ring.
const READY_WORD := "Đủ lực"
const READY_GAP := 6.0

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
## Less motion (the settings' switch): the flames do not flicker.
var reduced: bool = false
## The guide shows while aiming (ShootoutRules.shows_landing_marker()).
var show_target: bool = false
## Seconds on the round clock now, where the moving hoop is read from (ShootoutParams.hoop_x).
var clock: float = 0.0
## The power (0 to 1) of the last throw from this spot, shown as a faint tick on the ring (below 0: none).
var last_power: float = -1.0
var _time: float = 0.0
var _trail: Array[Vector3] = []
var _spin: float = 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## Shows `shown` from now on, without the trail of the ball before it.
func follow(shown: BallSim) -> void:
	ball = shown
	_trail.clear()


func ball_screen() -> Vector2:
	return camera.project(ball.position).round()


## The ball's radius on screen now (whole pixels).
func ball_radius() -> float:
	return maxf(roundf(params.ball_radius * camera.scale_at(ball.position)), 2.0)


## Called every frame by the screen: spins the ball and records the trail while it flies.
func tick(delta: float) -> void:
	_time += delta
	if ball.phase == BallSim.Phase.HELD:
		_trail.clear()
		_spin = 0.0
	else:
		_spin -= delta * TAU * 1.5
		_trail.push_front(ball.position)
		var limit := TRAIL_LENGTH_HOT if hot else TRAIL_LENGTH
		if _trail.size() > limit:
			_trail.resize(limit)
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
	var ball_at := at
	if aiming and ball.phase == BallSim.Phase.HELD:
		var tension := ShotSolver.power_of(swipe, params)
		ball_at = at + Vector2(0.0, roundf(tension * 2.0))
	if hot and aiming:
		_draw_flames(ball_at, radius)
	if aiming:
		_draw_aim(at, radius)
	for i in range(_trail.size() - 1, 0, -1):
		if camera.is_visible(_trail[i]):
			var size := maxf(roundf(radius * (1.0 - 0.14 * i)) * 0.55, 1.0)
			var spot := camera.project(_trail[i]).round()
			var trail_colour := (TRAIL_HOT if i % 2 == 1 else TRAIL_EMBER) if hot else TRAIL
			draw_rect(Rect2(spot - Vector2(size, size) / 2.0, Vector2(size, size)).abs(), trail_colour)
	if hot and not aiming:
		_draw_flames(ball_at, radius)
	if hot and ball.phase == BallSim.Phase.HELD:
		draw_arc(ball_at, radius + 2.0, 0.0, TAU, 32, TRAIL_HOT, 1.0)
	draw_circle(ball_at, radius, INK)
	draw_circle(ball_at, radius - 1.0, BALL)
	draw_circle(ball_at + Vector2(radius * 0.3, radius * 0.3).round(), maxf(radius * 0.55, 1.0), BALL_SHADE)
	draw_circle(ball_at - Vector2(radius * 0.35, radius * 0.35).round(), maxf(radius * 0.18, 1.0), BALL_LIGHT)
	if radius >= 4.0:
		var seam := Vector2(0, radius - 1.0).rotated(_spin)
		draw_line(ball_at - seam, ball_at + seam, INK, 1.0)
		draw_line(ball_at - seam.orthogonal(), ball_at + seam.orthogonal(), INK, 1.0)
	if ball.phase == BallSim.Phase.SCORED and ball.position.z < params.rim_z and ball.position.z > params.rim_z - 24.0:
		court.draw_front(self)


func _draw_aim(at: Vector2, radius: float) -> void:
	var power := ShotSolver.power_of(swipe, params)
	var hoop_x := params.hoop_x(clock)
	var ideal := ShotSolver.power_for_rim(ball.position, params, hoop_x)
	var aim := camera.swipe_to_aim(ball.position, swipe, hoop_x)
	var in_sweet := show_target and ShotSolver.is_in_sweet_spot(ball.position, aim.x, aim.y, params, clock)
	if power >= params.min_power:
		var velocity := ShotSolver.aim(ball.position, aim.x, aim.y, params, clock)
		var dots := ShotSolver.predict(ball.position, velocity,
				ShotSolver.flight_time(ball.position, velocity, params) * preview_fraction, params, 3)
		if show_target:
			_draw_landing(ShotSolver.landing_of(ball.position, aim.x, aim.y, params, clock), in_sweet)
		var dot_core := (TRAIL_HOT if hot else RING_FULL) if in_sweet else LINE
		for i in dots.size():
			if not camera.is_visible(dots[i]):
				continue
			var spot := camera.project(dots[i]).round()
			var size := clampf(roundf(camera.scale_at(dots[i]) * 2.0), 2.0, 6.0)
			draw_rect(Rect2(spot - Vector2(size, size) / 2.0, Vector2(size, size)), INK)
			if size > 2.0:
				draw_rect(Rect2(spot - Vector2(size - 2.0, size - 2.0) / 2.0, Vector2(size - 2.0, size - 2.0)), dot_core)
	var pull := swipe.limit_length(params.max_drag)
	var tip := (at + pull).round()
	draw_dashed_line(at, tip, INK, 2.0, 4.0)
	if power >= params.min_power:
		draw_rect(Rect2(tip - Vector2(2, 2), Vector2(4, 4)), INK)
		draw_rect(Rect2(tip - Vector2(1, 1), Vector2(2, 2)), RING_FULL if in_sweet else LINE)
	var ring := radius + 6.0
	draw_arc(at, ring, 0.0, TAU, 40, RING_BACK, 3.0)
	var band_lo := clampf(ideal - params.sweet_spot_tolerance, 0.0, 1.0)
	var band_hi := clampf(ideal + params.sweet_spot_tolerance, 0.0, 1.0)
	draw_arc(at, ring, -PI / 2.0 + TAU * band_lo, -PI / 2.0 + TAU * band_hi, 16, RING_BAND, 4.0)
	var ring_colour := RING
	if in_sweet:
		ring_colour = RING_FULL
	elif power > ideal + params.sweet_spot_tolerance * 1.4:
		ring_colour = RING_OVER
	draw_arc(at, ring, -PI / 2.0, -PI / 2.0 + TAU * power, 40, ring_colour, 3.0)
	for edge: float in [band_lo, band_hi]:
		var angle := -PI / 2.0 + TAU * edge
		var dir := Vector2(cos(angle), sin(angle))
		draw_line((at + dir * (ring - 2.0)).round(), (at + dir * (ring + 2.0)).round(), INK, 1.0)
	if last_power >= 0.0:
		var last_dir := Vector2.from_angle(-PI / 2.0 + TAU * last_power)
		draw_line((at + last_dir * (ring - 4.0)).round(), (at + last_dir * (ring + 4.0)).round(), INK, 5.0)
		draw_line((at + last_dir * (ring - 3.0)).round(), (at + last_dir * (ring + 3.0)).round(), LINE, 3.0)
	if in_sweet:
		_draw_ready(at + Vector2(ring + READY_GAP, 0.0))


## A ✓ on a cream chip and "Đủ lực", from `left` (its middle) rightwards.
func _draw_ready(left: Vector2) -> void:
	var chip := Rect2((left - Vector2(0.0, UiMarks.CHECK_SIZE.y / 2.0 + 3.0)).round(), UiMarks.CHECK_SIZE + Vector2(6, 6))
	draw_rect(chip, INK)
	draw_rect(chip.grow(-1.0), LINE)
	UiMarks.draw_check(self, chip.position + Vector2(3, 3))
	var font := get_theme_font(&"font", &"MinigamePopup")
	var font_size := get_theme_font_size(&"font_size", &"MinigamePopup")
	var base := Vector2(chip.end.x + 5.0, roundf(left.y + (font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0))
	OutlineLabel.draw_outlined(self, font, base, READY_WORD, font_size, RING_FULL)


## The landing ring: a flat ellipse a little wider than the ball on the rim's plane at `target`, inked, green when it
## goes in, with a dot at its centre.
func _draw_landing(target: Vector3, inside: bool) -> void:
	if not camera.is_visible(target):
		return
	var centre := camera.project(target).round()
	var r := maxf(roundf(params.ball_radius * 1.5 * camera.scale_at(target)), 5.0)
	var colour := RING_FULL if inside else LINE
	draw_set_transform(centre, 0.0, Vector2(1.0, 0.4))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, INK, 4.0)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, colour, 2.0)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(centre - Vector2(2, 2), Vector2(4, 4)), INK)
	draw_rect(Rect2(centre - Vector2(1, 1), Vector2(2, 2)), colour)


## Pixel flames licking up the top of a hot ball (behind it), flickering with time: ember tongues with hot cores.
func _draw_flames(at: Vector2, radius: float) -> void:
	for i in FLAMES:
		var angle := -PI / 2.0 + (float(i) - (FLAMES - 1) / 2.0) * 0.42
		var flicker := 0.5 + 0.5 * sin((0.0 if reduced else _time * 18.0) + float(i) * 2.1)
		var reach := radius * (0.8 + 0.45 * flicker) * (1.0 - absf(float(i) - (FLAMES - 1) / 2.0) * 0.15)
		var out := Vector2.from_angle(angle)
		var base := at + out * (radius * 0.8)
		var tip := (base + (out + Vector2(0, -0.8)).normalized() * reach).round()
		var side := out.orthogonal() * maxf(radius * 0.22, 2.0)
		draw_colored_polygon(PackedVector2Array([(base - side).round(), tip, (base + side).round()]), TRAIL_EMBER)
		draw_colored_polygon(PackedVector2Array([(base - side * 0.5).round(), base.lerp(tip, 0.6).round(),
				(base + side * 0.5).round()]), TRAIL_HOT)
