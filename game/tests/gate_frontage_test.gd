extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/gate_frontage_test.gd
## The gate A frontage on the real main scene: FenceRun art at 1x, a sealed fence line from world edge to world edge,
## the older fence pieces out of physics, the gate's open art, the debug dressing hidden, the ground patch and the
## planting. Also FenceRun on fixtures.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const FENCE_RUN := "res://scenes/world/entrance/fence_run.tscn"
const WORLD_LAYER := 2
const PLAYER_BOX := Vector2(13, 14)
const SWEEP_REACH := 24.0
const ASPHALT := 0
const PAVEMENT := 1
## Asphalt pockets in the generated ground, one near the gate and one on the long left run.
const POCKETS: Array[Vector2] = [Vector2(148, 4), Vector2(212, 52), Vector2(-460, 164)]
## The frontage line, west wall to east wall.
const LINE: Array[Vector2] = [
	Vector2(-2304, 307), Vector2(-2178, 310), Vector2(-268, 119), Vector2(-228, 119), Vector2(-100, -9),
	Vector2(92, -9), Vector2(214, -9), Vector2(220, 3), Vector2(284, 67), Vector2(764, 19), Vector2(848, 16),
]

var main: Node2D
var barrier: GateBarrier


func run_tests() -> void:
	await _test_fixtures()
	var scene := (load(MAIN_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await ticks(3)
	main = scene as Node2D
	barrier = main.get_node("World/GateA/Barrier") as GateBarrier
	_test_art()
	_test_dressing_hidden()
	_test_old_fence_is_gone()
	_test_street()
	_test_ground_patch()
	_test_planting()
	check_eq(_leaks(), PackedInt32Array(), "With the gate closed the frontage has no gap a player fits through")
	barrier.open()
	await ticks(3)
	_test_open_gate()
	barrier.close()
	await ticks(3)
	check(not (barrier.get_node("OpenArt") as CanvasItem).visible, "Closing hides the folded leaves")
	check((barrier.get_node("ClosedArt") as CanvasItem).visible, "Closing shows the closed leaves")
	check(true, "Ran to the end")
	current_scene.queue_free()
	await ticks(1)


func _test_fixtures() -> void:
	var flat := await _fixture(PackedVector2Array([Vector2(0, 0), Vector2(120, 0)]))
	check_eq(_count(flat, "Panel_"), 2, "Flat: two bays")
	check_eq(_count(flat, "Pillar_"), 3, "Flat: a pillar at each post")
	var slope := await _fixture(PackedVector2Array([Vector2(0, 12), Vector2(120, 0)]))
	check_eq(_count(slope, "Panel_"), 2, "Slope: two bays")
	check_eq(_sprite(slope, "Panel_").texture, FenceRun.SLOPE, "Slope uses the slope panel")
	var reversed := await _fixture(PackedVector2Array([Vector2(120, 0), Vector2(0, 12)]))
	check_eq(_count(reversed, "Panel_"), 2, "A run may be listed right to left")
	var down := await _fixture(PackedVector2Array([Vector2(0, 0), Vector2(64, 64)]))
	check_eq(_count(down, "Panel_"), 4, "Diagonal: one panel per 16 px")
	check_eq(_sprite(down, "Panel_").texture, FenceRun.DIAG_DOWN, "Down to the right uses its own panel")
	var up := await _fixture(PackedVector2Array([Vector2(0, 64), Vector2(64, 0)]))
	check_eq(_sprite(up, "Panel_").texture, FenceRun.DIAG_UP, "Up to the right uses its own panel")
	var short := await _fixture(PackedVector2Array([Vector2(0, 0), Vector2(42, 0)]))
	var panel := _sprite(short, "Panel_")
	check(panel.region_enabled and panel.region_rect.size.x == 35.0, "A short bay crops its panel at native size")
	var open_start := await _fixture(PackedVector2Array([Vector2(0, 0), Vector2(60, 0)]), false)
	check_eq(_count(open_start, "Pillar_"), 1, "pillar_at_start false leaves the start to an existing pillar")
	var odd := await _fixture(PackedVector2Array([Vector2(0, 0), Vector2(60, 25)]))
	check_eq(_count(odd, "Panel_"), 0, "An unsupported slope has no art")
	check_eq((odd.get_node("Collision") as Node).get_child_count(), 1, "An unsupported slope keeps its collision")


func _fixture(points: PackedVector2Array, pillar_at_start: bool = true) -> FenceRun:
	var run := (load(FENCE_RUN) as PackedScene).instantiate() as FenceRun
	run.points = points
	run.pillar_at_start = pillar_at_start
	root.add_child(run)
	await ticks(1)
	run.queue_free()
	return run


func _count(run: FenceRun, prefix: String) -> int:
	var total := 0
	for child in run.get_children():
		if String(child.name).begins_with(prefix):
			total += 1
	return total


func _sprite(run: FenceRun, prefix: String) -> Sprite2D:
	for child in run.get_children():
		if String(child.name).begins_with(prefix):
			return child as Sprite2D
	return null


func _test_art() -> void:
	var runs := main.get_node("World/GateFrontage").get_children().filter(func(node: Node) -> bool: return node is FenceRun)
	check_eq(runs.size(), 3, "Three fence runs on the frontage")
	check((main.get_node("World/GateFrontage") as Node2D).y_sort_enabled, "The frontage Y-sorts with the player")
	var sprites := 0
	var bad := PackedStringArray()
	for run: FenceRun in runs:
		check(run.y_sort_enabled, "%s Y-sorts" % run.name)
		for child in run.get_children():
			var sprite := child as Sprite2D
			if sprite == null:
				continue
			sprites += 1
			var on_grid := sprite.position == sprite.position.round() and sprite.offset == sprite.offset.round()
			if sprite.scale != Vector2.ONE or sprite.rotation != 0.0 or not on_grid:
				bad.append("%s/%s" % [run.name, sprite.name])
	check_eq(sprites, 100, "The runs build every panel and pillar")
	check_eq(bad, PackedStringArray(), "Fence sprites are at 1x, unrotated and on the pixel grid")


func _test_dressing_hidden() -> void:
	for path in ["World/FenceRows", "World/GateAArtSet/ScaleTest", "World/GateAArtSet/Gate/LeftGateLeaf", "World/GateAArtSet/Gate/RightGateLeaf",
			"Phase02/Gate/gate_a/Adjust/Generated/Marker", "Phase02/Gate/gate_b/Adjust/Generated/Marker",
			"Phase02/Gate/gate_a/Adjust/Generated/Label", "Phase02/Gate/gate_b/Adjust/Generated/Label"]:
		var node := main.get_node_or_null(path) as CanvasItem
		check(node != null and not node.visible, "%s stays hidden" % path)


func _test_old_fence_is_gone() -> void:
	for path in ["World/FenceRows", "Phase02/Fences/fence_29db2da7/Adjust/Collision", "Phase02/Fences/fence_a68e9c88/Adjust/Collision"]:
		var node := main.get_node_or_null(path)
		check(node != null and node.process_mode == Node.PROCESS_MODE_DISABLED, "%s is out of physics" % path)
	check(not _solid_at(Vector2(174, 24)), "The invisible data fence in front of the sign is gone")
	check(not _solid_at(Vector2(-407, 123)), "The generated row is gone")
	check(not _solid_at(Vector2(-140, -13)), "The parked left leaf is gone")


func _test_street() -> void:
	var street := main.get_node("StreetBackdrop") as Polygon2D
	check(street.z_index < (main.get_node("Ground") as CanvasItem).z_index, "The street is drawn below the ground")
	check_eq(street.get_child_count(), 0, "The street is display only")


func _test_open_gate() -> void:
	check((barrier.get_node("OpenArt") as CanvasItem).visible, "Opening shows the folded leaves")
	check(not (barrier.get_node("ClosedArt") as CanvasItem).visible, "Opening hides the closed leaves")
	var leaks := _leaks()
	check(not leaks.is_empty(), "The open gate lets a player through")
	check(leaks[0] >= -80 and leaks[-1] <= 72, "Only the gate opening is passable (x %d to %d)" % [leaks[0], leaks[-1]])
	check(leaks[-1] - leaks[0] >= 120, "The opening stays wide (%d px)" % (leaks[-1] - leaks[0]))


func _test_ground_patch() -> void:
	var ground := main.get_node("Ground") as TileMapLayer
	var patch := main.get_node("GateGroundPatch") as TileMapLayer
	check(patch.z_index > ground.z_index, "The patch is drawn above the ground")
	check_eq(patch.position, ground.position, "The patch shares the ground grid")
	check_eq(patch.tile_set, ground.tile_set, "The patch shares the ground tiles")
	for pocket in POCKETS:
		var cell := patch.local_to_map(patch.to_local(pocket))
		check_eq(_corners(ground, cell).has(ASPHALT), true, "The ground has an asphalt pocket at %s" % pocket)
		check_eq(_corners(patch, cell).has(ASPHALT), false, "The patch covers the pocket at %s" % pocket)


func _test_planting() -> void:
	var ground := main.get_node("Ground") as TileMapLayer
	var trees := main.get_node("World/GateFrontage/Trees").get_children()
	check_eq(trees.size(), 20, "Twenty trees behind the frontage")
	var off_lawn := PackedStringArray()
	for tree: Node2D in trees:
		var corners := _corners(ground, ground.local_to_map(ground.to_local(tree.global_position)))
		if corners.has(ASPHALT) or corners.has(PAVEMENT):
			off_lawn.append(String(tree.name))
	check_eq(off_lawn, PackedStringArray(), "Every tree stands on the lawn")
	var bed := main.get_node("World/GateFrontage/ShrubBed") as Node2D
	var sign_x := (main.get_node("World/GateAArtSet/Dressing/StoneSign") as Node2D).global_position.x
	check_eq(bed.global_position.x, sign_x, "The shrub bed is centred on the stone sign")
	check((main.get_node("World/GateFrontage") as Node2D).y_sort_enabled, "The bed sorts with the player")


func _corners(layer: TileMapLayer, cell: Vector2i) -> Array[int]:
	var data := layer.get_cell_tile_data(cell)
	if data == null:
		return []
	return [
		data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER),
		data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER),
		data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER),
		data.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER),
	]


## Sweeps a player-sized box across the frontage line every 4 px. Returns each x where it gets through.
func _leaks() -> PackedInt32Array:
	var leaks := PackedInt32Array()
	var space := main.get_world_2d().direct_space_state
	var box := RectangleShape2D.new()
	box.size = PLAYER_BOX
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.collision_mask = WORLD_LAYER
	query.motion = Vector2(0, -2.0 * SWEEP_REACH)
	var x := int(LINE[0].x) + 8
	while x < int(LINE[-1].x) - 8:
		query.transform = Transform2D(0.0, Vector2(x, _line_y(x) + SWEEP_REACH))
		if space.cast_motion(query)[0] >= 1.0:
			leaks.append(x)
		x += 4
	return leaks


func _line_y(x: float) -> float:
	for index in LINE.size() - 1:
		var a := LINE[index]
		var b := LINE[index + 1]
		if x >= a.x and x <= b.x:
			return lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
	return LINE[-1].y


func _solid_at(point: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = WORLD_LAYER
	return not main.get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()
