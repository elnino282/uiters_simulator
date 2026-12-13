extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/toa_a_f2_test.gd
## PD-093: Tòa A floor 2 (scenes/levels/toa_a/toa_a_f2.tscn), after the owner's walk video (docs/CAMPUS_REFERENCE.md,
## Tòa A floor 2). The level data and the server box; floor 1's stairs 1 and 3 lead up to the same spots on floor 2 and
## stair 2 stays closed; stair 3 down first, stair 1 down second, both asking first; spawns on clear floor and out of
## the stairs' reach; a walk from stair 3 reaches every band, the balcony, the space under the mezzanine, every game
## table and every sign, and never enters a closed block or the mezzanine stair; the filmed order along the south
## (stair 3, the game hall, the mezzanine, stair 1); each pool table opens pool and the other game tables wait for their minigames; the mezzanine fades over
## the player; the follow camera's limits; the climb campus → floor 1 → stair 1 up → floor 2 → stair 3 down →
## floor 1 → campus in the shell, declining once; and the server placing a member on floor 2.

const LEVEL := &"level_toa_a_f2"
const FLOOR_1 := &"level_toa_a"
const FLOOR := "res://scenes/levels/toa_a/toa_a_f2.tscn"
const FLOOR_1_SCENE := "res://scenes/levels/toa_a/toa_a_f1.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const WALLS := 2
const PLAYER_BOX := Vector2(13, 14)
const REACH := 32.0
const DRAWN := Rect2(0, 0, 1600, 704)
const WALK := Rect2(16, 64, 1568, 620)
const STEP := 8.0
## The closed blocks (toa_a_f2.py BLOCKS) and the mezzanine stair's flight: a walk never gets inside them.
const BLOCKS := {"north rooms of the game hall": Rect2(224, 160, 560, 64), "middle block": Rect2(784, 160, 672, 320),
		"stair 3 well": Rect2(96, 336, 128, 144), "glass office": Rect2(800, 64, 224, 56),
		"mezzanine stair": Rect2(600, 480, 104, 40)}
## One point in each part of the floor the video walks through (toa_a_f2.py ZONE_LABELS).
const ZONES := {"stair 3 landing": Vector2(120, 600), "balcony": Vector2(120, 672), "game hall": Vector2(480, 380),
		"under the mezzanine": Vector2(792, 600), "south study hall": Vector2(1120, 600), "east study hall": Vector2(1520, 320),
		"column hall": Vector2(1300, 112), "dark stretch": Vector2(904, 144), "bright hall": Vector2(480, 120),
		"table-tennis corner": Vector2(120, 200), "west corridor": Vector2(56, 400)}
const SIGNS: Array[String] = ["Stair3Up", "Stair1Up", "MezzanineStair", "WcHall", "PcccSouth", "PcccNorth"]
const TABLES := {"Billiards": [&"billiards_toa_a", 4], "Foosball": [&"foosball_toa_a", 3], "Pingpong": [&"pingpong_toa_a", 4]}


func run_tests() -> void:
	_test_data()
	_test_floor_1_stairs()
	await _test_layout()
	await _test_shell()
	await _test_server_placement()


func _test_data() -> void:
	var definition: LevelDefinition = load("res://data/levels/level_toa_a_f2.tres")
	check(definition.level_id == LEVEL and definition.scene.resource_path == FLOOR and not definition.keep_loaded,
			"level_toa_a_f2 is floor 2, freed when left")
	check_eq(definition.display_name, "Tòa A tầng 2", "Its name follows the other upper floors")
	var shared: SharedLevels = load("res://data/net/shared_levels.tres")
	check_eq(shared.bounds[LEVEL], WALK, "The server box is the walkable floor, balcony included")
	var level := (load(FLOOR) as PackedScene).instantiate()
	check_eq(shared.entry(LEVEL), (level.get_node("Spawns/stair_3") as Marker2D).position, "The server entry is the stair 3 spawn")
	var ground := level.get_node("Ground") as Sprite2D
	check_eq(Rect2(ground.position, ground.texture.get_size()), DRAWN, "The ground image covers the whole floor")
	level.free()


