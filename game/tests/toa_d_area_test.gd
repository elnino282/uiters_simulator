extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/toa_d_area_test.gd
## The Tòa D area on the real main scene (PD-028): the scene loads; the generated draft is hidden; the v02 art is a base
## layer under the player plus Y-sorted upper sprites (16 px strips along the long axis, rows on the visible short end,
## the porch on its own); the building keeps the Phase 01 footprint collision; the door is free, reachable and
## registered; and players at the door, under the porch, in front of the long face, beside the end and behind the
## building sort on the right side of the pixels that actually cover them.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const ART := "res://assets/campus/buildings/uit_building_d_v02.png"
const PROPS := "res://assets/campus/toa_d/uit_building_d_props_v02.png"
const WORLD_LAYER := 2
const PLAYER_BOX := Vector2(13, 14)
const MANNEQUIN := Vector2(16, 24)
## Building pivot (building_sprites.json of building_01) and D's own axes (building_d_geometry_v01.json).
const PIVOT := Vector2(135, -2471)
const LONG_AXIS := Vector2(-0.94682, -0.32175)
const FRONT_NORMAL := Vector2(-0.32175, 0.94682)
const FRONT_W := -2415.5
const STRIPS := 17
const END_ROWS := 9
## Phase 01 footprint of building_01 in this frame (footprint_layout_bbox_px of the geometry JSON).
const FOOTPRINT_BOX := Rect2(Vector2(-7.8, -2676.0), Vector2(285.2, 205.3))
## Ground points of the review mannequins (review_d_v02.py).
const UNDER_PORCH := Vector2(172, -2484)
const IN_FRONT := Vector2(216, -2459)
const BESIDE_END := Vector2(269, -2527)
const BEHIND := Vector2(160, -2647)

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
	_test_imports()
	check(true, "Ran to the end")
	current_scene.queue_free()
	await ticks(1)


func _toa_d() -> Node2D:
	return main.get_node("World/ToaD") as Node2D


func _uppers() -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	for child in _toa_d().get_children():
		if child is Sprite2D and String(child.name).begins_with("Upper"):
			out.append(child as Sprite2D)
	return out


func _test_draft_hidden() -> void:
	var draft := main.get_node("World/BuildingArt/building_01") as Sprite2D
	check(not draft.visible, "The generated Tòa D draft is hidden")


func _test_layers() -> void:
	var set := _toa_d()
	check(set.y_sort_enabled, "World/ToaD sorts with the player")
	var base := set.get_node("Base") as Sprite2D
	check_eq(base.texture.resource_path, ART, "Base uses the v02 atlas")
	check_eq(base.position, PIVOT, "Base sits at the building pivot")
	var apron := set.get_node("Apron") as Sprite2D
	check(base.z_index < 0, "Base is drawn under the player")
	check(apron.z_index < base.z_index, "The apron draws under the building")
	check_eq(apron.texture.resource_path, PROPS, "The apron uses the props atlas")
	var counts := {"UpperS": 0, "UpperE": 0, "UpperPorch": 0}
	for upper in _uppers():
		check_eq(upper.texture.resource_path, ART, "%s uses the v02 atlas" % upper.name)
		check_eq(upper.z_index, 0, "%s sorts with the player" % upper.name)
		check(upper.region_enabled and not upper.centered, "%s is an atlas region" % upper.name)
		for key in ["UpperPorch", "UpperS", "UpperE"]:
			if String(upper.name).begins_with(key):
				counts[key] += 1
				break
	check_eq(counts["UpperS"], STRIPS, "%d strips along the long axis" % STRIPS)
	check_eq(counts["UpperE"], END_ROWS, "%d rows on the visible short end" % END_ROWS)
	check_eq(counts["UpperPorch"], 1, "The porch is its own sprite")
	var whole := PackedStringArray()
	for node in set.find_children("*", "CanvasItem", true, false):
		var item := node as Node2D
		if item != null and item.global_position != item.global_position.round():
			whole.append(String(item.get_path()))
		if node is Sprite2D and (node as Sprite2D).offset != (node as Sprite2D).offset.round():
			whole.append(String(node.get_path()) + " offset")
	check_eq(whole, PackedStringArray(), "Every Tòa D node sits on whole pixels")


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
	var door := anchors.get_location_anchor(&"loc_toa_d_door").global_position
	for case in [[door, "at the door"], [IN_FRONT, "in front of the long face"], [BESIDE_END, "beside the short end"]]:
		var ground: Vector2 = case[0]
		var wrong := PackedStringArray()
		for upper in _covering(ground):
			if upper.position.y >= ground.y:
				wrong.append(String(upper.name))
		check_eq(wrong, PackedStringArray(), "A player %s is drawn over every Tòa D sprite that overlaps them" % case[1])
	# under the porch: in front of the walls, behind the porch roof and posts
	var walls_wrong := PackedStringArray()
	var porch_over := false
	for upper in _covering(UNDER_PORCH):
		if String(upper.name) == "UpperPorch":
			porch_over = upper.position.y > UNDER_PORCH.y
		elif upper.position.y >= UNDER_PORCH.y:
			walls_wrong.append(String(upper.name))
	check_eq(walls_wrong, PackedStringArray(), "A player under the porch is drawn over the walls behind them")
	check(porch_over, "The porch roof is drawn over a player standing under it")
	var behind := _covering(BEHIND)
	check(behind.size() > 0, "Tòa D covers a player standing behind it")
	var drawn_under := PackedStringArray()
	for upper in behind:
		if upper.position.y <= BEHIND.y:
			drawn_under.append(String(upper.name))
	check_eq(drawn_under, PackedStringArray(), "A player behind the building is drawn under every sprite that covers them")


func _test_collision() -> void:
	var body := main.get_node("Phase02/Buildings/building_01/Adjust/Collision") as CollisionObject2D
	check_eq(body.collision_layer, WORLD_LAYER, "Tòa D keeps its footprint collision on the world layer")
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
	check(locations.get_location_ids().has(&"loc_toa_d_door"), "The Tòa D entrance is a campus location")
	var door := locations.get_location_anchor(&"loc_toa_d_door").global_position
	var query := PhysicsPointQueryParameters2D.new()
	query.position = door
	query.collision_mask = WORLD_LAYER
	check_eq(main.get_world_2d().direct_space_state.intersect_point(query).size(), 0,
			"The entrance point is free ground, outside the building")
	var w := door.dot(FRONT_NORMAL)
	check(w > FRONT_W and w - FRONT_W <= 48.0, "The entrance point is in front of the porch on the front face")


func _test_paths_are_clear() -> void:
	var locations := main.get_node("World/Locations") as CampusLocations
	var door := locations.get_location_anchor(&"loc_toa_d_door").global_position
	_walk([door + FRONT_NORMAL * 40.0, door], "door from the yard")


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
