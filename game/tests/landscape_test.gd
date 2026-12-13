extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/landscape_test.gd
## Outdoor landscaping on the real main scene (P3c): props sit on whole pixels, keep off the roads, leave the
## campus locations and the entrance footpath free, and the Phase 02 furniture marks they replace are hidden.
## Reachability of every location with these props in place is covered by campus_boundary_test.gd.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const WORLD_LAYER := 2
const PLAYER_BOX := Vector2(13, 14)
const AREAS: Array[String] = ["GateA", "ToaA", "SanCo", "ToaC", "North", "Parking", "Lawns"]
## The motorbike parking's parts (docs/CAMPUS_REFERENCE.md, Motorbike parking).
const PARKING_PARTS: Array[String] = ["Marks", "Gate1", "Gate2", "Lane", "Hall", "HallBikes", "SouthStrip", "RoadSide"]
## Parking props that stand on the lane's asphalt by design, as in the owner's video: the movable barriers on its west
## edge and the bikes parked along the tall west wall.
const ON_ROAD_BY_DESIGN: Array[String] = ["Parking/Gate2/Rail", "Parking/Lane/L2/Rail", "Parking/Lane/L4/BikesW"]
## The paved verge east of the entrance road, from the gate to the Tòa E forecourt.
const FOOTPATH_FROM := Vector2(72, -40)
const FOOTPATH_TO := Vector2(72, -700)
const BARRIER_POINTS: Array[Vector2] = [
	Vector2(-1927, -2466),
	Vector2(-927, -2351),
	Vector2(-2002, -1281),
	Vector2(-1642, -573),
	Vector2(-1142, -256),
	Vector2(-202, -506),
	Vector2(488, -2206),
	Vector2(183, -456),
]
## Trunks of two trees stand at least this far apart (a round or tall canopy is 32 px wide), over the whole campus.
const TREE_GAP := 24.0
## Grass-plot rows are open lines of trees, not hedges: a canopy is 32 px wide.
const GRASS_ROW_GAP := 48.0
const GRASS_ROW_TO_TREE_GAP := 40.0
const OPEN_PAVED_POINTS: Array[Vector2] = [
	Vector2(-1700, -2000),
	Vector2(-371, -686),
	Vector2(675, -1527),
	Vector2(-237, -2536),
]

var main: Node2D
var landscape: Node2D


func run_tests() -> void:
	main = (load(MAIN_SCENE) as PackedScene).instantiate() as Node2D
	root.add_child(main)
	current_scene = main
	await ticks(3)
	landscape = main.get_node_or_null("World/Landscape") as Node2D
	check(landscape != null and landscape.y_sort_enabled, "World/Landscape exists and sorts with the player")
	if landscape == null:
		return
	_test_areas()
	_test_props()
	_test_clearances()
	_test_grass_plot_barriers()
	_test_san_co()
	_test_trees()


func _test_areas() -> void:
	var names: Array[String] = []
	for area in landscape.get_children():
		names.append(String(area.name))
		check((area as Node2D).y_sort_enabled, "%s is Y-sorted" % area.name)
	check_eq(names, AREAS, "Landscape areas")
	check(landscape.get_node("Lawns").get_child_count() >= 80, "Trees stand on the open lawns (%d)" % landscape.get_node("Lawns").get_child_count())
	var parts: Array[String] = []
	for part in landscape.get_node("Parking").get_children():
		parts.append(String(part.name))
	check_eq(parts, PARKING_PARTS, "Motorbike parking parts")
	check(not (main.get_node("Phase02/Details") as CanvasItem).visible, "The Phase 02 furniture marks are hidden")


func _bodies() -> Array[Node]:
	return landscape.find_children("*", "StaticBody2D", true, false)


