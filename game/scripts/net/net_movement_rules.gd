class_name NetMovementRules
extends RefCounted
## The server's check of a submitted position (PD-047: the server decides). G1 only limits speed: the server has no
## campus collision. A step longer than the player could walk in the elapsed time is cut down along its direction.
## A position that is not a finite number is ignored, and a campus position is kept inside the campus map's frame.

## Player.move_speed (px/s).
const MAX_SPEED := 120.0
## Headroom for jitter between the client's send times and the server's receive times.
const TOLERANCE := 1.5
## Always allowed, so tiny steps that arrive in the same frame are not cut.
const SLACK := 4.0
## Elapsed time above this counts as this much: a client that went quiet cannot then jump far.
const MAX_ELAPSED := 0.25
## The campus frame in main-scene pixels: CampusPixelArt.tscn's `demo_area` meta (the camera and map frame; a test
## keeps the two equal). The edge blocker keeps the local Player inside it.
const CAMPUS_AREA := Rect2(-2304, -2976, 3152, 3376)
## Gate A's check (main.tscn World/GateA/Checkpoint), where the student card is shown: a check-in counts only this
## close to it (the speed limit can leave the server's position a few steps behind the player's).
const GATE := Vector2(-4, 6)
const GATE_REACH := 96.0


## The position the server accepts when a player at `from` reports `to` after `elapsed` seconds.
static func accept(from: Vector2, to: Vector2, elapsed: float) -> Vector2:
	var allowed := MAX_SPEED * clampf(elapsed, 0.0, MAX_ELAPSED) * TOLERANCE + SLACK
	var step := to - from
	if step.length() <= allowed:
		return to
	return from + step.normalized() * allowed


## Whether a submitted position can be used at all (no NaN or infinity).
static func is_valid(where: Vector2) -> bool:
	return where.is_finite()


## `where` moved into the campus frame.
static func clamp_to_campus(where: Vector2) -> Vector2:
	return where.clamp(CAMPUS_AREA.position, CAMPUS_AREA.end)


## Whether a player standing at `where` on the campus is at Gate A's check.
static func is_at_gate(where: Vector2) -> bool:
	return where.distance_to(GATE) <= GATE_REACH
