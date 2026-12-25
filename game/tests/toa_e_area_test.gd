extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/toa_e_area_test.gd
## The Tòa E area on the real main scene (PD-025): the generated draft is hidden; the v02 art is a base layer under the
## player plus Y-sorted upper sprites (strips along the long axis, rows on the south-east face, the spiral stair and
## the columns); the entrance stair draws over the podium; the building keeps the Phase 01 footprint collision; the
## props block the player; the stair-foot entrance is reachable and registered; and players in front of / beside /
## behind the slab sort on the right side of the pixels that actually cover them.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const ART := "res://assets/campus/buildings/uit_building_e_v02.png"
const PROPS := "res://assets/campus/toa_e/uit_building_e_props_v02.png"
const WORLD_LAYER := 2
const PLAYER_BOX := Vector2(13, 14)
const MANNEQUIN := Vector2(16, 24)
## Building pivot (building_sprites.json of building_04) and the slab axes (building_e_geometry_v01.json).
const PIVOT := Vector2(37, -1085)
const LONG_AXIS := Vector2(0.72342, 0.69041)
const FRONT_NORMAL := Vector2(-0.69041, 0.72342)
const STRIPS := 19
const SE_ROWS := 7
const COLUMNS := 6
## Phase 01 footprint of building_04 in this frame (uit_building_e_footprint_v01.json source).
const FOOTPRINT_BOX := Rect2(Vector2(-120.91, -1426.31), Vector2(315.33, 340.96))
## Ground points of the review mannequins (review_e_v02.py): in front of the long face, beside the south-east face,
## behind the slab.
const IN_FRONT := Vector2(7, -1153)
const BESIDE_SE := Vector2(155, -1141)
const BEHIND := Vector2(71, -1308)
const PROP_BODIES: Array[String] = ["TopiaryLeft", "TopiaryRight", "PalmLeft", "PalmRight", "PalmFar", "Flagpole"]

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
	_test_sort_around_the_slab()
	_test_collision()
	_test_locations()
	_test_paths_are_clear()
	_test_imports()
	check(true, "Ran to the end")
	current_scene.queue_free()
	await ticks(1)


func _toa_e() -> Node2D:
	return main.get_node("World/ToaE") as Node2D


func _uppers() -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	for child in _toa_e().get_children():
		if child is Sprite2D and String(child.name).begins_with("Upper"):
			out.append(child as Sprite2D)
	return out


func _test_draft_hidden() -> void:
	var draft := main.get_node("World/BuildingArt/building_04") as Sprite2D
	check(not draft.visible, "The generated Tòa E draft is hidden")


func _test_layers() -> void:
	var set := _toa_e()
	check(set.y_sort_enabled, "World/ToaE sorts with the player")
	var base := set.get_node("Base") as Sprite2D
	check_eq(base.texture.resource_path, ART, "Base uses the v02 atlas")
	check_eq(base.position, PIVOT, "Base sits at the building pivot")
	check(base.region_enabled and not base.centered, "Base is an atlas region with a top-left offset")
	var stair := set.get_node("Stair") as Sprite2D
	var apron := set.get_node("Apron") as Sprite2D
	check(base.z_index < 0, "Base is drawn under the player")
	check(stair.z_index < 0 and stair.z_index > base.z_index, "The entrance stair draws over the podium, under the player")
	check(not apron.visible, "The flag plaza paving continues to the stair without a second tile pattern")
	check_eq(stair.texture.resource_path, PROPS, "The stair uses the props atlas")
	var counts := {"UpperS": 0, "UpperE": 0, "UpperCol": 0, "UpperSpiral": 0}
	var strip_pivots: Array[Vector2] = []
	for upper in _uppers():
		check_eq(upper.texture.resource_path, ART, "%s uses the v02 atlas" % upper.name)
		check_eq(upper.z_index, 0, "%s sorts with the player" % upper.name)
		check(upper.region_enabled and not upper.centered, "%s is an atlas region" % upper.name)
		for key in ["UpperSpiral", "UpperCol", "UpperS", "UpperE"]:
			if String(upper.name).begins_with(key):
				counts[key] += 1
				if key == "UpperS":
					strip_pivots.append(upper.position)
				break
	check_eq(counts["UpperS"], STRIPS, "%d strips along the long axis" % STRIPS)
	check_eq(counts["UpperE"], SE_ROWS, "%d rows on the south-east face" % SE_ROWS)
	check_eq(counts["UpperCol"], COLUMNS, "%d columns" % COLUMNS)
	check_eq(counts["UpperSpiral"], 1, "One spiral stair sprite")
	strip_pivots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.dot(LONG_AXIS) < b.dot(LONG_AXIS))
	var ordered := true
	for i in range(1, strip_pivots.size()):
		ordered = ordered and strip_pivots[i].dot(LONG_AXIS) > strip_pivots[i - 1].dot(LONG_AXIS)
	check(ordered, "Strip pivots step along the long axis")
	# the north-west aluminium core of the model stands about 10 px beyond the Phase 01 footprint
	for p in strip_pivots:
		check(FOOTPRINT_BOX.grow(16.0).has_point(p), "Strip pivot %s lies on the building" % p)
	var whole := PackedStringArray()
	for node in set.find_children("*", "CanvasItem", true, false):
		var item := node as Node2D
		if item != null and item.global_position != item.global_position.round():
			whole.append(String(item.get_path()))
		if node is Sprite2D and (node as Sprite2D).offset != (node as Sprite2D).offset.round():
			whole.append(String(node.get_path()) + " offset")
	check_eq(whole, PackedStringArray(), "Every Tòa E node sits on whole pixels")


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


