class_name BadmintonFlight
extends RefCounted
## The shuttle's free flight (PD-074): gravity and the drag of the air, which grows with the square of the speed and
## points against it, as on a real shuttle: a = g - g * |v| * v / terminal². A hard stroke leaves very fast, loses most
## of its speed in the first metres and drops almost straight down; a soft one hardly notices the air. The one
## integrator of the module: the match, the computer player and the assists all fly the shuttle with these numbers.
## The net and the players are not part of it.
## One tick solves the drag exactly for its length (v / (1 + k|v|dt)), so no speed is too fast for it, and moves the
## shuttle at the mean of the speeds before and after. Plain floats, no trigonometry: the same on every machine.

const DT := 1.0 / 60.0
## Positions and speeds stay on this grid.
const SUBPIXEL := Vector2(1.0 / 256.0, 1.0 / 256.0)
const GRID := 256.0
## The net's line. Positions are moved in distances from it, so mirrored play gives exactly mirrored numbers.
const CENTRE := 320.0


static func snap(value: Vector2) -> Vector2:
	return (value / SUBPIXEL).round() * SUBPIXEL


## `at` moved by `step`, on the grid.
static func moved(at: Vector2, step: Vector2) -> Vector2:
	return Vector2(CENTRE + roundf(((at.x - CENTRE) + step.x) * 256.0) / 256.0, roundf((at.y + step.y) * 256.0) / 256.0)


## Share of its speed the air takes per px flown (1/px).
static func drag(params: BadmintonParams) -> float:
	return params.shuttle_gravity / (params.shuttle_terminal * params.shuttle_terminal)


## One tick of flight: [position, velocity] after it.
static func tick(at: Vector2, velocity: Vector2, params: BadmintonParams) -> PackedVector2Array:
	var vx: float = velocity.x
	var vy: float = velocity.y
	var keep := 1.0 / (1.0 + drag(params) * sqrt(vx * vx + vy * vy) * DT)
	var nx := roundf(vx * keep * GRID) / GRID
	var ny := roundf((vy + params.shuttle_gravity * DT) * keep * GRID) / GRID
	return PackedVector2Array([moved(at, Vector2((vx + nx) * 0.5 * DT, (vy + ny) * 0.5 * DT)), Vector2(nx, ny)])


## A whole free flight in one pass, step for step as tick(): x is where it comes down on `floor_y`, y the ticks it
## takes, z the row at which it crosses the upright line x = `plane` (INF when it comes down first).
static func trace(at: Vector2, velocity: Vector2, params: BadmintonParams, floor_y: float, plane: float = CENTRE,
		limit: int = 600) -> Vector3:
	var k := drag(params) * DT
	var fall := params.shuttle_gravity * DT
	var x: float = at.x - CENTRE
	var y: float = at.y
	var vx: float = velocity.x
	var vy: float = velocity.y
	var line := plane - CENTRE
	var row := INF
	for t in range(1, limit + 1):
		var keep := 1.0 / (1.0 + k * sqrt(vx * vx + vy * vy))
		var nx := roundf(vx * keep * GRID) / GRID
		var ny := roundf((vy + fall) * keep * GRID) / GRID
		var to_x := roundf((x + (vx + nx) * 0.5 * DT) * GRID) / GRID
		var to_y := roundf((y + (vy + ny) * 0.5 * DT) * GRID) / GRID
		if row == INF and to_x != x and (x - line) * (to_x - line) <= 0.0:
			row = y + (to_y - y) * (line - x) / (to_x - x)
		if to_y >= floor_y:
			var share := 1.0 if to_y <= y else clampf((floor_y - y) / (to_y - y), 0.0, 1.0)
			return Vector3(CENTRE + x + (to_x - x) * share, t, row)
		x = to_x
		y = to_y
		vx = nx
		vy = ny
	return Vector3(CENTRE + x, limit, row)


## Where a free flight comes down on `floor_y`: x is the spot, y the ticks it takes.
static func landing(at: Vector2, velocity: Vector2, params: BadmintonParams, floor_y: float,
		limit: int = 600) -> Vector2:
	var flown := trace(at, velocity, params, floor_y, CENTRE, limit)
	return Vector2(flown.x, flown.y)


## The screen row at which a free flight crosses the upright line x = `plane`; INF when it comes down first.
static func height_at(at: Vector2, velocity: Vector2, params: BadmintonParams, plane: float, floor_y: float,
		limit: int = 600) -> float:
	return trace(at, velocity, params, floor_y, plane, limit).z


## The next `ticks` positions of a free flight, stopping on `floor_y`.
static func path(at: Vector2, velocity: Vector2, params: BadmintonParams, floor_y: float, ticks: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for t in ticks:
		var next := tick(at, velocity, params)
		at = next[0]
		velocity = next[1]
		points.append(at)
		if at.y >= floor_y:
			break
	return points
