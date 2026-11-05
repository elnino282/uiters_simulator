extends Node2D
## Runtime glue for CampusPixelArt, the full pixel-art campus (project main scene since Phase 03).
## Keys: WASD move · M campus map · wheel / + / − zoom · F fit / 1:1 · O 3D reference overlay (editor/desktop only)
## · [ ] overlay opacity · P Phase 02 placeholders · N missing fence-art lines · L gate labels.
## res://scenes/main/main.tscn inherits this scene. (The old schematic campus, main_legacy.tscn, was removed in the repository cleanup.)

@onready var player: CharacterBody2D = $World/Player
@onready var camera: PrototypeCamera = $Camera2D
@onready var overlay: ReferenceOverlay = $ReferenceOverlay
@onready var campus_map: CampusPixelMap = $HUD/CampusMap
@onready var spawn: Marker2D = get_node_or_null(^"SpawnPoint")


func _ready() -> void:
	var area: Rect2 = get_meta(&"demo_area", Rect2(-512, -512, 1024, 1024))
	CampusDebugKeys.setup_inspection_camera(player, camera, spawn, area,
		"CampusPixelArt has not been built yet: run res://scripts/campus/campus_pixel_cli.gd.")
	campus_map.configure(area, player)
	campus_map.hide()


func _unhandled_input(event: InputEvent) -> void:
	var key := CampusDebugKeys.pressed_key(event)
	if CampusDebugKeys.handle_overlay_key(key, overlay):
		return
	match key:
		KEY_P:
			CampusDebugKeys.toggle_visible($Phase02/ReviewLayer as CanvasItem)
		KEY_N:
			CampusDebugKeys.toggle_visible(get_node_or_null(^"DemoOverlay/MissingFenceArt") as CanvasItem)
		KEY_L:
			CampusDebugKeys.toggle_gate_labels($Phase02/Gate)
