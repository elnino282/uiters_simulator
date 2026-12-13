extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/toa_b_interior_test.gd
## PD-091: Tòa B interior (Floor G and the courtyard-facing Floor 1), the two campus doors (open; a `closed` door
## plays its line instead), the O-key stage exit, stepped shutter curtain transition, and lifts and stairs that go up on E with no question.
## Floor G is the open ground-floor car park of the owner's walk videos (docs/CAMPUS_REFERENCE.md, Tòa B interior
## floors): validates the west-to-east order along the curved core, the core's five faces, the guard's desk out on
## the floor, cars at the character scale, the open south edge with ONLY two ramps to the campus (the front one at
## x=1208 by lift lobby 1, the west one at x=496 by lift lobby 3), full walkability, Floor 1's aligned return exits
## and its classroom corridor, and online shared-level server placement.

const LEVEL_G := &"level_toa_b_g"
const LEVEL_F1 := &"level_toa_b_f1"
const FLOOR_G := "res://scenes/levels/toa_b/toa_b_g.tscn"
const FLOOR_F1 := "res://scenes/levels/toa_b/toa_b_f1.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const WALLS := 2
const PLAYER_BOX := Vector2(13, 14)
const REACH := 32.0
const DRAWN_G := Rect2(0, 0, 1536, 480)
## From the northernmost face of the core down to the end of the ramps.
const WALK_G := Rect2(16, 88, 1504, 368)
const DRAWN_F1 := Rect2(0, 0, 1536, 368)
const WALK_F1 := Rect2(16, 80, 1504, 224)
## First row south of the slab: only the two ramps cross it.
const EDGE_Y := 424.0
const STEP := 8.0


func run_tests() -> void:
	_test_data()
	await _test_floor_g_layout()
	await _test_floor_1_layout()
	await _test_shell_flow()
	await _test_server_placement()


func _test_data() -> void:
	var def_g: LevelDefinition = load("res://data/levels/level_toa_b_g.tres")
	var def_f1: LevelDefinition = load("res://data/levels/level_toa_b_f1.tres")
	check(def_g != null and def_g.level_id == LEVEL_G and def_g.display_name == "Tòa B tầng G" and not def_g.keep_loaded,
			"Floor G LevelDefinition is registered")
	check(def_f1 != null and def_f1.level_id == LEVEL_F1 and def_f1.display_name == "Tòa B tầng 1" and not def_f1.keep_loaded,
			"Floor 1 LevelDefinition is registered")

	var shared: SharedLevels = load("res://data/net/shared_levels.tres")
	check(shared.is_shared(LEVEL_G) and shared.is_shared(LEVEL_F1), "Both Tòa B floors are shared levels (PD-050)")
	check_eq(shared.bounds[LEVEL_G], WALK_G, "Floor G server box matches the walkable floor and ramps")
	check_eq(shared.bounds[LEVEL_F1], WALK_F1, "Floor 1 server box matches walkable slab")

	var floor_g := (load(FLOOR_G) as PackedScene).instantiate()
	var floor_f1 := (load(FLOOR_F1) as PackedScene).instantiate()
	check_eq(shared.entry(LEVEL_G), (floor_g.get_node("Spawns/entrance") as Marker2D).position,
			"Floor G shared entry is right-door entrance spawn")
	check_eq(shared.entry(LEVEL_F1), (floor_f1.get_node("Spawns/elevator_1") as Marker2D).position,
			"Floor 1 shared entry is elevator_1 spawn")
	for fl: Array in [[floor_g, "Floor G", DRAWN_G], [floor_f1, "Floor 1", DRAWN_F1]]:
		var ground := (fl[0] as Node).get_node("Ground") as Sprite2D
		check_eq(Rect2(ground.position, ground.texture.get_size()), fl[2], "%s ground covers %s" % [fl[1], fl[2].size])
	floor_g.free()
	floor_f1.free()


func _free_box(space: PhysicsDirectSpaceState2D, at: Vector2) -> bool:
	var box := RectangleShape2D.new()
	box.size = PLAYER_BOX
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.transform = Transform2D(0.0, at)
	query.collision_mask = WALLS
	return space.intersect_shape(query, 1).is_empty()


