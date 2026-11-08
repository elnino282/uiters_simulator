extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/canteen_area_test.gd
## The Nhà ăn area on the real main scene (PD-029, PD-027): the scene loads; the generated draft is hidden; the v02 art
## is a base layer under the player plus Y-sorted 16 px upper columns; players in front of and beside the building sort
## over the pixels that cover them and players behind it (or in the walkway's inner part) under them; the walkway roof
## is drawn above the player and fades while the player is under it; the building keeps the Phase 01 footprint
## collision; the railing blocks; the entrance is free, reachable and registered as loc_nha_an_door; and the entrance
## Interactable door_nha_an plays the placeholder line.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const ART := "res://assets/campus/buildings/uit_canteen_v02.png"
const PROPS := "res://assets/campus/nha_an/uit_canteen_props_v02.png"
const WORLD_LAYER := 2
const INTERACTION_LAYER := 4
const PLAYER_BOX := Vector2(13, 14)
const MANNEQUIN := Vector2(16, 24)
const FADE_TICKS := 30
## Building pivot (building_sprites.json of building_05) and the upper columns (uit_canteen_v02.atlas.json).
const PIVOT := Vector2(-1468, -2092)
const COLUMNS := 29
## Phase 01 footprint of building_05 in this frame (footprint_layout_bbox_px of canteen_geometry_v01.json).
const FOOTPRINT_BOX := Rect2(Vector2(-1689.8, -2541.1), Vector2(442.9, 449.0))
## The covered walkway (canteen_geometry_v01.json covered_walkway): inner end, outward axis, length.
const WALK_A := Vector2(-1325.0, -2391.5)
const WALK_AX := Vector2(0.72, 0.69398)
const WALK_LEN := 263.9
## Ground points of the review mannequins (review_canteen_v02.py).
const IN_FRONT := Vector2(-1356, -2061)
## On the paved ring between the large drum and its railing (reachable round the railing's ends).
const ON_RING := Vector2(-1356, -2086)
const BESIDE_SMALL_DRUM := Vector2(-1671, -2199)
const BEHIND := Vector2(-1430, -2570)
const INNER_WALKWAY := Vector2(-1303, -2371)
const UNDER_ROOF := Vector2(-1166, -2234)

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
	_test_paths()
	_test_interactable()
	await _test_walkway_roof()
	_test_imports()
	check(true, "Ran to the end")
	current_scene.queue_free()
	await ticks(1)


func _nha_an() -> Node2D:
	return main.get_node("World/NhaAn") as Node2D


func _walk_point(s: float) -> Vector2:
	return WALK_A + WALK_AX.normalized() * s


func _door() -> Vector2:
	var locations := main.get_node("World/Locations") as CampusLocations
	return locations.get_location_anchor(&"loc_nha_an_door").global_position


func _columns() -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	for child in _nha_an().get_children():
		if child is Sprite2D and String(child.name).begins_with("UpperC"):
			out.append(child as Sprite2D)
	return out


func _test_draft_hidden() -> void:
	var draft := main.get_node("World/BuildingArt/building_05") as Sprite2D
	check(not draft.visible, "The generated Nhà ăn draft is hidden")


func _test_layers() -> void:
	var set := _nha_an()
	check(set.y_sort_enabled, "World/NhaAn sorts with the player")
	var base := set.get_node("Base") as Sprite2D
	check_eq(base.texture.resource_path, ART, "Base uses the v02 atlas")
	check_eq(base.position, PIVOT, "Base sits at the building pivot")
	check(base.z_index < 0, "Base is drawn under the player")
	var apron := set.get_node("Apron") as Sprite2D
	check(apron.z_index < base.z_index, "The apron draws under the building")
	check_eq(apron.texture.resource_path, PROPS, "The apron uses the props atlas")
	var columns := _columns()
	check_eq(columns.size(), COLUMNS, "%d upper columns" % COLUMNS)
	for column in columns:
		check_eq(column.texture.resource_path, ART, "%s uses the v02 atlas" % column.name)
		check_eq(column.z_index, 0, "%s sorts with the player" % column.name)
		check(column.region_enabled and not column.centered, "%s is an atlas region" % column.name)
		check(column.region_rect.size.x <= 16.0, "%s is at most 16 px wide" % column.name)
	var whole := PackedStringArray()
	for node in set.find_children("*", "CanvasItem", true, false):
		var item := node as Node2D
		if item != null and item.global_position != item.global_position.round():
			whole.append(String(item.get_path()))
		if node is Sprite2D and (node as Sprite2D).offset != (node as Sprite2D).offset.round():
			whole.append(String(node.get_path()) + " offset")
	check_eq(whole, PackedStringArray(), "Every Nhà ăn node sits on whole pixels")


