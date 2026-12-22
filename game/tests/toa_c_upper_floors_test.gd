extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/toa_c_upper_floors_test.gd
## PD-090: Tòa C tầng 2 and tầng 3 as levels. Each is listed in the shell and shared (its box is the walkable floor, its
## entry the stair A spawn); its stairs lead to levels and spawns that exist and pair up with the stair they land on;
## every spawn stands clear of walls and props, out of reach of the doors; a player-sized walk from stair A reaches every
## spawn and every door, both 64 px corridors past their planters and benches, both ends of the wing and the tower B
## floor, while the courtyard, the view over the fish-pond yard, the atrium and the flights of towers B and C stay
## closed; the stair markers and the atrium columns stand where they should, the lobby's furniture in mirrored pairs;
## the camera follows the player inside the drawn floor.
## The shell climbs campus -> T1 -> T2 -> T3 by stair A and comes back down by stair B, climbs again by stair C from
## the café door (owner, chat 2026-12-05) and comes back down by it, and guidance from a floor points down stair A. On
## every floor the clock names it ("Tòa C tầng 2"), on the campus it does not and the clock shrinks back, and it
## hides with the rest of the top HUD under a menu (improvement review item 9). On the server a member who arrives on
## T2 by stair B is placed where it stands.

const GAME_SCENE := "res://scenes/main/game.tscn"
const WALLS := 2
## The player's collision box (scenes/player/player.tscn) and the sum of the interaction reaches (player 18, door 14).
const PLAYER_BOX := Vector2(13, 14)
const REACH := 32.0
## The floor art (toa_c_fN_ground_v01) and its walkable band between the north wall and the south wall top.
const DRAWN := Rect2(0, 0, 1632, 368)
const WALK := Rect2(6, 80, 1620, 272)
const STEP := 4.0
## The lobby's west and east edges (x); the entrance axis runs down its middle.
const LOBBY := Vector2(384, 704)
## Per floor: name, its stair doors in order (exits[0] first), the marker props by kind, the flights of towers B and C.
const FLOORS := {
	&"level_toa_c_f2": {
		"name": "Tòa C tầng 2",
		"doors": ["StairADown", "StairAUp", "StairBDown", "StairBUp", "StairCDown", "StairCUp"],
		"markers": {"StairGateGreenDown": 3, "StairGateGreen": 3},
		"flights": [Vector2(1542, 200), Vector2(1598, 200), Vector2(34, 200), Vector2(94, 200)],
	},
	&"level_toa_c_f3": {
		"name": "Tòa C tầng 3",
		"doors": ["StairADown", "StairBDown", "StairCDown"],
		"markers": {"StairGateGreenDown": 3},
		"flights": [Vector2(1598, 200), Vector2(34, 200)],
	},
}


func run_tests() -> void:
	for level: StringName in FLOORS:
		_test_data(level)
		await _test_layout(level)
	await _test_shell_journey()
	await _test_server_placement()


func _scene(level: StringName) -> String:
	return "res://scenes/levels/toa_c/toa_c_%s.tscn" % String(level).trim_prefix("level_toa_c_")


func _test_data(level: StringName) -> void:
	var definition: LevelDefinition = load("res://data/levels/%s.tres" % level)
	check(definition.level_id == level and definition.display_name == FLOORS[level].name and not definition.keep_loaded, "%s is a level" % FLOORS[level].name)
	var shared: SharedLevels = load("res://data/net/shared_levels.tres")
	check(shared.is_shared(level), "and a shared one")
	check_eq(shared.bounds[level], WALK, "Its box is the walkable floor")
	var floor := (load(_scene(level)) as PackedScene).instantiate()
	check_eq(shared.entry(level), (floor.get_node("Spawns/stair_a") as Marker2D).position, "Its entry is the stair A spawn")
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


