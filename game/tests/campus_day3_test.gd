extends SceneTree
## godot --headless --path game --fixed-fps 60 --script res://tests/campus_day3_test.gd
## Optional -- --preview writes rendered screenshots instead of running physics checks.
## AStarGrid2D is a test probe only; no runtime NPC/navigation system is introduced.

const MAIN_SCENE: PackedScene = preload("res://scenes/main/main_legacy.tscn")
const CAMPUS_SCENE: PackedScene = preload("res://scenes/world/campus_world.tscn")
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]
const DESTINATIONS: Array[StringName] = [
	&"uit_building_a", &"uit_building_d", &"blockout_green", &"uit_building_c",
	&"blockout_plaza", &"uit_building_b", &"uit_building_e", &"blockout_arrival"
]

var checks: int = 0
var failures: int = 0
var world: Node2D
var campus: Node2D
var player: CharacterBody2D
var camera: Camera2D
var anchors: Dictionary[StringName, Marker2D]


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	world = MAIN_SCENE.instantiate() as Node2D
	root.add_child(world)
	campus = world.get_node("CampusWorld") as Node2D
	player = world.get_node("Player") as CharacterBody2D
	camera = player.get_node("Camera2D") as Camera2D
	anchors = campus.get_location_anchors()
	await _tick()
	if "--preview" in OS.get_cmdline_user_args():
		_check(await _preview(), "Rendered preview sequence completes")
	else:
		_check_configuration()
		_check_official_map_relations()
		var grid := _collision_grid()
		_check_perimeter(grid)
		_check_paved_routes()
		await _walk_destinations(grid)
		await _check_buildings()
		await _check_boundary_movement()
		await _check_camera()
		await _check_reuse()
	_release()
	world.queue_free()
	await process_frame
	if failures == 0:
		print("DAY3 PASS: %d checks" % checks)
	else:
		push_error("DAY3 FAIL: %d/%d checks failed" % [failures, checks])
	quit(0 if failures == 0 else 1)


func _check_configuration() -> void:
	_check(Engine.get_version_info().string.begins_with("4.7.2"), "Required Godot 4.7.2 engine")
	_check(campus.get_world_rect() == Rect2(campus.global_position, Vector2(1280, 896)), "World size comes from 80x56 tile layout")
	_check(anchors.size() == 8, "Five unique buildings and three outdoor IDs")
	_check(player.global_position == anchors[&"blockout_arrival"].global_position, "Player starts at arrival marker")
	_check(not _occupied(player.global_position), "Spawn has clearance for real player shape")
	_check(player.collision_layer == 1 and player.collision_mask == 2, "Day 2 player collision contract preserved")
	_check(campus.get_node("Buildings").get_child_count() == 5, "All five building scenes resolve")
	for name in ["Ground", "Roads", "Pavements", "Grass", "GroundDetails", "Decorations"]:
		var layer := campus.get_node("Terrain/" + name) as TileMapLayer
		_check(layer != null and not layer.get_used_cells().is_empty(), "Populated TileMapLayer: " + name)
		_check(layer.tile_set.tile_size == Vector2i(16, 16), "16px tile grid: " + name)
		_check(not layer.navigation_enabled, "No accidental tile navigation: " + name)
	_check(not campus.get_node("Terrain/Ground").collision_enabled, "Ground is non-solid")
	_check(not campus.get_node("Terrain/Roads").collision_enabled, "Roads are non-solid")
	var decorations := campus.get_node("Terrain/Decorations") as TileMapLayer
	_check(decorations.collision_enabled and decorations.tile_set.get_physics_layer_collision_layer(0) == 2, "Fence uses world-solid layer 2")
	for building in campus.get_node("Buildings").get_children():
		var metadata: CampusLocation = building.location
		_check(metadata.identity_verified and not metadata.placement_verified, "Identity evidence separate from geometry: " + metadata.display_name)
		_check(not metadata.reference_url.is_empty(), "Building identity has a source: " + metadata.display_name)
		_check(building.position == building.position.snapped(Vector2(16, 16)), "Building placed on tile grid")
		var body := building.get_node("Walls") as StaticBody2D
		_check(body.collision_layer == 2 and body.collision_mask == 0, "Building wall collision contract")
		_check(body.get_child_count() == 3, "Mass and two solid entry wings")
		for collision in body.get_children():
			_check(collision.shape is RectangleShape2D and not collision.disabled, "Active wall shape")
		_check(not _occupied(anchors[metadata.location_id].global_position), "Entrance marker has player clearance")
	for anchor in campus.get_node("Locations").get_children():
		_check(not anchor.location.identity_verified and not anchor.location.placement_verified, "Game-only outdoor marker is provisional")