func _test_props() -> void:
	var roads: Array[PackedVector2Array] = []
	for node in main.get_node("CampusGroundV02/Roads").get_children():
		# Slivers hidden by main.tscn (under the Sân cờ plaza) are not drawn, so they are not roads to keep off.
		if (node as Polygon2D).visible:
			roads.append((node as Polygon2D).polygon)
	# Parking surfaces painted over the road (the checkpoint patches, the strip) are not road to keep off.
	var paved: Array[PackedVector2Array] = []
	for node in main.get_node("CampusGroundV02/Courts").get_children():
		var court := node as Polygon2D
		if court.visible and court.texture != null and court.texture.resource_path.contains("parking"):
			paved.append(court.polygon)
	# So are the parking pads of the hand-owned overlay (the strip pad, the hall's apron; it sits at the origin).
	for node in main.get_node("ParkingGround").find_children("*", "Polygon2D", true, false):
		var pad := node as Polygon2D
		if pad.texture != null and pad.texture.resource_path.contains("parking"):
			paved.append(pad.polygon)
	var fractional := PackedStringArray()
	var on_road := PackedStringArray()
	var wrong_layer := PackedStringArray()
	for body in _bodies():
		var b := body as StaticBody2D
		var p := b.global_position
		if p != p.round():
			fractional.append(str(b.get_path()))
		if b.collision_layer != WORLD_LAYER or b.collision_mask != 0:
			wrong_layer.append(str(b.get_path()))
		if _on_road_by_design(str(b.get_path())) or _inside_any(p, paved):
			continue
		if _inside_any(p, roads):
			on_road.append("%s %s" % [b.name, p])
	check(_bodies().size() > 150, "Landscape props are in the scene (%d bodies)" % _bodies().size())
	check(fractional.is_empty(), "Every prop sits on whole pixels (%s)" % [fractional])
	check(wrong_layer.is_empty(), "Every prop footprint is on the world layer only (%s)" % [wrong_layer])
	check(on_road.is_empty(), "No prop stands on a road (%s)" % [on_road])


func _inside_any(p: Vector2, rings: Array[PackedVector2Array]) -> bool:
	for ring in rings:
		if Geometry2D.is_point_in_polygon(p, ring):
			return true
	return false


func _on_road_by_design(path: String) -> bool:
	for part in ON_ROAD_BY_DESIGN:
		if path.contains("/Landscape/" + part):
			return true
	return false


func _occupied(at: Vector2) -> bool:
	var shape := RectangleShape2D.new()
	shape.size = PLAYER_BOX
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, at)
	query.collision_mask = WORLD_LAYER
	return not main.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _test_clearances() -> void:
	for trigger in main.get_node("World/Locations").get_children():
		check(not _occupied((trigger as Node2D).global_position), "%s is not blocked by a prop" % trigger.name)
	for npc in main.get_node("World/NPCs").get_children():
		var at := (npc as Node2D).global_position
		check(not _occupied(at + Vector2(0, 20)) or not _occupied(at + Vector2(0, -20)) or not _occupied(at + Vector2(20, 0)) or not _occupied(at + Vector2(-20, 0)),
			"%s can still be approached" % npc.name)
	var blocked := PackedVector2Array()
	var steps := int(FOOTPATH_FROM.distance_to(FOOTPATH_TO) / 8.0)
	for i in steps + 1:
		var p := FOOTPATH_FROM.lerp(FOOTPATH_TO, float(i) / steps)
		if _occupied(p):
			blocked.append(p)
	check(blocked.is_empty(), "The footpath beside the entrance road is clear (%s)" % [blocked])


func _test_grass_plot_barriers() -> void:
	var blockers := landscape.get_node_or_null("Lawns/GrassPlotBlockers") as Node2D
	check(blockers != null, "Grass plot boundaries have blockers")
	if blockers == null:
		return
	var shape := RectangleShape2D.new()
	shape.size = PLAYER_BOX
	for at in BARRIER_POINTS:
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = shape
		query.transform = Transform2D(0.0, at)
		query.collision_mask = WORLD_LAYER
		var blocked := false
		for hit in main.get_world_2d().direct_space_state.intersect_shape(query, 64):
			var body := hit["collider"] as Node
			if body != null and blockers.is_ancestor_of(body):
				blocked = true
				break
		check(blocked, "Grass plot boundary at %s blocks the player" % at)
	var trees := landscape.get_node_or_null("Lawns/GrassPlotTrees") as Node2D
	check(trees != null and trees.get_child_count() > 0, "Tree rows mark the grass boundaries")
	if trees != null:
		_test_grass_plot_tree_placement(trees)
	_test_west_lawn_boundary(blockers)
	for layer in ["Roads", "Verges", "Courts", "Pavement"]:
		var overlaps := PackedStringArray()
		for body in blockers.get_children():
			var wall_shape := body.get_node("CollisionPolygon2D") as CollisionPolygon2D
			var wall := wall_shape.global_transform * wall_shape.polygon
			for ground in main.get_node("CampusGroundV02/%s" % layer).get_children():
				var surface := ground as Polygon2D
				if surface == null or not surface.visible:
					continue
				if layer == "Pavement" and not String(surface.name).begins_with("walkway_"):
					continue
				if not Geometry2D.intersect_polygons(wall, surface.global_transform * surface.polygon).is_empty():
					overlaps.append("%s/%s" % [body.name, surface.name])
		check(overlaps.is_empty(), "Grass barriers keep off %s (%s)" % [layer, overlaps])
	var forecourt_overlaps := PackedStringArray()
	for body in blockers.get_children():
		var wall_shape := body.get_node("CollisionPolygon2D") as CollisionPolygon2D
		var wall := wall_shape.global_transform * wall_shape.polygon
		for name in ["Plaza", "Path"]:
			var surface := main.get_node("ToaAForecourtGround/%s" % name) as Polygon2D
			if not Geometry2D.intersect_polygons(wall, surface.global_transform * surface.polygon).is_empty():
				forecourt_overlaps.append("%s/%s" % [body.name, name])
	check(forecourt_overlaps.is_empty(), "Grass barriers keep off the Tòa A forecourt and path (%s)" % [forecourt_overlaps])
	for at in OPEN_PAVED_POINTS:
		check(not _occupied(at), "Paved area at %s stays open" % at)


