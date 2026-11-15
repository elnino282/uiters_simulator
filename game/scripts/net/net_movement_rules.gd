class_name NetMovementRules
extends RefCounted
## The server's check of a submitted position (PD-047: the server decides). G1 only limits speed: the server has no
## campus collision. A step longer than the player could walk in the elapsed time is cut down along its direction.

## Player.move_speed (px/s).
const MAX_SPEED := 120.0
## Headroom for jitter between the client's send times and the server's receive times.
const TOLERANCE := 1.5
## Always allowed, so tiny steps that arrive in the same frame are not cut.
const SLACK := 4.0
## Elapsed time above this counts as this much: a client that went quiet cannot then jump far.
const MAX_ELAPSED := 0.25


## The position the server accepts when a player at `from` reports `to` after `elapsed` seconds.
static func accept(from: Vector2, to: Vector2, elapsed: float) -> Vector2:
	var allowed := MAX_SPEED * clampf(elapsed, 0.0, MAX_ELAPSED) * TOLERANCE + SLACK
	var step := to - from
	if step.length() <= allowed:
		return to
	return from + step.normalized() * allowed