func _walk(space: PhysicsDirectSpaceState2D, start: Vector2, walk: Rect2) -> Dictionary[Vector2i, bool]:
	var seen: Dictionary[Vector2i, bool] = {}
	var origin := walk.position
	var first := Vector2i(((start - origin) / STEP).round())
	var todo: Array[Vector2i] = [first]
	seen[first] = true
	var cols := int(walk.size.x / STEP)
	var rows := int(walk.size.y / STEP)
	while not todo.is_empty():
		var cell: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + d
			if next.x < 0 or next.y < 0 or next.x > cols or next.y > rows or seen.has(next):
				continue
			if _free_box(space, origin + Vector2(next) * STEP):
				seen[next] = true
				todo.append(next)
	return seen


func _reaches(reached: Dictionary[Vector2i, bool], at: Vector2, within: float, walk: Rect2) -> bool:
	for cell in reached:
		if (walk.position + Vector2(cell) * STEP).distance_to(at) <= within:
			return true
	return false


func _test_floor_g_layout() -> void:
	var floor_g := (load(FLOOR_G) as PackedScene).instantiate() as Node2D
	root.add_child(floor_g)
	await ticks(3)
	var facade := floor_g.get_node("LevelFacade") as LevelFacade
	check_eq(facade.level_id, LEVEL_G, "Floor G facade matches level_toa_b_g")
	check(facade.presence != null and facade.presence.get_parent() == floor_g.get_node("World"),
			"Floor G LevelPresence lives in Y-sorted World")

	# West to east along the core, as filmed east of lift lobby 2 and as approved on 2026-12-06 west of it.
	var ordered := [
		"Stair4Up", "WcFemale2", "Elevator3Up", "Stair3Up", "WcFemale1",
		"Elevator2Up", "Stair2Up", "WcMale", "Elevator1Up", "Stair1Up",
	]
	for i in ordered.size() - 1:
		var a := floor_g.get_node(ordered[i]) as Node2D
		var b := floor_g.get_node(ordered[i + 1]) as Node2D
		check(a != null and b != null and a.global_position.x < b.global_position.x,
				"Floor G order keeps %s (x=%.0f) west of %s (x=%.0f)" % [
					ordered[i], a.global_position.x if a != null else -1.0,
					ordered[i + 1], b.global_position.x if b != null else -1.0])

	# The curved core: five flat faces that tile the north side and come nearest the camera in the middle.
	var faces: Array[Rect2] = []
	for i in range(1, 6):
		var face := floor_g.get_node("Walls/Core%d" % i) as CollisionShape2D
		var size := (face.shape as RectangleShape2D).size
		faces.append(Rect2(face.position - size / 2.0, size))
	check_eq(faces[0].position.x, WALK_G.position.x, "The core starts at the west wall")
	check_eq(faces[4].end.x, WALK_G.end.x, "The core ends at the east wall")
	check_eq(faces[0].end.y, WALK_G.position.y, "The walkable box starts at the foot of the outer faces")
	for i in 4:
		check_eq(faces[i].end.x, faces[i + 1].position.x, "Core faces %d and %d meet" % [i + 1, i + 2])
	check(faces[0].end.y < faces[1].end.y and faces[1].end.y < faces[2].end.y
			and faces[2].end.y > faces[3].end.y and faces[3].end.y > faces[4].end.y,
			"The core bulges toward the camera in the middle (convex)")
	for node_name: String in ordered:
		var node := floor_g.get_node(node_name) as Node2D
		var foot := 0.0
		for face in faces:
			if node.global_position.x >= face.position.x and node.global_position.x < face.end.x:
				foot = face.end.y
		check(node.global_position.y > foot and node.global_position.y <= foot + 16.0,
				"%s stands at the foot of its core face" % node_name)

	# A fire cabinet between each lift lobby (1, 2, 3) and the stair east of it.
	for i in [1, 2, 3]:
		var lift := floor_g.get_node("Elevator%dUp" % i) as Node2D
		var stair := floor_g.get_node("Stair%dUp" % i) as Node2D
		var pccc_prop := floor_g.get_node("World/Props/FirePccc%d" % i) as Node2D
		var pccc_act := floor_g.get_node("Pccc%d" % i) as Interactable
		check(pccc_prop != null and pccc_act != null, "Lift lobby %d has its fire cabinet and a way to look at it" % i)
		check(pccc_prop.global_position.x > lift.global_position.x and pccc_prop.global_position.x < stair.global_position.x
				and lift.global_position.distance_to(pccc_prop.global_position) <= 96.0,
				"Fire cabinet %d stands between lift lobby %d and stair %d" % [i, i, i])
		check(pccc_act.global_position.distance_to(pccc_prop.global_position) <= 8.0, "Pccc%d is at its cabinet" % i)

	# The guard sits at a desk out on the floor, south of the walkway, across from WC Nam.
	var guard := floor_g.get_node("World/NPCs/GuardCctv") as NPC
	var cctv_prop := floor_g.get_node("World/Props/CctvDesk") as Node2D
	var cctv_spot := floor_g.get_node("CctvMonitor") as Interactable
	var wc_male := floor_g.get_node("WcMale") as Node2D
	check(guard != null and guard.definition != null and guard.definition.npc_id == &"npc_toa_b_guard",
			"Floor G has security guard NPC at CCTV post")
	check(cctv_prop != null and guard.global_position.distance_to(cctv_prop.global_position) <= 64.0,
			"Guard stands by the CCTV monitor desk")
	check(cctv_spot.global_position.distance_to(cctv_prop.global_position) <= 8.0, "CctvMonitor is at the desk")
	check(cctv_prop.global_position.y > wc_male.global_position.y + 64.0
			and absf(cctv_prop.global_position.x - wc_male.global_position.x) <= 64.0,
			"The desk stands out on the floor across from WC Nam, not against the core")

	# Parked cars at the character scale (about 17 px to the metre), nose to the drive aisle.
	var cars: Array[StaticBody2D] = []
	for prop in floor_g.get_node("World/Props").get_children():
		if str(prop.name).begins_with("Car"):
			cars.append(prop as StaticBody2D)
	check(cars.size() >= 8, "The car park holds parked cars (%d)" % cars.size())
	for car in cars:
		var car_sprite := car.get_node("Sprite") as Sprite2D
		var car_shape := (car.get_node("Footprint") as CollisionShape2D).shape as RectangleShape2D
		check(car.collision_layer == WALLS, "Parked car %s present with collision" % car.name)
		# Top-down art: the car's whole plan is solid, so the player cannot walk through its bonnet.
		var plan := car_sprite.texture.get_image().get_used_rect()
		check(car_shape.size.y >= plan.size.y * 0.9 and car_shape.size.x >= plan.size.x * 0.85,
				"Parked car %s collides over its drawn plan (%s for %s)" % [car.name, car_shape.size, plan.size])
		check(plan.size.x >= 28 and plan.size.x <= 36 and plan.size.y >= 68 and plan.size.y <= 84,
				"Parked car %s is a car beside a 29 px student (%s)" % [car.name, plan.size])
		check(car.global_position.y > cctv_prop.global_position.y, "Parked car %s stands south of the walkway" % car.name)

	# ONLY TWO exits back to campus: ExitCampusFront (the ramp at x=1208 by lift lobby 1) & ExitCampusBack (the ramp at x=496 by lift lobby 3).
	var campus_exits := facade.exits.filter(func(d: LevelExit) -> bool: return d.target_level == &"level_campus")
	check_eq(campus_exits.size(), 2, "Floor G exposes ONLY two exits back to campus")
	var exit_front := floor_g.get_node("ExitCampusFront") as LevelExit
	var exit_back := floor_g.get_node("ExitCampusBack") as LevelExit
	var elev1 := floor_g.get_node("Elevator1Up") as LevelExit
	var elev3 := floor_g.get_node("Elevator3Up") as LevelExit
	var entrance_spawn := facade.spawn_point(&"entrance")
	check_eq(facade.exits[0], exit_front, "exits[0] is the RIGHT entry doorway")
	check(exit_front.global_position.x > exit_back.global_position.x,
			"Arrival door sits on the RIGHT side of the map (%.0f > %.0f)" % [
				exit_front.global_position.x, exit_back.global_position.x])
	check(absf(entrance_spawn.global_position.x - exit_front.global_position.x) < 1.0,
			"Initial Floor G spawn stands directly at the RIGHT doorway (x=%.0f)" % entrance_spawn.global_position.x)
	check_eq(exit_front.target_spawn, &"toa_b_door", "Right front exit returns to Tòa B steps")
	check_eq(exit_back.target_spawn, &"toa_b_west_door", "Left exit returns to west T-junction sidewalk")
	check_eq(exit_front.global_position.x, elev1.global_position.x,
			"Right doorway sits opposite Elevator 1 (x=%.0f)" % elev1.global_position.x)
	check_eq(exit_back.global_position.x, elev3.global_position.x,
			"Left doorway sits opposite Elevator 3 (x=%.0f)" % elev3.global_position.x)

	# Spawns clear of walls, props, and door reach; flood fill reaches every feature.
	var space := floor_g.get_world_2d().direct_space_state
	for marker: Marker2D in facade.spawns.get_children():
		check(WALK_G.has_point(marker.global_position) and _free_box(space, marker.global_position),
				"Floor G spawn %s stands on clear walkable floor" % marker.name)
		for door in facade.exits:
			check(marker.global_position.distance_to(door.global_position) > REACH,
					"Spawn %s is out of reach of %s" % [marker.name, door.name])

	var reached := _walk(space, facade.spawn_point(&"entrance").global_position, WALK_G)
	for marker: Marker2D in facade.spawns.get_children():
		check(_reaches(reached, marker.global_position, STEP * 2.0, WALK_G), "Walk reaches spawn %s" % marker.name)
	for door in facade.exits:
		check(_reaches(reached, door.global_position, REACH, WALK_G), "Walk reaches exit %s" % door.name)
	for node_name: String in ordered + ["CctvMonitor", "Pccc1", "Pccc2", "Pccc3"]:
		var node := floor_g.get_node(node_name) as Node2D
		check(_reaches(reached, node.global_position, REACH, WALK_G), "Walk reaches %s" % node_name)
	check(_reaches(reached, guard.global_position, REACH, WALK_G), "Walk reaches GuardCctv")

	# The south edge is open to the eye but only the two ramps leave the slab.
	var crossings: Dictionary[int, bool] = {}
	for cell in reached:
		var at := WALK_G.position + Vector2(cell) * STEP
		if at.y >= EDGE_Y:
			crossings[int(signf(at.x - 768.0))] = true
			check(absf(at.x - exit_front.global_position.x) <= 28.0 or absf(at.x - exit_back.global_position.x) <= 28.0,
					"Past the edge the walk is on a ramp (%s)" % at)
	check(crossings.size() == 2, "Both ramps can be walked down")
	check(not _free_box(space, Vector2(800, EDGE_Y + 8.0)) and not _free_box(space, Vector2(100, EDGE_Y + 8.0)),
			"The planters close the edge between the ramps")

	var cam := facade.camera
	check(cam != null and Rect2(cam.limit_left, cam.limit_top, cam.limit_right - cam.limit_left, cam.limit_bottom - cam.limit_top) == DRAWN_G,
			"Floor G camera clamps to drawn floor bounds")

	floor_g.free()
	await ticks(1)