func _test_sort_around_the_slab() -> void:
	var anchors := (main.get_node("World/Locations") as CampusLocations)
	var door := anchors.get_location_anchor(&"loc_toa_e_door").global_position
	for case in [[door, "at the stair foot"], [IN_FRONT, "in front of the long face"], [BESIDE_SE, "beside the south-east face"]]:
		var ground: Vector2 = case[0]
		var wrong := PackedStringArray()
		for upper in _covering(ground):
			if upper.position.y >= ground.y:
				wrong.append(String(upper.name))
		check_eq(wrong, PackedStringArray(), "A player %s is drawn over every Tòa E sprite that overlaps them" % case[1])
	var behind := _covering(BEHIND)
	check(behind.size() > 0, "Tòa E covers a player standing behind the slab")
	var drawn_under := PackedStringArray()
	for upper in behind:
		if upper.position.y <= BEHIND.y:
			drawn_under.append(String(upper.name))
	check_eq(drawn_under, PackedStringArray(), "A player behind the slab is drawn under every sprite that covers them")


func _test_collision() -> void:
	var body := main.get_node("Phase02/Buildings/building_04/Adjust/Collision") as CollisionObject2D
	check_eq(body.collision_layer, WORLD_LAYER, "Tòa E keeps its footprint collision on the world layer")
	var poly := body.get_node("Footprint0") as CollisionPolygon2D
	var box := Rect2()
	for i in poly.polygon.size():
		var p: Vector2 = poly.global_transform * poly.polygon[i]
		box = Rect2(p, Vector2.ZERO) if i == 0 else box.expand(p)
	check(absf(box.position.x - FOOTPRINT_BOX.position.x) <= 2.0 and absf(box.end.x - FOOTPRINT_BOX.end.x) <= 2.0
			and absf(box.position.y - FOOTPRINT_BOX.position.y) <= 2.0 and absf(box.end.y - FOOTPRINT_BOX.end.y) <= 2.0,
			"The collision matches the Phase 01 footprint within 2 px (%s)" % box)
	for name in PROP_BODIES:
		var prop := _toa_e().get_node(name) as StaticBody2D
		check_eq(prop.collision_layer, WORLD_LAYER, "%s blocks the player" % name)
		check_eq((prop.get_node("Sprite2D") as Sprite2D).texture.resource_path, PROPS, "%s uses the props atlas" % name)
		check(prop.get_node("Footprint") is CollisionShape2D, "%s has a footprint" % name)
	# Playtest: the small UIT letters on the Tòa E lawn were removed; the Sân cờ keeps its own large letters.
	check(not _toa_e().has_node("LettersUIT"), "The Tòa E lawn has no small UIT letters")


func _test_locations() -> void:
	var locations := main.get_node("World/Locations") as CampusLocations
	check(locations.get_location_ids().has(&"loc_toa_e_door"), "The Tòa E entrance is a campus location")
	var door := locations.get_location_anchor(&"loc_toa_e_door").global_position
	var query := PhysicsPointQueryParameters2D.new()
	query.position = door
	query.collision_mask = WORLD_LAYER
	check_eq(main.get_world_2d().direct_space_state.intersect_point(query).size(), 0,
			"The entrance point is free ground, outside the building")
	var stair := _toa_e().get_node("Stair") as Sprite2D
	check(door.distance_to(stair.position) <= 24.0, "The entrance point is at the foot of the stair")
	check((door - PIVOT).dot(FRONT_NORMAL) > 0.0, "The entrance faces the A-E courtyard side")


func _test_paths_are_clear() -> void:
	var locations := main.get_node("World/Locations") as CampusLocations
	var door := locations.get_location_anchor(&"loc_toa_e_door").global_position
	# from the courtyard side, straight along the paved path up to the stair foot
	_walk([door + FRONT_NORMAL * 60.0, door], "stair foot")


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
