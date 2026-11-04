extends Node2D
## Runtime glue for Campus2DPrototype (Phase 02 validation scene; not the production campus).
## Keys: O overlay on/off, [ / ] overlay opacity, G see-through geometry, L labels, H confirmed hitboxes,
## F fit/unfit, wheel/+/− zoom.
## Layers below are filled by the campus re-import tool; see docs/campus/LAYOUT_WORKFLOW.md.

@onready var player: CharacterBody2D = $Player
## prototype_camera.gd and reference_overlay.gd have no class_name; kept untyped for their script members.
@onready var camera = $Camera2D
@onready var overlay = $ReferenceOverlay
@onready var spawn: Marker2D = get_node_or_null(^"DebugMarkers/SpawnPoint")

const GEOMETRY_LAYERS: Array[StringName] = [&"GroundLayer", &"RoadLayer", &"PavementLayer", &"Buildings", &"Vegetation", &"Details", &"ReviewLayer"]

## Opacity of generated geometry so the reference overlay underneath can be compared (display only).
@export_range(0.0, 1.0, 0.05) var geometry_opacity: float = 1.0:
	set(value):
		geometry_opacity = clampf(value, 0.0, 1.0)
		if is_inside_tree():
			for layer_name in GEOMETRY_LAYERS:
				var layer := get_node_or_null(NodePath(layer_name)) as CanvasItem
				if layer != null:
					layer.modulate.a = geometry_opacity

var labels_visible: bool = true
var hitboxes_visible: bool = false


func _ready() -> void:
	# The player's own pixel camera stays in player.tscn (unchanged); this scene uses an inspection camera.
	var inner := player.get_node_or_null(^"Camera2D") as Camera2D
	if inner != null:
		inner.enabled = false
	if spawn == null:
		push_warning("Campus2DPrototype has not been imported yet: run the campus re-import tool.")
	else:
		player.global_position = spawn.global_position
	camera.target = player
	camera.set_frame(get_meta(&"campus_frame_rect", Rect2()))
	camera.make_current()
	camera.global_position = player.global_position.round()
	geometry_opacity = geometry_opacity


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.physical_keycode:
		KEY_O:
			overlay.overlay_visible = not overlay.overlay_visible
		KEY_BRACKETLEFT:
			overlay.opacity -= 0.1
		KEY_BRACKETRIGHT:
			overlay.opacity += 0.1
		KEY_G:
			geometry_opacity = 0.35 if geometry_opacity > 0.5 else 1.0
		KEY_L:
			labels_visible = not labels_visible
			_set_visible_named(&"Label", labels_visible)
		KEY_H:
			hitboxes_visible = not hitboxes_visible
			for i in 3:
				_set_visible_named(StringName("Hitbox%d" % i), hitboxes_visible)


func _set_visible_named(node_name: StringName, value: bool) -> void:
	for layer in [$Buildings, $Gate]:
		for item in layer.get_children():
			var node := item.get_node_or_null(NodePath("Adjust/Generated/%s" % node_name)) as CanvasItem
			if node != null:
				node.visible = value
