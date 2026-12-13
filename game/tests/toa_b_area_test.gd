extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/toa_b_area_test.gd
## The Tòa B area on the real main scene (PD-024): the generated draft is hidden, the v02 art is a base layer under
## the player plus one Y-sorted upper sprite per block at that block's ground pivot, the building keeps the Phase 01
## footprint collision, and the convex door, stage court and plaza lobby are reachable.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const ART := "res://assets/campus/buildings/uit_building_b_v03.png"
const PROPS := "res://assets/campus/toa_b/uit_building_b_props_v02.png"
const BIKES := "res://assets/campus/toa_b/uit_motorbike_v01.png"
const WORLD_LAYER := 2
const PLAYER_BOX := Vector2(13, 14)
## Arc of Tòa B in game px (building_b_geometry_v01.json).
const CENTER := Vector2(-778.19, -1831.38)
const R_OUT := 379.52
const R_IN := 191.75
## Building pivot and, per block, the front-most footprint point (uit_building_b_v03.atlas.json; the regions are identical to v02).
const PIVOT := Vector2(-871, -1450)
const BLOCK_PIVOTS: Array[Vector2] = [Vector2(-758, -1452), Vector2(-778, -1452), Vector2(-936, -1486),
		Vector2(-1077, -1598), Vector2(-1151, -1762), Vector2(-962, -1886)]
## Phase 01 footprint of building_06 in this frame (uit_building_b_footprint_v01.json source).
const FOOTPRINT_BOX := Rect2(Vector2(-1158.22, -2093.99), Vector2(574.57, 644.05))

var main: Node2D


