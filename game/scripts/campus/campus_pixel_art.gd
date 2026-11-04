extends Node2D
## Runtime glue for CampusPixelArt, the full pixel-art campus (project main scene since Phase 03).
## Keys: WASD move · M campus map · wheel / + / − zoom · F fit / 1:1 · O 3D reference overlay (editor/desktop only)
## · [ ] overlay opacity · P Phase 02 placeholders · N missing fence-art lines · L gate labels.
## res://scenes/main/main.tscn inherits this scene. (The old schematic campus, main_legacy.tscn, was removed in the repository cleanup.)

@onready var player: CharacterBody2D = $World/Player
## prototype_camera.gd / reference_overlay.gd / campus_pixel_map.gd have no class_name; kept untyped.
@onready var camera = $Camera2D
@onready var overlay = $ReferenceOverlay
@onready var campus_map = $HUD/CampusMap
@onready var spawn: Marker2D = get_node_or_null(^"SpawnPoint")


func _ready() -> void:
	var inner := player.get_node_or_null(^"Camera2D") as Camera2D
	if inner != null:
		inner.enabled = false
	if spawn == null:
		push_warning("CampusPixelArt has not been built yet: run res://scripts/campus/campus_pixel_cli.gd.")
	else:
		player.global_position = spawn.global_position
	var area: Rect2 = get_meta(&"demo_area", Rect2(-512, -512, 1024, 1024))
	camera.target = player
	camera.set_frame(area)
	camera.make_current()
	camera.global_position = player.global_position.round()
	campus_map.configure(area, player)
	campus_map.hide()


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
			var review := $Phase02/ReviewLayer as CanvasItem
			review.visible = not review.visible
		KEY_N:
			var missing := get_node_or_null(^"DemoOverlay/MissingFenceArt") as CanvasItem
			if missing != null:
				missing.visible = not missing.visible
		KEY_L:
			for gate in $Phase02/Gate.get_children():
				var label := gate.get_node_or_null(^"Adjust/Generated/Label") as CanvasItem
				if label != null:
					label.visible = not label.visible
