extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/classroom_room_test.gd
## C1 (PD-067, PD-050): the CLC classroom in Tòa C. The level is listed in the shell and shared: its box is the floor
## and its entry the front door spawn. The room is 16x22 tiles and fits the fixed 640x360 view, with 36 seats, the
## screen and its one whiteboard on the front wall, and two doors on the corridor wall that both lead back to the CLC
## door of the Tòa C T1 lobby (PD-090). On the campus the door in the Tòa C lobby opening leads into that lobby and on
## to the classroom (LevelExit.leads_to); it and its spawn stand clear of walls and within reach of each other. The
## shell goes in and out, and two room members see each other inside.

const LEVEL := &"level_toa_c_classroom"
const INTERIOR := "res://scenes/levels/toa_c_classroom.tscn"
const CAMPUS := "res://scenes/main/main.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const ROOM := Rect2(-128, -176, 256, 352)
const VIEW := Rect2(-320, -180, 640, 360)
const WALLS := 2
## A box around the player's collision box (scenes/player/player.tscn), for free floor, and the sum of the interaction
## reaches (player 18, door 14).
const PLAYER_BOX := Vector2(13, 14)
const PLAYER := "res://scenes/player/player.tscn"
const REACH := 32.0


func run_tests() -> void:
	_test_data()
	await _test_room_layout()
	await _test_campus_door()
	await _test_shell()
	await _test_members()


func _test_data() -> void:
	var level: LevelDefinition = load("res://data/levels/level_toa_c_classroom.tres")
	check(level.level_id == LEVEL and level.scene.resource_path == INTERIOR and not level.keep_loaded, "The classroom is an interior that is freed when left")
	var shared: SharedLevels = load("res://data/net/shared_levels.tres")
	check(shared.is_shared(LEVEL) and shared.is_shared(&"level_toa_a"), "The classroom is shared, like Tòa A")
	var interior := (load(INTERIOR) as PackedScene).instantiate()
	check_eq(shared.bounds[LEVEL], (interior.get_node("Floor") as ColorRect).get_rect(), "Its box is the floor")
	check_eq(shared.entry(LEVEL), (interior.get_node("Spawns/front_door") as Marker2D).position, "Its entry is the front door spawn")
	check_eq(shared.clamp_to(LEVEL, Vector2(900, 900)), Vector2(112, 160), "Positions are kept inside the floor")
	interior.free()


func _free_box(space: PhysicsDirectSpaceState2D, at: Vector2) -> bool:
	var box := RectangleShape2D.new()
	box.size = PLAYER_BOX
	return _free_shape(space, box, at)


func _free_shape(space: PhysicsDirectSpaceState2D, shape: Shape2D, at: Vector2) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, at)
	query.collision_mask = WALLS
	return space.intersect_shape(query, 1).is_empty()


func _test_room_layout() -> void:
	var interior := (load(INTERIOR) as PackedScene).instantiate() as Node2D
	root.add_child(interior)
	await physics_frame
	await physics_frame
	var facade := interior.get_node("LevelFacade") as LevelFacade
	check(facade.level_id == LEVEL and facade.net_lobby == null and facade.campus_map == null, "The classroom has no lobby and no map")
	check(facade.presence != null and facade.presence.get_parent() == interior.get_node("World"), "It draws members in its Y-sorted World")
	check(facade.locations != null and facade.npcs != null and facade.camera != null, "It gives the shell locations, NPCs and a camera")
	check(VIEW.encloses(ROOM), "16x22 tiles fit the fixed 640x360 view")
	check(ROOM.encloses((interior.get_node("Floor") as ColorRect).get_rect()), "The floor is inside the walls")

	var desks := interior.get_node("World/Desks").get_children()
	var seats := 0
	for desk in desks:
		seats += desk.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Chair")).size()
	check_eq(desks.size(), 18, "6 rows of 3 desks")
	check_eq(seats, 36, "36 seats")
	var screen := (interior.get_node("ProjectorScreen/Surface") as ColorRect).get_global_rect()
	var board := (interior.get_node("Whiteboard/Board") as ColorRect).get_global_rect()
	check(screen.end.y <= -144.0 and board.end.y <= -144.0, "The screen and the whiteboard are on the front wall")
	check(board.position.x > screen.end.x, "with the one whiteboard right of the screen")

	var space := interior.get_world_2d().direct_space_state
	var spawn := facade.spawn_point(&"front_door")
	check(spawn != null and _free_box(space, spawn.global_position), "The front door spawn is clear of walls and desks")
	check_eq(facade.exits.size(), 2, "Two doors")
	for door in facade.exits:
		check(door.target_level == &"level_toa_c_f1" and door.target_spawn == &"clc_door" and door.prompt == "Ra sảnh", "%s leads out to the CLC door of the T1 lobby" % door.name)
		check(door.global_position.x < -100.0, "%s is on the corridor wall (left)" % door.name)
		var stand := Vector2(-104, door.global_position.y)
		check(_free_box(space, stand) and stand.distance_to(door.global_position) <= REACH, "%s can be reached from the floor" % door.name)
	check(facade.exits[0].global_position.y < -80.0 and facade.exits[1].global_position.y > 112.0, "one at the front, one at the back")
	check(_free_box(space, Vector2(32, 20)), "The aisle between rows 3 and 4 is free")
	_check_chairs_sort_behind_players(interior, space)
	_check_seats(interior, space)
	interior.queue_free()
	await ticks(1)


