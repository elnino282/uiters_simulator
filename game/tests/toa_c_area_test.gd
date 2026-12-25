extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/toa_c_area_test.gd
## The Tòa C area on the real main scene (PD-026): the generated draft is hidden; the v02 art is a base layer under the
## player plus Y-sorted upper sprites (16 px strips along the long axis, rows on the west end of the west block); the
## building keeps the Phase 01 footprint collision; the lobby entrance is free, reachable and registered; the two other
## ways into Tòa C (owner, chat 2026-12-05: opposite the café at the east end, from the football pitch side behind the
## lobby) stand on free ground with their spawns in reach and are walked to from the main door; and players in front of
## the north face, at the entrance, beside the west end and behind the building sort on the right side of the pixels
## that actually cover them.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const ART := "res://assets/campus/buildings/uit_building_c_v02.png"
const PROPS := "res://assets/campus/toa_c/uit_building_c_props_v02.png"
const WORLD_LAYER := 2
const PLAYER_BOX := Vector2(13, 14)
const MANNEQUIN := Vector2(16, 24)
## Building pivot (building_sprites.json of building_02) and the facade axes (building_c_geometry_v01.json).
const PIVOT := Vector2(43, -1375)
const LONG_AXIS := Vector2(-0.72345, -0.69038)
const FRONT_NORMAL := Vector2(-0.69038, 0.72345)
const STRIPS := 70
const WEST_ROWS := 8
## v (along FRONT_NORMAL) of the lobby's north face, where the entrance openings are.
const LOBBY_FRONT_V := -1238.0
## Phase 01 footprint of building_02 in this frame (footprint_layout_bbox_px of the geometry JSON).
const FOOTPRINT_BOX := Rect2(Vector2(-407.0, -2245.0), Vector2(899.7, 870.1))
## Ground points of the review mannequins (review_c_v02.py): in front of the north wing, beside the west end, behind
## the south wing.
const IN_FRONT := Vector2(-66, -1741)
const BESIDE_WEST := Vector2(459, -1412)
const BEHIND := Vector2(141, -1886)

var main: Node2D
var art: Image


