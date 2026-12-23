extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/toa_c_floors_test.gd
## PD-090: the floors of Tòa C as levels. Tầng 1 is listed in the shell and shared (its box is the walkable floor, its
## entry the entrance spawn). Its doors lead to levels and spawns that exist; every spawn stands clear of walls and
## props, out of reach of the doors; a player-sized walk from the entrance reaches every spawn and every door; the
## camera follows the player inside the drawn floor; a door's leads_to points guidance through it. Four ways out
## lead to matching campus doors: the main entrance, the torii towards the pitch, tower C by the café and tower B
## by Tòa E. Arrivals face into the building, or into the hall when entering under the torii. One flag
## image hangs over the lobby; the lobby has six stone columns and six long desks, the aisles between the desk rows and
## the lanes along the columns stay walkable, nothing stands either side of the torii or in front of the main entrance,
## stair A is a short flight beside the entrance (a wall) with its door up to T2 at its green bar, the courtyard and the
## fish pond yard stay closed and the palm planter by the pond leaves the lobby's north-west corner open; the wider
## corridors stay clear past their planters and benches and the tower B and tower C flights are walls with their doors
## up at their foot (the upper floors: toa_c_upper_floors_test.gd). The shell walks campus -> T1 -> classroom -> T1 ->
## campus through the doors, and in and out by both towers and the back door. On the server a member who enters the
## floor by another door than the entrance is placed where it stands, not slid there from the entry.

const LEVEL := &"level_toa_c_f1"
const FLOOR := "res://scenes/levels/toa_c/toa_c_f1.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const WALLS := 2
## The player's collision box (scenes/player/player.tscn) and the sum of the interaction reaches (player 18, door 14).
const PLAYER_BOX := Vector2(13, 14)
const REACH := 32.0
## The floor art (toa_c_f1_ground_v01) and its walkable band between the north wall and the south wall top.
const DRAWN := Rect2(0, 0, 1632, 368)
const WALK := Rect2(6, 80, 1620, 272)
const STEP := 4.0


func run_tests() -> void:
	_test_data()
	await _test_layout()
	await _test_shell_journey()
	await _test_server_placement()


func _test_data() -> void:
	var level: LevelDefinition = load("res://data/levels/level_toa_c_f1.tres")
	check(level.level_id == LEVEL and level.display_name == "Tòa C tầng 1" and not level.keep_loaded, "Tầng 1 is a level")
	var shared: SharedLevels = load("res://data/net/shared_levels.tres")
	check(shared.is_shared(LEVEL), "and a shared one")
	check_eq(shared.bounds[LEVEL], WALK, "Its box is the walkable floor")
	var floor := (load(FLOOR) as PackedScene).instantiate()
	check_eq(shared.entry(LEVEL), (floor.get_node("Spawns/entrance") as Marker2D).position, "Its entry is the entrance spawn")
	var ground := floor.get_node("Ground") as Sprite2D
	check_eq(Rect2(ground.position, ground.texture.get_size()), DRAWN, "The ground art covers the floor")
	floor.free()


func _free_box(space: PhysicsDirectSpaceState2D, at: Vector2) -> bool:
	var box := RectangleShape2D.new()
	box.size = PLAYER_BOX
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.transform = Transform2D(0.0, at)
	query.collision_mask = WALLS
	return space.intersect_shape(query, 1).is_empty()


