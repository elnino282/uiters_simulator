extends "res://tests/campus_day3_test.gd"
## Additional real-physics checks for new facilities, full-body paths and map UI.


func _run() -> void:
	world = MAIN_SCENE.instantiate() as Node2D
	root.add_child(world)
	campus = world.get_node("CampusWorld") as Node2D
	player = world.get_node("Player") as CharacterBody2D
	camera = player.get_node("Camera2D") as Camera2D
	anchors = campus.get_location_anchors()
	await _tick()
	var props := campus.get_node("Props")
	var facilities: Dictionary[StringName, Marker2D] = props.get_landmark_anchors()
	_check(props.get_child_count() == 25, "25 independent prop instances from JSON")
	var paved := _collision_grid(true)
	var grid := _collision_grid()
	var start := Vector2i(campus.to_local(player.global_position) / 16)
	for id: StringName in [&"uit_rear_gate", &"uit_parking_main", &"uit_parking_e", &"uit_service", &"uit_sports_court", &"uit_sports_lawn"]:
		_check(facilities.has(id), "Stable facility ID " + String(id))
		var target := Vector2i(campus.to_local(facilities[id].global_position) / 16)
		_check(not _occupied(facilities[id].global_position), "Full player fits at " + String(id))
		_check(not paved.get_id_path(start, target).is_empty(), "Paved route to " + String(id))
		player.global_position = anchors[&"blockout_arrival"].global_position
		await _tick()
		var route: Array[Vector2i] = grid.get_id_path(start, target)
		var arrived: bool = not route.is_empty()
		for cell in route:
			if not await _walk_to(campus.to_global(grid.get_point_position(cell))):
				arrived = false
				break
		_check(arrived, "Actual controller reaches " + String(id))
	# Probe independent physics bodies, not just their configured flags.
	_check(_occupied(Vector2(784, 120) + campus.global_position), "Service walls are solid")
	_check(_occupied(Vector2(144, 152) + campus.global_position), "Tree trunk is solid")
	_check(_occupied(Vector2(920, 59) + campus.global_position), "Rear gate side is solid")
	_check(not _occupied(Vector2(984, 59) + campus.global_position), "Rear gate center remains open")
	_check(_occupied(Vector2(256, 851) + campus.global_position), "Parking rear rail is solid")
	_check(campus.get_node("Buildings").y_sort_enabled and props.y_sort_enabled, "Nested world objects participate in actor sorting")
	for building in campus.get_node("Buildings").get_children():
		_check(building.get_node("Visuals").position.y == building.footprint_cells.y * 16, "Building presentation sorts at front ground edge")
	# Check every used tile, including data-derived roads, against its real atlas.
	for layer: TileMapLayer in campus.get_node("Terrain").get_children():
		for cell in layer.get_used_cells():
			if layer.get_cell_tile_data(cell) == null:
				_check(false, "Invalid tile: " + layer.name + str(cell))
		_check(not layer.get_used_cells().is_empty(), "Valid populated layer " + layer.name)
	var overlay := world.get_node("BlockoutHUD/CampusMap") as Control
	_check(not overlay.visible, "Directory starts hidden")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_M
	key.pressed = true
	Input.parse_input_event(key)
	await _tick()
	_check(overlay.visible, "M opens directory through real input dispatch")
	if "--preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://.godot/phase01_directory.png") == OK, "Directory capture")
	key = InputEventKey.new()
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	Input.parse_input_event(key)
	await _tick()
	_check(not overlay.visible, "Escape closes directory")
	if "--preview" in OS.get_cmdline_user_args():
		player.global_position = anchors[&"blockout_arrival"].global_position
		await _tick()
		await _preview()
	_release()
	world.queue_free()
	await process_frame
	print("PHASE01: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
