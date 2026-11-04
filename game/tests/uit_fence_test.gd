extends SceneTree
## Real-campus physics/configuration checks, optional Compatibility captures.

const MAIN: PackedScene = preload("res://scenes/main/main_legacy.tscn")
const MODULE: PackedScene = preload("res://scenes/world/entrance/modular_fence.tscn")
var failures: int = 0
var checks: int = 0


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var main := MAIN.instantiate() as Node2D
	root.add_child(main)
	await _tick()
	var campus := main.get_node("CampusWorld") as Node2D
	var entrance := campus.get_node("UITEntrance") as Node2D
	var fence := entrance.get_node("TestFence") as StaticBody2D
	var player := main.get_node("Player") as CharacterBody2D
	_check(main.y_sort_enabled and campus.y_sort_enabled and entrance.y_sort_enabled, "Nested ground-anchor sorting includes player and fence")
	_check(not fence.y_sort_enabled and fence.z_index == 0, "Fence module sorts as one object at ground anchor")
	_check(fence.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Nearest filtering")
	_check(fence.collision_layer == 2 and fence.collision_mask == 0, "World-solid layer")
	_check(fence.scale == Vector2.ONE, "Native runtime pixels; no fractional node scaling")
	_check(fence.get_node("Fence").texture.get_size() == Vector2(96, 32), "Fence scale")
	_check(fence.get_node("LeftPillar").texture.get_size() == Vector2(16, 40), "Pillar scale relative to 16x24 player")
	_check(fence.get_node("LeftPillar").texture == fence.get_node("RightPillar").texture, "Pillars share texture")
	_check(fence.get_node("Footprint").shape.size == Vector2(116, 6), "Ground-only collision")
	# Scan the entire module including joins with the real player's shape.
	for x in range(-56, 57, 4):
		_check(_occupied(player, fence.global_position + Vector2(x, -3)), "Solid span/join at %d" % x)
	for side in [-1, 1]:
		player.global_position = fence.global_position + Vector2(0, side * 40)
		Input.action_press(&"move_up" if side == 1 else &"move_down")
		for frame in 40:
			await _tick()
		Input.action_release(&"move_up" if side == 1 else &"move_down")
		var local_y := player.global_position.y - fence.global_position.y
		_check(local_y >= 7 if side == 1 else local_y <= -13, "Player blocked from side %d" % side)
		_check(player.get_slide_collision_count() > 0, "Real controller contacts fence")
	# Walking around either end remains possible in the existing campus.
	for x in [-76, 68]:
		player.global_position = fence.global_position + Vector2(x, 32)
		Input.action_press(&"move_up")
		for frame in 32:
			await _tick()
		Input.action_release(&"move_up")
		_check(player.global_position.y < fence.global_position.y - 16, "Walk around end %d" % x)
	_check(not _occupied(player, campus.to_global(Vector2(648, 808))), "Existing spawn clear")
	_check(not _occupied(player, entrance.global_position), "Entrance passage clear")
	# New geometry must not overlap any pre-existing world-solid content.
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = fence.get_node("Footprint").shape
	query.transform = fence.get_node("Footprint").global_transform
	query.collision_mask = 2
	query.exclude = [fence.get_rid()]
	_check(player.get_world_2d().direct_space_state.intersect_shape(query).is_empty(), "No overlap with existing map solids")
	var repeat := MODULE.instantiate() as StaticBody2D
	entrance.add_child(repeat)
	repeat.position = fence.position + Vector2(104, -128)
	_check(repeat.get_node("LeftPillar").texture == fence.get_node("LeftPillar").texture, "Reusable instance shares imported art")
	repeat.position = fence.position + Vector2(104, 0)
	var first_right := fence.to_global(fence.get_node("RightPillar").offset)
	var next_left := repeat.to_global(repeat.get_node("LeftPillar").offset)
	_check(first_right == next_left, "104px module repeat shares exact pillar pixels at join")
	_check(repeat.global_position.x - fence.global_position.x < 116, "Repeated ground colliders overlap without a passage gap")
	repeat.queue_free()
	if "--preview" in OS.get_cmdline_user_args():
		await _preview()
	main.queue_free()
	await process_frame
	print("UIT FENCE: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _preview() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(640, 360)
	view.world_2d = World2D.new()
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var copy := MAIN.instantiate() as Node2D
	view.add_child(copy)
	await _tick()
	var body := copy.get_node("Player") as CharacterBody2D
	var anchor := copy.get_node("CampusWorld/UITEntrance/TestFence") as StaticBody2D
	for capture in [["front", Vector2(0, 12)], ["behind", Vector2(0, -14)]]:
		body.global_position = anchor.global_position + capture[1]
		await _tick()
		await RenderingServer.frame_post_draw
		_check(view.get_texture().get_image().save_png("res://.godot/uit_fence_" + capture[0] + ".png") == OK, "Save native renderer capture: " + capture[0])
	view.queue_free()


func _occupied(player: CharacterBody2D, point: Vector2) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = player.get_node("CollisionShape2D").shape
	query.transform = Transform2D(0, point)
	query.collision_mask = 2
	return not player.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _tick() -> void:
	await physics_frame
	await process_frame


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