func _collision_grid(paved_only: bool = false) -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, 80, 56)
	grid.cell_size = Vector2(16, 16)
	grid.offset = Vector2(8, 8)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	var roads := campus.get_node("Terrain/Roads") as TileMapLayer
	var pavements := campus.get_node("Terrain/Pavements") as TileMapLayer
	# Query actual physics bodies with the player's full footprint, not a point ray.
	for y in 56:
		for x in 80:
			var cell := Vector2i(x, y)
			var unpaved: bool = paved_only and roads.get_cell_source_id(cell) == -1 and pavements.get_cell_source_id(cell) == -1
			grid.set_point_solid(cell, unpaved or _occupied(campus.to_global(Vector2(x * 16 + 8, y * 16 + 8))))
	return grid


func _check_official_map_relations() -> void:
	# Independent relative-order oracle: 2026 official diagram with gate A at bottom.
	# These are screen directions, never geographic bearings or measured distances.
	var buildings := campus.get_node("Buildings")
	var a: Node2D = buildings.get_node("BuildingA")
	var b: Node2D = buildings.get_node("BuildingB")
	var c: Node2D = buildings.get_node("BuildingC")
	var d: Node2D = buildings.get_node("BuildingD")
	var e: Node2D = buildings.get_node("BuildingE")
	_check(a.position.x < e.position.x and a.position.y > b.position.y, "Map: A left of E and below B")
	_check(b.position.x < c.position.x and b.position.y < a.position.y, "Map: B left of C and above A")
	_check(c.position.y < e.position.y and d.position.y < c.position.y, "Map: D above C above E")
	var passage: Vector2 = campus.get_node("UITEntrance/Passage").global_position
	_check(passage.x > a.global_position.x + a.footprint_cells.x * 16 and passage.x < e.global_position.x, "Main approach lies between A and E")
	_check(passage.y > a.global_position.y + a.footprint_cells.y * 16 and passage.y > e.global_position.y + e.footprint_cells.y * 16, "Main gate is below A and E")
	_check(campus.layout.buildings.size() == buildings.get_child_count(), "Every data-defined building is composed once")
	for building in buildings.get_children():
		var bounds := Rect2(building.position, Vector2(building.footprint_cells * 16))
		_check(Rect2(Vector2.ZERO, campus.get_world_rect().size).encloses(bounds), "Building inside camera/world extent")
		for other in buildings.get_children():
			if other == building:
				continue
			_check(not bounds.intersects(Rect2(other.position, Vector2(other.footprint_cells * 16))), "No overlapping building colliders")


func _check_paved_routes() -> void:
	var grid := _collision_grid(true)
	var start := Vector2i(campus.to_local(anchors[&"blockout_arrival"].global_position) / 16)
	for location_id in DESTINATIONS:
		if location_id == &"blockout_green":
			continue # This is deliberately a walkable grass destination.
		var destination := Vector2i(campus.to_local(anchors[location_id].global_position) / 16)
		_check(not grid.is_point_solid(destination), "Entry/outdoor approach has paving: " + String(location_id))
		_check(not grid.get_id_path(start, destination).is_empty(), "Continuous paved route from spawn to " + String(location_id))


func _check_perimeter(grid: AStarGrid2D) -> void:
	for x in 80:
		_check(grid.is_point_solid(Vector2i(x, 0)) and grid.is_point_solid(Vector2i(x, 55)), "Continuous top/bottom fence at column %d" % x)
	for y in 56:
		_check(grid.is_point_solid(Vector2i(0, y)) and grid.is_point_solid(Vector2i(79, y)), "Continuous left/right fence at row %d" % y)


