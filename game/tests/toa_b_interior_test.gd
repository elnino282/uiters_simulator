extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/toa_b_interior_test.gd
## PD-091: Tòa B interior (Floor G and Floor 1, which is not open yet), the two campus doors closed for now ([E] plays a line), the O-key stage exit, stepped shutter
## curtain transition, and confirmable elevators/stairs. Validates the reversed left-to-right order along Floor G
## (docs/CAMPUS_REFERENCE.md, Tòa B interior floors), parked cars, ONLY two campus exits (the front entry at the RIGHT
## doorway x=1208 opposite Elevator 1, the back entry at the LEFT doorway x=496 opposite Elevator 3), full
## walkability, Floor 1's aligned return exits and its closed-floor notice, the confirmation prompt, and online
## shared-level server placement.

const LEVEL_G := &"level_toa_b_g"
const LEVEL_F1 := &"level_toa_b_f1"
const FLOOR_G := "res://scenes/levels/toa_b/toa_b_g.tscn"
const FLOOR_F1 := "res://scenes/levels/toa_b/toa_b_f1.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const WALLS := 2
const PLAYER_BOX := Vector2(13, 14)
const REACH := 32.0
const DRAWN := Rect2(0, 0, 1536, 320)
const WALK := Rect2(16, 80, 1504, 224)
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
	check_eq(shared.bounds[LEVEL_G], WALK, "Floor G server box matches walkable slab")
	check_eq(shared.bounds[LEVEL_F1], WALK, "Floor 1 server box matches walkable slab")

	var floor_g := (load(FLOOR_G) as PackedScene).instantiate()
	var floor_f1 := (load(FLOOR_F1) as PackedScene).instantiate()
	check_eq(shared.entry(LEVEL_G), (floor_g.get_node("Spawns/entrance") as Marker2D).position,
			"Floor G shared entry is right-door entrance spawn")
	check_eq(shared.entry(LEVEL_F1), (floor_f1.get_node("Spawns/elevator_1") as Marker2D).position,
			"Floor 1 shared entry is elevator_1 spawn")
	for fl: Array in [[floor_g, "Floor G"], [floor_f1, "Floor 1"]]:
		var ground := (fl[0] as Node).get_node("Ground") as Sprite2D
		check_eq(Rect2(ground.position, ground.texture.get_size()), DRAWN, "%s ground covers 1536x320" % fl[1])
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


func _walk(space: PhysicsDirectSpaceState2D, start: Vector2) -> Dictionary[Vector2i, bool]:
	var seen: Dictionary[Vector2i, bool] = {}
	var origin := WALK.position
	var first := Vector2i(((start - origin) / STEP).round())
	var todo: Array[Vector2i] = [first]
	seen[first] = true
	var cols := int(WALK.size.x / STEP)
	var rows := int(WALK.size.y / STEP)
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


