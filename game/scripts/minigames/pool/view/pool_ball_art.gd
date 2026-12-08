class_name PoolBallArt
extends RefCounted
## How the sixteen balls look (PD-102), drawn in code with the colours of upl_core_v1: the cue ball is white, 1 to 7
## are one colour each with a white spot, 9 to 15 are white with a band of the same seven colours, the 8 is black.
## A ball is a small sphere: its spot (or the two white ends of a striped ball) is a cap that turns with it, so a
## rolling ball is seen to roll. Balls 12 px across have no room for their numbers.

const INK := Color("222034")
const WHITE := Color("eee5cf")
const BLACK := Color("3f3f55")
const SHADOW := Color(0.05, 0.07, 0.2, 0.35)
const COLOURS: Array[Color] = [Color("e5ac69"), Color("7fa0e6"), Color("c46c56"), Color("558999"), Color("ad7560"),
		Color("71936b"), Color("914b4b")]
## Half the angle of a solid ball's spot and of a striped ball's white end, seen from the ball's centre.
const SPOT := 0.62
const END := 0.95
## Corners of a cap's outline.
const CAP_POINTS := 10


## The colour that fills `ball`'s disc.
static func body(ball: int) -> Color:
	if ball == PoolSim.CUE:
		return WHITE
	if ball == PoolSim.EIGHT:
		return BLACK
	return COLOURS[(ball - 1) % 8]


static func is_stripe(ball: int) -> bool:
	return ball > PoolSim.EIGHT


## The ball's caps: [the pole's sign, half angle] each. The cue ball has none.
static func caps(ball: int) -> Array:
	if ball == PoolSim.CUE:
		return []
	if is_stripe(ball):
		return [[1.0, END], [-1.0, END]]
	return [[1.0, SPOT]]


## A ball as a flat icon (the trays of the HUD): `dim` for a ball that is no longer on the table.
static func draw_icon(canvas: CanvasItem, centre: Vector2, radius: float, ball: int, dim: bool = false) -> void:
	var fade := 0.35 if dim else 1.0
	canvas.draw_circle(centre, radius, Color(INK, fade))
	canvas.draw_circle(centre, radius - 1.0, Color(body(ball), fade))
	if is_stripe(ball):
		var half := radius * 0.45
		canvas.draw_rect(Rect2(centre.x - radius + 1.0, centre.y - radius + 1.0, radius * 2.0 - 2.0, radius - half - 1.0),
				Color(WHITE, fade))
		canvas.draw_rect(Rect2(centre.x - radius + 1.0, centre.y + half, radius * 2.0 - 2.0, radius - half - 1.0),
				Color(WHITE, fade))
		# The corners of the two white ends lie outside the disc: the outline is drawn over them again.
		canvas.draw_arc(centre, radius - 0.5, 0.0, TAU, 16, Color(INK, fade), 1.0)
	elif ball != PoolSim.CUE:
		canvas.draw_circle(centre, maxf(radius * 0.35, 1.0), Color(WHITE, fade))


## Adds the outline of the cap around `pole` (a unit vector; z points at the viewer) of a ball drawn at `centre` with
## `radius`, as a fan of triangles. Points on the far side are pulled to the disc's edge, so the fan stays inside it.
static func add_cap(points: PackedVector2Array, colours: PackedColorArray, indices: PackedInt32Array, centre: Vector2,
		radius: float, pole: Vector3, half_angle: float, colour: Color) -> void:
	if pole.z < -cos(half_angle) - 0.05:
		return
	var side := pole.cross(Vector3.RIGHT if absf(pole.x) < 0.9 else Vector3.UP).normalized()
	var up := pole.cross(side)
	var first := points.size()
	var middle := Vector2.ZERO
	for corner in CAP_POINTS:
		var turn := TAU * corner / CAP_POINTS
		var on_ball := pole * cos(half_angle) + (side * cos(turn) + up * sin(turn)) * sin(half_angle)
		var flat := Vector2(on_ball.x, on_ball.y)
		if on_ball.z < 0.0:
			flat = flat.normalized() if flat.length_squared() > 0.000001 else Vector2(pole.x, pole.y).normalized()
		middle += flat
		points.append(centre + flat * radius)
		colours.append(colour)
	points.append(centre + middle / CAP_POINTS * radius)
	colours.append(colour)
	for corner in CAP_POINTS:
		indices.append(first + CAP_POINTS)
		indices.append(first + corner)
		indices.append(first + (corner + 1) % CAP_POINTS)