## The chairs are sprites (prop_class_chair_{back,front}_v01): students' seen from behind, the lecturer's from the
## front, each standing on its ground line (a desk's front + 14, the lecturer's at y -132).
## Chairs are walk-through, and a Y-sorted player is drawn in front of a node whose origin is above its own. The
## player sorts by its origin, which its collision box (GF-08: a strip at the feet, 1 px above the origin to 7 below)
## keeps off the desks and walls, so a chair must sort above every place a player can stand at it: no free position
## of the real box lies above a chair's origin within a seat's depth, while the seat itself is free to stand on.
func _check_chairs_sort_behind_players(interior: Node, space: PhysicsDirectSpaceState2D) -> void:
	var player := (load(PLAYER) as PackedScene).instantiate()
	var foot := player.get_node("CollisionShape2D") as CollisionShape2D
	var foot_shape := foot.shape
	var foot_offset := foot.position
	player.free()
	var chairs: Array[Node2D] = [interior.get_node("World/Teacher/Chair") as Node2D]
	var grounds: Array[float] = [-132.0]
	for desk: Node2D in interior.get_node("World/Desks").get_children():
		for chair in desk.get_children():
			if chair.name.begins_with("Chair"):
				chairs.append(chair as Node2D)
				grounds.append(desk.global_position.y + 14.0)
	var wrong_art := 0
	var drawn_over := 0
	for i in chairs.size():
		var chair := chairs[i]
		var sprite := chair.get_node("Sprite") as Sprite2D
		var art := "front" if i == 0 else "back"
		var box := Rect2(sprite.global_position + sprite.offset, sprite.texture.get_size())
		if sprite.texture.resource_path != "res://assets/interiors/toa_c/prop_class_chair_%s_v01.png" % art \
				or sprite.centered or box.size != Vector2(16, 20) or box.end.y != grounds[i] \
				or box.get_center().x != chair.global_position.x:
			wrong_art += 1
		var at := chair.global_position
		var above_free := false
		for dy in range(1, int(PLAYER_BOX.y) + 1):
			above_free = above_free or _free_shape(space, foot_shape, at - Vector2(0, dy) + foot_offset)
		if above_free or not _free_shape(space, foot_shape, Vector2(at.x, grounds[i] - 2.0) + foot_offset):
			drawn_over += 1
	check_eq(chairs.size(), 37, "36 student chairs and the lecturer's")
	check_eq(wrong_art, 0, "Students' chairs are drawn from behind and the lecturer's from the front, 16x20, on their ground lines")
	check_eq(drawn_over, 0, "A player standing at any chair is drawn in front of it, never under its seat")


## C3: the 36 seats you sit on (ClassroomPlaces) match the chairs, row by row from the front, left to right. A seated
## body stands between its desk and its chair in the Y-sort (the backrest hides its lower body); the E spot in front
## of each chair (a MinigameEntry of the classroom, no hint icon) is on free floor. The facade names the crowd of NPCs.
func _check_seats(interior: Node, space: PhysicsDirectSpaceState2D) -> void:
	var places: ClassroomPlaces = load("res://data/minigames/classroom/classroom_places.tres")
	var facade := interior.get_node("LevelFacade") as LevelFacade
	check_eq(places.level_id, LEVEL, "The places belong to the classroom level")
	check_eq(places.seats.size(), 36, "36 seats in the places")
	check_eq(facade.minigame_entries.size(), 36, "and 36 seat entries")
	check(facade.classroom_crowd != null and facade.classroom_crowd.get_parent() == interior.get_node("World"), "The crowd of NPCs sits in the Y-sorted World")
	var index := 0
	var wrong := 0
	for desk: Node2D in interior.get_node("World/Desks").get_children():
		for side in [&"ChairLeft", &"ChairRight"]:
			var chair := desk.get_node(NodePath(side)) as Node2D
			var seat := places.seats[index]
			var entry := facade.minigame_entries[index] if index < facade.minigame_entries.size() else null
			if seat.x != chair.global_position.x or seat.y <= desk.global_position.y or seat.y >= chair.global_position.y \
					or entry == null or entry.game_id != &"classroom" or entry.court_id != ClassroomPlaces.seat_id(index) \
					or entry.global_position != seat + places.stand_offset or entry.show_hint or entry.prompt != "Ngồi vào chỗ" \
					or not _free_box(space, entry.global_position):
				wrong += 1
			index += 1
	check_eq(wrong, 0, "Each seat sits behind its desk and before its chair, with its E spot on free floor in front")