func _test_layout() -> void:
	var floor := (load(FLOOR) as PackedScene).instantiate() as Node2D
	root.add_child(floor)
	for i in 3:
		await physics_frame
	var facade := floor.get_node("LevelFacade") as LevelFacade
	check_eq(facade.level_id, LEVEL, "The facade names the level")
	check(facade.presence != null and facade.presence.get_parent() == floor.get_node("World"), "Members are drawn in the Y-sorted World")
	var shell := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	var host := shell.get_node("LevelHost") as LevelHost
	check(host.find_level(LEVEL) != null, "The shell lists the level")

	var space := floor.get_world_2d().direct_space_state
	var spawns := facade.spawns.get_children()
	check_eq(spawns.map(func(n: Node) -> String: return String(n.name)), ["entrance", "torii", "clc_door", "stair_a", "stair_b", "stair_c", "street_c", "street_b"], "Eight spawns: the main entrance, the torii, the CLC door, the foot of each stair and both tower street doors")
	for marker: Marker2D in spawns:
		check(WALK.has_point(marker.global_position) and _free_box(space, marker.global_position), "Spawn %s is on the floor, clear of walls and props" % marker.name)
		for door in facade.exits:
			check(marker.global_position.distance_to(door.global_position) > REACH, "Spawn %s is out of reach of %s" % [marker.name, door.name])
	for door in facade.exits:
		var target := host.find_level(door.target_level)
		check(target != null, "%s leads to a listed level" % door.name)
		if target != null:
			var other := target.scene.instantiate()
			var facade_other := other.get_node("LevelFacade") as LevelFacade
			check(facade_other.spawn_point(door.target_spawn) != null, "%s lands on a spawn that exists (%s)" % [door.name, door.target_spawn])
			other.free()
	var out := facade.exit_to(&"level_campus")
	check(out != null and out == facade.exits[0] and out.name == "ExitCampus" and out.prompt == "Ra ngoài", "The way out is the main entrance")
	check(out != null and out.target_spawn == &"toa_c_door", "back to the campus door the player came in by")
	var entrance := facade.spawn_point(&"entrance")
	check(out != null and out.global_position.y > 330.0 and entrance.global_position.y > 280.0, "The main entrance and its spawn are at the lobby's south wall (owner)")
	check_eq(entrance.get_meta(&"facing", Vector2.ZERO), Vector2(0, -1), "A player who comes in faces the torii at the back of the hall")
	check(facade.player.global_position == entrance.global_position and facade.player.start_facing == Vector2(0, -1), "and the floor's own player starts there, facing it")
	var back := floor.get_node("ExitTorii") as LevelExit
	check(back != null and back.target_level == &"level_campus" and back.target_spawn == &"toa_c_back_door" and back.prompt == "Ra ngoài", "The torii leads out towards the football pitch")
	check_eq(facade.spawn_point(&"torii").get_meta(&"facing", Vector2.ZERO), Vector2(0, 1), "and a player who comes in under it faces the hall")
	var street := floor.get_node("ExitStreetC") as LevelExit
	check(street != null and street.target_level == &"level_campus" and street.target_spawn == &"toa_c_cafe_door" and street.prompt == "Ra ngoài", "The tower C street door leads out towards the café")
	check(street != null and street.global_position.x < 128.0 and street.global_position.y > 330.0, "in the south wall of tower C at the west end")
	check_eq(facade.spawn_point(&"street_c").get_meta(&"facing", Vector2.ZERO), Vector2(0, -1), "and a player who comes in by it faces into the tower")
	var east := floor.get_node("ExitStreetB") as LevelExit
	check(east != null and east.target_level == &"level_campus" and east.target_spawn == &"toa_c_tower_b_door" and east.prompt == "Ra ngoài", "Tower B leads out towards Tòa E")
	check(facade.corner_exit == east and east.position.x >= 1576 and east.position.y > 330, "The HUD leaves room for the door in the south wall of tower B")
	check_eq(facade.spawn_point(&"street_b").get_meta(&"facing", Vector2.ZERO), Vector2.UP, "Arrivals face stair B")
	var clc := facade.exit_to(&"level_toa_c_classroom")
	check(clc != null and clc.name == "ClcDoor" and clc.target_spawn == &"front_door", "The CLC door leads into the classroom")
	check(clc != null and clc.subject_id == &"door_toa_c_classroom" and facade.play_spots.has(clc), "and is the floor's play spot, the meeting spot Lớp học")
	check_eq(facade.exit_to(&"level_nowhere"), out, "An unknown level falls back to the way out")
	var up := facade.exit_to(&"level_toa_c_f2")
	check(up != null and up.name == "StairA" and up.prompt == "Lên tầng 2" and up.target_spawn == &"stair_a", "Stair A leads up to T2, onto its stair A")
	check_eq(facade.exit_to(&"level_toa_c_f3"), up, "and guidance to T3 goes through it")
	var up_b := floor.get_node("StairB") as LevelExit
	check(up_b != null and up_b.target_level == &"level_toa_c_f2" and up_b.target_spawn == &"stair_b", "Stair B leads up to T2, onto its stair B")
	var up_c := floor.get_node("StairC") as LevelExit
	check(up_c != null and up_c.target_level == &"level_toa_c_f2" and up_c.target_spawn == &"stair_c" and up_c.prompt == "Lên tầng 2", "Stair C leads up to T2, onto its stair C")

	# A player-sized walk from the entrance: every spawn and every door is reached.
	var reached := _walk(space, facade.spawn_point(&"entrance").global_position)
	for marker: Marker2D in spawns:
		check(_reaches(reached, marker.global_position, STEP * 1.5), "The walk reaches spawn %s" % marker.name)
	for door in facade.exits:
		check(_reaches(reached, door.global_position, REACH - 4.0), "The walk comes within reach of %s" % door.name)
	check(not _reaches(reached, Vector2(1000, 216), 24.0), "The courtyard garden is closed")
	check(not _reaches(reached, Vector2(232, 216), 24.0), "and so is the fish pond yard between the wing corridors (owner)")
	check(_free_box(space, Vector2(424, 140)) and _reaches(reached, Vector2(424, 140), STEP * 1.5), "A player passes the lobby's north-west corner by the pond")
	check(_reaches(reached, Vector2(1576, 104), STEP * 1.5) and _reaches(reached, Vector2(40, 328), STEP * 1.5), "Both corridors reach the tower B landing and the far end of the wing")
	# Tower C (owner): like tower B at the west end, its floor linking both corridors beside the flight.
	check(_reaches(reached, Vector2(96, 200), STEP * 1.5) and _reaches(reached, Vector2(40, 104), STEP * 1.5), "The tower C floor is open beside its flight and at its landing")
	check(not _reaches(reached, Vector2(34, 220), 4.0), "and its flight is a wall: the door at its foot takes the player up")
	# T1 pots hug the classroom walls. Keep both inner edges clear beside the courtyard.
	for prop in floor.get_node("World/Props").get_children():
		if String(prop.name).begins_with("Planter") or prop.name == &"TreeDecorOrange1":
			var base := (prop as Node2D).global_position
			check(base.y <= WALK.position.y + 6.0 or base.y >= WALK.end.y, "%s stays against the door wall" % prop.name)
	for lane: Vector2 in [Vector2(402, 136), Vector2(686, 320), Vector2(846, 296), Vector2(1102, 296), Vector2(1390, 296), Vector2(250, 296)]:
		check(_free_box(space, lane), "Clear former planter spot at %s" % lane)
	for lane: Vector2 in [Vector2(946, 112), Vector2(1262, 104), Vector2(846, 320), Vector2(250, 320), Vector2(120, 112)]:
		check(_free_box(space, lane) and _reaches(reached, lane, STEP * 1.5), "A player walks the corridor past the planters and benches at %s" % lane)
	# Tower B: one terrazzo floor, the flight up along the east wall closed at its foot by the green bar.
	check(_reaches(reached, Vector2(1598, 276), STEP * 1.5) and _reaches(reached, Vector2(1520, 200), STEP * 1.5), "The tower B floor is open in front of the flight and beside it")
	check(not _reaches(reached, Vector2(1598, 240), 4.0), "and its flight is a wall: the door at its foot takes the player up")
	check(_reaches(reached, Vector2(544, 336), STEP * 1.5), "The aisle down the lobby reaches the main entrance at the south wall")
	for side: Vector2 in [Vector2(500, 336), Vector2(588, 336)]:
		check(_free_box(space, side) and _reaches(reached, side, STEP * 1.5), "The lobby floor beside the main entrance is open at %s" % side)
	check(not _reaches(reached, Vector2(448, 336), 4.0), "Stair A's short flight beside the entrance is a wall: the door at its bar takes the player up")
	check(_reaches(reached, Vector2(448, 312), STEP * 1.5), "and the floor in front of its bar is open")
	# The lobby (360 photos): two lines of three stone columns, rows of long desks on both sides, a green gate on stair A.
	var props_by_kind := {}
	for prop in floor.get_node("World/Props").get_children():
		var kind := String(prop.name).rstrip("0123456789")
		props_by_kind[kind] = props_by_kind.get(kind, 0) + 1
	check_eq(props_by_kind.get("ColumnStone", 0), 6, "The lobby has six stone columns")
	check_eq(props_by_kind.get("DeskLong", 0), 6, "and six long desks, three rows a side")
	for aisle: Vector2 in [Vector2(436, 199), Vector2(436, 247), Vector2(652, 199), Vector2(652, 247)]:
		check(_free_box(space, aisle) and _reaches(reached, aisle, STEP * 1.5), "A player walks the aisle between the desk rows at %s" % aisle)
	for lane: Vector2 in [Vector2(400, 176), Vector2(400, 220), Vector2(400, 268), Vector2(688, 176), Vector2(688, 220), Vector2(688, 268)]:
		check(_free_box(space, lane) and _reaches(reached, lane, STEP * 1.5), "A player walks the lane between the desks and the wall at %s" % lane)
	for desk in floor.get_node("World/Props").get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("DeskLong")):
		var column_x := 472.0 if (desk as Node2D).position.x < 544.0 else 616.0
		check(absf((desk as Node2D).position.x - column_x) - 32.0 <= 4.0, "%s stands against its column line (owner)" % desk.name)
	var gate := floor.get_node("World/Props/StairGateGreen1") as Node2D
	check(gate != null and gate.global_position.distance_to(up.global_position) < 20.0 and gate.global_position.x < out.global_position.x - 64.0, "The green bar of stair A stands at its door, left of the main entrance (owner)")
	var in_front := floor.get_node("World/Props").get_children().filter(func(n: Node) -> bool:
		var at := (n as Node2D).global_position
		return absf(at.x - out.global_position.x) < 48.0 and at.y > 280.0)
	check_eq(in_front.map(func(n: Node) -> String: return String(n.name)), [], "Nothing stands in front of the main entrance")
	var entrance_props := floor.get_node("World/Props").get_children().filter(func(n: Node) -> bool:
		var at := (n as Node2D).global_position
		return n.name != &"ToriiGate1" and at.x > 384.0 and at.x < 704.0 and at.y < 136.0)
	check_eq(entrance_props.map(func(n: Node) -> String: return String(n.name)), [], "Nothing stands either side of the torii: the entrance stays open")

	# The torii stands over the back way out, on the axis of the main entrance; the flag strings are one image above everyone.
	var torii := floor.get_node("World/Props/ToriiGate1") as Node2D
	check(torii != null and back != null and is_equal_approx(torii.global_position.x, back.global_position.x) and torii.global_position.y <= WALK.position.y + 1.0, "The torii stands on the back way out, in the wall line")
	check(torii != null and is_equal_approx(torii.global_position.x, out.global_position.x), "facing the main entrance across the hall")
	var overhead := floor.get_node("Overhead") as Node2D
	var flags := overhead.get_children()
	check(flags.size() == 1 and flags[0] is Sprite2D and (flags[0] as Sprite2D).texture.resource_path.ends_with("toa_c_f1_flags_v01.png"), "One flag image hangs over the lobby")
	check(overhead.z_index > 0, "above everyone")

	# The camera follows the player inside the drawn floor.
	var camera := facade.camera
	check(camera != null and camera.get_parent() == facade.player, "The camera is the player's")
	check(camera != null and Rect2(camera.limit_left, camera.limit_top, camera.limit_right - camera.limit_left, camera.limit_bottom - camera.limit_top) == DRAWN, "and stops at the edges of the art")
	var props := floor.get_node("World/Props")
	check(props.get_child_count() > 0 and (floor.get_node("World") as Node2D).y_sort_enabled and (props as Node2D).y_sort_enabled, "The props are Y-sorted with the players")
	floor.queue_free()
	shell.free()
	await ticks(1)


