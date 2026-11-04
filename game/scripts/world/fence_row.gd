@tool
extends Node2D
## Generated children are transient; only the row settings are saved/duplicated.

const PILLAR: PackedScene = preload("res://scenes/world/entrance/fence_pillar.tscn")
const SEGMENT: PackedScene = preload("res://scenes/world/entrance/fence_segment.tscn")
const GENERATED: StringName = &"fence_row_generated"
var _rebuild_pending: bool = false

@export_range(0, 128, 1) var segment_count: int = 5:
	set(value):
		segment_count = clampi(value, 0, 128)
		_schedule_rebuild()

## Even integer pixels keep segment centers and texture sampling on the grid.
@export_range(16, 512, 2) var spacing: int = 104:
	set(value):
		spacing = clampi(roundi(value / 2.0) * 2, 16, 512)
		_schedule_rebuild()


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
	# Segments first, so same-Y pillars cover only their connection edges.
	for index in segment_count:
		var segment := SEGMENT.instantiate() as StaticBody2D
		segment.name = "Segment_%03d" % index
		segment.span_width = spacing - 8
		segment.position = Vector2(index * spacing + spacing / 2, 0)
		_add_generated(segment)
	for index in segment_count + 1:
		var pillar := PILLAR.instantiate() as StaticBody2D
		pillar.name = "Pillar_%03d" % index
		pillar.position = Vector2(index * spacing, 0)
		_add_generated(pillar)


func _add_generated(piece: Node2D) -> void:
	piece.set_meta(GENERATED, true)
	add_child(piece)
	# No owner: generated pieces aren't baked into the saved scene a second time.