func _test_floor_1_layout() -> void:
	var floor_f1 := (load(FLOOR_F1) as PackedScene).instantiate() as Node2D
	root.add_child(floor_f1)
	await ticks(3)
	var facade := floor_f1.get_node("LevelFacade") as LevelFacade
	check_eq(facade.level_id, LEVEL_F1, "Floor 1 facade matches level_toa_b_f1")
	check_eq(facade.npcs.get_child_count(), 0, "Floor 1 has no NPCs")
	var directory := floor_f1.get_node("FloorDirectory") as Interactable
	check(directory.dialogue.lines[0].text.contains("B1.22"), "Directory describes the room row")
	var cam := facade.camera
	check_eq(Vector2(cam.limit_right, cam.limit_bottom), DRAWN_F1.size, "Camera covers floor 1 art")
	var rooms := floor_f1.get_node("Rooms")
	check_eq(rooms.get_child_count(), 11, "Eleven classroom signs")
	check_eq(facade.exits.size(), 8, "Floor 1 provides aligned return exits for all 3 elevators + 4 stairs plus direct stage exit")
	var space := floor_f1.get_world_2d().direct_space_state
	var reached := _walk(space, facade.spawn_point(&"elevator_3").global_position, WALK_F1)
	check(_reaches(reached, directory.position, REACH, WALK_F1), "Walk reaches directory")
	var last_x := 0.0
	for n in range(22, 0, -2):
		var sign_node := rooms.get_node("B1_%02d" % n) as Label
		var foot := sign_node.position + Vector2(18, 63)
		check(sign_node.text == "B1.%02d" % n and foot.x > last_x, "Rooms descend left to right: %d" % n)
		check(not _free_box(space, foot) and _reaches(reached, foot, REACH, WALK_F1),
				"Walk reaches the closed classroom threshold %d" % n)
		last_x = foot.x
	for body: StaticBody2D in floor_f1.get_node("World/Props").get_children():
		var shape := body.get_node("Footprint") as CollisionShape2D
		check(not _free_box(space, shape.global_position), "%s footprint is solid" % body.name)
	for x in [432, 1184]:
		check(not _free_box(space, Vector2(x, 232)), "Side steps are closed at %d" % x)
	for cell in reached:
		var at := WALK_F1.position + Vector2(cell) * STEP
		if at.y >= 240:
			check(absf(at.x - 808) < 32, "Only middle steps lead to plaza")
	for marker: Marker2D in facade.spawns.get_children():
		for exit in facade.exits:
			check(marker.position.distance_to(exit.position) > REACH, "%s spawns out of reach of %s" % [marker.name, exit.name])
		check_eq(marker.get_meta(&"facing"), Vector2.UP, "Faces the classrooms")
		check(WALK_F1.has_point(marker.global_position) and _free_box(space, marker.global_position),
				"Floor 1 spawn %s is clear" % marker.name)
		check(_reaches(reached, marker.global_position, STEP * 2.0, WALK_F1), "Floor 1 walk reaches spawn %s" % marker.name)
	var stage_exit := floor_f1.get_node("ExitStageCourt") as LevelExit
	check(stage_exit != null and stage_exit.target_level == &"level_campus"
			and stage_exit.target_spawn == &"toa_b_courtyard_door"
			and stage_exit.display_key() == "O" and stage_exit.transition,
			"Floor 1 has [O] ExitStageCourt straight to Campus mini stage spawn")
	for door in facade.exits:
		if door == stage_exit:
			check(door.target_level == &"level_campus", "ExitStageCourt exits to campus")
		else:
			check(door.target_level == LEVEL_G, "%s returns to Floor G" % door.name)
		check(_reaches(reached, door.global_position, REACH, WALK_F1), "Floor 1 walk reaches %s" % door.name)
	# Walk both ways with the real CharacterBody2D, including all four facet seams.
	facade.player.position = Vector2(1376, 168)
	for action in [&"move_left", &"move_right"]:
		Input.action_press(action)
		await ticks(632)
		Input.action_release(action)
		await ticks(1)
		var x := facade.player.position.x
		check(x < 150 if action == &"move_left" else x > 1370, "Crosses corridor with %s (x=%s)" % [action, x])
	floor_f1.free()
	await ticks(1)


