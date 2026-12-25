class_name NetMovementRules
extends RefCounted
## The server's check of a submitted position (PD-047: the server decides). G1 only limits speed: the server has no
## campus collision. Each player has a distance budget (SEC-M2): it refills at the walking speed (with TOLERANCE) up to
## MAX_BUDGET, and every accepted step spends what it moved; a step longer than the budget is cut down along its
## direction. Sending more positions therefore never moves a player faster. The first position a member reports after
## joining a room, or after arriving in a shared level, places it, but only near where it can stand then (place()).
## A position that is not a finite number is ignored, and a campus position is kept inside the campus map's frame.

## Player.move_speed (px/s).
const MAX_SPEED := 120.0
## Headroom for jitter between the client's send times and the server's receive times.
const TOLERANCE := 1.5
## Always allowed on top of MAX_ELAPSED of walking, so tiny steps that arrive in the same frame are not cut.
const SLACK := 4.0
## The budget saves up at most this much walking time: a client that went quiet cannot then jump far.
const MAX_ELAPSED := 0.25
## The most a player can move at once (px).
const MAX_BUDGET := MAX_SPEED * TOLERANCE * MAX_ELAPSED + SLACK
## A first campus position is taken as it is this close to where the server holds the player or to the spawn point
## (a reconnect may take some steps before the room is joined again); further off it is moved this close.
const FIRST_REACH := 160.0
## A first position in a shared level is taken as it is this close to one of the level's arrival points (its doors,
## stairs and lifts, SharedLevels.arrivals_of); further off it is moved this close.
const ARRIVAL_REACH := 96.0
## The campus frame in main-scene pixels: CampusPixelArt.tscn's `demo_area` meta (the camera and map frame; a test
## keeps the two equal). The edge blocker keeps the local Player inside it.
const CAMPUS_AREA := Rect2(-2304, -2976, 3152, 3376)
## Where Đi nhanh and the first play offer put a player on the campus, by QuickTravel target (main.tscn World/Spawns
## court_1, football and badminton; first_play_offer_test keeps them equal).
const CAMPUS_ARRIVALS: Dictionary[StringName, Vector2] = {
	&"shootout": Vector2(384, -1826),
	&"football": Vector2(30, -2150),
	&"badminton": Vector2(-1984, -1900),
}
## Gate A's check (main.tscn World/GateA/Checkpoint), where the student card is shown: a check-in counts only this
## close to it (the speed limit can leave the server's position a few steps behind the player's). Every place a new
## member steps aside to at the spawn (SpawnSpread) is within it: Đi nhanh swipes the card from there.
const GATE := Vector2(-4, 6)
const GATE_REACH := 112.0


## The distance budget `budget` after `elapsed` more seconds: refilled at the walking speed, at most MAX_BUDGET.
static func refill(budget: float, elapsed: float) -> float:
	return minf(budget + MAX_SPEED * TOLERANCE * maxf(elapsed, 0.0), MAX_BUDGET)


## `to`, or the point `allowed` px from `from` towards it when it is further.
static func reach(from: Vector2, to: Vector2, allowed: float) -> Vector2:
	var step := to - from
	if step.length() <= allowed:
		return to
	return from + step.normalized() * maxf(allowed, 0.0)


## A first reported position `to`: as it is within `radius` of one of `anchors`, else moved to `radius` from the
## nearest one. No anchors: `to` as it is.
static func place(to: Vector2, anchors: PackedVector2Array, radius: float) -> Vector2:
	if anchors.is_empty():
		return to
	var nearest := anchors[0]
	for anchor in anchors:
		if anchor.distance_squared_to(to) < nearest.distance_squared_to(to):
			nearest = anchor
	return reach(nearest, to, radius)


## Whether a submitted position can be used at all (no NaN or infinity).
static func is_valid(where: Vector2) -> bool:
	return where.is_finite()


## `where` moved into the campus frame.
static func clamp_to_campus(where: Vector2) -> Vector2:
	return where.clamp(CAMPUS_AREA.position, CAMPUS_AREA.end)


## Whether a player standing at `where` on the campus is at Gate A's check.
static func is_at_gate(where: Vector2) -> bool:
	return where.distance_to(GATE) <= GATE_REACH