func _test_west_lawn_boundary(blockers: Node2D) -> void:
	var edges := [
		[Vector2(-1527, -706), Vector2(-1950, -216)],
		[Vector2(-1950, -216), Vector2(-2052, -216)],
		[Vector2(-2052, -216), Vector2(-2044, -510)],
		[Vector2(-2044, -510), Vector2(-1934, -800)],
		[Vector2(-1934, -800), Vector2(-1862, -921)],
	]
	var shape := RectangleShape2D.new()
	shape.size = PLAYER_BOX
	var gaps := PackedVector2Array()
	for edge in edges:
		var start: Vector2 = edge[0]
		var end: Vector2 = edge[1]
		var steps := ceili(start.distance_to(end) / 8.0)
		for i in steps + 1:
			var at := start.lerp(end, float(i) / steps)
			var query := PhysicsShapeQueryParameters2D.new()
			query.shape = shape
			query.transform = Transform2D(0.0, at)
			query.collision_mask = WORLD_LAYER
			var blocked := false
			for hit in main.get_world_2d().direct_space_state.intersect_shape(query, 64):
				if blockers.is_ancestor_of(hit["collider"] as Node):
					blocked = true
					break
			if not blocked:
				gaps.append(at)
	check(gaps.is_empty(), "The expanded west lawn boundary has no gaps (%s)" % [gaps])


func _test_grass_plot_tree_placement(trees: Node2D) -> void:
	var points: Array[Vector2] = []
	for row in trees.get_children():
		for tree in row.get_children():
			points.append((tree as Node2D).global_position)
	var rows := points.size()
	for node in landscape.get_node("Lawns").get_children():
		if String(node.name).begins_with("Tree"):
			points.append((node as Node2D).global_position)
	for node in main.get_node("World/ToaAForecourt").get_children():
		if String(node.name).begins_with("Lawn"):
			points.append((node as Node2D).global_position)
		elif node is PropRow and String(node.name).contains("Trees"):
			for tree in node.get_children():
				points.append((tree as Node2D).global_position)
	var off_grass := PackedStringArray()
	var too_close := PackedStringArray()
	var forecourt := main.get_node("ToaAForecourtGround")
	for i in points.size():
		var point := points[i]
		for offset in [Vector2.ZERO, Vector2(-4, 0), Vector2(4, 0), Vector2(0, -3), Vector2(0, 3)]:
			var at: Vector2 = point + offset
			var on_grass := true
			for layer in ["Pavement", "Verges", "Kerbs", "Roads", "Courts"]:
				for child in main.get_node("CampusGroundV02/%s" % layer).get_children():
					var surface := child as Polygon2D
					if surface == null or not surface.is_visible_in_tree():
						continue
					if Geometry2D.is_point_in_polygon(surface.to_local(at), surface.polygon):
						on_grass = surface.texture != null and surface.texture.resource_path.contains("grass")
			for path in ["Plaza", "Path"]:
				var overlay := forecourt.get_node(path) as Polygon2D
				if Geometry2D.is_point_in_polygon(overlay.to_local(at), overlay.polygon):
					on_grass = false
			if not on_grass:
				off_grass.append(str(at))
				break
		for j in range(i + 1, points.size()):
			var minimum := GRASS_ROW_GAP if j < rows else GRASS_ROW_TO_TREE_GAP
			if point.distance_to(points[j]) < minimum:
				too_close.append("%s / %s" % [point, points[j]])
	check(off_grass.is_empty(), "Grass plot tree footprints keep off visible paving and courts (%s)" % [off_grass])
	check(too_close.is_empty(), "Grass plot trees do not crowd each other or existing trees (%s)" % [too_close])


