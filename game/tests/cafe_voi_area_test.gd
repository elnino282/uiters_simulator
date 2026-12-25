extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/cafe_voi_area_test.gd
## The Café Vối area on the real main scene (PD-030, PD-027): the scene loads; the generated draft is hidden; the v02 art
## is a base layer under the player plus Y-sorted 16 px upper columns; players in front of and beside the café sort over
## the pixels that cover them and players behind it under them; the umbrellas and the tarp are drawn above the player
## and fade while the player is under them; the café keeps the Phase 01 footprint collision; tables, chairs and poles
## have small footprints and leave the way from the pavement to the door and the counter open; loc_cafe_voi is
## registered and free; the counter and the info board are Interactables; reading the board through GameplayRoot is
## recorded as TALKED_TO(board_cafe_voi) and walking into the entrance as VISITED(loc_cafe_voi).

## The shell (PD-018): the event checks need GameplayRoot; `main` is the campus level under it.
const GAME_SCENE := "res://scenes/main/game.tscn"
const ART := "res://assets/campus/buildings/uit_cafe_voi_v02.png"
const PROPS := "res://assets/campus/cafe_voi/uit_cafe_voi_props_v02.png"
const WORLD_LAYER := 2
const INTERACTION_LAYER := 4
const PLAYER_BOX := Vector2(13, 14)
const MANNEQUIN := Vector2(16, 24)
const FADE_TICKS := 30
## Building pivot (building_sprites.json of building_03) and the upper columns (uit_cafe_voi_v02.atlas.json).
const PIVOT := Vector2(-553, -2229)
const COLUMNS := 17
## Phase 01 footprint of building_03 in this frame (footprint_layout_bbox_px of cafe_voi_geometry_v01.json).
const FOOTPRINT_BOX := Rect2(Vector2(-686.9, -2498.6), Vector2(267.6, 269.8))
## The café's axes (cafe_voi_geometry_v01.json): game point = u * LONG_AXIS + w * FRONT_NORMAL.
const LONG_AXIS := Vector2(0.69037, -0.72346)
const FRONT_NORMAL := Vector2(0.72346, 0.69037)
const FRONT_W := -1957.8
const DOOR_U := Vector2(1299.1, 1317.9)
const COUNTER_U := Vector2(1321.9, 1335.9)

var main: Node2D
var art: Image


