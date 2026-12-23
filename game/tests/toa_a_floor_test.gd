extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/toa_a_floor_test.gd
## PD-092: Tòa A floor 1 (scenes/levels/toa_a/toa_a_f1.tscn), rebuilt after the owner's walk videos
## (docs/CAMPUS_REFERENCE.md, Tòa A floor 1). The level data and the server box; spawns on clear floor and out of the
## doors' reach; the plaza door first, the back door second, then stairs 3 and 1 up (floor 2: toa_a_f2_test.gd); a walk from the steps reaches every spawn, both doors,
## An, Huy, the piano and every readable sign, and never enters a closed room block or goes behind the reception counter; the order of the east corridor
## (A.113, A.111, stair 1, A.109) and of the wood box (A118, A116) as filmed; the follow camera's limits; the
## exploration place covers the entrance; the round trip campus → plaza door → floor 1 → back door → campus → back
## door → floor 1 → plaza door → campus in the shell; the campus back door on reachable ground; and the server placing
## a member who comes in by the back door.

const LEVEL := &"level_toa_a"
const FLOOR := "res://scenes/levels/toa_a/toa_a_f1.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const WALLS := 2
const PLAYER_BOX := Vector2(13, 14)
const REACH := 32.0
const DRAWN := Rect2(0, 0, 1600, 704)
const WALK := Rect2(16, 64, 1568, 640)
const STEP := 8.0
## The closed blocks of rooms (make_toa_a_kit.py BLOCKS): a walk never gets inside them.
const BLOCKS := {"west block": Rect2(112, 160, 448, 320), "wood box": Rect2(640, 160, 320, 320),
		"east block": Rect2(960, 160, 512, 320)}
## Between the west block's south wall (y 480) and the reception counter's footprint (x 400-480, from y 506).
const BEHIND_COUNTER := Rect2(400, 480, 80, 26)
const SIGNS: Array[String] = ["Stair2", "Pccc1", "WcBack", "WcLobby", "RoomA113", "RoomA111",
		"RoomA109", "RoomA118", "RoomA116", "Room123"]


func run_tests() -> void:
	_test_data()
	await _test_layout()
	await _test_shell()
	await _test_server_placement()


