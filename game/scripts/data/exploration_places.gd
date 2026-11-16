class_name ExplorationPlaces
extends Resource
## The places that count for "% khám phá" (G10, PD-057): location ID → the name shown in the notebook and beside the
## map, in list order. data/exploration/places.tres. The client marks every location it enters; only these count, and
## the server accepts only these.

@export var names: Dictionary[StringName, String] = {}


func has(location_id: StringName) -> bool:
	return names.has(location_id)


## How many of the places are in `visited`.
func count_in(visited: Array[StringName]) -> int:
	var count := 0
	for id: StringName in names:
		if visited.has(id):
			count += 1
	return count


## The share of the places in `visited`, 0 to 100.
func percent(visited: Array[StringName]) -> int:
	return roundi(count_in(visited) * 100.0 / names.size()) if not names.is_empty() else 0
