class_name PianoPlaces
extends CourtAreas
## Where the pianos are (G7), for the server, which has no level loaded: place ID → its box (CourtAreas) in the
## coordinates of the level it stands in, and place ID → that level ("" is the campus). Read-only data.

@export var levels: Dictionary[StringName, StringName] = {}


## Whether a player in `level_id` at `point` stands at the piano `place_id`.
func is_at_level(place_id: StringName, level_id: StringName, point: Vector2) -> bool:
	return levels.get(place_id, &"") == level_id and is_at(place_id, point)