func run_tests() -> void:
	var scene := (load(MAIN_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await ticks(3)
	main = scene as Node2D
	art = (load(ART) as Texture2D).get_image()
	_test_draft_hidden()
	_test_layers()
	_test_sort_around_the_building()
	_test_collision()
	_test_locations()
	_test_paths_are_clear()
	_test_side_doors()
	_test_imports()
	check(true, "Ran to the end")
	current_scene.queue_free()
	await ticks(1)


func _toa_c() -> Node2D:
	return main.get_node("World/ToaC") as Node2D


func _uppers() -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	for child in _toa_c().get_children():
		if child is Sprite2D and String(child.name).begins_with("Upper"):
			out.append(child as Sprite2D)
	return out


func _test_draft_hidden() -> void:
	var draft := main.get_node("World/BuildingArt/building_02") as Sprite2D
	check(not draft.visible, "The generated Tòa C draft is hidden")


func _test_layers() -> void:
	var set := _toa_c()
	check(set.y_sort_enabled, "World/ToaC sorts with the player")
	var base := set.get_node("Base") as Sprite2D
	check_eq(base.texture.resource_path, ART, "Base uses the v02 atlas")
	check_eq(base.position, PIVOT, "Base sits at the building pivot")
	check(base.region_enabled and not base.centered, "Base is an atlas region with a top-left offset")
	var apron := set.get_node("Apron") as Polygon2D
	check(base.z_index < 0, "Base is drawn under the player")
	check(apron.z_index < base.z_index, "The apron draws under the building")
	check_eq(apron.texture.resource_path, PROPS, "The apron uses the props atlas")
	check(apron.uv == apron.polygon, "Apron clipping preserves the pixel grid")
	check(not Geometry2D.is_point_in_polygon(apron.to_local(Vector2(458, -1386)), apron.polygon),
		"No apron overhang on the east lawn")
	var counts := {"UpperS": 0, "UpperW": 0}
	var strip_pivots: Array[Vector2] = []
	for upper in _uppers():
		check_eq(upper.texture.resource_path, ART, "%s uses the v02 atlas" % upper.name)
		check_eq(upper.z_index, 0, "%s sorts with the player" % upper.name)
		check(upper.region_enabled and not upper.centered, "%s is an atlas region" % upper.name)
		for key in ["UpperS", "UpperW"]:
			if String(upper.name).begins_with(key):
				counts[key] += 1
				if key == "UpperS":
					strip_pivots.append(upper.position)
				break
	check_eq(counts["UpperS"], STRIPS, "%d strips along the long axis" % STRIPS)
	check_eq(counts["UpperW"], WEST_ROWS, "%d rows on the west end" % WEST_ROWS)
	strip_pivots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.dot(LONG_AXIS) < b.dot(LONG_AXIS))
	var ordered := true
	for i in range(1, strip_pivots.size()):
		ordered = ordered and strip_pivots[i].dot(LONG_AXIS) > strip_pivots[i - 1].dot(LONG_AXIS)
	check(ordered, "Strip pivots step along the long axis")
	for p in strip_pivots:
		check(FOOTPRINT_BOX.grow(16.0).has_point(p), "Strip pivot %s lies on the building" % p)
	var whole := PackedStringArray()
	for node in set.find_children("*", "CanvasItem", true, false):
		var item := node as Node2D
		if item != null and item.global_position != item.global_position.round():
			whole.append(String(item.get_path()))
		if node is Sprite2D and (node as Sprite2D).offset != (node as Sprite2D).offset.round():
			whole.append(String(node.get_path()) + " offset")
	check_eq(whole, PackedStringArray(), "Every Tòa C node sits on whole pixels")


## Upper sprites with an opaque pixel inside a 16x24 player standing at `ground`.
func _covering(ground: Vector2) -> Array[Sprite2D]:
	var player := Rect2(ground - Vector2(MANNEQUIN.x / 2.0, MANNEQUIN.y - 1.0), MANNEQUIN)
	var out: Array[Sprite2D] = []
	for upper in _uppers():
		var rect := Rect2(upper.position + upper.offset, upper.region_rect.size)
		var overlap := rect.intersection(player)
		if overlap.size.x <= 0.0 or overlap.size.y <= 0.0:
			continue
		var hit := false
		for y in range(int(overlap.position.y), int(overlap.end.y)):
			for x in range(int(overlap.position.x), int(overlap.end.x)):
				var src := upper.region_rect.position + Vector2(x, y) - rect.position
				if art.get_pixel(int(src.x), int(src.y)).a > 0.5:
					hit = true
					break
			if hit:
				break
		if hit:
			out.append(upper)
	return out


func _test_sort_around_the_building() -> void:
	var anchors := (main.get_node("World/Locations") as CampusLocations)
	var door := anchors.get_location_anchor(&"loc_toa_c_door").global_position
	for case in [[door, "at the lobby entrance"], [IN_FRONT, "in front of the north wing"],
			[BESIDE_WEST, "beside the west end"]]:
		var ground: Vector2 = case[0]
		var covering := _covering(ground)
		var wrong := PackedStringArray()
		for upper in covering:
			if upper.position.y >= ground.y:
				wrong.append(String(upper.name))
		check_eq(wrong, PackedStringArray(), "A player %s is drawn over every Tòa C sprite that overlaps them" % case[1])
	var behind := _covering(BEHIND)
	check(behind.size() > 0, "Tòa C covers a player standing behind the south wing")
	var drawn_under := PackedStringArray()
	for upper in behind:
		if upper.position.y <= BEHIND.y:
			drawn_under.append(String(upper.name))
	check_eq(drawn_under, PackedStringArray(), "A player behind the building is drawn under every sprite that covers them")


func _test_collision() -> void:
	var body := main.get_node("Phase02/Buildings/building_02/Adjust/Collision") as CollisionObject2D
	check_eq(body.collision_layer, WORLD_LAYER, "Tòa C keeps its footprint collision on the world layer")
	var poly := body.get_node("Footprint0") as CollisionPolygon2D
	var box := Rect2()
	for i in poly.polygon.size():
		var p: Vector2 = poly.global_transform * poly.polygon[i]
		box = Rect2(p, Vector2.ZERO) if i == 0 else box.expand(p)
	check(absf(box.position.x - FOOTPRINT_BOX.position.x) <= 2.0 and absf(box.end.x - FOOTPRINT_BOX.end.x) <= 2.0
			and absf(box.position.y - FOOTPRINT_BOX.position.y) <= 2.0 and absf(box.end.y - FOOTPRINT_BOX.end.y) <= 2.0,
			"The collision matches the Phase 01 footprint within 2 px (%s)" % box)


func _test_locations() -> void:
	var locations := main.get_node("World/Locations") as CampusLocations
	check(locations.get_location_ids().has(&"loc_toa_c_door"), "The Tòa C entrance is a campus location")
	var door := locations.get_location_anchor(&"loc_toa_c_door").global_position
	var query := PhysicsPointQueryParameters2D.new()
	query.position = door
	query.collision_mask = WORLD_LAYER
	check_eq(main.get_world_2d().direct_space_state.intersect_point(query).size(), 0,
			"The entrance point is free ground, outside the building")
	var v := door.dot(FRONT_NORMAL)
	check(v > LOBBY_FRONT_V and v - LOBBY_FRONT_V <= 24.0, "The entrance point is just in front of the lobby's north face")


func _test_paths_are_clear() -> void:
	var locations := main.get_node("World/Locations") as CampusLocations
	var door := locations.get_location_anchor(&"loc_toa_c_door").global_position
	# from the walkway in front of the north face straight up to the lobby opening
	_walk([door + FRONT_NORMAL * 36.0, door], "lobby entrance")
	# from the east part of the forecourt, past the front of the stair tower
	_walk([door + FRONT_NORMAL * 40.0 + LONG_AXIS * 70.0, door + FRONT_NORMAL * 40.0, door], "lobby entrance from the east")
	# The north wing meets the lobby beside Bin0. Use the player's foot collider in the narrow gap.
	var player := main.get_node("World/Player") as CharacterBody2D
	var wing := Vector2(-164, -1830)
	var corner := Vector2(-207, -1873)
	check(not player.test_move(Transform2D(0, wing), corner - wing), "Walk past the bin towards the lobby")
	check(not player.test_move(Transform2D(0, corner), wing - corner), "Walk back along the north wing")
	_walk([corner, door], "lobby entrance from the north wing")
	check(player.test_move(Transform2D(0, wing), -FRONT_NORMAL * 24.0), "The north wing wall still blocks entry")


## Both tower doors and the back door behind the lobby.
func _test_side_doors() -> void:
	var space := main.get_world_2d().direct_space_state
	var facade := main.get_node("LevelFacade") as LevelFacade
	var east_tower := Vector2(-335.6, -2170.0)   # building_c_geometry_v01 stair_towers[2], the café end
	var cafe := Vector2(-492, -2278)               # CafeVoiDoor, the Canteen's location trigger
	var back_opening := Vector2(-87.9, -2079.9)    # uit_building_c_landmarks_v01 south_exit
	var reached := _flood(space, facade.spawn_point(&"toa_c_door").global_position, Rect2(-720, -2520, 1200, 1200))
	for way: Array in [["ToaCCafeDoor", &"street_c", &"toa_c_cafe_door", east_tower, "the café door at the east tower"],
			["ToaCTowerBDoor", &"street_b", &"toa_c_tower_b_door", Vector2(317, -1454), "the side entrance by Tòa E"],
			["ToaCBackDoor", &"torii", &"toa_c_back_door", back_opening, "the back door behind the lobby"]]:
		var door := main.get_node("World/" + way[0]) as LevelExit
		check(door != null and facade.exits.has(door), "%s is a campus door" % way[4])
		if door == null:
			continue
		check(door.target_level == &"level_toa_c_f1" and door.target_spawn == way[1] and door.prompt == "Vào Tòa C", "%s leads into T1 at %s" % [way[4], way[1]])
		check(door.leads_to.has(&"level_toa_c_f2") and door.leads_to.has(&"level_toa_c_f3"), "and on to the upper floors")
		check(door.global_position.distance_to(way[3]) <= 48.0, "%s stands by its opening" % way[4])
		var point := PhysicsPointQueryParameters2D.new()
		point.position = door.global_position
		point.collision_mask = WORLD_LAYER
		check(space.intersect_point(point, 1).is_empty(), "%s is on free ground, not in a wall" % way[4])
		var spawn := facade.spawn_point(way[2])
		check(spawn != null, "The campus has a %s spawn" % way[2])
		if spawn == null:
			continue
		var box := RectangleShape2D.new()
		box.size = PLAYER_BOX
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = box
		query.transform = Transform2D(0.0, spawn.global_position)
		query.collision_mask = WORLD_LAYER
		check(space.intersect_shape(query, 1).is_empty(), "The %s spawn is clear of walls" % way[2])
		check(spawn.global_position.distance_to(door.global_position) <= 32.0, "and within reach of its door")
		check(_near_cell(reached, spawn.global_position, 12.0), "A player walks there from the main Tòa C door")
	var cafe_door := main.get_node("World/ToaCCafeDoor") as Node2D
	check(cafe_door != null and cafe_door.global_position.distance_to(cafe) < east_tower.distance_to(cafe), "The café door faces the café: nearer to it than the tower is")
	check_eq(facade.exit_to(&"level_toa_c_f1"), main.get_node("World/ToaCClassroomDoor"), "Guidance into Tòa C still points at the main door")


const FLOOD_STEP := 8.0


## Grid points (FLOOD_STEP apart, inside `window`) a player box reaches from `start` without touching the world.
func _flood(space: PhysicsDirectSpaceState2D, start: Vector2, window: Rect2) -> Dictionary[Vector2, bool]:
	var box := RectangleShape2D.new()
	box.size = PLAYER_BOX
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.collision_mask = WORLD_LAYER
	var seen: Dictionary[Vector2, bool] = {}
	var first := window.position + ((start - window.position) / FLOOD_STEP).round() * FLOOD_STEP
	var todo: Array[Vector2] = [first]
	seen[first] = true
	while not todo.is_empty():
		var cell: Vector2 = todo.pop_back()
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var next := cell + d * FLOOD_STEP
			if seen.has(next) or not window.has_point(next):
				continue
			query.transform = Transform2D(0.0, next)
			if space.intersect_shape(query, 1).is_empty():
				seen[next] = true
				todo.append(next)
	return seen


func _near_cell(reached: Dictionary[Vector2, bool], at: Vector2, within: float) -> bool:
	for cell: Vector2 in reached:
		if cell.distance_to(at) <= within:
			return true
	return false


func _walk(points: Array[Vector2], label: String) -> void:
	var space := main.get_world_2d().direct_space_state
	var box := RectangleShape2D.new()
	box.size = PLAYER_BOX
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.collision_mask = WORLD_LAYER
	for index in points.size() - 1:
		query.transform = Transform2D(0.0, points[index])
		query.motion = points[index + 1] - points[index]
		check_eq(space.cast_motion(query)[0], 1.0,
				"The way to the %s from %s to %s is clear" % [label, points[index].round(), points[index + 1].round()])


func _test_imports() -> void:
	for path in [ART, PROPS]:
		var text := FileAccess.get_file_as_string(path + ".import")
		check(text.contains("compress/mode=0"), "%s is imported lossless" % path.get_file())
		check(text.contains("mipmaps/generate=false"), "%s has no mipmaps" % path.get_file())
