@tool
class_name CampusBuildingPlacement
extends Resource
## Game pixels only. Evidence describes relative placement, never surveyed scale.

@export var scene: PackedScene:
	set(value):
		scene = value
		emit_changed()
@export var node_name: StringName:
	set(value):
		node_name = value
		emit_changed()
@export var position: Vector2:
	set(value):
		position = value
		emit_changed()
@export var footprint_cells: Vector2i = Vector2i.ZERO:
	set(value):
		footprint_cells = value
		emit_changed()
@export_multiline var evidence: String
