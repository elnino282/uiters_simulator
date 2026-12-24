extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/building_travel_test.gd
## Travel between the buildings, through every door of the game as a player does it: walk up to the LevelExit until the
## prompt names it, press its key while a move key is held. Each door plays the curtain (PD-091), lands on its target
## spawn in its target level, on free ground, with the camera on the player, and the held move key walks the player on
## once the curtain has opened. A canopy the player left the campus under is not left faded, and arriving behind a
## building shows the player's window at once. The curtain opens step by step even after a long loading frame.

const GAME_SCENE := "res://scenes/main/game.tscn"
const WALLS := 2
const FOOT_BOX := Vector2(12, 8)
const FOOT_OFFSET := Vector2(0, 3)
const HELD := &"move_left"
## Doors in the game: 8 on the campus, 4 + 2 in Tòa A, 9 + 8 in Tòa B, 8 + 6 + 3 in Tòa C, 2 in the classroom.
const DOORS := 50
## A curtain takes about 25 ticks; more than this is stuck.
const CURTAIN_LIMIT := 90
## A spawn of each level, to come back to between two doors.
const HOME: Dictionary[StringName, StringName] = {&"level_campus": &"toa_a_door", &"level_toa_a": &"entrance",
		&"level_toa_a_f2": &"stair_3", &"level_toa_b_g": &"entrance", &"level_toa_b_f1": &"elevator_1",
		&"level_toa_c_f1": &"entrance", &"level_toa_c_f2": &"stair_a", &"level_toa_c_f3": &"stair_a",
		&"level_toa_c_classroom": &"front_door"}

var game: GameShell
var host: LevelHost


func run_tests() -> void:
	await _test_curtain_after_a_long_frame()
	game = (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	root.add_child(game)
	current_scene = game
	await ticks(3)
	host = game.level_host
	await _test_toa_a_entrance_visibility()
	await _test_doors()
	await _test_canopies()
	await _test_arrival_behind_a_building()
	game.queue_free()
	await ticks(1)


func _test_toa_a_entrance_visibility() -> void:
	var door := _door("ToaADoor")
	var player := host.facade().player
	var prompt := game.gameplay.prompt
	var building := host.current.get_node("World/ToaA")
	for offset: float in [-20.0, 0.0, 20.0]:
		await _put(&"level_campus", &"toa_a_door")
		player.global_position.x += offset
		Input.action_press(&"move_up")
		await ticks(25)
		Input.action_release(&"move_up")
		await ticks(6)
		check(player.is_on_wall() and host.facade().detector.focus == door,
				"The front door is usable when pressed against the facade at %s" % player.global_position)
		var body := Rect2(player.global_position + Paperdoll.CELL_OFFSET, Vector2(Paperdoll.CELL_SIZE))
		for column: Sprite2D in building.get_children():
			if (column.global_transform * column.get_rect()).intersects(body):
				check(roundf(column.global_position.y) < roundf(player.global_position.y),
						"%s sorts behind the player after pixel snapping" % column.name)
		_check_clear_prompt(prompt, player)
		Input.action_press(&"campus_jump")
		await ticks(12)
		Input.action_release(&"campus_jump")
		check(player.paperdoll().position.y < 0.0, "Jump reaches the top of the doorway pose")
		_check_clear_prompt(prompt, player)
		await ticks(14)


func _check_clear_prompt(prompt: InteractionPrompt, player: Player) -> void:
	var body := Rect2(Paperdoll.CELL_OFFSET, Vector2(Paperdoll.CELL_SIZE))
	var on_canvas := player.paperdoll().get_global_transform_with_canvas() * body
	check(prompt.is_visible_in_tree() and not (prompt.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, prompt.size)).intersects(on_canvas),
			"The door's prompt remains visible and clears the character")


