extends Node2D
## Runtime glue for GatePixelArtDemo (Phase 03 art vertical slice; not a production scene).
## Keys: O reference overlay, [ / ] overlay opacity, P Phase 02 placeholders, N missing-art lines,
## L labels, F fit / 1:1, wheel or + / − zoom. Movement uses the standard move_* actions.

@onready var player: CharacterBody2D = $World/Player
@onready var camera: PrototypeCamera = $Camera2D
@onready var overlay: ReferenceOverlay = $ReferenceOverlay
@onready var spawn: Marker2D = get_node_or_null(^"SpawnPoint")


func _ready() -> void:
	CampusDebugKeys.setup_inspection_camera(player, camera, spawn,
		get_meta(&"demo_area", Rect2(-512, -512, 1024, 1024)),
		"GatePixelArtDemo has not been built yet: run res://scripts/campus/gate_demo_cli.gd.")


func _unhandled_input(event: InputEvent) -> void:
	var key := CampusDebugKeys.pressed_key(event)
	if CampusDebugKeys.handle_overlay_key(key, overlay):
		return
	match key:
		KEY_P:
			CampusDebugKeys.toggle_visible($Phase02 as CanvasItem)
		KEY_N:
			CampusDebugKeys.toggle_visible(get_node_or_null(^"DemoOverlay/MissingFenceArt") as CanvasItem)
		KEY_L:
			CampusDebugKeys.toggle_gate_labels($Phase02/Gate)
