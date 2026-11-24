extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/campus_debug_keys_test.gd
## CampusDebugKeys helpers in isolation, plus the shared keys wired through the main scene and the
## Gate A demo (O / [ / ] overlay, N missing-fence lines, L gate labels).


func run_tests() -> void:
	_test_pressed_key()
	_test_overlay_keys()
	_test_toggles()
	_test_inspection_allowed()
	await _test_scene(load("res://scenes/main/main.tscn") as PackedScene, "main")
	await _test_scene(load("res://scenes/campus/GatePixelArtDemo.tscn") as PackedScene, "gate demo")


## The inspection zoom and the debug keys are for development and act only while the player explores.
func _test_inspection_allowed() -> void:
	check(CampusDebugKeys.inspection_allowed(true, true), "Exploring in a debug build: the keys act")
	check(not CampusDebugKeys.inspection_allowed(false, true), "Not under a dialogue, a menu or a minigame")
	check(not CampusDebugKeys.inspection_allowed(true, false), "Never in a release export")
	check_eq(CampusDebugKeys.inspection_allowed(true), OS.is_debug_build(), "The build is read from the engine")


func _key(code: Key, pressed: bool = true, echo: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	event.echo = echo
	return event


func _test_pressed_key() -> void:
	check_eq(CampusDebugKeys.pressed_key(_key(KEY_O)), KEY_O, "Fresh press returns its physical key")
	check_eq(CampusDebugKeys.pressed_key(_key(KEY_O, false)), KEY_NONE, "Release is ignored")
	check_eq(CampusDebugKeys.pressed_key(_key(KEY_O, true, true)), KEY_NONE, "Echo is ignored")
	check_eq(CampusDebugKeys.pressed_key(InputEventMouseButton.new()), KEY_NONE, "Non-key events are ignored")


func _test_overlay_keys() -> void:
	var overlay := ReferenceOverlay.new()
	overlay.image_path = "res://tests/__missing_reference__.png"
	var start := overlay.overlay_visible
	check(CampusDebugKeys.handle_overlay_key(KEY_O, overlay), "O is handled")
	check_eq(overlay.overlay_visible, not start, "O toggles the overlay")
	var opacity := overlay.opacity
	check(CampusDebugKeys.handle_overlay_key(KEY_BRACKETLEFT, overlay), "[ is handled")
	check(is_equal_approx(overlay.opacity, opacity - 0.1), "[ lowers opacity by 0.1")
	check(CampusDebugKeys.handle_overlay_key(KEY_BRACKETRIGHT, overlay), "] is handled")
	check(is_equal_approx(overlay.opacity, opacity), "] raises opacity by 0.1")
	check(not CampusDebugKeys.handle_overlay_key(KEY_P, overlay), "Scene-specific keys are not consumed")
	overlay.free()


func _test_toggles() -> void:
	CampusDebugKeys.toggle_visible(null)
	check(true, "toggle_visible(null) is a no-op")
	var gates := Node.new()
	var labels: Array[CanvasItem] = []
	for i in 2:
		var gate := Node2D.new()
		var adjust := Node2D.new()
		adjust.name = "Adjust"
		var generated := Node2D.new()
		generated.name = "Generated"
		var label := Label.new()
		label.name = "Label"
		generated.add_child(label)
		adjust.add_child(generated)
		gate.add_child(adjust)
		gates.add_child(gate)
		labels.append(label)
	gates.add_child(Node2D.new())  # a gate without a label must be skipped
	CampusDebugKeys.toggle_gate_labels(gates)
	check(labels.all(func(l: CanvasItem) -> bool: return not l.visible), "L hides every gate label")
	CampusDebugKeys.toggle_gate_labels(gates)
	check(labels.all(func(l: CanvasItem) -> bool: return l.visible), "L shows them again")
	gates.free()


func _test_scene(packed: PackedScene, label: String) -> void:
	var scene := packed.instantiate() as Node2D
	root.add_child(scene)
	await ticks(2)
	var overlay := scene.get_node("ReferenceOverlay") as ReferenceOverlay
	var camera := scene.get_node("Camera2D") as PrototypeCamera
	var player := scene.get_node("World/Player") as Node2D
	check(camera.is_current() and camera.target == player, label + ": inspection camera follows the player")
	var inner := player.get_node_or_null(^"Camera2D") as Camera2D
	check(inner == null or not inner.enabled, label + ": player's own camera is disabled")
	var visible_before := overlay.overlay_visible
	scene._unhandled_input(_key(KEY_O))
	check_eq(overlay.overlay_visible, not visible_before, label + ": O toggles the overlay")
	var missing := scene.get_node_or_null(^"DemoOverlay/MissingFenceArt") as CanvasItem
	if missing != null:
		var was := missing.visible
		scene._unhandled_input(_key(KEY_N))
		check_eq(missing.visible, not was, label + ": N toggles missing-fence lines")
	var first_label: CanvasItem = null
	for gate in scene.get_node("Phase02/Gate").get_children():
		first_label = gate.get_node_or_null(^"Adjust/Generated/Label") as CanvasItem
		if first_label != null:
			break
	if first_label != null:
		var shown := first_label.visible
		scene._unhandled_input(_key(KEY_L))
		check_eq(first_label.visible, not shown, label + ": L toggles gate labels")
	scene.queue_free()
	await ticks(1)