## The frame that swaps the level can take hundreds of milliseconds, and the engine then catches up on physics ticks:
## no frame may skip a step of the opening curtain.
func _test_curtain_after_a_long_frame() -> void:
	var curtain := (load("res://scenes/ui/scene_transition.tscn") as PackedScene).instantiate() as SceneTransition
	root.add_child(curtain)
	await ticks(1)
	var midpoints := record(curtain.midpoint_reached)
	curtain.play(func() -> void: pass)
	for i in CURTAIN_LIMIT:
		if not midpoints.is_empty():
			break
		await process_frame
	check_eq(midpoints.size(), 1, "The curtain closes and swaps the level once")
	var before := curtain.coverage_step()
	check_eq(before, SceneTransition.STEPS, "It is fully closed while the level swaps")
	var skipped := 0
	for i in CURTAIN_LIMIT:
		curtain.advance(0.5)
		if before - curtain.coverage_step() > 1:
			skipped += 1
		before = curtain.coverage_step()
		if not curtain.is_playing():
			break
	check_eq(skipped, 0, "Half-second frames open it one step at a time")
	check(not curtain.is_playing(), "and it ends")
	curtain.queue_free()
	await ticks(1)


func _test_doors() -> void:
	var count := 0
	for definition in host.levels:
		var level := definition.level_id
		check(HOME.has(level), "%s has a spawn to test from" % level)
		await _put(level, HOME[level])
		var names: Array[String] = []
		for door in host.facade().exits:
			names.append(String(door.name))
		for door_name in names:
			count += 1
			await _put(level, HOME[level])
			await _go_through(level, door_name)
	check_eq(count, DOORS, "Every door of the game was tried")


## Puts the player on `spawn` of `level` without a door. LevelHost.enter is for another level only: the level the
## player is in just moves them, as GameShell.travel does.
func _put(level: StringName, spawn: StringName) -> void:
	if host.facade().level_id == level:
		host.facade().place_player(spawn)
	else:
		host.enter(level, spawn)
	await ticks(2)


func _door(door_name: String) -> LevelExit:
	for door in host.facade().exits:
		if door.name == door_name:
			return door
	return null


func _go_through(level: StringName, door_name: String) -> void:
	var label := "%s/%s" % [level, door_name]
	var from := host.facade()
	var door := _door(door_name)
	if not await _walk_up(from, door):
		check(false, "%s: a player can stand where the prompt names it" % label)
		return
	var target := door.target_level
	var spawn := door.target_spawn
	var action := door.interact_action
	var loads := record(host.level_loaded)
	Input.action_press(HELD)
	await tap_action(action)
	var curtain := game.scene_transition.is_playing()
	check(curtain, "%s: the curtain covers the change of level" % label)
	for i in CURTAIN_LIMIT:
		if not loads.is_empty():
			break
		await ticks(1)
	if loads.is_empty():
		check(false, "%s: its key changes the level" % label)
		Input.action_release(HELD)
		return
	var facade := host.facade()
	var marker := facade.spawn_point(spawn)
	check(facade.level_id == target and marker != null, "%s leads to %s/%s (got %s)" % [label, target, spawn, facade.level_id])
	if marker != null:
		check(facade.player.global_position.distance_to(marker.global_position) <= 3.0,
				"%s: the player arrives on the spawn (%s, spawn %s)" % [label, facade.player.global_position, marker.global_position])
		check(_is_free(facade.player, marker.global_position), "%s: the spawn is on free ground" % label)
	# A room that fits the screen has a fixed camera (the classroom).
	var on_player := not facade.camera.has_method(&"snap_to_target") \
			or facade.camera.get_screen_center_position().distance_to(_camera_goal(facade)) <= 3.0
	check(facade.camera.is_current() and on_player,
			"%s: the camera is on the player" % label)
	for i in CURTAIN_LIMIT:
		if not game.scene_transition.is_playing():
			break
		await ticks(1)
	check(not game.scene_transition.is_playing(), "%s: the curtain opens" % label)
	check(game.gameplay.modes.is_exploring() and facade.player.controls_enabled, "%s: the player has the controls" % label)
	var at := facade.player.global_position
	var open := not facade.player.test_move(facade.player.global_transform, Vector2(-12, 0))
	await ticks(6)
	if open:
		check(facade.player.global_position.x < at.x - 4.0, "%s: the held move key walks the player on" % label)
	Input.action_release(HELD)
	await ticks(1)


