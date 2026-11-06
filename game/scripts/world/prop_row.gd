@tool
class_name PropRow
extends Node2D
## Places a scene at even steps along a straight line, on whole pixels. Used for street trees, tree pits, lamps and
## lane marks. Generated children are transient; only the row settings are saved.

const GENERATED: StringName = &"prop_row_generated"

@export var scene: PackedScene:
	set(value):
		scene = value
		_schedule_rebuild()

## First and last ground point of the row, in local pixels. Steps are measured along the longer axis.
@export var from: Vector2 = Vector2.ZERO:
	set(value):
		from = value
		_schedule_rebuild()

@export var to: Vector2 = Vector2.ZERO:
	set(value):
		to = value
		_schedule_rebuild()

@export_range(1, 1024, 1) var step: int = 60:
	set(value):
		step = maxi(1, value)
		_schedule_rebuild()

var _rebuild_pending: bool = false


func _ready() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rebuild()


func _schedule_rebuild() -> void:
	if not is_node_ready() or _rebuild_pending:
		return
	_rebuild_pending = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_pending = false
	if not is_inside_tree():
		return
	for child in get_children():
		if child.has_meta(GENERATED):
			remove_child(child)
			child.queue_free()
	if scene == null:
		return
	var span := maxf(absf(to.x - from.x), absf(to.y - from.y))
	var count := int(floor(span / step)) + 1
	for index in count:
		var piece := scene.instantiate() as Node2D
		piece.name = "Item_%03d" % index
		var weight := 0.0 if span == 0.0 else float(index * step) / span
		piece.position = from.lerp(to, weight).round()
		piece.set_meta(GENERATED, true)
		add_child(piece)
		# No owner: generated pieces aren't baked into the saved scene a second time.
