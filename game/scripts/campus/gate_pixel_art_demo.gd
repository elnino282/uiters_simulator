extends Node2D
## Runtime glue for GatePixelArtDemo (Phase 03 art vertical slice; not a production scene).
## Keys: O reference overlay, [ / ] overlay opacity, P Phase 02 placeholders, M missing-art lines,
## L labels, F fit / 1:1, wheel or + / − zoom. Movement uses the standard move_* actions.

@onready var player: CharacterBody2D = $World/Player
## prototype_camera.gd / reference_overlay.gd have no class_name; kept untyped for their script members.
@onready var camera = $Camera2D
@onready var overlay = $ReferenceOverlay
@onready var spawn: Marker2D = get_node_or_null(^"SpawnPoint")


func _ready() -> void:
	var inner := player.get_node_or_null(^"Camera2D") as Camera2D
	if inner != null:
		inner.enabled = false
	if spawn == null:
		push_warning("GatePixelArtDemo has not been built yet: run res://scripts/campus/gate_demo_cli.gd.")
	else:
		player.global_position = spawn.global_position
	camera.target = player
	camera.set_frame(get_meta(&"demo_area", Rect2(-512, -512, 1024, 1024)))
	camera.make_current()
	camera.global_position = player.global_position.round()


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
		KEY_P:
			var phase02 := $Phase02 as CanvasItem
			phase02.visible = not phase02.visible
		KEY_M:
			var missing := get_node_or_null(^"DemoOverlay/MissingFenceArt") as CanvasItem
			if missing != null:
				missing.visible = not missing.visible
		KEY_L:
			for gate in $Phase02/Gate.get_children():
				var label := gate.get_node_or_null(^"Adjust/Generated/Label") as CanvasItem
				if label != null:
					label.visible = not label.visible