func _test_data() -> void:
	var definition: LevelDefinition = load("res://data/levels/level_toa_a.tres")
	check(definition.level_id == LEVEL and definition.scene.resource_path == FLOOR and not definition.keep_loaded,
			"level_toa_a is floor 1, freed when left")
	var shared: SharedLevels = load("res://data/net/shared_levels.tres")
	check_eq(shared.bounds[LEVEL], WALK, "The server box is the walkable floor")
	var level := (load(FLOOR) as PackedScene).instantiate()
	check_eq(shared.entry(LEVEL), (level.get_node("Spawns/entrance") as Marker2D).position, "The server entry is the entrance spawn")
	var ground := level.get_node("Ground") as Sprite2D
	check_eq(Rect2(ground.position, ground.texture.get_size()), DRAWN, "The ground image covers the whole floor")
	level.free()
	var places: PianoPlaces = load("res://data/minigames/piano/piano_places.tres")
	check_eq(places.levels.get(&"loc_piano_toa_a", &""), LEVEL, "The piano's place is on floor 1")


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
	check_eq(facade.level_id, LEVEL, "The facade is level_toa_a")
	check(facade.presence != null and facade.presence.get_parent() == level.get_node("World"), "Members are drawn in the Y-sorted World")

	var front := level.get_node("ExitDoor") as LevelExit
	var back := level.get_node("BackDoor") as LevelExit
	check(facade.exits == [front, back, level.get_node("Stair3"), level.get_node("Stair1")],
			"exits[0] is the plaza door, exits[1] the back door, then stairs 3 and 1 up to floor 2 (PD-093)")
	check(front.target_level == &"level_campus" and front.target_spawn == &"toa_a_door", "The plaza door leads out to the plaza")
	check(back.target_level == &"level_campus" and back.target_spawn == &"toa_a_back_door", "The back door leads out behind Tòa A")
	check_eq(facade.exit_to(&"level_campus"), front, "Guidance out points at the plaza door")
	check(back.global_position.x < front.global_position.x, "The main lobby's way out is west of the steps")

	var space := level.get_world_2d().direct_space_state
	for marker: Marker2D in facade.spawns.get_children():
		check(WALK.has_point(marker.global_position) and _free_box(space, marker.global_position), "Spawn %s is on clear floor" % marker.name)
		for door in facade.exits:
			check(marker.global_position.distance_to(door.global_position) > REACH, "Spawn %s is out of reach of %s" % [marker.name, door.name])

	var reached := _walk(space, facade.spawn_point(&"entrance").global_position, WALK)
	for marker: Marker2D in facade.spawns.get_children():
		check(_reaches(reached, marker.global_position, STEP * 2.0), "The walk reaches spawn %s" % marker.name)
	for door in facade.exits:
		var side := Vector2(0, 14) if door.target_level == &"level_toa_a_f2" else Vector2(0, -14)
		check(_reaches(reached, door.global_position + side, STEP * 2.0), "The walk reaches %s" % door.name)
	for npc_name: String in ["An", "Huy"]:
		var npc := level.get_node("World/NPCs/" + npc_name) as Node2D
		check(_reaches(reached, npc.global_position + Vector2(0, 30), STEP), "The walk reaches the front of the desk at %s" % npc_name)
	var piano := level.get_node("World/Piano") as Node2D
	check(_reaches(reached, piano.global_position + Vector2(0, 12), STEP), "The walk reaches the piano's playing spot")
	for sign_name in SIGNS:
		check(_reaches(reached, (level.get_node(sign_name) as Node2D).global_position, REACH), "The walk reaches the sign %s" % sign_name)
	for block: String in BLOCKS:
		var inside := (BLOCKS[block] as Rect2).grow(-8.0)
		check(not reached.keys().any(func(cell: Vector2) -> bool: return inside.has_point(cell)), "Nobody walks into the %s" % block)
	# MAP-02: the strip between the west block's wall and the reception counter is closed from both ends.
	check(not reached.keys().any(func(cell: Vector2) -> bool: return BEHIND_COUNTER.has_point(cell)), "Nobody walks behind the reception counter")

	# The order filmed along the east corridor (v1 0:12-0:31) and the wood box (v1 1:19-1:30).
	var east := ["RoomA113", "RoomA111", "Stair1", "RoomA109"]
	for i in east.size() - 1:
		check((level.get_node(east[i]) as Node2D).global_position.x < (level.get_node(east[i + 1]) as Node2D).global_position.x,
				"Along the east corridor %s comes before %s" % [east[i], east[i + 1]])
	var a118 := level.get_node("RoomA118") as Node2D
	var a116 := level.get_node("RoomA116") as Node2D
	check(piano.global_position.x < a118.global_position.x and a118.global_position.x < a116.global_position.x,
			"The piano, A118, A116 from west to east along the wood box")
	var counter := level.get_node("World/Props/ReceptionCounter1") as Node2D
	for npc_name: String in ["An", "Huy"]:
		check((level.get_node("World/NPCs/" + npc_name) as Node2D).global_position.distance_to(counter.global_position) <= 120.0,
				"%s stands by the reception counter" % npc_name)

	var lobby := level.get_node("Locations/Lobby") as Area2D
	var radius := ((lobby.get_node("Shape") as CollisionShape2D).shape as CircleShape2D).radius
	check(lobby.global_position.distance_to(facade.spawn_point(&"entrance").global_position) < radius,
			"Coming in by the steps discovers Tòa A (loc_toa_a_lobby covers the entrance)")

	var cam := facade.camera
	check(cam != null and cam.get_parent() == facade.player and cam.name == "FloorCamera", "A follow camera of its own on the player")
	check(cam != null and Rect2(cam.limit_left, cam.limit_top, cam.limit_right - cam.limit_left, cam.limit_bottom - cam.limit_top) == DRAWN,
			"The camera stops at the drawn floor")
	level.free()
	await ticks(1)