func _test_floor_1_stairs() -> void:
	var f1 := (load(FLOOR_1_SCENE) as PackedScene).instantiate()
	var f2 := (load(FLOOR) as PackedScene).instantiate()
	for pair: Array in [["Stair1", "stair_1", "Stair1Down"], ["Stair3", "stair_3", "Stair3Down"]]:
		var up := f1.get_node(pair[0]) as LevelExit
		check(up != null and up.target_level == LEVEL and up.target_spawn == pair[1] and up.prompt == "Lên tầng 2 · Thang " + str(pair[1]).right(1),
				"Floor 1's %s leads up to floor 2" % pair[0])
		check(up != null and up.dialogue == null and up.transition, "at once, behind the curtain")
		var down := f2.get_node(pair[2]) as Node2D
		check_eq(down.position, (up as Node2D).position, "%s arrives where it leaves on floor 1" % pair[0])
		check(f2.get_node("Spawns/" + pair[1]) != null, "Floor 2 has the spawn %s" % pair[1])
	var stair_2 := f1.get_node("Stair2") as Interactable
	check(not (stair_2 is LevelExit) and stair_2.dialogue.dialogue_id == &"toa_a_upper_closed", "Stair 2 stays closed (owner)")
	check(f2.get_node_or_null("Stair2Down") == null, "Floor 2 draws no stair 2")
	f1.free()
	f2.free()


func _free_box(space: PhysicsDirectSpaceState2D, at: Vector2) -> bool:
	var box := RectangleShape2D.new()
	box.size = PLAYER_BOX
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.transform = Transform2D(0.0, at)
	query.collision_mask = WALLS
	return space.intersect_shape(query, 1).is_empty()


## Grid points STEP apart inside `window` that a player box reaches from `start` without touching a wall or a prop.
func _walk(space: PhysicsDirectSpaceState2D, start: Vector2, window: Rect2) -> Dictionary[Vector2, bool]:
	var seen: Dictionary[Vector2, bool] = {}
	var first := window.position + ((start - window.position) / STEP).round() * STEP
	var todo: Array[Vector2] = [first]
	seen[first] = true
	while not todo.is_empty():
		var cell: Vector2 = todo.pop_back()
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var next := cell + d * STEP
			if not window.has_point(next) or seen.has(next):
				continue
			if _free_box(space, next):
				seen[next] = true
				todo.append(next)
	return seen


func _reaches(reached: Dictionary[Vector2, bool], at: Vector2, within: float) -> bool:
	for cell: Vector2 in reached:
		if cell.distance_to(at) <= within:
			return true
	return false


