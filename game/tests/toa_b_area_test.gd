extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/toa_b_area_test.gd
## The Tòa B area on the real main scene (PD-024): the generated draft is hidden, the v02 art is a base layer under
## the player plus one Y-sorted upper sprite per block at that block's ground pivot, the building keeps the Phase 01
## footprint collision, and the convex door and the plaza lobby are reachable and registered as locations.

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
		var item := node as Node2D
		if item != null and item.global_position != item.global_position.round():
			whole.append(String(item.get_path()))
		if node is Sprite2D and (node as Sprite2D).offset != (node as Sprite2D).offset.round():
			whole.append(String(node.get_path()) + " offset")
	check_eq(whole, PackedStringArray(), "Every Tòa B node sits on whole pixels")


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
	# around the open (north-east) side of the ring into the plaza, then to the lobby
	var outside := CENTER + Vector2.from_angle(deg_to_rad(285.0)) * (R_OUT + 70.0)
	var inside := CENTER + Vector2.from_angle(deg_to_rad(285.0)) * 90.0
	_walk([outside, inside, lobby], "plaza lobby")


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
	for path in [ART, PROPS, BIKES]:
		var text := FileAccess.get_file_as_string(path + ".import")
		check(text.contains("compress/mode=0"), "%s is imported lossless" % path.get_file())
		check(text.contains("mipmaps/generate=false"), "%s has no mipmaps" % path.get_file())