func _reaches(reached: Dictionary[Vector2i, bool], at: Vector2, within: float) -> bool:
	for cell in reached:
		if (WALK.position + Vector2(cell) * STEP).distance_to(at) <= within:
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

	# Strict REVERSED ordered sequence from left -> right:
	# Stair 4 < WC F2 < Elevator 3 < Guard/CCTV < Stair 3 < Elevator 2 < Stair 2 < WC M < Elevator 1 < Stair 1 < WC F1
	var ordered := [
		"Stair4Up", "WcFemale2", "Elevator3Up", "CctvMonitor",
		"Stair3Up", "Elevator2Up", "Stair2Up", "WcMale",
		"Elevator1Up", "Stair1Up", "WcFemale1",
	]
	for i in ordered.size() - 1:
		var a := floor_g.get_node(ordered[i]) as Node2D
		var b := floor_g.get_node(ordered[i + 1]) as Node2D
		check(a != null and b != null and a.global_position.x < b.global_position.x,
				"Floor G reversed sequence preserves %s (x=%.0f) < %s (x=%.0f)" % [
					ordered[i], a.global_position.x if a != null else -1.0,
					ordered[i + 1], b.global_position.x if b != null else -1.0])

	# Every elevator (1, 2, 3) has a paired PCCC + emergency extinguisher nearby.
	for i in [1, 2, 3]:
		var elev := floor_g.get_node("World/Props/ElevatorProp%d" % i) as Node2D
		var pccc_prop := floor_g.get_node("World/Props/FirePccc%d" % i) as Node2D
		var pccc_act := floor_g.get_node("Pccc%d" % i) as Interactable
		check(elev != null and pccc_prop != null and pccc_act != null, "Elevator %d has PCCC + extinguisher" % i)
		if elev != null and pccc_prop != null:
			check(elev.global_position.distance_to(pccc_prop.global_position) <= 64.0,
					"PCCC %d stands beside Elevator %d" % [i, i])

	# Security guard beside CCTV desk between Elevator 3 and Stair 3.
	var guard := floor_g.get_node("World/NPCs/GuardCctv") as NPC
	var cctv_prop := floor_g.get_node("World/Props/CctvDesk") as Node2D
	check(guard != null and guard.definition != null and guard.definition.npc_id == &"npc_toa_b_guard",
			"Floor G has security guard NPC at CCTV post")
	check(cctv_prop != null and guard.global_position.distance_to(cctv_prop.global_position) <= 64.0,
			"Guard stands by the CCTV monitor desk")

	# Vertically parked cars present.
	for car_name: String in ["Car1", "Car2", "Car3"]:
		var car := floor_g.get_node("World/Props/" + car_name) as StaticBody2D
		var car_sprite := car.get_node("Sprite") as Sprite2D
		var car_shape := (car.get_node("Footprint") as CollisionShape2D).shape as RectangleShape2D
		check(car != null and car.collision_layer == WALLS, "Parked car %s present with collision" % car_name)
		check(car_sprite != null and car_sprite.texture.get_height() > car_sprite.texture.get_width() and car_shape.size.y > car_shape.size.x,
				"Parked car %s is oriented vertically" % car_name)
		# Top-down art: the car's whole plan is solid, so the player cannot walk through its bonnet.
		var plan := car_sprite.texture.get_image().get_used_rect()
		check(car_shape.size.y >= plan.size.y * 0.9 and car_shape.size.x >= plan.size.x * 0.85,
				"Parked car %s collides over its drawn plan (%s for %s)" % [car_name, car_shape.size, plan.size])

	# ONLY TWO exits back to campus: ExitCampusFront (RIGHT door at x=1208 opposite Elevator 1) & ExitCampusBack (LEFT door at x=496 opposite Elevator 3).
	var campus_exits := facade.exits.filter(func(d: LevelExit) -> bool: return d.target_level == &"level_campus")
	check_eq(campus_exits.size(), 2, "Floor G exposes ONLY two exits back to campus")
	var exit_front := floor_g.get_node("ExitCampusFront") as LevelExit
	var exit_back := floor_g.get_node("ExitCampusBack") as LevelExit
	var elev1 := floor_g.get_node("Elevator1Up") as ConfirmLevelExit
	var elev3 := floor_g.get_node("Elevator3Up") as ConfirmLevelExit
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
		check(WALK.has_point(marker.global_position) and _free_box(space, marker.global_position),
				"Floor G spawn %s stands on clear walkable floor" % marker.name)
		for door in facade.exits:
			check(marker.global_position.distance_to(door.global_position) > REACH,
					"Spawn %s is out of reach of %s" % [marker.name, door.name])

	var reached := _walk(space, facade.spawn_point(&"entrance").global_position)
	for marker: Marker2D in facade.spawns.get_children():
		check(_reaches(reached, marker.global_position, STEP * 2.0), "Walk reaches spawn %s" % marker.name)
	for door in facade.exits:
		check(_reaches(reached, door.global_position, REACH), "Walk reaches exit %s" % door.name)
	for node_name: String in ordered:
		var node := floor_g.get_node(node_name) as Node2D
		check(_reaches(reached, node.global_position, REACH), "Walk reaches %s" % node_name)
	check(_reaches(reached, guard.global_position, REACH), "Walk reaches GuardCctv")

	var cam := facade.camera
	check(cam != null and Rect2(cam.limit_left, cam.limit_top, cam.limit_right - cam.limit_left, cam.limit_bottom - cam.limit_top) == DRAWN,
			"Floor G camera clamps to drawn floor bounds")

	floor_g.free()
	await ticks(1)


