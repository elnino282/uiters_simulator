extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/toa_a_forecourt_test.gd
## The Tòa A area on the real main scene: the repainted building keeps the draft's silhouette, the forecourt ground is
## display only, every tree stands on the lawn, and the path from the campus road to the plaza stays clear.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const ART := "res://assets/campus/buildings/uit_building_toa_a_v01.png"
const DRAFT := "res://assets/campus/buildings/building_07_draft_v01.png"
const WORLD_LAYER := 2
const PLAYER_BOX := Vector2(13, 14)
const ASPHALT := 0
const ROWS := {"Benches": 5, "PathTreesLeft": 3, "PathTreesRight": 3, "DiagonalTreesRight": 3, "DiagonalTreesLeft": 2}
const LAWN_TREES := 14
## The walk from the road, along the path, past the quest point, to the plaza.
const WALK: Array[Vector2] = [Vector2(-520, -214), Vector2(-720, -400), Vector2(-720, -640)]

var main: Node2D


func run_tests() -> void:
	var scene := (load(MAIN_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await ticks(3)
	main = scene as Node2D
	_test_building()
	_test_ground()
	_test_rows()
	_test_trees_on_lawn()
	_test_path_is_clear()
	check(true, "Ran to the end")
	current_scene.queue_free()
	await ticks(1)


func _test_building() -> void:
	var sprite := main.get_node("World/BuildingArt/building_07") as Sprite2D
	check_eq(sprite.texture.resource_path, ART, "Tòa A uses the repainted art")
	check_eq(sprite.scale, Vector2.ONE, "Tòa A is drawn at 1x")
	check_eq(sprite.offset, Vector2(-497, -936), "Tòa A keeps the draft's anchor")
	var art := Image.load_from_file(ProjectSettings.globalize_path(ART))
	var draft := Image.load_from_file(ProjectSettings.globalize_path(DRAFT))
	check_eq(art.get_size(), draft.get_size(), "Tòa A keeps the draft's size")
	var different := 0
	for y in art.get_height():
		for x in art.get_width():
			if (art.get_pixel(x, y).a > 0.5) != (draft.get_pixel(x, y).a > 0.5):
				different += 1
	check_eq(different, 0, "Tòa A keeps the draft's silhouette")


func _test_ground() -> void:
	var ground := main.get_node("ToaAForecourtGround") as Node2D
	check(ground.z_index > (main.get_node("Ground") as CanvasItem).z_index, "The forecourt is drawn above the ground")
	check(ground.z_index < 0, "The forecourt is drawn below the world")
	check_eq(ground.find_children("*", "CollisionObject2D", true, false).size(), 0, "The forecourt is display only")
	var path := (ground.get_node("Path") as Polygon2D).polygon
	var point := (main.get_node("World/Locations/ToaAFront") as Node2D).global_position
	check(Geometry2D.is_point_in_polygon(point, path), "The Tòa A quest point stands on the path")


func _test_rows() -> void:
	var forecourt := main.get_node("World/ToaAForecourt") as Node2D
	check(forecourt.y_sort_enabled, "The forecourt props sort with the player")
	for row_name: String in ROWS:
		check_eq((forecourt.get_node(row_name) as PropRow).get_child_count(), ROWS[row_name], "%s has its props" % row_name)


func _test_trees_on_lawn() -> void:
	var ground := main.get_node("Ground") as TileMapLayer
	var trees: Array[Node2D] = []
	for child in main.get_node("World/ToaAForecourt").get_children():
		if String(child.name).begins_with("Lawn"):
			trees.append(child as Node2D)
	check_eq(trees.size(), LAWN_TREES, "All lawn trees are present")
	for row_name in ["PathTreesLeft", "PathTreesRight", "DiagonalTreesRight", "DiagonalTreesLeft"]:
		for child in main.get_node("World/ToaAForecourt/" + row_name).get_children():
			trees.append(child as Node2D)
	var off_lawn := PackedStringArray()
	for tree in trees:
		var data := ground.get_cell_tile_data(ground.local_to_map(ground.to_local(tree.global_position)))
		for corner in [TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER, TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER]:
			var terrain := data.get_terrain_peering_bit(corner)
			if terrain == ASPHALT:
				off_lawn.append("%s at %s" % [tree.name, tree.global_position])
	check_eq(off_lawn, PackedStringArray(), "No tree stands on a road")


func _test_path_is_clear() -> void:
	var space := main.get_world_2d().direct_space_state
	var box := RectangleShape2D.new()
	box.size = PLAYER_BOX
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.collision_mask = WORLD_LAYER
	for index in WALK.size() - 1:
		query.transform = Transform2D(0.0, WALK[index])
		query.motion = WALK[index + 1] - WALK[index]
		check_eq(space.cast_motion(query)[0], 1.0, "The way from %s to %s is clear" % [WALK[index], WALK[index + 1]])
