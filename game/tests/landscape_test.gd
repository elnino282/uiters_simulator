extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/landscape_test.gd
## Outdoor landscaping on the real main scene (P3c): props sit on whole pixels, keep off the roads, leave the
## campus locations and the entrance footpath free, and the Phase 02 furniture marks they replace are hidden.
## Reachability of every location with these props in place is covered by campus_boundary_test.gd.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const WORLD_LAYER := 2
const PLAYER_BOX := Vector2(13, 14)
const AREAS: Array[String] = ["GateA", "ToaA", "SanCo", "ToaC", "North", "Parking", "Lawns"]
## The paved verge east of the entrance road, from the gate to the Tòa E forecourt.
const FOOTPATH_FROM := Vector2(72, -40)
const FOOTPATH_TO := Vector2(72, -700)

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
	_test_san_co()


func _test_areas() -> void:
	var names: Array[String] = []
	for area in landscape.get_children():
		names.append(String(area.name))
		check((area as Node2D).y_sort_enabled, "%s is Y-sorted" % area.name)
	check_eq(names, AREAS, "Landscape areas")
	check(landscape.get_node("Lawns").get_child_count() >= 80, "Trees stand on the open lawns (%d)" % landscape.get_node("Lawns").get_child_count())
	check_eq(landscape.get_node("Parking/Sheds").get_child_count(), 11, "Eleven motorbike sheds on the parking strip")
	check(not (main.get_node("Phase02/Details") as CanvasItem).visible, "The Phase 02 furniture marks are hidden")


func _bodies() -> Array[Node]:
	return landscape.find_children("*", "StaticBody2D", true, false)


func _test_props() -> void:
	var roads: Array[PackedVector2Array] = []
	for node in main.get_node("CampusGroundV02/Roads").get_children():
		# Slivers hidden by main.tscn (under the Sân cờ plaza) are not drawn, so they are not roads to keep off.
		if (node as Polygon2D).visible:
			roads.append((node as Polygon2D).polygon)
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
		# The parking strip lies on the road apron by design.
		if str(b.get_path()).contains("/Parking/"):
			continue
		for ring in roads:
			if Geometry2D.is_point_in_polygon(p, ring):
				on_road.append("%s %s" % [b.name, p])
				break
	check(_bodies().size() > 150, "Landscape props are in the scene (%d bodies)" % _bodies().size())
	check(fractional.is_empty(), "Every prop sits on whole pixels (%s)" % [fractional])
	check(wrong_layer.is_empty(), "Every prop footprint is on the world layer only (%s)" % [wrong_layer])
	check(on_road.is_empty(), "No prop stands on a road (%s)" % [on_road])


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