func _test_layout() -> void:
	var level := (load(FLOOR) as PackedScene).instantiate() as Node2D
	root.add_child(level)
	await ticks(3)
	var facade := level.get_node("LevelFacade") as LevelFacade
	check_eq(facade.level_id, LEVEL, "The facade is level_toa_a_f2")
	check(facade.presence != null and facade.presence.get_parent() == level.get_node("World"), "Members are drawn in the Y-sorted World")

	var stair_3 := level.get_node("Stair3Down") as LevelExit
	var stair_1 := level.get_node("Stair1Down") as LevelExit
	check(facade.exits == [stair_3, stair_1], "exits[0] is stair 3 down, exits[1] stair 1 down")
	for pair: Array in [[stair_3, &"stair_3"], [stair_1, &"stair_1"]]:
		var door := pair[0] as LevelExit
		check(door.target_level == FLOOR_1 and door.target_spawn == pair[1] and door.prompt == "Xuống tầng 1 · Thang " + str(pair[1]).right(1),
				"%s leads down to floor 1" % door.name)
		check(door.transition and door.dialogue == null, "%s goes at once, behind the curtain" % door.name)
	check_eq(facade.exit_to(&"level_campus"), stair_3, "Guidance out points at stair 3")
	check(stair_3.global_position.x < stair_1.global_position.x, "Stair 3 is west, stair 1 east")

	var space := level.get_world_2d().direct_space_state
	for marker: Marker2D in facade.spawns.get_children():
		check(WALK.has_point(marker.global_position) and _free_box(space, marker.global_position), "Spawn %s is on clear floor" % marker.name)
		for door in facade.exits:
			check(marker.global_position.distance_to(door.global_position) > REACH, "Spawn %s is out of reach of %s" % [marker.name, door.name])

	var reached := _walk(space, facade.spawn_point(&"stair_3").global_position, WALK)
	for marker: Marker2D in facade.spawns.get_children():
		check(_reaches(reached, marker.global_position, STEP * 2.0), "The walk reaches spawn %s" % marker.name)
	for door in facade.exits:
		check(_reaches(reached, door.global_position + Vector2(0, 14), STEP * 2.0), "The walk reaches %s" % door.name)
	for zone: String in ZONES:
		check(_reaches(reached, ZONES[zone], STEP * 2.0), "The walk reaches the %s" % zone)
	for sign_name in SIGNS:
		check(_reaches(reached, (level.get_node(sign_name) as Node2D).global_position, REACH), "The walk reaches the sign %s" % sign_name)
	for block: String in BLOCKS:
		var inside := (BLOCKS[block] as Rect2).grow(-4.0)
		check(not reached.keys().any(func(cell: Vector2) -> bool: return inside.has_point(cell)), "Nobody walks into the %s" % block)

	# The game tables: one spot each, reachable. A pool table opens its minigame (PD-102); the others say theirs is coming.
	for label: String in TABLES:
		var count := 0
		for spot: Node in level.get_children():
			if spot.name.begins_with(label) and spot is Interactable:
				var it := spot as Interactable
				count += 1
				if it is MinigameEntry:
					var entry := it as MinigameEntry
					var played: String = {"Billiards": "pool", "Pingpong": "pingpong"}.get(label, "")
					check(it.subject_id == TABLES[label][0] and entry.game_id == StringName(played)
							and entry.court_id == StringName("loc_%s_toa_a_%d" % [played, count]) and facade.minigame_entries.has(entry),
							"%s opens %s at its table, and the shell is told of it" % [it.name, played])
				else:
					check(it.subject_id == TABLES[label][0] and it.dialogue != null and it.dialogue.lines[0].text.contains("sắp có"),
							"%s says its minigame is coming" % it.name)
				check(_reaches(reached, it.global_position, REACH * 0.75), "The walk reaches %s" % it.name)
		check_eq(count, TABLES[label][1], "%s tables as filmed" % label)
	var billiards := level.get_node("Billiards1") as Node2D
	var foosball := level.get_node("Foosball1") as Node2D
	var pingpong := level.get_node("Pingpong1") as Node2D
	check(billiards.global_position.y > 560 and foosball.global_position.y < billiards.global_position.y,
			"Billiards along the south windows, foosball before the panel wall")
	check(pingpong.global_position.x < 224 and pingpong.global_position.y < 300, "Table tennis in the north-west corner")

	# The order filmed along the south (v8 0:00-0:29): stair 3, the game hall, the mezzanine stair, stair 1.
	var mezz_stair := level.get_node("MezzanineStair") as Node2D
	check(stair_3.global_position.x < billiards.global_position.x and billiards.global_position.x < mezz_stair.global_position.x
			and mezz_stair.global_position.x < stair_1.global_position.x, "Stair 3, the game hall, the mezzanine, stair 1 from west to east")

	var mezzanine := level.get_node("Mezzanine") as CanopyFade
	var slab := mezzanine.get_node("Slab") as Sprite2D
	check(mezzanine.roof == slab and slab.z_index > 0, "The mezzanine slab is drawn over the player")
	var under := ((mezzanine.get_node("Shape") as CollisionShape2D).shape as RectangleShape2D)
	var under_rect := Rect2((mezzanine.get_node("Shape") as Node2D).global_position - under.size / 2.0, under.size)
	check(under_rect.has_point(ZONES["under the mezzanine"]), "and fades while the player is under it")

	var cam := facade.camera
	check(cam != null and cam.get_parent() == facade.player and cam.name == "FloorCamera", "A follow camera of its own on the player")
	check(cam != null and Rect2(cam.limit_left, cam.limit_top, cam.limit_right - cam.limit_left, cam.limit_bottom - cam.limit_top) == DRAWN,
			"The camera stops at the drawn floor")
	level.free()
	await ticks(1)


## Stands at `at`, presses E on the stair there and waits out the curtain: the stair asks nothing.
func _climb(game: GameShell, at: Vector2, text: String) -> void:
	game.gameplay.player.global_position = at
	await ticks(6)
	check(game.gameplay.prompt.visible and game.gameplay.prompt.text.contains(text), "The prompt offers '%s'" % text)
	await tap_action(&"interact")
	await ticks(2)
	check(not game.gameplay.dialogue_box.visible and game.scene_transition.is_playing(), "'%s' goes at once" % text)
	await ticks(40)


