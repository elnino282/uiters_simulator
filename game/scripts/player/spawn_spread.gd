class_name SpawnSpread
extends RefCounted
## Spreads players who join a room at the same spawn point (chat audit A1): every client starts on the level's spawn,
## so without this two new players stand on one spot and their name tags and bubbles cover each other. The client
## steps aside on its own; the server takes a member's first position as it is (NetServer `_unplaced`), so nothing
## changes on the wire. Pure, apart from the body's own collision test.

## Where the n-th member of a room stands, from the spawn: the first stays on it, the next ones to the sides, then a
## row below (facing the gate, the row in front stays clear). Whole pixels, far enough apart for two name tags.
const OFFSETS: Array[Vector2] = [Vector2.ZERO, Vector2(36, 0), Vector2(-36, 0), Vector2(0, 24), Vector2(36, 24),
		Vector2(-36, 24), Vector2(72, 0), Vector2(-72, 0)]
## A player further than this from the spawn has already moved (or came back after a lost connection): left alone.
const ON_SPAWN := 2.0
## A slot with another member standing closer than this is taken (someone who joined earlier and stayed there).
const TAKEN_RADIUS := 16.0


## The offset of slot `slot` (wraps around).
static func offset(slot: int) -> Vector2:
	return OFFSETS[posmod(slot, OFFSETS.size())]


## Moves `body` off `spawn` to slot `slot`, or the next slot that no member in `taken` (their positions) stands on and
## the body's collision allows. Does nothing (false) if the body is not on the spawn any more, or every slot is
## blocked.
static func step_aside(body: CharacterBody2D, spawn: Vector2, slot: int, taken: Array[Vector2] = []) -> bool:
	if body == null or body.global_position.distance_to(spawn) > ON_SPAWN:
		return false
	for tried in OFFSETS.size():
		var move := offset(slot + tried)
		if taken.any(func(at: Vector2) -> bool: return at.distance_to(spawn + move) < TAKEN_RADIUS):
			continue
		if move == Vector2.ZERO:
			return true
		if not body.test_move(body.global_transform, move):
			body.global_position = spawn + move
			body.reset_physics_interpolation()
			return true
	return false