## Grid points (STEP apart) a player box reaches from `start` without touching a wall or a prop.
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
	for cell: Vector2i in reached:
		if (WALK.position + Vector2(cell) * STEP).distance_to(at) <= within:
			return true
	return false


## Through the doors, as a player presses E on them.
func _test_shell_journey() -> void:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	root.add_child(game)
	current_scene = game
	await ticks(3)
	var host := game.level_host
	var campus := host.facade()
	var door := campus.exit_to(&"level_toa_c_classroom")
	check(door != null and door.name == "ToaCClassroomDoor", "On the campus, guidance to the classroom points at the Tòa C door")
	door.interact(campus.player)
	await through_door(game.scene_transition)
	var floor := host.facade()
	check(floor != null and floor.level_id == LEVEL, "The Tòa C door enters the T1 lobby")
	check(floor != null and floor.player.global_position == floor.spawn_point(&"entrance").global_position, "at the entrance")
	check(floor != null and floor.camera.is_current(), "with the floor's camera")
	check_eq(game.net.level_id, LEVEL, "The client reports the floor")
	floor.exit_to(&"level_toa_c_classroom").interact(floor.player)
	await through_door(game.scene_transition)
	var room := host.facade()
	check(room != null and room.level_id == &"level_toa_c_classroom", "The CLC door enters the classroom")
	room.exits[0].interact(room.player)
	await through_door(game.scene_transition)
	floor = host.facade()
	check(floor != null and floor.level_id == LEVEL, "The classroom door leads back to the lobby")
	check(floor != null and floor.player.global_position == floor.spawn_point(&"clc_door").global_position, "in front of the CLC door")
	floor.exit_to(&"level_campus").interact(floor.player)
	await through_door(game.scene_transition)
	campus = host.facade()
	check(campus != null and campus.level_id == &"level_campus", "and the main entrance leads out to the campus")
	check(campus != null and campus.player.global_position == campus.spawn_point(&"toa_c_door").global_position, "at the Tòa C door")
	# Round trip by each side entrance.
	for way: Array in [["ToaCCafeDoor", &"street_c", "ExitStreetC", &"toa_c_cafe_door", "the café door"],
			["ToaCTowerBDoor", &"street_b", "ExitStreetB", &"toa_c_tower_b_door", "the door by Tòa E"],
			["ToaCBackDoor", &"torii", "ExitTorii", &"toa_c_back_door", "the back door"]]:
		campus = host.facade()
		var outside: LevelExit = null
		for d in campus.exits:
			if d.name == way[0]:
				outside = d
		check(outside != null, "The campus has %s of Tòa C" % way[4])
		if outside == null:
			continue
		outside.interact(campus.player)
		await through_door(game.scene_transition)
		floor = host.facade()
		check(floor != null and floor.level_id == LEVEL and floor.player.global_position == floor.spawn_point(way[1]).global_position, "%s enters T1 at %s" % [way[4], way[1]])
		(floor.get_parent().get_node(way[2]) as LevelExit).interact(floor.player)
		await through_door(game.scene_transition)
		campus = host.facade()
		check(campus != null and campus.level_id == &"level_campus" and campus.player.global_position == campus.spawn_point(way[3]).global_position, "and %s leads back out to it" % way[2])
	game.queue_free()
	await ticks(1)