## The point the camera's limits let it show for the player.
func _camera_goal(facade: LevelFacade) -> Vector2:
	var camera := facade.camera
	var half := camera.get_viewport_rect().size / 2.0 / camera.zoom
	var goal := facade.player.global_position
	if camera.limit_right - camera.limit_left >= half.x * 2.0:
		goal.x = clampf(goal.x, camera.limit_left + half.x, camera.limit_right - half.x)
	if camera.limit_bottom - camera.limit_top >= half.y * 2.0:
		goal.y = clampf(goal.y, camera.limit_top + half.y, camera.limit_bottom - half.y)
	return goal


func _walk_up(facade: LevelFacade, door: LevelExit) -> bool:
	for radius: float in [0.0, 8.0, 14.0, 20.0, 26.0]:
		for i in 8:
			var at := door.global_position + Vector2.DOWN.rotated(TAU * i / 8.0) * radius
			if not _is_free(facade.player, at):
				continue
			facade.player.global_position = at
			facade.player.reset_physics_interpolation()
			# A player who walks to a door looks at it, which the focus counts.
			facade.player.face_toward(door.global_position)
			await ticks(3)
			if facade.detector.focus == door:
				return true
	return false


func _is_free(player: Player, at: Vector2) -> bool:
	var box := RectangleShape2D.new()
	box.size = FOOT_BOX
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.transform = Transform2D(0.0, at + FOOT_OFFSET)
	query.collision_mask = WALLS
	return player.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _test_canopies() -> void:
	await _put(&"level_campus", &"toa_a_door")
	var campus := host.current
	var controller := campus.get_node("BuildingOcclusion") as BuildingOcclusionController
	check(not controller.canopies.is_empty(), "The campus has canopies")
	for canopy in controller.canopies:
		var shape := canopy.find_children("*", "CollisionShape2D", true, false) + canopy.find_children("*", "CollisionPolygon2D", true, false)
		var inside := Vector2.ZERO
		if shape[0] is CollisionPolygon2D:
			var polygon := (shape[0] as CollisionPolygon2D).polygon
			var triangle := Geometry2D.triangulate_polygon(polygon)
			inside = (shape[0] as Node2D).to_global((polygon[triangle[0]] + polygon[triangle[1]] + polygon[triangle[2]]) / 3.0)
		else:
			inside = (shape[0] as Node2D).global_position
		host.facade().player.global_position = inside
		await ticks(3)
		check(canopy.is_faded(), "%s fades over the player" % campus.get_path_to(canopy))
		host.enter(&"level_toa_a", &"entrance")
		await ticks(3)
		host.enter(&"level_campus", &"toa_a_door")
		await ticks(3)
		check(not canopy.is_faded(), "%s is whole again after a visit indoors" % campus.get_path_to(canopy))
	await ticks(1)
	check(not controller.is_occluded(), "Nothing covers the player in front of Tòa A's door")


func _test_arrival_behind_a_building() -> void:
	var controller := host.current.get_node("BuildingOcclusion") as BuildingOcclusionController
	for spawn: StringName in [&"toa_c_back_door", &"toa_b_courtyard_door"]:
		await _put(&"level_campus", &"toa_a_door")
		await ticks(30)
		await _put(&"level_toa_a", &"entrance")
		host.enter(&"level_campus", spawn)
		await ticks(1)
		var covered := false
		var shown := 1.0
		for i in controller.building_count():
			if controller.building_occluded(i):
				covered = true
				shown = minf(shown, controller.building_fade(i))
		check(covered, "%s is behind a building" % spawn)
		check(is_equal_approx(shown, 1.0), "%s: the window over the player is open at once (%.2f)" % [spawn, shown])