func _test_shell_flow() -> void:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	root.add_child(game)
	current_scene = game
	await ticks(3)
	var host := game.level_host
	var campus := host.facade()
	var campus_node := host.current
	# 1) The front door is open (owner, 2026-12-09): the prompt is [E] and E goes in behind the curtain. A door that
	#    is `closed` plays its line instead and the player stays on the campus.
	campus.player.global_position = Vector2(-849, -1434)
	await ticks(3)
	var front_door := campus_node.get_node("World/ToaBFrontDoor") as LevelExit
	var box := game.gameplay.dialogue_box
	check(campus.detector.focus == front_door, "Front steps focus ToaBFrontDoor")
	check(not front_door.closed and front_door.interact_action == &"interact", "The front door is open and answers to E")
	check(game.gameplay.prompt.visible and game.gameplay.prompt.text == "[E] Vào Tòa B",
			"Prompt displays [E] Vào Tòa B")
	front_door.dialogue = load("res://data/dialogue/toa_b_closed.tres")
	front_door.closed = true
	await tap_action(&"interact")
	await ticks(3)
	check(box.visible and str(box.get_node("%Text").get(&"text")).contains("tạm đóng"), "E at a closed door says that Tòa B is closed")
	check(not game.scene_transition.is_playing(), "and starts no transition")
	await _close_dialogue(game)
	check_eq(host.facade().level_id, &"level_campus", "The player stays on the campus")
	front_door.closed = false
	front_door.dialogue = null

	await _enter(game, "ToaBFrontDoor")
	var floor_g := host.facade()
	check_eq(floor_g.level_id, LEVEL_G, "The front door leads into Tòa B Floor G")
	check_eq(floor_g.player.global_position, floor_g.spawn_point(&"entrance").global_position,
			"Player spawns at the front ramp of Floor G (entrance x=1208)")

	# 2) Talk to GuardCctv
	var guard := floor_g.npcs.get_node("GuardCctv") as Node2D
	floor_g.player.global_position = guard.global_position + Vector2(0, 20)
	await ticks(3)
	check(floor_g.detector.focus != null and (floor_g.detector.focus == guard or guard.is_ancestor_of(floor_g.detector.focus)),
			"Standing in front of the guard focuses the guard")
	await tap_action(&"interact")
	await ticks(2)
	check(game.gameplay.dialogue_box.visible, "Talking to GuardCctv opens DialogueBox")
	await _close_dialogue(game)

	# 3) E at lift lobby 2 goes straight up, no question -> Floor 1 corridor -> return -> west ramp -> back door
	floor_g.player.global_position = _below(floor_g, "Elevator2Up")
	await ticks(3)
	check(floor_g.detector.focus == floor_g.get_parent().get_node("Elevator2Up"),
			"Focus in front of lift lobby 2 is Elevator2Up")
	check(game.gameplay.prompt.visible and (game.gameplay.prompt.get_node("%Glyph") as Label).text == "E",
			"Inside Floor G prompt switches cleanly back to [E]")
	await tap_action(&"interact")
	await ticks(2)
	check(not box.visible, "E at a lift asks nothing")
	check(game.scene_transition.is_playing(), "Going up plays SceneTransition curtain")
	await ticks(32)
	var floor_f1 := host.facade()
	check_eq(floor_f1.level_id, LEVEL_F1, "E at lift lobby 2 loads Tòa B Floor 1")
	check_eq(floor_f1.player.global_position, floor_f1.spawn_point(&"elevator_2").global_position,
			"Player lands at aligned elevator_2 on Floor 1")

	# Return down via Elevator 3 (on the right side)
	floor_f1.player.global_position = _above(floor_f1, "Elevator3Down")
	await ticks(3)
	await tap_action(&"interact")
	await ticks(32)
	floor_g = host.facade()
	check_eq(floor_g.level_id, LEVEL_G, "Floor 1 elevator returns down to Floor G")
	check_eq(floor_g.player.global_position, floor_g.spawn_point(&"elevator_3").global_position,
			"Lands at elevator_3 on Floor G")

	# Round trip every shaft, including the lower-numbered stairs at the left of this view.
	for shaft in ["Stair1", "Stair2", "Stair3", "Stair4", "Elevator1", "Elevator2", "Elevator3"]:
		var up := floor_g.get_parent().get_node(shaft + "Up") as LevelExit
		var spawn := up.target_spawn
		var expected_x := DRAWN_F1.size.x - up.position.x
		floor_g.player.global_position = _below(floor_g, shaft + "Up")
		await ticks(3)
		await tap_action(&"interact")
		await ticks(32)
		floor_f1 = host.facade()
		check_eq(floor_f1.level_id, LEVEL_F1, "%s goes up" % shaft)
		var down := floor_f1.get_parent().get_node(shaft + "Down") as LevelExit
		check_eq(down.target_spawn, spawn, "Return matches %s" % spawn)
		check_eq(down.position.x, expected_x, "%s mirrors G" % shaft)
		check_eq(floor_f1.player.position, floor_f1.spawn_point(spawn).position, "Lands at %s" % spawn)
		check_eq(floor_f1.player.position.x, expected_x, "Spawn aligned to %s" % shaft)
		floor_f1.player.global_position = _above(floor_f1, shaft + "Down")
		await ticks(3)
		await tap_action(&"interact")
		await ticks(32)
		floor_g = host.facade()
		check_eq(floor_g.level_id, LEVEL_G, "%s goes down" % shaft)
		check_eq(floor_g.player.position, floor_g.spawn_point(spawn).position, "Returns to %s" % spawn)

	# Climb a different stair each time and verify the return against the physical stair on G.
	for number in range(1, 5):
		floor_g.player.global_position = _below(floor_g, "Stair%dUp" % (number % 4 + 1))
		await ticks(4)
		await tap_action(&"interact")
		await ticks(38)
		floor_f1 = host.facade()
		floor_f1.player.global_position = _above(floor_f1, "Stair%dDown" % number)
		await ticks(4)
		check(game.gameplay.prompt.text.contains("Thang %d" % number), "Prompt identifies stair %d" % number)
		var stair_touch := InputEventScreenTouch.new()
		stair_touch.pressed = true
		game.gameplay.prompt._gui_input(stair_touch)
		await ticks(42)
		floor_g = host.facade()
		check_eq(floor_g.level_id, LEVEL_G, "Touch returns to G")
		var landing := floor_g.get_parent().get_node("Stair%dUp" % number) as LevelExit
		check_eq(floor_g.player.position, landing.position + Vector2(0, 42), "Touch lands at stair %d on G" % number)

	# Exit down the west ramp (x=496, by lift lobby 3) -> lands on the west sidewalk by the T-junction (Cổng 2)
	floor_g.player.global_position = _above(floor_g, "ExitCampusBack")
	await ticks(3)
	await tap_action(&"interact")
	await ticks(32)
	campus = host.facade()
	check_eq(campus.level_id, &"level_campus", "Left exit returns to campus")
	var west_spawn := campus.spawn_point(&"toa_b_west_door")
	check_eq(campus.player.global_position, west_spawn.global_position,
			"Exits onto Tòa B west T-junction sidewalk")
	var c_space := campus.player.get_world_2d().direct_space_state
	check(_free_box(c_space, west_spawn.global_position), "West gate spawn stands clear of building wall")
	var west_door := host.current.get_node("World/ToaBBackDoor") as LevelExit
	check(campus.detector.focus == west_door, "West gate focuses ToaBBackDoor immediately at exit spot")
	check(not west_door.closed and game.gameplay.prompt.visible and game.gameplay.prompt.text == "[E] Vào Tòa B",
			"West gate displays [E] Vào Tòa B and is open too")

	# Gate 2 leads inside Floor G at the west ramp (exit_elevator_3)
	await _enter(game, "ToaBBackDoor")
	floor_g = host.facade()
	check_eq(floor_g.level_id, LEVEL_G, "West Gate 2 re-enters Floor G")
	check_eq(floor_g.player.global_position, floor_g.spawn_point(&"exit_elevator_3").global_position,
			"Spawns at the west ramp by lift lobby 3")

	# Exercise the O action and both kinds of prompt input through the shell.
	for method in ["mouse", "action", "touch"]:
		floor_g.player.global_position = _below(floor_g, "Elevator1Up")
		await ticks(3)
		await tap_action(&"interact")
		await ticks(34)
		floor_f1 = host.facade()
		check_eq(floor_f1.level_id, LEVEL_F1, "Returned up to Floor 1 to test mini-stage exit")
		floor_f1.player.global_position = _above(floor_f1, "ExitStageCourt")
		await ticks(3)
		check(game.gameplay.prompt.visible and game.gameplay.prompt.text == "[O] Ra sân khấu mini",
				"Floor 1 south exit displays [O] Ra sân khấu mini")
		if method == "action":
			await tap_action(&"interact_alt")
		elif method == "touch":
			var touch := InputEventScreenTouch.new()
			touch.pressed = true
			touch.position = Vector2(4, 4)
			game.gameplay.prompt._gui_input(touch)
		else:
			var stage_click := InputEventMouseButton.new()
			stage_click.button_index = MOUSE_BUTTON_LEFT
			stage_click.pressed = true
			stage_click.position = Vector2(4, 4)
			game.gameplay.prompt._gui_input(stage_click)
		await ticks(2)
		check(game.scene_transition.is_playing(), "Stage exit starts SceneTransition via %s" % method)
		await ticks(32)
		campus = host.facade()
		check_eq(campus.level_id, &"level_campus", "Floor 1 direct exit returns to campus")
		check_eq(campus.player.global_position, campus.spawn_point(&"toa_b_courtyard_door").global_position,
				"Floor 1 [O] exit lands directly at mini-stage courtyard spot")

		# Re-enter via Gate 2 -> down the front ramp (x=1208) -> campus steps
		campus.player.global_position = west_spawn.global_position
		await ticks(3)
		await _enter(game, "ToaBBackDoor")
		floor_g = host.facade()
		check_eq(floor_g.level_id, LEVEL_G, "Back on Floor G via Gate 2")

	floor_g.player.global_position = _above(floor_g, "ExitCampusFront")
	await ticks(3)
	await tap_action(&"interact")
	await ticks(32)
	campus = host.facade()
	check_eq(campus.player.global_position, campus.spawn_point(&"toa_b_door").global_position,
			"The front ramp returns to convex front steps")

	# Clicking the prompt of the front door goes in as E does.
	campus.player.global_position = Vector2(-849, -1434)
	await ticks(3)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(4, 4)
	game.gameplay.prompt._gui_input(click)
	await ticks(2)
	check(game.scene_transition.is_playing(), "Clicking the prompt of the front door starts the curtain")
	await ticks(32)
	check_eq(host.facade().level_id, LEVEL_G, "and leads into Floor G")

	game.queue_free()
	await ticks(1)