func _stand(game: GameShell, at: Vector2) -> void:
	game.gameplay.player.global_position = at
	await ticks(6)


func _use(game: GameShell, at: Vector2, text: String) -> void:
	await _stand(game, at)
	check(game.gameplay.prompt.visible and game.gameplay.prompt.text.contains(text), "The prompt offers '%s'" % text)
	var loads := record(game.level_host.level_loaded)
	await tap_action(&"interact")
	await through_door(game.scene_transition)
	check_eq(loads.size(), 1, "E on '%s' changes the level" % text)


func _test_shell() -> void:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	root.add_child(game)
	current_scene = game
	await ticks(3)
	var host := game.level_host
	var campus := host.facade()
	var main := host.current
	var plaza_door := main.get_node("World/ToaADoor") as LevelExit
	var back_door := main.get_node("World/ToaABackDoor") as LevelExit
	check(back_door != null and campus.exits.has(back_door), "The campus has a back door into Tòa A")
	check(back_door.target_level == LEVEL and back_door.target_spawn == &"back_door" and back_door.prompt == "Vào tòa A",
			"It leads into floor 1 at the main lobby")
	check(campus.exits.find(plaza_door) < campus.exits.find(back_door) and campus.exit_to(LEVEL) == plaza_door,
			"Guidance into Tòa A still points at the plaza door")
	var c_space := campus.player.get_world_2d().direct_space_state
	var back_spawn := campus.spawn_point(&"toa_a_back_door")
	check(_free_box(c_space, back_spawn.global_position), "The campus back-door spawn is clear of walls")
	var near_b := campus.spawn_point(&"toa_b_door").global_position
	var around := _walk(c_space, back_spawn.global_position, Rect2(-1000, -1500, 480, 320))
	check(_reaches(around, near_b, STEP * 2.0), "From the back door a player walks to the Tòa B steps")

	await _use(game, plaza_door.global_position + Vector2(0, 14), "Vào tòa A")
	var inside := host.facade()
	check_eq(inside.level_id, LEVEL, "The plaza door enters floor 1")
	check_eq(inside.player.global_position, inside.spawn_point(&"entrance").global_position, "at the top of the steps")
	check(inside.camera.is_current(), "with the follow camera current")
	await _use(game, (inside.exits[1] as Node2D).global_position + Vector2(0, -14), "Ra ngoài")
	campus = host.facade()
	check_eq(campus.level_id, &"level_campus", "The back door leads out to the campus")
	check_eq(campus.player.global_position, back_spawn.global_position, "behind Tòa A")
	await _use(game, back_spawn.global_position, "Vào tòa A")
	inside = host.facade()
	check_eq(inside.level_id, LEVEL, "The campus back door enters floor 1")
	check_eq(inside.player.global_position, inside.spawn_point(&"back_door").global_position, "in the main lobby")
	await _use(game, (inside.exits[0] as Node2D).global_position + Vector2(0, -14), "Ra ngoài")
	campus = host.facade()
	check_eq(campus.player.global_position, campus.spawn_point(&"toa_a_door").global_position, "The plaza door leads back to the plaza")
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
	var lobby_spawn := (level.get_node("Spawns/back_door") as Marker2D).position
	level.free()
	(a.player as Node2D).position = lobby_spawn
	net_a.set_level(LEVEL)
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.level_id == LEVEL), "The server knows A is on floor 1")
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.net_position.distance_to(lobby_spawn) <= 4.0),
			"A member who comes in by the back door is placed in the main lobby")
	NetTestSupport.cleanup(server, [a])
	await ticks(2)
