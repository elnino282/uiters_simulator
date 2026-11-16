class_name CourtAreas
extends Resource
## Where the minigame courts are on the campus (G6b), for the server, which has no level loaded: court ID → its
## bounding box in main-scene pixels (ground v02 polygons, CAMPUS_REFERENCE.md; placement unverified). The server opens
## a round only for a player standing on the court and counts the room members near it ("Đang xem"). Read-only data.

## court_id → bounding box (main-scene pixels).
@export var areas: Dictionary[StringName, Rect2] = {}
## How far around a court still counts as at the court.
@export var margin: float = 32.0


## Whether `point` is at court `court_id` (inside its box grown by `margin`).
func is_at(court_id: StringName, point: Vector2) -> bool:
	return areas.has(court_id) and areas[court_id].grow(margin).has_point(point)
