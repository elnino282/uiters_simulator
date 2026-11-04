@tool
extends Node2D
## Footprints/anchors are independent of replaceable presentation children.

@export_enum("tree", "parking", "sports_lawn", "sports_court", "service", "rear_gate", "sign") var style: String = "tree"
var size_px := Vector2(32, 32)
var display_name: String = ""
var evidence: Dictionary = {}
var approach_local := Vector2.ZERO


func configure(entry: Dictionary) -> void:
	evidence = entry.duplicate(true)
	var rect: Array = entry["footprint_cells"]
	size_px = Vector2(float(rect[2]), float(rect[3])) * 16.0
	position = Vector2(float(rect[0]) * 16.0 + size_px.x / 2.0, float(rect[1]) * 16.0 + size_px.y)
	display_name = entry["name"]
	var approach: Array = entry.get("approach_px", [position.x, position.y + 12])
	approach_local = Vector2(float(approach[0]), float(approach[1])) - position
	set_meta("landmark_id", entry["id"])
	set_meta("confidence", entry["confidence"])
	if is_node_ready():
		_build()


func _ready() -> void:
	_build()


func _build() -> void:
	$Visuals.style = style
	$Visuals.size_px = size_px
	$Visuals.queue_redraw()
	$Approach.position = approach_local
	$Label.text = display_name.to_upper() + " *" if style not in ["tree", "sign"] else ""
	$Label.position = Vector2(-size_px.x / 2.0 - 32, -size_px.y - 18)
	$Label.size = Vector2(size_px.x + 64, 18)
	for child in $Solids.get_children():
		$Solids.remove_child(child)
		child.queue_free()
	match style:
		"tree":
			_solid(Rect2(-4, -8, 8, 8))
		"parking":
			_solid(Rect2(-size_px.x / 2.0, -size_px.y, size_px.x, 6))
		"service":
			_solid(Rect2(-size_px.x / 2.0, -size_px.y, size_px.x, size_px.y - 8))
		"rear_gate":
			# Reuse the existing gate textures; leave a four-tile center passage.
			_solid(Rect2(-size_px.x / 2.0, -8, (size_px.x - 64) / 2.0, 6))
			_solid(Rect2(32, -8, (size_px.x - 64) / 2.0, 6))
		"sign":
			_solid(Rect2(-8, -8, 16, 8))


func _solid(rect: Rect2) -> void:
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	collision.position = rect.get_center()
	$Solids.add_child(collision)
