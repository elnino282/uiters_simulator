@tool
extends Node2D
## Reusable outdoor shell: solid mass and side wings surround a 3-tile entry.
## Geometry is provisional. Metadata never supplies collision or art settings.

const TILE_SIZE: int = 16
const ENTRY_WIDTH: float = 48.0
const ENTRY_DEPTH: float = 32.0

@export var location: CampusLocation:
	set(value):
		if location != null and location.changed.is_connected(_rebuild):
			location.changed.disconnect(_rebuild)
		location = value
		if location != null:
			location.changed.connect(_rebuild)
		if is_node_ready():
			_rebuild()
@export var footprint_cells: Vector2i = Vector2i(14, 8):
	set(value):
		footprint_cells = Vector2i(maxi(value.x, 5), maxi(value.y, 4))
		if is_node_ready():
			_rebuild()


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	var size := Vector2(footprint_cells * TILE_SIZE)
	var wing_width: float = (size.x - ENTRY_WIDTH) / 2.0
	_set_wall($Walls/Mass, Vector2(size.x, size.y - ENTRY_DEPTH), Vector2(size.x / 2.0, (size.y - ENTRY_DEPTH) / 2.0))
	_set_wall($Walls/LeftWing, Vector2(wing_width, ENTRY_DEPTH), Vector2(wing_width / 2.0, size.y - ENTRY_DEPTH / 2.0))
	_set_wall($Walls/RightWing, Vector2(wing_width, ENTRY_DEPTH), Vector2(size.x - wing_width / 2.0, size.y - ENTRY_DEPTH / 2.0))
	$Entrance.position = Vector2(size.x / 2.0, size.y - ENTRY_DEPTH / 2.0)
	$Visuals.size = size
	# Sort the roof/facade at its front ground edge, retaining top-left data origin.
	$Visuals.position.y = size.y
	$Visuals.queue_redraw()
	$Nameplate.position = Vector2(8, 8)
	$Nameplate.size = Vector2(size.x - 16, 20)
	$Nameplate.text = location.display_name.to_upper() if location != null else "BUILDING"


func _set_wall(collision: CollisionShape2D, size: Vector2, center: Vector2) -> void:
	# Fresh shapes keep differently sized instances independent, including in editor.
	var shape := RectangleShape2D.new()
	shape.size = size
	collision.shape = shape
	collision.position = center