func run_tests() -> void:
	var scene := (load(GAME_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await ticks(3)
	main = scene.get_node("LevelHost/Main") as Node2D
	art = (load(ART) as Texture2D).get_image()
	_test_draft_hidden()
	_test_layers()
	_test_sort_around_the_cafe()
	_test_collision()
	_test_locations()
	_test_paths()
	_test_interactables()
	await _test_canopies()
	await _test_events()
	_test_imports()
	check(true, "Ran to the end")
	current_scene.queue_free()
	await ticks(1)


func _uw(u: float, w: float) -> Vector2:
	return LONG_AXIS * u + FRONT_NORMAL * w


func _cafe() -> Node2D:
	return main.get_node("World/CafeVoi") as Node2D


func _door() -> Vector2:
	var locations := main.get_node("World/Locations") as CampusLocations
	return locations.get_location_anchor(&"loc_cafe_voi").global_position


func _columns() -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	for child in _cafe().get_children():
		if child is Sprite2D and String(child.name).begins_with("UpperC"):
			out.append(child as Sprite2D)
	return out


func _test_draft_hidden() -> void:
	var draft := main.get_node("World/BuildingArt/building_03") as Sprite2D
	check(not draft.visible, "The generated Café Vối draft is hidden")


func _test_layers() -> void:
	var set := _cafe()
	check(set.y_sort_enabled, "World/CafeVoi sorts with the player")
	var base := set.get_node("Base") as Sprite2D
	check_eq(base.texture.resource_path, ART, "Base uses the v02 atlas")
	check_eq(base.position, PIVOT, "Base sits at the building pivot")
	check(base.z_index < 0, "Base is drawn under the player")
	var apron := set.get_node("Apron") as Polygon2D
	check(apron.z_index < base.z_index, "The apron draws under the building")
	check_eq(apron.texture.resource_path, PROPS, "The apron uses the props atlas")
	check(apron.uv == apron.polygon, "The terrace preserves the atlas pixel grid")
	check(Geometry2D.is_point_in_polygon(apron.to_local(Vector2(-500, -2295)), apron.polygon),
		"The seating strip keeps its paving")
	for pt in [Vector2(-715, -2315), Vector2(-565, -2195), Vector2(-395, -2375)]:
		check(not Geometry2D.is_point_in_polygon(apron.to_local(pt), apron.polygon),
			"The terrace does not paint over sidewalk %s" % pt)
	var columns := _columns()
	check_eq(columns.size(), COLUMNS, "%d upper columns" % COLUMNS)
	for column in columns:
		check_eq(column.texture.resource_path, ART, "%s uses the v02 atlas" % column.name)
		check_eq(column.z_index, 0, "%s sorts with the player" % column.name)
		check(column.region_enabled and not column.centered and column.region_rect.size.x <= 16.0,
				"%s is an atlas region at most 16 px wide" % column.name)
	var whole := PackedStringArray()
	for node in set.find_children("*", "CanvasItem", true, false):
		var item := node as Node2D
		if item != null and item.global_position != item.global_position.round():
			whole.append(String(item.get_path()))
		if node is Sprite2D and (node as Sprite2D).offset != (node as Sprite2D).offset.round():
			whole.append(String(node.get_path()) + " offset")
	check_eq(whole, PackedStringArray(), "Every Café Vối node sits on whole pixels")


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


func _test_sort_around_the_cafe() -> void:
	var on_strip := _uw(1308.5, FRONT_W + 11.0)
	var beside_end := _uw(1190.0, -1975.0)
	for case in [[_door(), "at the entrance"], [on_strip, "on the front strip at the door"],
			[beside_end, "beside the south-west end"]]:
		var ground: Vector2 = case[0]
		var wrong := PackedStringArray()
		for column in _covering(ground):
			if column.position.y >= ground.y:
				wrong.append(String(column.name))
		check_eq(wrong, PackedStringArray(), "A player %s is drawn over every column that overlaps them" % case[1])
	check(_covering(on_strip).size() > 0, "The player at the door overlaps the café on screen")
	var behind := _uw(1330.0, -2094.0)
	var covering := _covering(behind)
	check(covering.size() > 0, "Café Vối covers a player behind the back annex")
	var drawn_under := PackedStringArray()
	for column in covering:
		if column.position.y <= behind.y:
			drawn_under.append(String(column.name))
	check_eq(drawn_under, PackedStringArray(), "A player behind the café is drawn under every column that covers them")


func _test_collision() -> void:
	var body := main.get_node("Phase02/Buildings/building_03/Adjust/Collision") as CollisionObject2D
	check_eq(body.collision_layer, WORLD_LAYER, "Café Vối keeps its footprint collision on the world layer")
	var poly := body.get_node("Footprint0") as CollisionPolygon2D
	var box := Rect2()
	for i in poly.polygon.size():
		var p: Vector2 = poly.global_transform * poly.polygon[i]
		box = Rect2(p, Vector2.ZERO) if i == 0 else box.expand(p)
	check(absf(box.position.x - FOOTPRINT_BOX.position.x) <= 2.0 and absf(box.end.x - FOOTPRINT_BOX.end.x) <= 2.0
			and absf(box.position.y - FOOTPRINT_BOX.position.y) <= 2.0 and absf(box.end.y - FOOTPRINT_BOX.end.y) <= 2.0,
			"The collision matches the Phase 01 footprint within 2 px (%s)" % box)
	var counts := {"Table": 0, "Chair": 0, "UmbrellaPole": 0}
	for child in _cafe().get_children():
		if not child is StaticBody2D:
			continue
		check_eq((child as StaticBody2D).collision_layer, WORLD_LAYER, "%s blocks on the world layer" % child.name)
		var name := String(child.name)
		var foot := (child as Node).get_node("Footprint") as CollisionPolygon2D
		for key in counts:
			if name.begins_with(key):
				counts[key] += 1
				var area := 0.0
				for i in foot.polygon.size():
					var a: Vector2 = foot.polygon[i]
					var b: Vector2 = foot.polygon[(i + 1) % foot.polygon.size()]
					area += a.x * b.y - b.x * a.y
				check(absf(area) / 2.0 <= 24.0, "%s has a small footprint at its feet (%.1f px2)" % [name, absf(area) / 2.0])
	check_eq(counts["Table"], 5, "5 tables")
	check_eq(counts["Chair"], 10, "10 chairs")
	check_eq(counts["UmbrellaPole"], 3, "3 umbrella poles")


func _test_locations() -> void:
	var locations := main.get_node("World/Locations") as CampusLocations
	check(locations.get_location_ids().has(&"loc_cafe_voi"), "The café entrance is a campus location")
	var query := PhysicsPointQueryParameters2D.new()
	query.position = _door()
	query.collision_mask = WORLD_LAYER
	check_eq(main.get_world_2d().direct_space_state.intersect_point(query).size(), 0, "The entrance point is free ground")
	var u := _door().dot(LONG_AXIS)
	check(u > DOOR_U.x and u < DOOR_U.y, "The entrance point is in front of the door (u %.1f)" % u)


func _test_paths() -> void:
	# the player's 13x14 box spans ~9.5 px along the café's diagonal axes, so its centre stays 11 px off the wall
	var at_door := _uw((DOOR_U.x + DOOR_U.y) / 2.0, FRONT_W + 11.0)
	_walk([_door() + FRONT_NORMAL * 30.0, _door(), at_door], "door from the pavement", true)
	var counter := (_cafe().get_node("CounterInteract") as Node2D).global_position
	check(at_door.distance_to(counter) < 14.0, "The counter is within reach from the door corridor (%.1f px)" % at_door.distance_to(counter))
	var board := (_cafe().get_node("BoardInteract") as Node2D).global_position
	check(_door().distance_to(board) < 14.0, "The board is within reach from the entrance gap (%.1f px)" % _door().distance_to(board))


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


func _test_interactables() -> void:
	var counter := _cafe().get_node("CounterInteract") as Interactable
	check_eq(counter.subject_id, &"counter_cafe_voi", "The counter's subject id")
	check_eq(counter.collision_layer, INTERACTION_LAYER, "The counter is on the interaction layer")
	var u := counter.global_position.dot(LONG_AXIS)
	check(u > COUNTER_U.x - 4.0 and u < COUNTER_U.y, "The counter Interactable stands at the counter's door-side end")
	var lines := counter.current_dialogue()
	check(lines != null and lines.dialogue_id == &"cafe_voi_counter_preparing", "The counter has its placeholder dialogue")
	if lines != null:
		check_eq(lines.lines.size(), 1, "One placeholder line")
		check_eq(lines.lines[0].text, "Đang chuẩn bị", "The counter says it is being prepared")
	var board := _cafe().get_node("BoardInteract") as Interactable
	check_eq(board.subject_id, &"board_cafe_voi", "The board's subject id")
	check_eq(board.collision_layer, INTERACTION_LAYER, "The board is on the interaction layer")
	var info := board.current_dialogue()
	check(info != null and info.dialogue_id == &"cafe_voi_board", "The board has its dialogue")
	if info != null:
		check_eq(info.lines.size(), 3, "Three lines of public text")
		check(info.lines[0].text.begins_with("Không gian thư giãn"), "The board starts with the café's summary")


func _test_canopies() -> void:
	var player := main.get_node("World/Player") as Node2D
	var fades: Array[CanopyFade] = []
	for child in _cafe().get_children():
		if child is CanopyFade:
			fades.append(child as CanopyFade)
	check_eq(fades.size(), 4, "Three umbrellas and the tarp fade")
	for fade in fades:
		var roof := fade.get_node("Roof") as Sprite2D
		check(fade.roof == roof and roof.z_index > 0, "%s fades a roof drawn above the player" % fade.name)
		check_eq(roof.texture.resource_path, PROPS, "%s uses the props atlas" % fade.name)
	var umbrella := _cafe().get_node("FadeUmbrella2") as CanopyFade
	player.global_position = _uw(1420.0, -1940.0)
	await ticks(FADE_TICKS)
	check(umbrella.is_faded(), "A player under the umbrella fades it")
	check(is_equal_approx((umbrella.roof as Sprite2D).modulate.a, umbrella.faded_alpha), "The umbrella is see-through")
	var tarp := _cafe().get_node("FadeTarp") as CanopyFade
	player.global_position = _uw(1460.0, -1990.0)
	await ticks(FADE_TICKS)
	check(tarp.is_faded(), "A player under the tarp fades it")
	player.global_position = _door()
	await ticks(FADE_TICKS)
	check(not umbrella.is_faded() and not tarp.is_faded(), "At the entrance nothing is faded")
	check(is_equal_approx((umbrella.roof as Sprite2D).modulate.a, 1.0), "The umbrella is opaque again")


func _test_events() -> void:
	var gameplay := current_scene.get_node("Gameplay") as GameplayRoot
	var player := main.get_node("World/Player") as Node2D
	var box := current_scene.get_node("HUD/DialogueBox") as DialogueBox
	var state := gameplay.state
	player.global_position = _door()
	await ticks(6)
	check(state.count_of(QuestTracker.VISITED, &"loc_cafe_voi") >= 1, "Walking into the entrance records VISITED(loc_cafe_voi)")
	var board := _cafe().get_node("BoardInteract") as Node2D
	player.global_position = _door()
	await ticks(6)
	await tap_action(&"interact")
	check(box.visible, "Reading the board opens the dialogue box")
	var guard := 0
	while gameplay.dialogue.is_active() and guard < 20:
		while box.is_input_locked():
			await ticks(1)
		await tap_action(&"interact")
		guard += 1
	check(not gameplay.dialogue.is_active(), "The board's lines end")
	check_eq(state.count_of(QuestTracker.TALKED_TO, &"board_cafe_voi"), 1,
			"Reading the board records TALKED_TO(board_cafe_voi) for the Sổ tay")


func _test_imports() -> void:
	for path in [ART, PROPS]:
		var text := FileAccess.get_file_as_string(path + ".import")
		check(text.contains("compress/mode=0"), "%s is imported lossless" % path.get_file())
		check(text.contains("mipmaps/generate=false"), "%s has no mipmaps" % path.get_file())
