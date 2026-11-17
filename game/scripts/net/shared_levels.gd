class_name SharedLevels
extends Resource
## Levels other than the campus that the members of a room share (PD-050): inside one, players keep sending their
## position (in the level's own coordinates) and see each other. A level that is not listed stays private, as every
## interior was before G7. Read by the server (bounds, entry) and by the client (whether to send positions).

## Level ID → the walkable box in level coordinates; the server keeps positions inside it.
@export var bounds: Dictionary[StringName, Rect2] = {}
## Level ID → where a player stands on arrival (the level's entrance spawn); the server starts there.
@export var entries: Dictionary[StringName, Vector2] = {}


func is_shared(level_id: StringName) -> bool:
	return bounds.has(level_id)


func entry(level_id: StringName) -> Vector2:
	return entries.get(level_id, bounds[level_id].get_center())


## `where` moved into the level's box.
func clamp_to(level_id: StringName, where: Vector2) -> Vector2:
	var box := bounds[level_id]
	return where.clamp(box.position, box.end)