## Upper columns with an opaque pixel inside a 16x24 player standing at `ground`.
func _covering(ground: Vector2) -> Array[Sprite2D]:
	var player := Rect2(ground - Vector2(MANNEQUIN.x / 2.0, MANNEQUIN.y - 1.0), MANNEQUIN)
	var out: Array[Sprite2D] = []
	for column in _columns():
		var rect := Rect2(column.position + column.offset, column.region_rect.size)
		var overlap := rect.intersection(player)
		if overlap.size.x <= 0.0 or overlap.size.y <= 0.0:
			continue
		var hit := false
		for y in range(int(overlap.position.y), int(overlap.end.y)):
			for x in range(int(overlap.position.x), int(overlap.end.x)):
				var src := column.region_rect.position + Vector2(x, y) - rect.position
				if art.get_pixel(int(src.x), int(src.y)).a > 0.5:
					hit = true
					break
			if hit:
				break
		if hit:
			out.append(column)
	return out


func _test_sort_around_the_building() -> void:
	for case in [[_door(), "at the entrance"], [IN_FRONT, "in front of the railing"], [ON_RING, "on the ring by the drum"],
			[BESIDE_SMALL_DRUM, "beside the small drum"]]:
		var ground: Vector2 = case[0]
		var wrong := PackedStringArray()
		for column in _covering(ground):
			if column.position.y >= ground.y:
				wrong.append(String(column.name))
		check_eq(wrong, PackedStringArray(), "A player %s is drawn over every column that overlaps them" % case[1])
	check(_covering(ON_RING).size() > 0, "The player on the ring overlaps the building on screen")
	for case in [[BEHIND, "behind the back block"], [INNER_WALKWAY, "in the walkway's inner part"]]:
		var ground: Vector2 = case[0]
		var covering := _covering(ground)
		check(covering.size() > 0, "Nhà ăn covers a player %s" % case[1])
		var drawn_under := PackedStringArray()
		for column in covering:
			if column.position.y <= ground.y:
				drawn_under.append(String(column.name))
		check_eq(drawn_under, PackedStringArray(), "A player %s is drawn under every column that covers them" % case[1])


func _test_collision() -> void:
	var body := main.get_node("Phase02/Buildings/building_05/Adjust/Collision") as CollisionObject2D
	check_eq(body.collision_layer, WORLD_LAYER, "Nhà ăn keeps its footprint collision on the world layer")
	var poly := body.get_node("Footprint0") as CollisionPolygon2D
	var box := Rect2()
	for i in poly.polygon.size():
		var p: Vector2 = poly.global_transform * poly.polygon[i]
		box = Rect2(p, Vector2.ZERO) if i == 0 else box.expand(p)
	check(absf(box.position.x - FOOTPRINT_BOX.position.x) <= 2.0 and absf(box.end.x - FOOTPRINT_BOX.end.x) <= 2.0
			and absf(box.position.y - FOOTPRINT_BOX.position.y) <= 2.0 and absf(box.end.y - FOOTPRINT_BOX.end.y) <= 2.0,
			"The collision matches the Phase 01 footprint within 2 px (%s)" % box)
	var bodies := 0
	for child in _nha_an().get_children():
		if child is StaticBody2D:
			bodies += 1
			check_eq((child as StaticBody2D).collision_layer, WORLD_LAYER, "%s blocks on the world layer" % child.name)
			var foot := (child as Node).get_node("Footprint") as CollisionPolygon2D
			var name := String(child.name)
			if name.begins_with("Leg") or name == "Easel":
				var r := Rect2(foot.polygon[0], Vector2.ZERO)
				for p in foot.polygon:
					r = r.expand(p)
				check(r.size.x <= 8.0 and r.size.y <= 4.0, "%s has a small footprint at its foot (%s)" % [name, r.size])
	check(bodies > 0, "The walkway props and the railing have collision")


