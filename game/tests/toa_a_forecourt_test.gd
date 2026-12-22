extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/toa_a_forecourt_test.gd
## The Tòa A area on the real main scene: the v02 repaint keeps the draft's silhouette, the forecourt ground is
## display only, every tree stands on the lawn, and the path from the campus road to the plaza stays clear.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const ART := "res://assets/campus/buildings/uit_building_toa_a_v02.png"
const DRAFT := "res://assets/campus/buildings/building_07_draft_v01.png"
const WORLD_LAYER := 2
const PLAYER_BOX := Vector2(13, 14)
const ASPHALT := 0
const ROWS := {"Benches": 5, "PathTreesLeft": 3, "PathTreesRight": 3, "DiagonalTreesRight": 3}
const LAWN_TREES := 8
## The walk from the road, along the path, past the quest point, to the plaza.
const WALK: Array[Vector2] = [Vector2(-520, -214), Vector2(-720, -400), Vector2(-720, -640)]
## The walkway between Tòa A's planted bed and the bench row at the edge of the lawn, from the path to the east side of the plaza (owner, 2026-12-22).
const BENCH_WALK: Array[Vector2] = [Vector2(-720, -621), Vector2(-430, -621), Vector2(-390, -690)]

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
	_test_path_is_clear(WALK)
	_test_path_is_clear(BENCH_WALK)
	_test_benches_line_the_edge()
	check(true, "Ran to the end")
	current_scene.queue_free()
	await ticks(1)


func _test_building() -> void:
	var draft_sprite := main.get_node("World/BuildingArt/building_07") as Sprite2D
	check(not draft_sprite.visible, "The one-piece Tòa A is hidden")
	_test_columns(draft_sprite.global_position + draft_sprite.offset)
	var art := Image.load_from_file(ProjectSettings.globalize_path(ART))
	var draft := Image.load_from_file(ProjectSettings.globalize_path(DRAFT))
	check_eq(art.get_size(), draft.get_size(), "Tòa A keeps the draft's size")
	var different := 0
	for y in art.get_height():
		for x in art.get_width():
			if (art.get_pixel(x, y).a > 0.5) != (draft.get_pixel(x, y).a > 0.5):
				different += 1
	check_eq(different, 0, "Tòa A keeps the draft's silhouette")


## World/ToaA is the picture cut into columns (PD-118): put together again they are the whole picture, in place.
func _test_columns(top_left: Vector2) -> void:
	var building := main.get_node("World/ToaA") as Node2D
	check(building.y_sort_enabled, "Tòa A's columns sort with the player")
	var art := Image.load_from_file(ProjectSettings.globalize_path(ART))
	var joined := Image.create_empty(art.get_width(), art.get_height(), false, art.get_format())
	var misplaced := PackedStringArray()
	for column: Sprite2D in building.get_children():
		var drawn_at := column.global_position + column.offset - top_left
		if column.texture.resource_path != ART or column.global_scale != Vector2.ONE or column.centered \
				or not column.region_enabled or drawn_at != column.region_rect.position:
			misplaced.append(column.name)
		joined.blit_rect(art, Rect2i(column.region_rect), Vector2i(drawn_at))
	check(misplaced.is_empty(), "Every column shows its own part of the art at 1x, in place (%s)" % [misplaced])
	var different := 0
	for y in art.get_height():
		for x in art.get_width():
			var a := art.get_pixel(x, y)
			var b := joined.get_pixel(x, y)
			if a.a != b.a or (a.a > 0.0 and a != b):
				different += 1
	check_eq(different, 0, "The columns together are the whole Tòa A")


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
	for row_name in ["PathTreesLeft", "PathTreesRight", "DiagonalTreesRight"]:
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


func _test_path_is_clear(walk: Array[Vector2]) -> void:
	var space := main.get_world_2d().direct_space_state
	var box := RectangleShape2D.new()
	box.size = PLAYER_BOX
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.collision_mask = WORLD_LAYER
	for index in walk.size() - 1:
		query.transform = Transform2D(0.0, walk[index])
		query.motion = walk[index + 1] - walk[index]
		check_eq(space.cast_motion(query)[0], 1.0, "The way from %s to %s is clear" % [walk[index], walk[index + 1]])


## The bench row stands on the paving, along its south edge.
func _test_benches_line_the_edge() -> void:
	var plaza := (main.get_node("ToaAForecourtGround/Plaza") as Polygon2D).polygon
	for bench in main.get_node("World/ToaAForecourt/Benches").get_children():
		var feet := (bench as Node2D).global_position
		check(Geometry2D.is_point_in_polygon(feet, plaza) and not Geometry2D.is_point_in_polygon(feet + Vector2(0, 10), plaza),
				"%s stands at the edge of the paving" % bench.name)