func _test_san_co() -> void:
	var san_co := landscape.get_node_or_null("SanCo") as Node2D
	check(san_co != null, "World/Landscape/SanCo exists")
	if san_co == null:
		return
	_test_san_co_flags(san_co)
	_test_san_co_front(san_co)
	var ground := main.get_node_or_null("SanCoGround") as Node2D
	check(ground != null, "SanCoGround is in the main scene")
	if ground != null:
		check_eq(ground.z_index, -48, "SanCoGround draws above CampusGroundV02 and below World")
		check(ground.find_children("*", "CollisionObject2D", true, false).is_empty(), "SanCoGround is display only")
		check(is_equal_approx(fposmod(ground.global_position.x, 16.0), 0.0) and is_equal_approx(fposmod(ground.global_position.y, 16.0), 0.0),
			"SanCoGround aligns to the 16 px paver grid (%s)" % ground.global_position)
	for stray_path in [
		"CampusGroundV02/Lawn/lawn_7c516110_0",
		"CampusGroundV02/Pavement/pavement_95957e27_0_hole4",
		"CampusGroundV02/Pavement/pavement_95957e27_0_hole5",
		"CampusGroundV02/Verges/road_12bdbb69_0",
		"CampusGroundV02/Verges/road_12bdbb69_1",
		"CampusGroundV02/Kerbs/road_12bdbb69_0",
		"CampusGroundV02/Kerbs/road_12bdbb69_1",
		"CampusGroundV02/Roads/road_12bdbb69_0",
		"CampusGroundV02/Roads/road_12bdbb69_1",
	]:
		var stray := main.get_node_or_null(stray_path) as CanvasItem
		check(stray != null and not stray.visible, "Stray GroundV02 sliver %s is hidden" % stray_path)


## Line-up after the owner's photos: bare, white emblem, national (tallest), UIT, bare; all behind the sculpture.
func _test_san_co_flags(san_co: Node2D) -> void:
	const EXPECTED: Array[StringName] = [&"", &"emblem", &"vn", &"uit", &""]
	const MIN_BEHIND := 20.0
	var poles: Array[SanCoFlagpole] = []
	for i in 5:
		var pole := san_co.get_node_or_null("Flagpole%d" % i) as SanCoFlagpole
		check(pole != null, "SanCo has Flagpole%d (SanCoFlagpole)" % i)
		if pole != null:
			poles.append(pole)
	if poles.size() != 5:
		return
	var starts: Dictionary = {}
	for i in 5:
		var pole := poles[i]
		var flag := pole.get_node("Flag") as AnimatedSprite2D
		check_eq(pole.flag, EXPECTED[i], "Flagpole%d flies the expected flag" % i)
		check_eq(flag.visible, EXPECTED[i] != &"", "Flagpole%d flag visibility matches" % i)
		if flag.visible:
			check(flag.is_playing() and flag.animation == EXPECTED[i], "Flagpole%d flag waves (%s)" % [i, flag.animation])
			starts["%d:%.2f" % [flag.frame, flag.frame_progress]] = true
		if i != 2:
			check(poles[2].pole_height() > pole.pole_height(), "The national flag's pole is taller than Flagpole%d" % i)
	check(starts.size() == 3, "The three flags start at different points of the wave (%s)" % [starts.keys()])
	var sculpture := san_co.get_node_or_null("UITSculpture") as Node2D
	if sculpture != null:
		for pole in poles:
			check(pole.position.y < sculpture.position.y - MIN_BEHIND,
				"%s stands behind the UIT sculpture (y %s)" % [pole.name, pole.position.y])