## Steps through whatever dialogue is open.
func _close_dialogue(game: GameShell) -> void:
	for step in 12:
		if not game.gameplay.dialogue_box.visible:
			break
		await ticks(12)
		await tap_action(&"interact")
		await ticks(2)
	# E interacts again only GameplayRoot.REOPEN_DELAY after a dialogue closed (GF-09).
	await create_timer(GameplayRoot.REOPEN_DELAY).timeout


## Presses E at the campus door in focus and waits for its curtain.
func _enter(game: GameShell, door_name: String) -> void:
	await tap_action(&"interact")
	await ticks(2)
	check(game.scene_transition.is_playing(), "%s plays the stepped curtain" % door_name)
	await ticks(32)
	check(not game.scene_transition.is_playing(), "and the curtain ends")


## Where the player stands to use a lift or stair on the core wall: on the walkway in front of it.
func _below(level: LevelFacade, node_name: String) -> Vector2:
	return (level.get_parent().get_node(node_name) as Node2D).global_position + Vector2(0, 20)


## Where the player stands to use a ramp's exit: on the ramp, just inside it.
func _above(level: LevelFacade, node_name: String) -> Vector2:
	return (level.get_parent().get_node(node_name) as Node2D).global_position + Vector2(0, -10)


func _test_server_placement() -> void:
	var server := NetTestSupport.start_server(self)
	var a: Dictionary = NetTestSupport.make_client(self, "A")
	var net_a := a.net as NetClient
	net_a.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_a.is_online()), "Client connects for Tòa B server placement")
	check(await NetTestSupport.login(self, a, "Bao Minh"), "Logs in")
	net_a.join("Bao Minh", RoomRules.PUBLIC_CODE)
	var a_id := net_a.api.get_unique_id()
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return net_a.room != null and server.lobby.room(RoomRules.PUBLIC_CODE).player_node(a_id) != null),
		"Player joins room")
	var on_server := server.lobby.room(RoomRules.PUBLIC_CODE).player_node(a_id)
	var back_entry := Vector2(496, 396)
	(a.player as Node2D).position = back_entry
	net_a.set_level(LEVEL_G)
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.level_id == LEVEL_G),
			"Server tracks player in Floor G")
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.net_position.distance_to(back_entry) <= 4.0),
			"Arriving via the west door places member at the west ramp on server")
	var b: Dictionary = NetTestSupport.make_client(self, "B")
	var net_b := b.net as NetClient
	net_b.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_b.is_online()), "Second client connects")
	check(await NetTestSupport.login(self, b, "Bao Ngoc"), "Second client logs in")
	net_b.join("Bao Ngoc", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_b.room != null), "B joins A's room")
	var floor_f1 := (load(FLOOR_F1) as PackedScene).instantiate() as Node2D
	root.add_child(floor_f1)
	var facade := floor_f1.get_node("LevelFacade") as LevelFacade
	facade.presence.bind(net_b, LEVEL_F1)
	(b.player as Node2D).position = facade.spawn_point(&"elevator_1").position
	net_b.set_level(LEVEL_F1)
	var other_shaft := facade.spawn_point(&"stair_4").position
	(a.player as Node2D).position = other_shaft
	net_a.set_level(LEVEL_F1)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return on_server.level_id == LEVEL_F1 and on_server.net_position.distance_to(other_shaft) <= 4.0),
		"Server accepts arrival at stair 4 away from the default lift")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		var proxy := facade.presence.proxy_of(a_id)
		return proxy != null and proxy.position.distance_to(other_shaft) <= 4.0),
		"B sees A at stair 4 in the actual Floor 1 scene")
	net_a.set_level(LEVEL_G)
	check(await NetTestSupport.wait_until(self, func() -> bool: return facade.presence.proxy_of(a_id) == null),
			"B no longer sees A after A returns to G")
	floor_f1.free()
	NetTestSupport.cleanup(server, [a, b])
	await ticks(2)