func _test_locations() -> void:
	var locations := main.get_node("World/Locations") as CampusLocations
	check(locations.get_location_ids().has(&"loc_nha_an_door"), "The Nhà ăn entrance is a campus location")
	var query := PhysicsPointQueryParameters2D.new()
	query.position = _door()
	query.collision_mask = WORLD_LAYER
	check_eq(main.get_world_2d().direct_space_state.intersect_point(query).size(), 0,
			"The entrance point is free ground")
	var s := (_door() - WALK_A).dot(WALK_AX.normalized())
	check(s > WALK_LEN and s - WALK_LEN <= 32.0, "The entrance point is just beyond the walkway's outer end (s %.1f)" % s)


func _test_paths() -> void:
	var out := WALK_AX.normalized()
	_walk([_door() + out * 40.0, _door()], "entrance from the pavement", true)
	_walk([_door(), _walk_point(WALK_LEN - 30.0), _walk_point(WALK_LEN - 120.0)], "walkway from the entrance", true)
	_walk([IN_FRONT, IN_FRONT + Vector2(0, -34)], "railing in front of the drum", false)


func _walk(points: Array[Vector2], label: String, clear: bool) -> void:
	var space := main.get_world_2d().direct_space_state
	var box := RectangleShape2D.new()
	box.size = PLAYER_BOX
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.collision_mask = WORLD_LAYER
	var free := true
	for index in points.size() - 1:
		query.transform = Transform2D(0.0, points[index])
		query.motion = points[index + 1] - points[index]
		free = free and space.cast_motion(query)[0] >= 1.0
	if clear:
		check(free, "The way to the %s is clear" % label)
	else:
		check(not free, "The %s blocks the way" % label)


func _test_interactable() -> void:
	var door := _nha_an().get_node("DoorInteract") as Interactable
	check(door != null, "The entrance has an Interactable")
	check_eq(door.subject_id, &"door_nha_an", "Its subject id is door_nha_an")
	check_eq(door.collision_layer, INTERACTION_LAYER, "It is on the interaction layer")
	check(door.global_position.distance_to(_door()) <= 1.0, "It stands at the entrance point")
	var lines := door.current_dialogue()
	check(lines != null, "It has a placeholder dialogue")
	if lines != null:
		check_eq(lines.dialogue_id, &"nha_an_preparing", "The dialogue id matches its file")
		check_eq(lines.lines.size(), 1, "One placeholder line")
		check_eq(lines.lines[0].text, "Đang chuẩn bị", "The line says the place is being prepared")


func _test_walkway_roof() -> void:
	var fade := _nha_an().get_node("CanopyFade") as CanopyFade
	var roof := fade.get_node("Roof") as Sprite2D
	check_eq(fade.roof, roof, "CanopyFade fades the walkway roof")
	check_eq(roof.texture.resource_path, PROPS, "The roof uses the props atlas")
	check(roof.z_index > 0, "The roof is drawn above the player")
	check_eq(fade.collision_mask, 1, "The fade area watches the player layer")
	var player := main.get_node("World/Player") as Node2D
	player.global_position = UNDER_ROOF
	await ticks(FADE_TICKS)
	check(fade.is_faded(), "The player under the walkway roof fades it")
	check(is_equal_approx(roof.modulate.a, fade.faded_alpha), "The roof alpha is %s under it" % roof.modulate.a)
	player.global_position = _door()
	await ticks(FADE_TICKS)
	check(not fade.is_faded(), "Standing at the entrance clears the fade")
	check(is_equal_approx(roof.modulate.a, 1.0), "The roof is opaque again (%s)" % roof.modulate.a)


func _test_imports() -> void:
	for path in [ART, PROPS]:
		var text := FileAccess.get_file_as_string(path + ".import")
		check(text.contains("compress/mode=0"), "%s is imported lossless" % path.get_file())
		check(text.contains("mipmaps/generate=false"), "%s has no mipmaps" % path.get_file())
