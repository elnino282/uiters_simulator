class_name CampusDebugKeys
extends RefCounted
## Shared runtime glue for the campus inspection scenes (CampusPixelArt / main scene, GatePixelArtDemo,
## Campus2DPrototype): inspection-camera setup and the debug keys they have in common.
## Static helpers only: no node, no state, no autoload. Debug keys stay physical keycodes until the
## InputMap migration listed in docs/PROJECT_STATUS.md; scene-specific keys stay in each scene script.


## Disables the player's own camera, moves the player to the built spawn marker and makes the
## inspection camera follow it inside [param frame]. Warns when the scene has not been built yet.
static func setup_inspection_camera(player: Node2D, camera: PrototypeCamera, spawn: Marker2D, frame: Rect2, unbuilt_warning: String) -> void:
	var inner := player.get_node_or_null(^"Camera2D") as Camera2D
	if inner != null:
		inner.enabled = false
	if spawn == null:
		push_warning(unbuilt_warning)
	else:
		player.global_position = spawn.global_position
	camera.target = player
	camera.set_frame(frame)
	camera.make_current()
	camera.global_position = player.global_position.round()


## Whether the inspection zoom and the debug keys may act now: only while the player explores (not under a dialogue,
## a menu or a minigame, whose keys and mouse wheel reach the level as well) and never in a release export.
static func inspection_allowed(exploring: bool, debug_build: bool = OS.is_debug_build()) -> bool:
	return exploring and debug_build


## Physical keycode of a fresh key press; KEY_NONE for releases, echoes and non-key events.
static func pressed_key(event: InputEvent) -> Key:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return KEY_NONE
	return key_event.physical_keycode


## O toggles the reference overlay; [ and ] lower / raise its opacity. Returns true when handled.
static func handle_overlay_key(key: Key, overlay: ReferenceOverlay) -> bool:
	match key:
		KEY_O:
			overlay.overlay_visible = not overlay.overlay_visible
		KEY_BRACKETLEFT:
			overlay.opacity -= 0.1
		KEY_BRACKETRIGHT:
			overlay.opacity += 0.1
		_:
			return false
	return true


## Flips the visibility of an optional canvas item (no-op when it does not exist).
static func toggle_visible(item: CanvasItem) -> void:
	if item != null:
		item.visible = not item.visible


## Phase 03 scenes (L): toggles the generated label of every Phase02/Gate placeholder.
static func toggle_gate_labels(gates: Node) -> void:
	for gate in gates.get_children():
		toggle_visible(gate.get_node_or_null(^"Adjust/Generated/Label") as CanvasItem)
