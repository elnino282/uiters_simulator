@tool
class_name CampusLayout
extends Resource
## Canonical composition data; keep identity, art and collision in their modules.

@export var reference_url: String
@export var terrain: CampusTerrainLayout:
	set(value):
		terrain = value
		emit_changed()
@export var buildings: Array[CampusBuildingPlacement] = []:
	set(value):
		buildings = value
		emit_changed()
@export var entrance_position: Vector2 = Vector2(640, 800):
	set(value):
		entrance_position = value
		emit_changed()
@export var arrival_position: Vector2 = Vector2(648, 808):
	set(value):
		arrival_position = value
		emit_changed()
@export var plaza_position: Vector2 = Vector2(776, 488):
	set(value):
		plaza_position = value
		emit_changed()
@export var green_position: Vector2 = Vector2(272, 432):
	set(value):
		green_position = value
		emit_changed()
