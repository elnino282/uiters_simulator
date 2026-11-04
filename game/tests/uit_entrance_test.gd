extends SceneTree
## Headless physics test; add -- --preview with the real renderer for captures.

const MAIN: PackedScene = preload("res://scenes/main/main_legacy.tscn")
const CAMPUS: PackedScene = preload("res://scenes/world/campus_world.tscn")
var checks: int = 0
var failures: int = 0
var main: Node2D
var campus: Node2D
var player: CharacterBody2D


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	main = MAIN.instantiate() as Node2D
	root.add_child(main)
	campus = main.get_node("CampusWorld") as Node2D
	player = main.get_node("Player") as CharacterBody2D
	await _tick()
	var entrance := campus.get_node("UITEntrance") as Node2D
	_check(entrance.get_meta("location").location_id == &"uit_entrance", "Stable identity stored separately from geometry")
	_check(not entrance.get_meta("location").placement_verified, "Gameplay placement remains provisional")
	_check(main.y_sort_enabled and campus.y_sort_enabled and entrance.y_sort_enabled, "Player and prop ground origins share nested Y sorting")
	_check(campus.get_node("Terrain").z_index == -1, "Terrain stays behind sorted actors")
	_check(not _occupied(Vector2(648, 808)), "Existing spawn remains clear")
	for name in ["LeftGate", "RightGate", "GuardBooth", "StoneSign"]:
		var body := entrance.get_node(name) as StaticBody2D
		var sprite := body.get_node("Sprite2D") as Sprite2D
		_check(body.collision_layer == 2 and body.collision_mask == 0, "World-solid footprint: " + name)
		_check(sprite.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE and body.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Nearest inherited by sprite: " + name)
		var expected_scale := Vector2(0.5, 0.5) if name == "StoneSign" else Vector2.ONE
		_check(sprite.scale == expected_scale, "Expected texture-to-world scale: " + name)
		_check(body.get_node("Footprint").shape is RectangleShape2D, "Explicit ground collider: " + name)
	_check(entrance.get_node("LeftGate/Sprite2D").texture == entrance.get_node("RightGate/Sprite2D").texture, "Both gates share one imported texture")
	var sign_sprite := entrance.get_node("StoneSign/Sprite2D") as Sprite2D
	_check(sign_sprite.texture.get_size() == Vector2(256, 160), "Sign reuses higher-detail existing texture")
	_check(sign_sprite.texture.get_size() * sign_sprite.scale == Vector2(128, 80), "Sign keeps original world canvas")
	_check(sign_sprite.offset * sign_sprite.scale == Vector2(-64, -72), "Sign keeps original ground registration")
	for point in [Vector2(600, 800), Vector2(624, 800), Vector2(648, 800), Vector2(672, 800), Vector2(680, 800)]:
		_check(not _occupied(point), "Player-width clearance through entrance: " + str(point))
	# Use the real player controller, not merely point probes, through the gap.
	player.global_position = campus.to_global(Vector2(640, 832))
	Input.action_press(&"move_up")
	for frame in 55:
		await _tick()
	Input.action_release(&"move_up")
	_check(campus.to_local(player.global_position).y < 736, "Controller walks north through gap")
	Input.action_press(&"move_down")
	for frame in 55:
		await _tick()
	Input.action_release(&"move_down")
	_check(campus.to_local(player.global_position).y > 824, "Controller returns south through gap")
	for x in [528, 752, 832, 896]:
		player.global_position = campus.to_global(Vector2(x, 832))
		Input.action_press(&"move_up")
		for frame in 32:
			await _tick()
		Input.action_release(&"move_up")
		_check(campus.to_local(player.global_position).y > 806 and player.get_slide_collision_count() > 0, "Prop blocks real player from front at x=" + str(x))
	var translated := CAMPUS.instantiate() as Node2D
	translated.position = Vector2(1800, 1200)
	root.add_child(translated)
	await _tick()
	var passage := translated.get_node("UITEntrance/Passage") as Marker2D
	_check(passage.global_position == translated.to_global(Vector2(640, 800)), "Reusable entrance follows translated campus")
	translated.queue_free()
	if "--preview" in OS.get_cmdline_user_args():
		await _preview()
	main.queue_free()
	await process_frame
	print("UIT ENTRANCE: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _occupied(local_point: Vector2) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = player.get_node("CollisionShape2D").shape
	query.transform = Transform2D(0, campus.to_global(local_point))
	query.collision_mask = 2
	return not player.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _preview() -> void:
	var camera := player.get_node("Camera2D") as Camera2D
	for capture in [
		["arrival", Vector2(648, 808)],
		["behind_booth", Vector2(832, 754)],
		["front_sign", Vector2(896, 808)]]:
		player.global_position = campus.to_global(capture[1])
		await _tick()
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://.godot/uit_entrance_" + capture[0] + ".png") == OK, "Save actual renderer capture: " + capture[0])
	_check(camera.zoom == Vector2.ONE, "Capture uses normal game camera scale")
	# A fixed 640x360 viewport gives an exportable native-resolution artifact.
	var view := SubViewport.new()
	view.size = Vector2i(640, 360)
	view.world_2d = World2D.new()
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var copy := MAIN.instantiate() as Node2D
	view.add_child(copy)
	await _tick()
	await RenderingServer.frame_post_draw
	_check(view.get_texture().get_image().save_png("res://.godot/uit_entrance_native.png") == OK, "Save native 640x360 capture")
	view.queue_free()


func _tick() -> void:
	await physics_frame
	await process_frame


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