func _test_layout(level: StringName) -> void:
	var spec: Dictionary = FLOORS[level]
	var floor := (load(_scene(level)) as PackedScene).instantiate() as Node2D
	root.add_child(floor)
	for i in 3:
		await physics_frame
	var facade := floor.get_node("LevelFacade") as LevelFacade
	check_eq(facade.level_id, level, "The facade names %s" % level)
	check(facade.presence != null and facade.presence.get_parent() == floor.get_node("World"), "Members are drawn in the Y-sorted World")
	var shell := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	var host := shell.get_node("LevelHost") as LevelHost
	check(host.find_level(level) != null, "The shell lists the level")

	var space := floor.get_world_2d().direct_space_state
	var spawns := facade.spawns.get_children()
	check_eq(spawns.map(func(n: Node) -> String: return String(n.name)), ["stair_a", "stair_b", "stair_c"], "Three spawns: the head of each stair")
	for marker: Marker2D in spawns:
		check(WALK.has_point(marker.global_position) and _free_box(space, marker.global_position), "Spawn %s is on the floor, clear of walls and props" % marker.name)
		for door in facade.exits:
			check(marker.global_position.distance_to(door.global_position) > REACH, "Spawn %s is out of reach of %s" % [marker.name, door.name])
	check_eq(facade.exits.map(func(d: LevelExit) -> String: return String(d.name)), spec.doors, "The stairs are its doors")
	for door in facade.exits:
		var target := host.find_level(door.target_level)
		check(target != null, "%s leads to a listed level" % door.name)
		if target == null:
			continue
		var other := target.scene.instantiate()
		var facade_other := other.get_node("LevelFacade") as LevelFacade
		check(facade_other.spawn_point(door.target_spawn) != null, "%s lands on a spawn that exists (%s)" % [door.name, door.target_spawn])
		var back := facade_other.exits.filter(func(d: LevelExit) -> bool: return d.target_level == level and d.target_spawn == door.target_spawn)
		check(back.size() == 1, "%s pairs up with the same stair on %s, which leads back here" % [door.name, door.target_level])
		other.free()
	var down := facade.exit_to(&"level_campus")
	check(down != null and down == facade.exits[0] and down.name == "StairADown" and down.prompt.begins_with("Xuống"), "The way out is down stair A")
	check_eq(facade.exit_to(&"level_toa_c_classroom"), down, "and so is the way to the classroom")

	# A player-sized walk from stair A: every spawn and every door is reached.
	var reached := _walk(space, facade.spawn_point(&"stair_a").global_position)
	for marker: Marker2D in spawns:
		check(_reaches(reached, marker.global_position, STEP * 1.5), "The walk reaches spawn %s" % marker.name)
	for door in facade.exits:
		check(_reaches(reached, door.global_position, REACH - 4.0), "The walk comes within reach of %s" % door.name)
	# Corridors 64 px wide (owner), the planters and benches against the parapets, both ends of the wing, tower B.
	for lane: Vector2 in [Vector2(120, 112), Vector2(946, 112), Vector2(1262, 104), Vector2(846, 320), Vector2(250, 320), Vector2(40, 328), Vector2(1576, 104), Vector2(40, 104)]:
		check(_free_box(space, lane) and _reaches(reached, lane, STEP * 1.5), "A player walks the corridor at %s" % lane)
	for lane: Vector2 in [Vector2(420, 200), Vector2(666, 200), Vector2(442, 228), Vector2(646, 228), Vector2(544, 96), Vector2(544, 290)]:
		check(_free_box(space, lane) and _reaches(reached, lane, STEP * 1.5), "A player walks around the atrium at %s" % lane)
	check(_reaches(reached, Vector2(1490, 200), STEP * 1.5), "The tower B floor links both corridors beside its flights")
	check(not _reaches(reached, Vector2(1000, 216), 24.0), "The courtyard, seen over the parapets, is closed")
	check(not _reaches(reached, Vector2(232, 216), 24.0), "and so is the view down onto the fish-pond yard (owner)")
	check(not _reaches(reached, Vector2(544, 194), 24.0), "and the atrium")
	for flight: Vector2 in spec.flights:
		check(not _reaches(reached, flight, 4.0), "The tower flight at %s is a wall: the door at its marker takes the player" % flight)

	# The markers: green bars at stair A and at the tower B flights; the cyan columns at the atrium corners.
	var props_by_kind := {}
	for prop in floor.get_node("World/Props").get_children():
		var kind := String(prop.name).rstrip("0123456789")
		props_by_kind[kind] = props_by_kind.get(kind, 0) + 1
	for kind: String in ["StairGateGreen", "StairGateGreenDown"]:
		check_eq(props_by_kind.get(kind, 0), spec.markers.get(kind, 0), "%d %s markers" % [spec.markers.get(kind, 0), kind])
	check_eq(props_by_kind.get("ColumnCyan", 0), 4, "Four cyan columns at the atrium corners")
	check_eq(props_by_kind.get("StudySet", 0), 4, "Four study sets, one beside each atrium column (owner)")
	# The lobby (x 384-704) is symmetric about the entrance axis (owner): each prop there has its mirror image.
	var lobby_props := floor.get_node("World/Props").get_children().filter(func(p: Node2D) -> bool:
		return p.position.x >= LOBBY.x and p.position.x <= LOBBY.y and not String(p.name).begins_with("StairGateGreen"))
	check(lobby_props.size() >= 8, "The lobby has its furniture and columns (%d)" % lobby_props.size())
	for prop: Node2D in lobby_props:
		var kind := String(prop.name).rstrip("0123456789")
		var mirror := Vector2(LOBBY.x + LOBBY.y - prop.position.x, prop.position.y)
		var twins := lobby_props.filter(func(p: Node2D) -> bool:
			return String(p.name).rstrip("0123456789") == kind and p.position.distance_to(mirror) <= 1.0)
		check(twins.size() == 1, "%s at %s has its mirror image across the lobby" % [prop.name, prop.position])
	for door in facade.exits:
		var nearest := INF
		for prop in floor.get_node("World/Props").get_children():
			if String(prop.name).begins_with("StairGateGreen"):
				nearest = minf(nearest, (prop as Node2D).global_position.distance_to(door.global_position))
		check(nearest < 12.0, "%s stands at a green marker" % door.name)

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