func _walk_destinations(grid: AStarGrid2D) -> void:
	for location_id in DESTINATIONS:
		var destination: Vector2 = anchors[location_id].global_position
		var path := grid.get_point_path(Vector2i(campus.to_local(player.global_position) / 16), Vector2i(campus.to_local(destination) / 16))
		_check(not path.is_empty(), "Connected full-body route from previous zone to " + String(location_id))
		if path.is_empty():
			continue
		var reached: bool = true
		for point in path:
			if not await _walk_to(campus.to_global(point)):
				reached = false
				break
		if reached:
			reached = await _walk_to(destination)
		_check(reached and player.position.distance_to(destination) <= 2.1, "Existing controller physically walks to " + String(location_id))
		_check(not _occupied(player.position), "Destination does not overlap solids")


func _check_buildings() -> void:
	for building in campus.get_node("Buildings").get_children():
		var origin: Vector2 = building.global_position
		var size: Vector2 = Vector2(building.footprint_cells * 16)
		player.position = origin + Vector2(-24, 48)
		await _hold([&"move_right"], 24)
		_check(absf(player.position.x - (origin.x - 6.58)) < 0.2, "Left wall blocks: " + building.name)
		player.position = origin + Vector2(size.x + 24, 48)
		await _hold([&"move_left"], 24)
		_check(absf(player.position.x - (origin.x + size.x + 6.58)) < 0.2, "Right wall blocks: " + building.name)
		player.position = origin + Vector2(size.x / 2, -24)
		await _hold([&"move_down"], 24)
		_check(absf(player.position.y - (origin.y - 7.08)) < 0.2, "Rear wall blocks: " + building.name)
		player.position = origin + Vector2(24, size.y + 24)
		await _hold([&"move_up"], 24)
		_check(absf(player.position.y - (origin.y + size.y + 7.08)) < 0.2, "Front wing blocks: " + building.name)
		var entry: Vector2 = building.get_node("Entrance").global_position
		player.position = entry + Vector2(0, 48)
		await _hold([&"move_up"], 40)
		_check(player.position.y < origin.y + size.y - 16, "Recessed entry is accessible: " + building.name)
		_check(absf(player.position.y - (origin.y + size.y - 32 + 7.08)) < 0.2, "Closed inner facade blocks beyond entry: " + building.name)


func _check_boundary_movement() -> void:
	var starts: Array[Vector2] = [Vector2(40, 448), Vector2(1240, 448), Vector2(640, 40), Vector2(640, 856), Vector2(40, 40), Vector2(1240, 40), Vector2(40, 856), Vector2(1240, 856)]
	var directions: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
	for index in starts.size():
		player.global_position = campus.to_global(starts[index])
		_press_direction(directions[index])
		for tick in 40:
			await _tick()
		_check(player.get_slide_collision_count() > 0, "Physics blocks perimeter direction %d" % index)
		var local_point := campus.to_local(player.global_position)
		_check(local_point.x >= 22.4 and local_point.x <= 1257.6 and local_point.y >= 23.0 and local_point.y <= 873.0, "Full body stays inside fence")
		_release()


func _check_camera() -> void:
	var bounds: Rect2 = campus.get_world_rect()
	_check(camera.limit_left == int(bounds.position.x) and camera.limit_top == int(bounds.position.y) and camera.limit_right == int(bounds.end.x) and camera.limit_bottom == int(bounds.end.y), "Camera limits match terrain extents")
	for point in [Vector2(40, 40), Vector2(1240, 40), Vector2(40, 856), Vector2(1240, 856), Vector2(648, 488)]:
		player.global_position = campus.to_global(point)
		await _tick()
		var center := camera.get_screen_center_position()
		var half_view: Vector2 = Vector2(root.get_visible_rect().size) / camera.zoom / 2.0
		_check(center.x >= bounds.position.x + half_view.x and center.x <= bounds.end.x - half_view.x and center.y >= bounds.position.y + half_view.y and center.y <= bounds.end.y - half_view.y, "Camera view remains within campus at " + str(point))
		_check(camera.global_position == player.global_position.round(), "Day 2 pixel follow still works")


