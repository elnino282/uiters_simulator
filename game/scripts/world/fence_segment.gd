@tool
extends StaticBody2D
## Crop/repeat the existing art at native pixel size; collision follows its span.

@export_range(8, 504, 2) var span_width: int = 96:
	set(value):
		span_width = maxi(8, value)
		if is_node_ready():
			_refresh()


func _ready() -> void:
	_refresh()


func _refresh() -> void:
	var sprite := $Sprite2D as Sprite2D
	sprite.region_rect = Rect2(0, 0, span_width, 32)
	sprite.position.x = -floorf(span_width / 2.0)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(span_width, 6)
	$Footprint.shape = shape