func _test_campus_door() -> void:
	var campus := (load(CAMPUS) as PackedScene).instantiate() as Node2D
	root.add_child(campus)
	for i in 3:
		await physics_frame
	var facade := campus.get_node("LevelFacade") as LevelFacade
	var door := facade.exit_to(LEVEL)
	check(door != null and door.target_level == &"level_toa_c_f1" and door.target_spawn == &"entrance", "The campus door leads into the Tòa C T1 lobby")
	check(door != null and door.leads_to.has(LEVEL), "and on to the classroom, so guidance points at it")
	check(door != null and door.prompt == "Vào Tòa C" and door.subject_id == &"door_toa_c_classroom", "with its prompt and its meeting-spot ID")
	var spawn := facade.spawn_point(&"toa_c_door")
	check(spawn != null, "The campus has a toa_c_door spawn")
	if door == null or spawn == null:
		campus.queue_free()
		await ticks(1)
		return
	var space := campus.get_world_2d().direct_space_state
	check(_free_box(space, spawn.global_position), "The spawn is clear of walls")
	var point := PhysicsPointQueryParameters2D.new()
	point.position = door.global_position
	point.collision_mask = WALLS
	check(space.intersect_point(point, 1).is_empty(), "The door stands in the lobby opening, not in a wall")
	check(spawn.global_position.distance_to(door.global_position) <= REACH, "and is within reach of its spawn")
	var lobby := campus.get_node("World/Locations/ToaCDoor") as Node2D
	check(lobby.global_position.distance_to(door.global_position) <= 24.0, "next to the 'Lối vào Tòa C' place")
	campus.queue_free()
	await ticks(1)


func _test_shell() -> void:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	root.add_child(game)
	current_scene = game
	await ticks(3)
	var host := game.level_host
	check(host.find_level(LEVEL) != null, "The shell lists the classroom")
	var facade := host.enter(LEVEL, &"front_door")
	await ticks(3)
	check(facade != null and facade.level_id == LEVEL, "The door enters the classroom")
	if facade == null:
		game.queue_free()
		await ticks(1)
		return
	check_eq(facade.player.global_position, facade.spawn_point(&"front_door").global_position, "The player stands at the front door")
	check(facade.camera.is_current(), "The classroom's camera is current")
	check(game.gameplay.player == facade.player and game.gameplay.locations == facade.locations, "Gameplay is bound to the classroom")
	check(game.net.level_id == LEVEL and game.net.away, "The client reports the classroom")
	var campus := host.enter(&"level_campus", &"toa_c_door")
	await ticks(3)
	check(campus != null and campus.level_id == &"level_campus", "Going out returns to the campus")
	check_eq(campus.player.global_position, campus.spawn_point(&"toa_c_door").global_position, "at the Tòa C door")
	check_eq(game.net.level_id, &"", "and the client reports the campus again")
	game.queue_free()
	await ticks(2)


func _near(a: Vector2, b: Vector2, slack: float = 2.0) -> bool:
	return a.distance_to(b) <= slack


func _test_members() -> void:
	var server := NetTestSupport.start_server(self)
	var a: Dictionary = NetTestSupport.make_client(self, "A")
	var b: Dictionary = NetTestSupport.make_client(self, "B")
	var net_a := a.net as NetClient
	var net_b := b.net as NetClient
	for net: NetClient in [net_a, net_b]:
		net.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_a.is_online() and net_b.is_online()), "Two clients connect")
	check(await NetTestSupport.login(self, a, "Minh Khoa") and await NetTestSupport.login(self, b, "Bao Ngoc"), "and log in")
	net_a.join("Minh Khoa", RoomRules.PUBLIC_CODE)
	net_b.join("Bao Ngoc", RoomRules.PUBLIC_CODE)
	var a_id := net_a.api.get_unique_id()
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_b.room != null and net_b.room.player_node(a_id) != null), "B sees A in the room")
	var on_server := server.lobby.room(RoomRules.PUBLIC_CODE).player_node(a_id)
	var presence := LevelPresence.new()
	root.add_child(presence)
	presence.bind(net_b, LEVEL)

	var entry := Vector2(-96, -120)
	(a.player as Node2D).position = entry
	net_a.set_level(LEVEL)
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.level_id == LEVEL), "The server knows A is in the classroom")
	check(_near(on_server.net_position, entry), "A starts at the front door on the server")
	var seat := Vector2(-16, -52)
	(a.player as Node2D).position = seat
	check(await NetTestSupport.wait_until(self, func() -> bool: return _near(on_server.net_position, seat)), "and walks to a seat")
	check(await NetTestSupport.wait_until(self, func() -> bool: return presence.proxy_of(a_id) != null), "B's classroom draws A")
	check(await NetTestSupport.wait_until(self, func() -> bool: return _near(presence.proxy_of(a_id).position, seat)), "at A's seat")
	(a.player as Node2D).position = Vector2(-500, 400)
	check(await NetTestSupport.wait_until(self, func() -> bool: return _near(on_server.net_position, Vector2(-112, 160))), "The server keeps A on the classroom floor")
	net_a.set_level(&"")
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.level_id == &"" and presence.proxy_of(a_id) == null), "A leaves the classroom and its proxy goes")
	presence.free()
	NetTestSupport.cleanup(server, [a, b])
	await ticks(2)