## Front of the sculpture after the owner's photos: the welcome sign stands just in front of the letters and hides their
## posts, one continuous clipped hedge runs along the sign's foot, and six bowl planters stand in an even row centred on the letters.
func _test_san_co_front(san_co: Node2D) -> void:
	const LETTER_POSTS := 6
	const HEDGE_MIN_WIDTH := 150
	var sculpture := san_co.get_node_or_null("UITSculpture") as StaticBody2D
	var sign := san_co.get_node_or_null("WelcomeSign") as StaticBody2D
	check(sculpture != null, "SanCo has UITSculpture")
	check(sign != null, "SanCo has WelcomeSign")
	if sculpture == null or sign == null:
		return
	var sprites := sculpture.find_children("*", "Sprite2D", true, false)
	check(sprites.size() == 1 and sculpture.find_children("*", "Polygon2D", true, false).is_empty(),
		"The UIT letters are one sprite, not per-pixel polygons")
	check(sign.position.y > sculpture.position.y, "The welcome sign stands in front of the letters")
	var sign_sprites := sign.find_children("*", "Sprite2D", true, false)
	check(sign_sprites.size() == 1 and sign.find_children("*", "Polygon2D", true, false).is_empty(),
		"The welcome sign is one sprite, not per-pixel polygons")
	if sign_sprites.size() == 1:
		var sign_height := (sign_sprites[0] as Sprite2D).texture.get_height()
		check(sign.position.y - sign_height < sculpture.position.y - LETTER_POSTS,
			"The welcome sign hides the letters' posts (sign top %s)" % (sign.position.y - sign_height))
	check_eq(sign.position.x, sculpture.position.x, "The welcome sign is centred on the letters")
	var hedge := san_co.get_node_or_null("Hedge") as StaticBody2D
	check(hedge != null, "SanCo has one Hedge")
	check(san_co.get_node_or_null("Hedge0") == null, "The hedge is no longer built from 32 px segments")
	if hedge != null:
		check(hedge.position.y > sign.position.y, "The hedge runs in front of the sign's foot")
		check_eq(hedge.position.x, sculpture.position.x, "The hedge is centred on the letters")
		var hedge_sprites := hedge.find_children("*", "Sprite2D", true, false)
		check(hedge_sprites.size() == 1, "The hedge is one sprite, so it has no seams")
		if hedge_sprites.size() == 1:
			check((hedge_sprites[0] as Sprite2D).texture.get_width() >= HEDGE_MIN_WIDTH,
				"The hedge is as wide as the welcome sign (%d px)" % (hedge_sprites[0] as Sprite2D).texture.get_width())
	var xs: Array[float] = []
	for i in 6:
		var planter := san_co.get_node_or_null("Planter%d" % i) as Node2D
		check(planter != null, "SanCo has Planter%d" % i)
		if planter != null:
			xs.append(planter.position.x)
			check(planter.position.y > sign.position.y + 16.0, "Planter%d stands in front of the hedge" % i)
	if xs.size() == 6:
		var step := xs[1] - xs[0]
		var even := true
		for i in range(1, 6):
			even = even and is_equal_approx(xs[i] - xs[i - 1], step)
		check(even and step > 16.0, "The six planters form an even row (%s)" % [xs])
		check(is_equal_approx((xs[0] + xs[5]) / 2.0, sculpture.position.x), "The planter row is centred on the letters")


## Every tree on the campus (generated World/Trees, hand-placed props and PropRow items) that is drawn.
func _trees() -> Array[StaticBody2D]:
	var trees: Array[StaticBody2D] = []
	for node in main.get_node("World").find_children("*", "StaticBody2D", true, false):
		var file := node.scene_file_path.get_file()
		if (file.begins_with("uit_tree_") or file.begins_with("uit_palm")) and (node as StaticBody2D).is_visible_in_tree():
			trees.append(node as StaticBody2D)
	return trees


func _test_trees() -> void:
	var trees := _trees()
	check(trees.size() > 800, "The campus trees are in the scene (%d)" % trees.size())
	var asphalt: Array[PackedVector2Array] = []
	for layer in ["Roads", "Kerbs"]:
		for node in main.get_node("CampusGroundV02/" + layer).get_children():
			if (node as Polygon2D).visible:
				asphalt.append((node as Polygon2D).polygon)
	var close := PackedStringArray()
	var on_road := PackedStringArray()
	for i in trees.size():
		var at := trees[i].global_position
		if _inside_any(at, asphalt):
			on_road.append("%s %s" % [main.get_path_to(trees[i]), at])
		for j in range(i + 1, trees.size()):
			if at.distance_to(trees[j].global_position) < TREE_GAP:
				close.append("%s %s | %s %s" % [main.get_path_to(trees[i]), at, main.get_path_to(trees[j]), trees[j].global_position])
	check(close.is_empty(), "No two trees stand closer than %d px (%d: %s)" % [TREE_GAP, close.size(), "\n".join(close)])
	check(on_road.is_empty(), "No tree stands on a road or its kerb (%d: %s)" % [on_road.size(), "\n".join(on_road)])