func run_tests() -> void:
	var scene := (load(MAIN_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await ticks(3)
	main = scene as Node2D
	_test_draft_hidden()
	_test_layers()
	_test_collision()
	_test_locations()
	_test_paths_are_clear()
	_test_stage_court()
	_test_imports()
	check(true, "Ran to the end")
	current_scene.queue_free()
	await ticks(1)


func _test_draft_hidden() -> void:
	var draft := main.get_node("World/BuildingArt/building_06") as Sprite2D
	check(not draft.visible, "The generated Tòa B draft is hidden")


func _test_layers() -> void:
	var set := main.get_node("World/ToaB") as Node2D
	check(set.y_sort_enabled, "World/ToaB sorts with the player")
	check((main.get_node("World") as Node2D).y_sort_enabled, "World is Y-sorted")
	var base := set.get_node("Base") as Sprite2D
	check_eq(base.texture.resource_path, ART, "Base uses the v02 atlas")
	check(base.z_index < 0, "Base is drawn under the player")
	check_eq(base.position, PIVOT, "Base sits at the building pivot")
	check(base.region_enabled and not base.centered, "Base is an atlas region with a top-left offset")
	for index in BLOCK_PIVOTS.size():
		var upper := set.get_node("UpperB%d" % (index + 1)) as Sprite2D
		check_eq(upper.texture.resource_path, ART, "Upper block %d uses the v02 atlas" % (index + 1))
		check_eq(upper.z_index, 0, "Upper block %d sorts with the player" % (index + 1))
		check_eq(upper.position, BLOCK_PIVOTS[index], "Upper block %d sits at its ground pivot" % (index + 1))
		check(upper.region_enabled and not upper.centered, "Upper block %d is an atlas region" % (index + 1))
		var a := rad_to_deg((upper.position - CENTER).angle())
		check(upper.position.distance_to(CENTER) >= R_IN - 1.0 and upper.position.distance_to(CENTER) <= R_OUT + 1.0,
				"Upper block %d pivot lies on the building ring (%.1f°)" % [index + 1, a])
	for decal in ["Apron", "Steps"]:
		var sprite := set.get_node(decal) as Sprite2D
		check(sprite.z_index < 0, "%s is drawn under the player" % decal)
		check_eq(sprite.texture.resource_path, PROPS, "%s uses the props atlas" % decal)
	var whole := PackedStringArray()
	for node in set.find_children("*", "CanvasItem", true, false):
		if node is CollisionShape2D:
			continue
		var item := node as Node2D
		if item != null and item.global_position != item.global_position.round():
			whole.append(String(item.get_path()))
		if node is Sprite2D and (node as Sprite2D).offset != (node as Sprite2D).offset.round():
			whole.append(String(node.get_path()) + " offset")
	check_eq(whole, PackedStringArray(), "The Tòa B drawing anchors sit on whole pixels")


func _test_collision() -> void:
	var body := main.get_node("Phase02/Buildings/building_06/Adjust/Collision") as CollisionObject2D
	check_eq(body.collision_layer, WORLD_LAYER, "Tòa B keeps its footprint collision on the world layer")
	var poly := body.get_node("Footprint0") as CollisionPolygon2D
	var box := Rect2()
	for i in poly.polygon.size():
		var p: Vector2 = poly.global_transform * poly.polygon[i]
		box = Rect2(p, Vector2.ZERO) if i == 0 else box.expand(p)
	check(absf(box.position.x - FOOTPRINT_BOX.position.x) <= 2.0 and absf(box.end.x - FOOTPRINT_BOX.end.x) <= 2.0
			and absf(box.position.y - FOOTPRINT_BOX.position.y) <= 2.0 and absf(box.end.y - FOOTPRINT_BOX.end.y) <= 2.0,
			"The collision matches the Phase 01 footprint within 2 px (%s)" % box)
	for planter in ["PlanterRight", "PlanterLeft"]:
		var p := main.get_node("World/ToaB/" + planter) as StaticBody2D
		check_eq(p.collision_layer, WORLD_LAYER, "%s blocks the player" % planter)
		check((p.get_node("Footprint") as CollisionPolygon2D).polygon.size() >= 3, "%s has a footprint" % planter)
	for i in 4:
		var bike := main.get_node("World/ToaB/Bike%d" % i) as StaticBody2D
		check_eq(bike.collision_layer, WORLD_LAYER, "Bike%d blocks the player" % i)
		check_eq((bike.get_node("Sprite2D") as Sprite2D).texture.resource_path, BIKES, "Bike%d uses the motorbike sheet" % i)


func _test_locations() -> void:
	var locations := main.get_node("World/Locations") as CampusLocations
	var ids := locations.get_location_ids()
	check(ids.has(&"loc_toa_b_door"), "The convex door is a campus location")
	check(ids.has(&"loc_toa_b_lobby"), "The plaza lobby is a campus location")
	var door := locations.get_location_anchor(&"loc_toa_b_door").global_position
	var lobby := locations.get_location_anchor(&"loc_toa_b_lobby").global_position
	check(door.distance_to(CENTER) > R_OUT, "The door point stands outside the convex wall")
	check(lobby.distance_to(CENTER) < R_IN, "The lobby point stands in the plaza")


func _test_paths_are_clear() -> void:
	var locations := main.get_node("World/Locations") as CampusLocations
	var door := locations.get_location_anchor(&"loc_toa_b_door").global_position
	var lobby := locations.get_location_anchor(&"loc_toa_b_lobby").global_position
	# from the open grass south of the door, straight up to it
	_walk([door + Vector2(0, 90), door], "convex door")
	# around the landscaped court on the open north-east side, then to the lobby
	var outside := CENTER + Vector2.from_angle(deg_to_rad(285.0)) * (R_OUT + 70.0)
	_walk([outside, Vector2(-682, -2005), Vector2(-740, -1940), Vector2(-740, -1910),
			Vector2(-704, -1844), Vector2(-712, -1786), Vector2(-771, -1748), Vector2(-847, -1706), lobby], "plaza lobby")


func _test_stage_court() -> void:
	var court := main.get_node("World/ToaB/StageCourt") as Node2D
	var center := court.global_position
	check_eq(center, CENTER.round(), "The court and stairs share the building arc center at pixel precision")
	var stage := court.get_node("Ground/StageDeck") as Polygon2D
	check_eq(stage.global_position - center, Vector2(-5, -3), "The stage follows the model floor instead of the building arc center")
	var planted_rim := court.get_node("StageRim") as Node2D
	var planted_bed := court.get_node("Ground/PlantingBed") as Polygon2D
	check_eq(planted_bed.global_position - stage.global_position, Vector2(0, -4),
			"The planting is slightly farther towards the open end of the yard")
	check_eq(planted_rim.global_position, planted_bed.global_position,
			"The planted rim collision follows the planted bed")
	check_eq(planted_rim.global_rotation, planted_bed.global_rotation,
			"The rim collision turns with the hedge toward the east side of the stage")
	var stage_walk := court.get_node("Ground/StageWalk") as Polygon2D
	check_eq(stage_walk.global_position, stage.global_position, "The circular paving follows the stage center")
	check(absf(stage_walk.polygon[0].length() - 126.0) < 0.5, "The paved court reaches the model's 126 px stair foot")
	for angle: float in [0.0, 90.0, 180.0, 270.0]:
		var direction := Vector2.from_angle(deg_to_rad(angle))
		check(Geometry2D.is_point_in_polygon(direction * 123.0, stage_walk.polygon),
				"The circular paving is continuous around the stage")
	var side_path: Array[Vector2] = [center + Vector2(200, 289), center + Vector2(161, 224),
			center + Vector2(81, 77), center + Vector2(30, 65), stage.global_position]
	_walk(side_path, "sidewalk along the east wall to the stage")
	var landing_art := court.get_node("Ground/BuildingLanding") as Polygon2D
	var south_lip := landing_art.polygon[landing_art.polygon.size() >> 2]
	check(absf((south_lip - Vector2(-5, -3)).length() - 194.0) <= 0.2,
			"The middle of the landing follows the model stair arc")
	var circuit: Array[Vector2] = []
	for i in range(25):
		circuit.append(stage.global_position + Vector2.from_angle(TAU * float(i % 24) / 24.0) * 82.0)
	_walk(circuit, "ring walkway")
	_walk([center + Vector2(96, -174), center + Vector2(38, -112), center + Vector2(38, -80),
			center + Vector2(78, -24), center + Vector2(78, 16), center + Vector2(72, 42)],
			"ring walkway from the north-east approach")
	_walk([center + Vector2(-138, 54), center + Vector2(-107, 64), center + Vector2(-61, 34)],
			"ring walkway from the west side of the court")
	_walk([stage.global_position + Vector2(0, 90), stage.global_position], "stage from its curved steps")
	var box := RectangleShape2D.new()
	box.size = PLAYER_BOX
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.collision_mask = WORLD_LAYER
	query.transform = Transform2D(0.0, stage.global_position + Vector2(0, -90))
	query.motion = Vector2(0, 90)
	var space := main.get_world_2d().direct_space_state
	check(space.cast_motion(query)[0] < 1.0, "The planted rim blocks cutting across the back of the stage")
	var east_rim := Vector2.from_angle(deg_to_rad(25.0)) * 90.0
	query.transform = Transform2D(0.0, stage.global_position + east_rim)
	query.motion = -east_rim
	check(space.cast_motion(query)[0] < 1.0, "The planted rim wraps around the east edge of the stage")

	var facade := main.get_node("LevelFacade") as LevelFacade
	var stair_foot := center + Vector2(0, 107)
	var landing := center + Vector2(-6, 181)
	_test_building_treads(court)
	check(Geometry2D.is_point_in_polygon(Vector2(-184, -55), landing_art.polygon),
			"The wide western stairs join the first-floor landing")
	_walk([stair_foot, landing], "front stairs from the circular walk to the first floor")
	_walk([center + Vector2(5, 81), center + Vector2(4, 99), center + Vector2(18, 115),
			center + Vector2(22, 174)], "flared east side of the staircase")
	_walk([center + Vector2(-85, -60), center + Vector2(-120, -72), center + Vector2(-146, -82)],
			"extended west side of the staircase")
	var lobby := facade.locations.get_location_anchor(&"loc_toa_b_lobby").global_position
	_walk([landing, center + Vector2(-104, 134), lobby], "first-floor landing through the west platform to the lobby")
	query.transform = Transform2D(0.0, landing)
	query.motion = Vector2(0, 40)
	check(space.cast_motion(query)[0] < 1.0, "The building wall still blocks walking beyond the landing")

	var ground_overlay := court.get_node_or_null("GroundOverlay") as Node2D
	check(ground_overlay != null and ground_overlay.z_index == -48,
			"StageCourt/GroundOverlay sits at z -48 above CampusGroundV02")
	if ground_overlay != null:
		check(ground_overlay.find_children("*", "CollisionObject2D", true, false).is_empty(),
				"GroundOverlay is display only")
		for patch in ["EseWalkwayPaving", "NorthLawnExt", "EastLawnExt"]:
			check(ground_overlay.get_node_or_null(patch) is Polygon2D,
					"GroundOverlay includes %s" % patch)

	_walk([center + Vector2(104, -180), center + Vector2(36, -110), center + Vector2(36, -92)],
			"NE walkway entrance is clear between the bench arcs")

	var court_seats := facade.bench_seats.seats().filter(
			func(seat: Interactable) -> bool: return court.is_ancestor_of(seat))
	check_eq(court_seats.size(), 18, "The nine curved-row benches each have two seats")
	_test_court_benches(court, court_seats)
	for seat: Interactable in court_seats:
		var stand_at := seat.global_position + BenchPlaces.stand_offset(facade.bench_seats.seat_id(seat))
		query.transform = Transform2D(0.0, stand_at)
		query.motion = Vector2.ZERO
		var hits := space.intersect_shape(query, 1)
		var obstacle := "" if hits.is_empty() else str((hits[0].collider as Node).get_path())
		check(hits.is_empty(), "Getting up from %s leaves room for the player (%s)" % [seat.get_path(), obstacle])


## Top-down art is never rotated (STYLE_GUIDE): the court benches stay straight, their sprites keep
## a gap between them and every seat sits on its own bench's footprint.
func _test_court_benches(court: Node2D, court_seats: Array) -> void:
	var rects: Array[Rect2] = []
	for i in range(9):
		var bench := court.get_node("Bench%d" % i) as Node2D
		var sprite := bench.get_node("Sprite2D") as Sprite2D
		check(is_zero_approx(bench.global_rotation) and is_zero_approx(sprite.rotation),
				"Court bench %d and its sprite are not rotated" % i)
		var rect := Rect2(sprite.global_position + sprite.offset, sprite.texture.get_size())
		for other: Rect2 in rects:
			check(not rect.grow(1.0).intersects(other), "Court bench %d does not touch another bench" % i)
		rects.append(rect)
		var footprint := bench.get_node("Footprint") as CollisionShape2D
		var area := Rect2(footprint.global_position - (footprint.shape as RectangleShape2D).size * 0.5,
				(footprint.shape as RectangleShape2D).size)
		var on_bench := court_seats.filter(func(seat: Interactable) -> bool:
				return absf(seat.global_position.x - area.get_center().x) <= area.size.x * 0.5 \
						and absf(seat.global_position.y - area.get_center().y) <= area.size.y)
		check_eq(on_bench.size(), 2, "Both seats of court bench %d sit on it" % i)


func _test_building_treads(court: Node2D) -> void:
	var base := court.get_node("Ground/BuildingStairBase") as Polygon2D
	var station_count := base.polygon.size() >> 1
	var tread_count := 8
	var arc_center := (court.get_node("Ground/StageWalk") as Polygon2D).position
	var inner_radius := base.polygon[-1].distance_to(arc_center)
	var outer_radius := base.polygon[0].distance_to(arc_center)
	for step in range(tread_count):
		var strip := court.get_node("Ground/BuildingTread%d" % (step + 1)) as Polygon2D
		check_eq(strip.polygon.size(), base.polygon.size(), "Every tread spans the full stair fan")
		for station: int in [0, 1, station_count >> 2, station_count >> 1, (station_count * 3) >> 2,
				station_count - 2, station_count - 1]:
			var foot := base.polygon[base.polygon.size() - 1 - station]
			var top := base.polygon[station]
			var inner := strip.polygon[strip.polygon.size() - 1 - station]
			var expected_radius := lerpf(inner_radius, outer_radius, float(step) / tread_count) + 0.95
			check(absf(inner.distance_to(arc_center) - expected_radius) < 0.2,
					"Tread %d has an aligned, evenly spaced nosing at station %d" % [step + 1, station])
			if station > 0 and station < station_count - 1:
				var middle := foot.lerp(top, (float(step) + 0.5) / tread_count)
				check(Geometry2D.is_point_in_polygon(middle, strip.polygon),
						"Tread %d continues through station %d" % [step + 1, station])


func _walk(points: Array[Vector2], label: String) -> void:
	var space := main.get_world_2d().direct_space_state
	var box := RectangleShape2D.new()
	box.size = PLAYER_BOX
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.collision_mask = WORLD_LAYER
	for point in points:
		query.transform = Transform2D(0.0, point)
		check(space.intersect_shape(query, 1).is_empty(), "A player can stand at %s on the %s route" % [point.round(), label])
	for index in points.size() - 1:
		query.transform = Transform2D(0.0, points[index])
		query.motion = points[index + 1] - points[index]
		check_eq(space.cast_motion(query)[0], 1.0,
				"The way to the %s from %s to %s is clear" % [label, points[index].round(), points[index + 1].round()])


func _test_imports() -> void:
	for path in [ART, PROPS, BIKES]:
		var text := FileAccess.get_file_as_string(path + ".import")
		check(text.contains("compress/mode=0"), "%s is imported lossless" % path.get_file())
		check(text.contains("mipmaps/generate=false"), "%s has no mipmaps" % path.get_file())
