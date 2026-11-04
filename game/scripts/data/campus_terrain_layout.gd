@tool
class_name CampusTerrainLayout
extends Resource
## Rectangles and cells are game-design coordinates, not geographic measurements.

@export var size_cells: Vector2i = Vector2i(80, 56):
	set(value):
		size_cells = value
		emit_changed()
@export var roads: Array[Rect2i] = []:
	set(value):
		roads = value
		emit_changed()
@export var paths: Array[Rect2i] = []:
	set(value):
		paths = value
		emit_changed()
@export var plazas: Array[Rect2i] = []:
	set(value):
		plazas = value
		emit_changed()
@export var shrubs: Array[Vector2i] = []:
	set(value):
		shrubs = value
		emit_changed()
