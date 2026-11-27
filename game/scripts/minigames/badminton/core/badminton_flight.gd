class_name BadmintonFlight
extends RefCounted
## The shuttle's free flight (PD-074): gravity and a linear drag on each axis, so a hard shot leaves fast, slows
## quickly and drops almost straight down. The one integrator of the module: the match, the computer player and the
## assists all fly the shuttle with tick(). The net and the players are not part of it.

const DT := 1.0 / 60.0
## Positions and speeds stay on this grid.
const SUBPIXEL := Vector2(1.0 / 256.0, 1.0 / 256.0)
## The net's line. Positions are moved in distances from it, so mirrored play gives exactly mirrored numbers.
const CENTRE := 320.0


static func snap(value: Vector2) -> Vector2:
	return (value / SUBPIXEL).round() * SUBPIXEL


## `at` moved by `step`, on the grid.
static func moved(at: Vector2, step: Vector2) -> Vector2:
	return Vector2(CENTRE + roundf(((at.x - CENTRE) + step.x) * 256.0) / 256.0, roundf((at.y + step.y) * 256.0) / 256.0)


## One tick of flight: [position, velocity] after it (speed first, then position).
static func tick(at: Vector2, velocity: Vector2, params: BadmintonParams) -> PackedVector2Array:
	velocity = snap(velocity + (Vector2(0.0, params.shuttle_gravity) - velocity * params.shuttle_drag) * DT)
	return PackedVector2Array([moved(at, velocity * DT), velocity])


## Where a free flight comes down on `floor_y`: x is the spot, y the ticks it takes.
static func landing(at: Vector2, velocity: Vector2, params: BadmintonParams, floor_y: float,
		limit: int = 600) -> Vector2:
	for t in range(1, limit + 1):
		var from := at
		var next := tick(at, velocity, params)
		at = next[0]
		velocity = next[1]
		if at.y >= floor_y:
			var share := 1.0 if at.y <= from.y else clampf((floor_y - from.y) / (at.y - from.y), 0.0, 1.0)
			return Vector2(lerpf(from.x, at.x, share), t)
	return Vector2(at.x, limit)


## The screen row at which a free flight crosses the upright line x = `plane`; INF when it comes down first.
static func height_at(at: Vector2, velocity: Vector2, params: BadmintonParams, plane: float, floor_y: float,
		limit: int = 600) -> float:
	for t in limit:
		var from := at
		var next := tick(at, velocity, params)
		at = next[0]
		velocity = next[1]
		if at.x != from.x and (from.x - plane) * (at.x - plane) <= 0.0:
			return lerpf(from.y, at.y, (plane - from.x) / (at.x - from.x))
		if at.y >= floor_y:
			return INF
	return INF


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
