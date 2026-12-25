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
## Half angles in radians. A solid's spot is about 3 px across when facing the viewer on a 12 px ball.
const SPOT := 0.30
const EIGHT_SPOT := 0.62
const END := 0.95
## Corners of a cap's outline.
const CAP_POINTS := 10
## Where the lamp over the table stands as a ball sees it (z towards the viewer), and the side of the light's picture.
const LAMP := Vector3(-0.42, -0.52, 0.74)
const LIGHT_SIZE := 40
const DISC_SIZE := 64

static var _light: Texture2D
static var _disc: Texture2D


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
	return [[1.0, EIGHT_SPOT if ball == PoolSim.EIGHT else SPOT]]


## A white disc that fills its square, to be drawn in any colour. All discs of a frame are one draw (circles are one
## each), and its edge is smooth.
static func disc() -> Texture2D:
	if _disc == null:
		var image := Image.create_empty(DISC_SIZE, DISC_SIZE, false, Image.FORMAT_RGBA8)
		for y in DISC_SIZE:
			for x in DISC_SIZE:
				var out := (Vector2(x, y) + Vector2(0.5, 0.5) - Vector2(DISC_SIZE, DISC_SIZE) * 0.5).length()
				image.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(DISC_SIZE * 0.5 - out, 0.0, 1.0)))
		_disc = ImageTexture.create_from_image(image)
	return _disc


## The light on a ball, drawn over it: darker away from the lamp, a bright spot towards it. One small picture made once
## (all balls are lit alike), so sixteen balls cost one draw.
static func light() -> Texture2D:
	if _light == null:
		var lamp := LAMP.normalized()
		var image := Image.create_empty(LIGHT_SIZE, LIGHT_SIZE, false, Image.FORMAT_RGBA8)
		for y in LIGHT_SIZE:
			for x in LIGHT_SIZE:
				var flat := (Vector2(x, y) + Vector2(0.5, 0.5)) * 2.0 / LIGHT_SIZE - Vector2.ONE
				var out := flat.length()
				if out >= 1.0:
					continue
				var normal := Vector3(flat.x, flat.y, sqrt(1.0 - out * out))
				var lit := maxf(normal.dot(lamp), 0.0)
				var glint := smoothstep(0.93, 0.985, lit)
				var shade := (1.0 - lit) * (1.0 - lit) * 0.6
				var edge := clampf((1.0 - out) * LIGHT_SIZE * 0.5, 0.0, 1.0)
				image.set_pixel(x, y, Color(INK, shade * edge).blend(Color(1.0, 0.98, 0.92, glint * 0.85)))
		_light = ImageTexture.create_from_image(image)
	return _light


## A ball as a flat icon (the trays of the HUD): `dim` for a ball that is no longer on the table.
static func draw_icon(canvas: CanvasItem, centre: Vector2, radius: float, ball: int, dim: bool = false) -> void:
	var fade := 0.35 if dim else 1.0
	canvas.draw_circle(centre, radius, Color(INK, fade))
	canvas.draw_circle(centre, radius - 1.0, Color(body(ball), fade))
	if is_stripe(ball):
		# The two white ends: the parts of the disc above and below the band.
		for turn: float in [0.0, PI]:
			var end := PackedVector2Array()
			for corner in 9:
				end.append(centre + Vector2.from_angle(turn + lerpf(0.42, PI - 0.42, corner / 8.0)) * (radius - 1.0))
			canvas.draw_colored_polygon(end, Color(WHITE, fade))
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
