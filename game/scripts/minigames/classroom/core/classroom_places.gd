class_name ClassroomPlaces
extends Resource
## Where the classroom's places are in toa_c_classroom.tscn (PD-067), shared by the server and the clients:
## data/minigames/classroom/classroom_places.tres. Read-only at runtime; classroom_room_test checks it against the
## scene. Seats are numbered row by row from the front, left to right (seat_00 … seat_35).

## A seated body's drawing is raised this far above the body (pixels), so the head and shoulders show over the
## chair's backrest; the body itself stays at its seat for the Y-sort.
const SIT_RAISE := 5

## The shared level the classroom is in (PD-050).
@export var level_id: StringName = &"level_toa_c_classroom"
## Where a seated body stands: 2 px behind its desk's front, so it sorts after the desk and before its chair (whose
## origin is the top of the seat, 3 px behind the desk): the chair's backrest hides the lower body.
@export var seats: PackedVector2Array = PackedVector2Array()
## Where a player gets up to, from a seat: the floor in front of the chair, clear of the desk.
@export var stand_offset: Vector2 = Vector2(0, 10)
## How far from a seat the server accepts a "sit" (the player's reported position, in pixels).
@export var reach: float = 40.0


static func seat_id(index: int) -> StringName:
	return StringName("seat_%02d" % index)


## The index of a seat ID, or -1.
func index_of(id: StringName) -> int:
	var text := String(id)
	if not text.begins_with("seat_") or not text.trim_prefix("seat_").is_valid_int():
		return -1
	var index := text.trim_prefix("seat_").to_int()
	return index if index >= 0 and index < seats.size() and seat_id(index) == id else -1
