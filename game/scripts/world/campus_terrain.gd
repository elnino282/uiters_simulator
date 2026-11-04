@tool
extends Node2D
## Small deterministic blockout painter. Edit the layout resource in tile units.
## Ground/roads are visual; the fence tile alone supplies perimeter collision.

const TILE_SIZE: int = 16
const GRASS := Vector2i(0, 0)
const GRASS_DETAIL := Vector2i(1, 0)
const PAVING := Vector2i(2, 0)
const ROAD := Vector2i(3, 0)
const PLAZA := Vector2i(4, 0)
const FENCE := Vector2i(5, 0)
const SHRUB := Vector2i(6, 0)

@export var layout: CampusTerrainLayout:
	set(value):
		if layout != null and layout.changed.is_connected(_paint):
			layout.changed.disconnect(_paint)
		layout = value
		if layout != null:
			layout.changed.connect(_paint)
		if is_node_ready():
			_paint()


func _ready() -> void:
	_paint()


func _paint() -> void:
	if not is_node_ready() or layout == null:
		return
	var ground: TileMapLayer = $Ground
	var roads: TileMapLayer = $Roads
	var decorations: TileMapLayer = $Decorations
	var pavements: TileMapLayer = $Pavements
	var grass: TileMapLayer = $Grass
	var details: TileMapLayer = $GroundDetails
	ground.clear()
	roads.clear()
	decorations.clear()
	pavements.clear()
	grass.clear()
	details.clear()
	for y in layout.size_cells.y:
		for x in layout.size_cells.x:
			ground.set_cell(Vector2i(x, y), 0, GRASS)
			if (x * 7 + y * 11) % 19 == 0:
				grass.set_cell(Vector2i(x, y), 0, GRASS_DETAIL)
	for rectangle in layout.roads:
		_fill(roads, rectangle, ROAD)
	for rectangle in layout.paths:
		_fill(pavements, rectangle, PAVING)
	for rectangle in layout.plazas:
		_fill(pavements, rectangle, PLAZA)
	for cell in layout.shrubs:
		details.set_cell(cell, 0, SHRUB)
	# Grass detail belongs only on uncovered ground, not over roads or paving.
	for cell in grass.get_used_cells():
		if roads.get_cell_source_id(cell) != -1 or pavements.get_cell_source_id(cell) != -1:
			grass.erase_cell(cell)
	for x in layout.size_cells.x:
		decorations.set_cell(Vector2i(x, 0), 0, FENCE)
		decorations.set_cell(Vector2i(x, layout.size_cells.y - 1), 0, FENCE)
	for y in layout.size_cells.y:
		decorations.set_cell(Vector2i(0, y), 0, FENCE)
		decorations.set_cell(Vector2i(layout.size_cells.x - 1, y), 0, FENCE)


func _fill(layer: TileMapLayer, rectangle: Rect2i, tile: Vector2i) -> void:
	for y in range(rectangle.position.y, rectangle.end.y):
		for x in range(rectangle.position.x, rectangle.end.x):
			layer.set_cell(Vector2i(x, y), 0, tile)