func _check_reuse() -> void:
	var second := CAMPUS_SCENE.instantiate() as Node2D
	second.position = Vector2(1536, 1024)
	root.add_child(second)
	await _tick()
	var second_anchors: Dictionary[StringName, Marker2D] = second.get_location_anchors()
	_check(second.get_world_rect() == Rect2(1536, 1024, 1280, 896), "Reusable world reports translated bounds")
	_check(second_anchors[&"uit_building_a"] != anchors[&"uit_building_a"], "Location lookup is local to each world instance")
	_check(second_anchors[&"uit_building_a"].global_position == second.to_global(campus.to_local(anchors[&"uit_building_a"].global_position)), "Entrance anchors follow scene transform")
	second.configure_camera(camera)
	_check(camera.limit_left == 1536 and camera.limit_bottom == 1920, "Camera accepts translated campus")
	# Data edits rebuild only the intended instance, without scene/asset recreation.
	second.layout = second.layout.duplicate(true) as CampusLayout
	var original: Vector2 = anchors[&"uit_building_a"].global_position
	var old_entry: Vector2 = second.get_location_anchors()[&"uit_building_a"].global_position
	second.layout.buildings[0].position += Vector2(16, 0)
	await _tick()
	_check(second.get_location_anchors()[&"uit_building_a"].global_position == old_entry + Vector2(16, 0), "Editing placement data updates building/entry together")
	_check(anchors[&"uit_building_a"].global_position == original, "Instance-local layout edit preserves the original campus")
	var resized_entry: Vector2 = second.get_location_anchors()[&"uit_building_a"].global_position
	second.layout.buildings[0].footprint_cells += Vector2i(2, 1)
	await _tick()
	_check(second.get_location_anchors()[&"uit_building_a"].global_position == resized_entry + Vector2(16, 16), "Footprint data edit moves entrance with the shell")
	_check(second.get_node("Buildings/BuildingA/Walls/Mass").shape.size == Vector2(480, 112), "Footprint data edit rebuilds wall collision")
	_check(campus.get_node("Buildings/BuildingA").footprint_cells == Vector2i(28, 8), "Resizing another instance preserves the original footprint")
	var entries: Array[CampusBuildingPlacement] = second.layout.buildings.duplicate()
	var subset: Array[CampusBuildingPlacement] = entries.slice(0, 4)
	second.layout.buildings = subset
	_check(second.get_node("Buildings").get_child_count() == 4, "Removing a placement removes its instance")
	second.layout.buildings = entries
	_check(second.get_node("Buildings").get_child_count() == 5 and second.get_location_anchors().size() == 8, "Adding a placement composes its existing scene without duplicates")
	second.queue_free()
	campus.configure_camera(camera)
	await _tick()


func _occupied(point: Vector2) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = player.get_node("CollisionShape2D").shape
	query.transform = Transform2D(0, point)
	query.collision_mask = 2
	return not player.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _walk_to(point: Vector2) -> bool:
	var budget: int = ceili(player.position.distance_to(point) / 2.0) + 16
	for tick in budget:
		if player.position.distance_to(point) <= 2.1:
			_release()
			return true
		var delta := point - player.position
		_press_direction(Vector2(signf(delta.x) if absf(delta.x) > 1.0 else 0.0, signf(delta.y) if absf(delta.y) > 1.0 else 0.0))
		await _tick()
	_release()
	return player.position.distance_to(point) <= 2.1


func _hold(actions: Array[StringName], ticks: int) -> void:
	_release()
	for action in actions:
		Input.action_press(action)
	for tick in ticks:
		await _tick()
	_release()


func _press_direction(direction: Vector2) -> void:
	_release()
	if direction.x < 0:
		Input.action_press(&"move_left")
	elif direction.x > 0:
		Input.action_press(&"move_right")
	if direction.y < 0:
		Input.action_press(&"move_up")
	elif direction.y > 0:
		Input.action_press(&"move_down")


func _release() -> void:
	for action in ACTIONS:
		Input.action_release(action)


func _tick() -> void:
	await physics_frame
	await process_frame


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)


func _preview() -> bool:
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://.godot/day3_spawn.png") == OK, "Save gameplay spawn preview")
	player.position = anchors[&"blockout_plaza"].global_position
	await _tick()
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://.godot/day3_plaza.png") == OK, "Save gameplay plaza preview")
	var overview := SubViewport.new()
	overview.size = Vector2i(1280, 896)
	overview.world_2d = World2D.new()
	overview.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(overview)
	overview.add_child(CAMPUS_SCENE.instantiate())
	await process_frame
	await RenderingServer.frame_post_draw
	_check(overview.get_texture().get_image().save_png("res://.godot/day3_overview.png") == OK, "Save full campus overview")
	overview.queue_free()
	await process_frame
	return true
