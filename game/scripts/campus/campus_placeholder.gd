@tool
class_name CampusPlaceholder
extends Node2D
## Data-driven stand-in for one Phase 01 layout record (building, gate or fence).
## Ownership:
##   - root transform, Adjust/Generated/*, Adjust/Collision/* → written by the campus re-import tool
##   - manual_offset / manual_rotation_degrees (applied to Adjust), Adjust/Art/*, lock_import,
##     use_custom_collision → yours; the re-import tool never overwrites them.
## Dragging the root in the editor is also kept: on re-import the move is folded into manual_offset.
## This script only applies the manual offset to Adjust; it never regenerates geometry.

## Stable id from campus_layout.json (e.g. building_04). Do not rename.
@export var campus_id: StringName = &""
@export var campus_category: StringName = &""
@export_file("*.json") var source_layout_path: String = "res://data/campus_3d/campus_layout.json"
## When true the re-import tool skips this object entirely (transform, geometry and collision).
@export var lock_import: bool = false
## When true the re-import tool leaves Adjust/Collision alone so hand-made collision survives.
@export var use_custom_collision: bool = false
## Manual correction in the object's own frame (pixels), applied on top of the generated transform.
@export var manual_offset: Vector2 = Vector2.ZERO:
	set(value):
		manual_offset = value
		_apply_manual()
@export_range(-180.0, 180.0, 0.01) var manual_rotation_degrees: float = 0.0:
	set(value):
		manual_rotation_degrees = value
		_apply_manual()
## Shows the name label (Adjust/Generated/Label) outside the editor.
@export var show_label_in_game: bool = true:
	set(value):
		show_label_in_game = value
		_apply_label()


func _ready() -> void:
	_apply_manual()
	_apply_label()


func _apply_manual() -> void:
	var adjust := get_node_or_null(^"Adjust") as Node2D
	if adjust == null:
		return
	adjust.position = manual_offset
	adjust.rotation = deg_to_rad(manual_rotation_degrees)


func _apply_label() -> void:
	var label := get_node_or_null(^"Adjust/Generated/Label") as CanvasItem
	if label != null:
		label.visible = Engine.is_editor_hint() or show_label_in_game


## Manual correction as a transform (Adjust's local transform).
func manual_transform() -> Transform2D:
	return Transform2D(deg_to_rad(manual_rotation_degrees), manual_offset)


func set_manual_transform(t: Transform2D) -> void:
	manual_offset = t.origin
	manual_rotation_degrees = rad_to_deg(t.get_rotation())


func has_manual_art() -> bool:
	var art := get_node_or_null(^"Adjust/Art")
	return art != null and art.get_child_count() > 0