func _near(a: Vector2, b: Vector2, slack: float = 2.0) -> bool:
	return a.distance_to(b) <= slack


func _test_server_placement() -> void:
	var server := NetTestSupport.start_server(self)
	var a: Dictionary = NetTestSupport.make_client(self, "A")
	var net_a := a.net as NetClient
	net_a.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_a.is_online()), "A client connects")
	check(await NetTestSupport.login(self, a, "Minh Khoa"), "and logs in")
	net_a.join("Minh Khoa", RoomRules.PUBLIC_CODE)
	var a_id := net_a.api.get_unique_id()
	var node_of := func() -> RemotePlayer:
		var room := server.lobby.room(RoomRules.PUBLIC_CODE)
		return room.player_node(a_id) if room != null else null
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_a.room != null and node_of.call() != null), "and joins the room")
	var on_server: RemotePlayer = node_of.call()
	var campus_spot := NetServer.SPAWN + Vector2(12, 0)
	(a.player as Node2D).position = campus_spot
	check(await NetTestSupport.wait_until(self, func() -> bool: return _near(on_server.net_position, campus_spot)), "The server follows A on the campus")

	var shared: SharedLevels = load("res://data/net/shared_levels.tres")
	var entry := shared.entry(LEVEL)
	var clc_spot := Vector2(424, 112)  # the clc_door spawn: A comes out of the classroom
	(a.player as Node2D).position = clc_spot
	net_a.set_level(LEVEL)
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.level_id == LEVEL), "The server knows A is on T1")
	check(await NetTestSupport.wait_until(self, func() -> bool: return not _near(on_server.net_position, entry)), "and takes A's first position there")
	check(_near(on_server.net_position, clc_spot), "where A stands, by the CLC door: not slid there from the entrance")
	var far := clc_spot + Vector2(300, 0)
	(a.player as Node2D).position = far
	await ticks(6)
	check(not _near(on_server.net_position, far), "Later positions are speed-checked again")
	check(await NetTestSupport.wait_until(self, func() -> bool: return _near(on_server.net_position, far)), "and followed at walking speed")
	NetTestSupport.cleanup(server, [a])
	await ticks(2)