func _test_shell() -> void:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	root.add_child(game)
	current_scene = game
	await ticks(3)
	var host := game.level_host
	var campus := host.facade()
	var plaza_door := host.current.get_node("World/ToaADoor") as LevelExit
	var back_door := host.current.get_node("World/ToaABackDoor") as LevelExit
	check(plaza_door.leads_to.has(LEVEL) and back_door.leads_to.has(LEVEL), "Both Tòa A doors lead on to floor 2")
	check_eq(campus.exit_to(LEVEL), plaza_door, "Guidance to floor 2 points at the plaza door")

	game.gameplay.player.global_position = plaza_door.global_position + Vector2(0, 14)
	await ticks(6)
	await tap_action(&"interact")
	await ticks(40)
	var f1 := host.facade()
	check_eq(f1.level_id, FLOOR_1, "The plaza door enters floor 1")
	var f1_stair_1 := f1.get_parent().get_node("Stair1") as Node2D
	await _climb(game, f1_stair_1.global_position + Vector2(0, 14), "Lên tầng 2")
	var f2 := host.facade()
	check_eq(f2.level_id, LEVEL, "Stair 1 up loads floor 2")
	check_eq(f2.player.global_position, f2.spawn_point(&"stair_1").global_position, "at the top of stair 1")
	check(f2.camera.is_current(), "with the follow camera current")
	await _climb(game, (f2.exits[0] as Node2D).global_position + Vector2(0, 14), "Xuống tầng 1")
	f1 = host.facade()
	check_eq(f1.level_id, FLOOR_1, "Stair 3 down returns to floor 1")
	check_eq(f1.player.global_position, f1.spawn_point(&"stair_3").global_position, "at the foot of stair 3")
	for step: Array in [["Stair3", LEVEL, &"stair_3"], ["Stair1Down", FLOOR_1, &"stair_1"]]:
		var stair := host.current.get_node(step[0]) as LevelExit
		host.facade().player.global_position = stair.global_position + Vector2(0, 14)
		await ticks(6)
		check_eq(host.facade().detector.focus, stair, "The stair can be reached from the hall")
		var touch := InputEventScreenTouch.new()
		touch.pressed = true
		game.gameplay.prompt._gui_input(touch)
		await ticks(42)
		check_eq(host.facade().level_id, step[1], "Touch reaches the other floor")
		check_eq(host.facade().player.position, host.facade().spawn_point(step[2]).position,
				"Touch arrives at %s" % step[2])
	f1 = host.facade()
	game.gameplay.player.global_position = (f1.exits[0] as Node2D).global_position + Vector2(0, -14)
	await ticks(6)
	await tap_action(&"interact")
	await ticks(40)
	check_eq(host.facade().level_id, &"level_campus", "and the plaza door leads back out")
	game.queue_free()
	await ticks(1)


func _test_server_placement() -> void:
	var server := NetTestSupport.start_server(self)
	var a: Dictionary = NetTestSupport.make_client(self, "A")
	var net_a := a.net as NetClient
	net_a.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_a.is_online()), "A client connects")
	check(await NetTestSupport.login(self, a, "Bao Minh"), "and logs in")
	net_a.join("Bao Minh", RoomRules.PUBLIC_CODE)
	var a_id := net_a.api.get_unique_id()
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return net_a.room != null and server.lobby.room(RoomRules.PUBLIC_CODE).player_node(a_id) != null), "and joins the room")
	var on_server := server.lobby.room(RoomRules.PUBLIC_CODE).player_node(a_id)
	var level := (load(FLOOR) as PackedScene).instantiate()
	var spawn := (level.get_node("Spawns/stair_1") as Marker2D).position
	level.free()
	(a.player as Node2D).position = spawn
	net_a.set_level(LEVEL)
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.level_id == LEVEL), "The server knows A is on floor 2")
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.net_position.distance_to(spawn) <= 4.0),
			"A member who comes up stair 1 is placed at the top of it")
	NetTestSupport.cleanup(server, [a])
	await ticks(2)
