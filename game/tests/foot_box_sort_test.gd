extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/foot_box_sort_test.gd
## GF-08: the player's collision box is a strip at the feet, so it walks up close to an object's lower edge. The player
## is Y-sorted by its origin, 7 px above its feet, and the art around it by its own sort point (most props at their
## ground line, the classroom chairs at the top of their seat). Walking up from the south into every blocking
## rectangle of every prop scene and interior level, the player stops with its origin below the sort point of every
## piece of art in its body's column whose sort point is above its feet: it is drawn in front of what it stands in
## front of, never behind it (a chair, a bench, a lamp). Art that sorts below the feet (a canopy or post of a shed the
## player is under) may cover it. The lecturer's chair, reached from the north, is in classroom_room_test.

const PLAYER := "res://scenes/player/player.tscn"
const PROP_DIRS: Array[String] = ["res://scenes/props", "res://scenes/campus/gate_demo/props", "res://scenes/campus/parking",
		"res://scenes/levels/toa_a/props", "res://scenes/levels/toa_b/props", "res://scenes/levels/toa_c/props"]
const EXTRA_PROPS: Array[String] = ["res://scenes/world/classroom_desk.tscn"]
const LEVELS_DIR := "res://data/levels"
## The campus is left to its prop scenes: its rows of parked bikes and posts, fence panels on slopes and diagonal
## planters sort piece by piece against one collider each, so a player stopped beside one piece can sort a few pixels
## above the next one with any box (the old 13x14 box too); that is not the walk-up this suite is about.
const SKIPPED_LEVELS: Array[StringName] = [&"level_campus"]
const WALLS := 2
const SPACING := 400.0
const START_BELOW := 24.0
const STEP := 8.0
const MAX_PER_RECT := 32

var box_top := 0.0
var box_bottom := 0.0
var box_half_width := 0.0


func run_tests() -> void:
	var player := (load(PLAYER) as PackedScene).instantiate() as Player
	var foot := player.get_node("CollisionShape2D") as CollisionShape2D
	box_top = foot.position.y - (foot.shape as RectangleShape2D).size.y / 2.0
	box_bottom = foot.position.y + (foot.shape as RectangleShape2D).size.y / 2.0
	box_half_width = (foot.shape as RectangleShape2D).size.x / 2.0
	player.free()
	check(box_top < 0.0, "The box reaches above the player's origin (top %.0f), so the origin stays below an object's lower edge" % box_top)
	await _test_props()
	await _test_levels()


func _test_props() -> void:
	var world := Node2D.new()
	world.y_sort_enabled = true
	root.add_child(world)
	var paths: Array[String] = []
	for dir_path in PROP_DIRS:
		for file in ResourceLoader.list_directory(dir_path):
			if file.ends_with(".tscn"):
				paths.append(dir_path.path_join(file))
	paths.append_array(EXTRA_PROPS)
	var column := 0
	for path in paths:
		var prop := (load(path) as PackedScene).instantiate() as Node2D
		if prop == null:
			continue
		prop.position = Vector2(column * SPACING, 0.0)
		prop.name = path.get_file().get_basename()
		world.add_child(prop)
		column += 1
	var result := await _walk_up(world)
	check(result.walked >= 60, "The player walked up to the props (%d stopped at what they walked at)" % result.walked)
	check(result.behind.is_empty(), "A player stopped at a prop from the south is drawn in front of it (%d behind: %s)" % [result.behind.size(), result.behind])
	world.queue_free()
	await ticks(1)


func _test_levels() -> void:
	for file in ResourceLoader.list_directory(LEVELS_DIR):
		var level := load(LEVELS_DIR.path_join(file)) as LevelDefinition
		if level == null or level.scene == null or SKIPPED_LEVELS.has(level.level_id):
			continue
		var scene := level.scene.instantiate() as Node2D
		root.add_child(scene)
		await ticks(2)
		var facade := scene.get_node_or_null("LevelFacade") as LevelFacade
		var pool := facade.player.get_parent() as Node2D if facade != null and facade.player != null else null
		check(pool != null and pool.y_sort_enabled, "%s draws players in a Y-sorted node" % level.level_id)
		if pool != null:
			var result := await _walk_up(pool)
			check(result.walked > 0, "%s: the player walked up to its walls and objects (%d)" % [level.level_id, result.walked])
			check(result.behind.is_empty(), "%s: a player stopped at an object from the south is drawn in front of it (%d behind: %s)" % [level.level_id, result.behind.size(), result.behind])
		scene.queue_free()
		await ticks(1)


