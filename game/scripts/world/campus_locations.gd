class_name CampusLocations
extends Node2D
## World facade for gameplay (PD-003): stable location ids instead of generated node paths.
## Lives on the hand-owned Main/World/Locations node; builders never regenerate it.
## Children are LocationTrigger nodes (or any Node2D with a `location: CampusLocation`).

signal location_entered(location_id: StringName)
signal location_exited(location_id: StringName)


func _ready() -> void:
	for child in get_children():
		if child is LocationTrigger:
			(child as LocationTrigger).entered.connect(location_entered.emit)
			(child as LocationTrigger).exited.connect(location_exited.emit)


func get_location_anchor(location_id: StringName) -> Node2D:
	for child in get_children():
		var location: CampusLocation = child.get(&"location")
		if location != null and location.location_id == location_id:
			return child as Node2D
	push_error("Unknown location id: %s" % location_id)
	return null


## True while the player stands in the location's trigger area (CHAPTER_1 §7).
func is_occupied(location_id: StringName) -> bool:
	for child in get_children():
		if child is LocationTrigger and (child as LocationTrigger).location_id() == location_id:
			return (child as LocationTrigger).contains_player()
	return false


func get_location_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for child in get_children():
		var location: CampusLocation = child.get(&"location")
		if location != null:
			ids.append(location.location_id)
	return ids