## Presses E on `door_name` of the current floor and checks where the player lands.
func _take(game: GameShell, door_name: String, level: StringName, spawn: StringName, what: String) -> void:
	var here := game.level_host.facade()
	var door: LevelExit = null
	if here != null:
		for d in here.exits:
			if d.name == door_name:
				door = d
	check(door != null, "%s is on %s" % [door_name, here.level_id if here != null else &"?"])
	if door == null:
		return
	door.interact(here.player)
	await through_door(game.scene_transition)
	var there := game.level_host.facade()
	check(there != null and there.level_id == level, what)
	check(there != null and there.player.global_position == there.spawn_point(spawn).global_position, "at its %s" % spawn)
	check(there != null and there.camera != null and there.camera.is_current(), "with the floor's camera")
	check_eq(game.net.level_id, level, "The client reports %s" % level)
	_check_place(game, (load("res://data/levels/%s.tres" % level) as LevelDefinition).display_name)


## The clock's floor line reads `place`, or is hidden when `place` is empty.
func _check_place(game: GameShell, place: String) -> void:
	var line := game.clock_panel.get_node("%Place") as Label
	if place.is_empty():
		check(not line.visible, "The clock names no floor on the campus")
	else:
		check(line.visible and line.text == place, "The clock names the floor: %s (%s)" % [place, line.text])


## Up stair A to the top floor, back down stair B, out to the campus.
func _test_shell_journey() -> void:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	root.add_child(game)
	current_scene = game
	await ticks(3)
	var campus := game.level_host.facade()
	_check_place(game, "")
	var door := campus.exit_to(&"level_toa_c_f3")
	check(door != null and door.name == "ToaCClassroomDoor", "On the campus, guidance to T3 points at the Tòa C door")
	door.interact(campus.player)
	await through_door(game.scene_transition)
	var t1 := game.level_host.facade()
	check(t1 != null and t1.level_id == &"level_toa_c_f1", "The Tòa C door enters the T1 lobby")
	_check_place(game, "Tòa C tầng 1")
	check(t1 != null and t1.exit_to(&"level_toa_c_f3") != null and t1.exit_to(&"level_toa_c_f3").name == "StairA", "and guidance to T3 points at stair A")
	await _take(game, "StairA", &"level_toa_c_f2", &"stair_a", "Stair A climbs to T2")
	check(game.clock_panel.visible, "The clock shows while exploring")
	check(game.gameplay.modes.request(ModeController.Mode.MENU), "A menu opens")
	await ticks(1)
	check(not game.clock_panel.visible, "and the clock with its floor line hides under it")
	game.gameplay.modes.release(ModeController.Mode.MENU)
	await ticks(1)
	check(game.clock_panel.visible and (game.clock_panel.get_node("%Place") as Label).text == "Tòa C tầng 2", "and comes back with it")
	await _take(game, "StairAUp", &"level_toa_c_f3", &"stair_a", "and on to T3")
	await _take(game, "StairBDown", &"level_toa_c_f2", &"stair_b", "Stair B goes down to T2")
	await _take(game, "StairBDown", &"level_toa_c_f1", &"stair_b", "and on to T1")
	var floor := game.level_host.facade()
	if floor != null:
		floor.exit_to(&"level_campus").interact(floor.player)
		await through_door(game.scene_transition)
	campus = game.level_host.facade()
	check(campus != null and campus.level_id == &"level_campus", "and the main entrance leads out to the campus")
	_check_place(game, "")
	await ticks(1)
	check_eq(game.clock_panel.size.y, game.clock_panel.get_combined_minimum_size().y, "and the clock shrinks back to its lines")
	# Stair C from the café door (owner): up to T3 and back down to T1.
	var cafe: LevelExit = null
	if campus != null:
		for d in campus.exits:
			if d.name == "ToaCCafeDoor":
				cafe = d
	check(cafe != null, "The campus has the café door of Tòa C")
	if cafe != null:
		cafe.interact(campus.player)
		await through_door(game.scene_transition)
		await _take(game, "StairC", &"level_toa_c_f2", &"stair_c", "Stair C climbs from the tower C street door to T2")
		await _take(game, "StairCUp", &"level_toa_c_f3", &"stair_c", "and on to T3")
		await _take(game, "StairCDown", &"level_toa_c_f2", &"stair_c", "Stair C goes down to T2")
		await _take(game, "StairCDown", &"level_toa_c_f1", &"stair_c", "and on to T1")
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

	var level := &"level_toa_c_f2"
	var shared: SharedLevels = load("res://data/net/shared_levels.tres")
	var entry := shared.entry(level)
	var stair_b := Vector2(1570, 300)  # the stair_b spawn: A comes up tower B
	(a.player as Node2D).position = stair_b
	net_a.set_level(level)
	check(await NetTestSupport.wait_until(self, func() -> bool: return on_server.level_id == level), "The server knows A is on T2")
	check(await NetTestSupport.wait_until(self, func() -> bool: return not _near(on_server.net_position, entry)), "and takes A's first position there")
	check(_near(on_server.net_position, stair_b), "where A stands, at the head of stair B: not slid there from stair A")
	NetTestSupport.cleanup(server, [a])
	await ticks(2)