## Puts a player south of every blocking rectangle in `pool`, walks them all up and lists the art drawn over a
## player that stopped at its rectangle while sorting above its feet.
func _walk_up(pool: Node2D) -> Dictionary:
	var items: Array[CanvasItem] = []
	for item: CanvasItem in pool.find_children("*", "CanvasItem", true, false):
		if not _in_player(item):
			items.append(item)
	var probes: Array[Dictionary] = []
	for rect in _blocking_rects(pool):
		# Walk up at points along the rectangle's lower edge, at most STEP apart.
		var span := maxf(rect.size.x - box_half_width * 2.0, 0.0)
		var count := mini(int(ceil(span / STEP)) + 1, MAX_PER_RECT)
		var xs: Array[float] = [rect.get_center().x]
		for i in count if count > 1 else 0:
			xs.append(rect.position.x + box_half_width + span * i / (count - 1))
		for x in xs:
			var player := (load(PLAYER) as PackedScene).instantiate() as Player
			player.position = pool.to_local(Vector2(x, rect.end.y + START_BELOW))
			pool.add_child(player)
			probes.append({"rect": rect, "player": player})
	await ticks(2)
	Input.action_press(&"move_up")
	await ticks(40)
	Input.action_release(&"move_up")
	await ticks(1)
	var walked := 0
	var behind: Array[String] = []
	for probe in probes:
		var player := probe.player as Player
		var rect := probe.rect as Rect2
		var at := player.global_position
		# Only a player stopped by the rectangle it walked at counts (it may start inside or below something else).
		if absf(at.y + box_top - rect.end.y) <= 0.5:
			walked += 1
			# The body column above the box (the paperdoll cell's sides are mostly empty).
			var body := Rect2(at.x - box_half_width, at.y + Paperdoll.CELL_OFFSET.y, box_half_width * 2.0, Paperdoll.CELL_SIZE.y)
			for item: CanvasItem in items:
				if not item.is_visible_in_tree() or item.z_index != 0:
					continue
				var drawn := _drawn_rect(item)
				var sort_y: float = (_sort_anchor(item, pool) as Node2D).global_position.y if _sort_anchor(item, pool) is Node2D else (_sort_anchor(item, pool) as Control).global_position.y
				if drawn.intersection(body).has_area() and sort_y >= at.y and sort_y < at.y + box_bottom:
					var entry := "%s (player y %.2f, art sorts at %.2f)" % [pool.get_path_to(item), at.y, sort_y]
					if not behind.has(entry):
						behind.append(entry)
		player.free()
	return {"walked": walked, "behind": behind}


func _in_player(node: Node) -> bool:
	while node != null:
		if node is Player:
			return true
		node = node.get_parent()
	return false


## The global rectangles the player's box stops at (layer 2): axis-aligned rectangle shapes.
func _blocking_rects(scope: Node) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for shape_node: CollisionShape2D in scope.find_children("*", "CollisionShape2D", true, false):
		var body := shape_node.get_parent() as CollisionObject2D
		var rect_shape := shape_node.shape as RectangleShape2D
		if body == null or body is Area2D or rect_shape == null or shape_node.disabled or body.collision_layer & WALLS == 0 \
				or not is_zero_approx(shape_node.global_rotation):
			continue
		var size := rect_shape.size * shape_node.global_scale.abs()
		rects.append(Rect2(shape_node.global_position - size / 2.0, size))
	return rects


## The node whose global y places `item` in the pool's Y-sort: the highest ancestor below a node without Y-sort.
func _sort_anchor(item: CanvasItem, pool: Node2D) -> CanvasItem:
	var node := item
	while node.get_parent() != pool and not (node.get_parent() as CanvasItem).y_sort_enabled:
		node = node.get_parent() as CanvasItem
	return node


func _drawn_rect(item: CanvasItem) -> Rect2:
	if item is Sprite2D:
		var sprite := item as Sprite2D
		return sprite.get_global_transform() * sprite.get_rect() if sprite.texture != null else Rect2()
	if item is Control:
		return (item as Control).get_global_rect()
	if item is Polygon2D and not (item as Polygon2D).polygon.is_empty():
		var points := (item as Polygon2D).polygon
		var bounds := Rect2(points[0], Vector2.ZERO)
		for point in points:
			bounds = bounds.expand(point)
		return (item as Polygon2D).get_global_transform() * bounds
	return Rect2()