func _test_floor_1_layout() -> void:
	var floor_f1 := (load(FLOOR_F1) as PackedScene).instantiate() as Node2D
	root.add_child(floor_f1)
	await ticks(3)
	var facade := floor_f1.get_node("LevelFacade") as LevelFacade
	check_eq(facade.level_id, LEVEL_F1, "Floor 1 facade matches level_toa_b_f1")
	check_eq(facade.npcs.get_child_count(), 0, "Floor 1 has no NPCs yet (not open to visitors)")
	check(floor_f1.get_node("SurveyNotice") is Interactable, "Floor 1 shows its closed-floor notice")
	check_eq(facade.exits.size(), 8, "Floor 1 provides aligned return exits for all 3 elevators + 4 stairs plus direct stage exit")
	var space := floor_f1.get_world_2d().direct_space_state
	var reached := _walk(space, facade.spawn_point(&"elevator_3").global_position)
	for marker: Marker2D in facade.spawns.get_children():
		check(WALK.has_point(marker.global_position) and _free_box(space, marker.global_position),
				"Floor 1 spawn %s is clear" % marker.name)
		check(_reaches(reached, marker.global_position, STEP * 2.0), "Floor 1 walk reaches spawn %s" % marker.name)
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
		check(_reaches(reached, door.global_position, REACH), "Floor 1 walk reaches %s" % door.name)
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
	# 1) The campus doors are closed for now (owner, 2026-12-08): the prompt is [E], E plays the closed line and the
	#    player stays on the campus. The rest of the flow walks the interior as it will be when the doors reopen.
	campus.player.global_position = Vector2(-849, -1434)
	await ticks(3)
	var front_door := campus_node.get_node("World/ToaBFrontDoor") as LevelExit
	check(campus.detector.focus == front_door, "Front steps focus ToaBFrontDoor")
	check(front_door.closed and front_door.interact_action == &"interact", "The front door is closed and answers to E")
	check(game.gameplay.prompt.visible and game.gameplay.prompt.text == "[E] Vào Tòa B",
			"Prompt displays [E] Vào Tòa B")
	await tap_action(&"interact")
	await ticks(3)
	var box := game.gameplay.dialogue_box
	check(box.visible and str(box.get_node("%Text").get(&"text")).contains("tạm đóng"), "E at the closed door says that Tòa B is closed")
	check(not game.scene_transition.is_playing(), "and starts no transition")
	await _close_dialogue(game)
	check_eq(host.facade().level_id, &"level_campus", "The player stays on the campus")

	await _open_door(game, front_door)
	var floor_g := host.facade()
	check_eq(floor_g.level_id, LEVEL_G, "The reopened front door leads into Tòa B Floor G")
	check_eq(floor_g.player.global_position, floor_g.spawn_point(&"entrance").global_position,
			"Player spawns at Floor G right doorway (entrance x=1208)")

	# 2) Talk to GuardCctv, then decline/cancel going up to Floor 1 at Elevator 1
	floor_g.player.global_position = Vector2(580, 134)
	await ticks(3)
	await tap_action(&"interact")
	await ticks(2)
	check(game.gameplay.dialogue_box.visible, "Talking to GuardCctv opens DialogueBox")
	while game.gameplay.dialogue_box.visible:
		await ticks(12)
		await tap_action(&"interact")
		await ticks(2)

	floor_g.player.global_position = Vector2(1208, 118)
	await ticks(3)
	check(game.gameplay.prompt.visible and (game.gameplay.prompt.get_node("%Glyph") as Label).text == "E",
			"Inside Floor G prompt switches cleanly back to [E]")
	await tap_action(&"interact")
	await ticks(12) # clear dialogue open input lock (0.15 s)
	await tap_action(&"interact") # finish typing so choices open
	await ticks(12) # wait for choices arm lock (0.15 s)
	check(box.is_choosing() and box.choice_buttons().size() == 2, "Elevator 1 offers confirm choices for Floor 1")
	box.choice_buttons()[1].pressed.emit() # "Ở lại tầng G"
	while box.visible:
		await ticks(12)
		await tap_action(&"interact")
		await ticks(2)
	await ticks(10)
	check_eq(host.facade().level_id, LEVEL_G, "Choosing stay keeps player on Floor G")

	# 3) Confirm ascending to Floor 1 at Elevator 2 -> transition -> Floor 1 placeholder -> return -> Left exit -> Back door
	floor_g.player.global_position = Vector2(824, 118)
	await ticks(3)
	check(floor_g.detector.focus == floor_g.get_parent().get_node("Elevator2Up"),
			"Focus at (824, 118) is Elevator2Up")
	await tap_action(&"interact")
	await ticks(12)
	await tap_action(&"interact")
	await ticks(12)
	check(box.is_choosing() and box.choice_buttons().size() == 2,
			"Elevator 2 offers confirm choices for Floor 1")
	box.choice_buttons()[0].pressed.emit() # "Lên tầng 1"
	while box.visible:
		await ticks(12)
		await tap_action(&"interact")
		await ticks(2)
	check(game.scene_transition.is_playing(), "Confirming up plays SceneTransition curtain")
	await ticks(32)
	var floor_f1 := host.facade()
	check_eq(floor_f1.level_id, LEVEL_F1, "Confirmed ascend loads Tòa B Floor 1")
	check_eq(floor_f1.player.global_position, floor_f1.spawn_point(&"elevator_2").global_position,
			"Player lands at aligned elevator_2 on Floor 1")

	# Return down via Elevator 3 (on the left side)
	floor_f1.player.global_position = Vector2(496, 118)
	await ticks(3)
	await tap_action(&"interact")
	await ticks(32)
	floor_g = host.facade()
	check_eq(floor_g.level_id, LEVEL_G, "Floor 1 elevator returns down to Floor G")
	check_eq(floor_g.player.global_position, floor_g.spawn_point(&"elevator_3").global_position,
			"Lands at elevator_3 on Floor G")

	# Exit via Left door (x=496, opposite Elevator 3) -> lands on the west sidewalk by the T-junction (Cổng 2)
	floor_g.player.global_position = Vector2(496, 286)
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
	check(west_door.closed and game.gameplay.prompt.visible and game.gameplay.prompt.text == "[E] Vào Tòa B",
			"West gate displays [E] Vào Tòa B and is closed too")
	await tap_action(&"interact")
	await ticks(3)
	check(box.visible and host.facade().level_id == &"level_campus", "E at the closed west gate says so and goes nowhere")
	await _close_dialogue(game)

	# Reopened, Gate 2 leads inside Floor G at the left doorway (exit_elevator_3)
	await _open_door(game, west_door)
	floor_g = host.facade()
	check_eq(floor_g.level_id, LEVEL_G, "West Gate 2 re-enters Floor G")
	check_eq(floor_g.player.global_position, floor_g.spawn_point(&"exit_elevator_3").global_position,
			"Spawns inside left doorway opposite Elevator 3")

	# From Floor G, go back up to Floor 1 (Elevator 1) and exit directly to the Campus mini stage by clicking [O]
	floor_g.player.global_position = Vector2(1208, 118)
	await ticks(3)
	await tap_action(&"interact")
	await ticks(12)
	await tap_action(&"interact")
	await ticks(12)
	box.choice_buttons()[0].pressed.emit() # "Lên tầng 1"
	while box.visible:
		await ticks(12)
		await tap_action(&"interact")
		await ticks(2)
	await ticks(32)
	floor_f1 = host.facade()
	check_eq(floor_f1.level_id, LEVEL_F1, "Returned up to Floor 1 to test mini-stage exit")
	floor_f1.player.global_position = Vector2(892, 286)
	await ticks(3)
	check(game.gameplay.prompt.visible and game.gameplay.prompt.text == "[O] Ra sân khấu mini",
			"Floor 1 south exit displays [O] Ra sân khấu mini")
	var stage_click := InputEventMouseButton.new()
	stage_click.button_index = MOUSE_BUTTON_LEFT
	stage_click.pressed = true
	stage_click.position = Vector2(4, 4)
	game.gameplay.prompt._gui_input(stage_click)
	await ticks(2)
	check(game.scene_transition.is_playing(), "Clicking [O] Ra sân khấu mini starts SceneTransition")
	await ticks(32)
	campus = host.facade()
	check_eq(campus.level_id, &"level_campus", "Floor 1 direct exit returns to campus")
	check_eq(campus.player.global_position, campus.spawn_point(&"toa_b_courtyard_door").global_position,
			"Floor 1 [O] exit lands directly at mini-stage courtyard spot")

	# Re-enter via Gate 2 -> exit Right door (x=1208) -> campus steps
	campus.player.global_position = west_spawn.global_position
	await ticks(3)
	await _open_door(game, host.current.get_node("World/ToaBBackDoor") as LevelExit)
	floor_g = host.facade()
	check_eq(floor_g.level_id, LEVEL_G, "Back on Floor G via Gate 2")

	# Return out Right door (x=1208) -> campus steps; clicking the prompt of the closed door plays its line too
	floor_g.player.global_position = Vector2(1208, 286)
	await ticks(3)
	await tap_action(&"interact")
	await ticks(32)
	campus = host.facade()
	check_eq(campus.player.global_position, campus.spawn_point(&"toa_b_door").global_position,
			"Right door returns to convex front steps")

	campus.player.global_position = Vector2(-849, -1434)
	await ticks(3)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(4, 4)
	game.gameplay.prompt._gui_input(click)
	await ticks(2)
	check(box.visible and not game.scene_transition.is_playing(), "Clicking the prompt of the closed door plays its line")
	await _close_dialogue(game)
	check_eq(host.facade().level_id, &"level_campus", "and the player stays outside")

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


## Goes through a campus door as it will once it reopens: the door's own request, with its curtain.
func _open_door(game: GameShell, door: LevelExit) -> void:
	door.exit_requested.emit(door.target_level, door.target_spawn)
	await ticks(2)
	check(game.scene_transition.is_playing(), "%s plays the stepped curtain" % door.name)
	await ticks(32)
	check(not game.scene_transition.is_playing(), "and the curtain ends")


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
	var back_entry := Vector2(496, 254)
	(a.player as Node2D).position = back_entry
	net_a.set_level(LEVEL_G)
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.level_id == LEVEL_G),
			"Server tracks player in Floor G")
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.net_position.distance_to(back_entry) <= 4.0),
			"Arriving via courtyard door places member at left entry on server")
	NetTestSupport.cleanup(server, [a])
	await ticks(2)
