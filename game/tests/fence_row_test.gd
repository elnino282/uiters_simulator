extends SceneTree

const ROW: PackedScene = preload("res://scenes/world/entrance/fence_row.tscn")
const DEMO: PackedScene = preload("res://scenes/tests/fence_row_demo.tscn")
var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	print("FenceRow editor_hint=", Engine.is_editor_hint())
	if Engine.is_editor_hint():
		# Let editor startup finish before exercising tool instances or quitting.
		await create_timer(2.0).timeout
		while EditorInterface.get_resource_filesystem().is_scanning():
			await process_frame
	var row := ROW.instantiate() as Node2D
	# Test an explicit fixture; authored scene defaults may be edited by designers.
	row.segment_count = 5
	row.spacing = 104
	row.scale = Vector2.ONE
	root.add_child(row)
	await _settle()
	_verify(row, 5, 104)
	# Inspector setters coalesce multiple changes and clear old physics bodies.
	row.segment_count = 3
	row.spacing = 160
	row.segment_count = 7
	await _settle()
	_verify(row, 7, 160)
	var shape_before: Shape2D = row.get_node("Segment_000/Footprint").shape
	var copy := row.duplicate() as Node2D
	copy.position = Vector2(0, 160)
	root.add_child(copy)
	await _settle()
	_verify(copy, 7, 160)
	copy.segment_count = 2
	copy.spacing = 80
	await _settle()
	_verify(copy, 2, 80)
	_verify(row, 7, 160)
	_check(row.get_node("Segment_000/Footprint").shape == shape_before, "Editing duplicate does not replace original collision")
	_check(copy.get_node("Segment_000/Footprint").shape != shape_before, "Collision resources isolated per piece/row")
	# Save/reopen must rebuild once, not bake generated children into the scene.
	var packed := PackedScene.new()
	_check(packed.pack(copy) == OK, "Pack configured row")
	var restored := packed.instantiate() as Node2D
	restored.position = Vector2(0, 320)
	root.add_child(restored)
	await _settle()
	_verify(restored, 2, 80)
	var removed_point := restored.to_global(Vector2(0, -3))
	_check(_occupied(removed_point), "Restored row owns active collision")
	restored.queue_free()
	await _settle()
	_check(not _occupied(removed_point), "Deleting row removes all piece collision")
	row.position = Vector2(100, 40)
	await _settle()
	_check(_occupied(row.to_global(Vector2(0, -3))), "Moving row moves physical pillars")
	_check(not _occupied(Vector2(0, -3)), "Old position no longer blocked")
	for x in range(0, 7 * 160 + 1, 2):
		_check(_occupied(row.to_global(Vector2(x, -3))), "Continuous base at %d" % x)
	row.segment_count = 0
	await _settle()
	_verify(row, 0, 160)
	row.segment_count = 2
	row.spacing = 16
	await _settle()
	_verify(row, 2, 16)
	row.queue_free()
	copy.queue_free()
	await _settle()
	if "--preview" in OS.get_cmdline_user_args():
		await _preview()
	print("FENCE ROW: %d checks, %d failures" % [checks, failures])
	if Engine.is_editor_hint():
		await create_timer(1.0).timeout
	quit(0 if failures == 0 else 1)


func _verify(row: Node2D, count: int, distance: int) -> void:
	_check(row.get_child_count() == count * 2 + 1, "Exactly N segments + N+1 pillars")
	_check(row.y_sort_enabled, "Individual pieces participate in Y sorting")
	var positions: Dictionary = {}
	for index in count + 1:
		var pillar := row.get_node("Pillar_%03d" % index) as StaticBody2D
		_check(not positions.has(pillar.position), "No duplicate pillar positions")
		positions[pillar.position] = true
		_check(pillar.position == Vector2(index * distance, 0), "Pillar spacing")
		_check(pillar.owner == null, "Generated pillar not saved as an extra instance")
		_check(pillar.collision_layer == 2 and pillar.get_node("Footprint").shape.size == Vector2(12, 6), "Independent pillar collider")
	for index in count:
		var segment := row.get_node("Segment_%03d" % index) as StaticBody2D
		_check(segment.position == Vector2(index * distance + distance / 2, 0), "Segment between shared pillars")
		_check(segment.get_node("Footprint").shape.size == Vector2(distance - 8, 6), "Segment collider follows spacing")
		_check(segment.get_node("Sprite2D").scale == Vector2.ONE, "Art repeats/crops without stretching pixels")


func _occupied(point: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = 2
	return not root.world_2d.direct_space_state.intersect_point(query).is_empty()


func _settle() -> void:
	for frame in 3:
		await process_frame
		await physics_frame


func _preview() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(640, 360)
	view.world_2d = World2D.new()
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(DEMO.instantiate())
	await _settle()
	await RenderingServer.frame_post_draw
	_check(view.get_texture().get_image().save_png("res://.godot/fence_row_demo.png") == OK, "Capture real renderer preview")
	view.queue_free()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
