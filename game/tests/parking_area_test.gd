extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/parking_area_test.gd
## The motorbike parking (nhà xe) on the real main scene, after the owner's parking video (2026-12-05,
## docs/CAMPUS_REFERENCE.md "Motorbike parking"): the bend from the west road into the west lane, the walk from the
## junction by Tòa B to the parking that the video follows, the roofs that fade over the player, the readable sign,
## the see-through net, the node budget for the Web build, and which aisles the player reaches between the bikes.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const WORLD_LAYER := 2
const PLAYER_BOX := Vector2(13, 14)
const CELL := 16.0
## The bend's centreline (parking_ground.tscn metadata/note): 10 %, 30 %, 50 %, 70 % and 90 % along the arc.
const BEND_CENTRE: Array[Vector2] = [
	Vector2(-2069, -1720), Vector2(-2099, -1707), Vector2(-2123, -1686), Vector2(-2140, -1659), Vector2(-2149, -1628),
]
## The walk of the video, in order: the junction by Tòa B, the west road, the bend, the lane south to the parking.
const ROUTE: Array[Vector2] = [
	Vector2(-1237, -1818), Vector2(-1500, -1790), Vector2(-1800, -1754),
	Vector2(-2069, -1720), Vector2(-2123, -1686), Vector2(-2149, -1628),
	Vector2(-2155, -1500), Vector2(-2151, -1300), Vector2(-2146, -1100), Vector2(-2142, -900),
	Vector2(-2137, -700), Vector2(-2133, -500), Vector2(-2128, -300), Vector2(-2125, -160),
]

## Every roof of the parking that fades over the player (PD-027), relative to World/Landscape/Parking.
const CANOPIES: Array[String] = [
	"Gate1/Shed/CanopyFade", "Gate2/Shed/CanopyFade", "Lane/L1/CanopyFade", "Hall/CanopyFade",
	"SouthStrip/Shed0/CanopyFade", "SouthStrip/Shed1/CanopyFade", "SouthStrip/Shed2/CanopyFade", "SouthStrip/Shed3/CanopyFade",
]
## Web budget for the whole parking (World/Landscape/Parking and World/Boundary/WestBank).
const NODE_BUDGET := 1200
const BODY_BUDGET := 150
const NET_MAX_SOLID := 0.30
## Where the player must get to: under the roofs, the aisles beside and between the bikes, the hall and the strip.
const REACH := {
	"under checkpoint 1": Vector2(-1512, -1790),
	"past checkpoint 2": Vector2(-2150, -1560),
	"the L1 aisle beside the bikes": Vector2(-2040, -1330),
	"the L1 aisle at its south end": Vector2(-2040, -1140),
	"a way between the L1 bike blocks": Vector2(-2082, -1390),
	"the parking lot east of L1": Vector2(-1900, -1480),
	"the aisle in the widening (L3)": Vector2(-2045, -700),
	"the lane past the wall bikes (L4)": Vector2(-2112, -300),
	"the hall's west aisle": Vector2(-2045, -40),
	"the hall's cross aisle by the tree": Vector2(-2000, 36),
	"the hall's east aisle": Vector2(-1967, 50),
	"the way in between two strip sheds": Vector2(-1726, 20),
	"the strip south of the sheds": Vector2(-1606, 72),
}
## Where the player must not get to: inside the bike blocks and beyond the bank and the wall.
const OUT_OF_REACH := {
	"inside the L1 bikes": Vector2(-2093, -1480),
	"inside the hall bikes": Vector2(-2007, -50),
	"inside the wall bikes": Vector2(-2141, -420),
	"the bank west of L1": Vector2(-2190, -1300),
	"behind the white wall": Vector2(-2170, -400),
}
## Where a roof must fade over the player standing there.
const UNDER_ROOF := {
	"Lane/L1/CanopyFade": Vector2(-2056, -1330),
	"Hall/CanopyFade": Vector2(-2045, -40),
	"Gate1/Shed/CanopyFade": Vector2(-1512, -1790),
}

var main: Node2D
var ground: Node2D
var area: Rect2
var cols: int
var rows: int
var seen := PackedByteArray()


func run_tests() -> void:
	main = (load(MAIN_SCENE) as PackedScene).instantiate() as Node2D
	root.add_child(main)
	current_scene = main
	await ticks(3)
	ground = main.get_node_or_null("ParkingGround") as Node2D
	check(ground != null, "ParkingGround is in the main scene")
	if ground == null:
		return
	_test_ground_overlay()
	area = main.get_meta(&"demo_area")
	cols = int(area.size.x / CELL)
	rows = int(area.size.y / CELL)
	_test_structure()
	_flood(main.get_node("World/Locations/ArrivalGateA").global_position)
	_test_route()
	_test_reach()
	await _test_fade()


func _test_ground_overlay() -> void:
	check_eq(ground.z_index, -48, "ParkingGround draws above the ground v02 overlay and below the props")
	check_eq(ground.global_position, Vector2.ZERO, "ParkingGround sits at the origin (its polygons are in world coordinates)")
	check(ground.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "ParkingGround uses nearest filtering")
	check(ground.find_children("*", "CollisionObject2D", true, false).is_empty(), "ParkingGround is display only")
	check(ground.get_index() < main.get_node("BadmintonCourtMarkings1").get_index(),
		"ParkingGround draws below the badminton court markings")
	var off_kit := PackedStringArray()
	var off_grid := PackedStringArray()
	for node in ground.find_children("*", "Polygon2D", true, false):
		var poly := node as Polygon2D
		if poly.texture != null and not CampusGroundV02Builder.TEXTURES.values().has(poly.texture.resource_path):
			off_kit.append(poly.texture.resource_path)
		for v in poly.polygon:
			if v * 2.0 != (v * 2.0).round():
				off_grid.append("%s %s" % [poly.name, v])
				break
	check(off_kit.is_empty(), "ParkingGround uses only ground v02 textures (%s)" % [off_kit])
	check(off_grid.is_empty(), "ParkingGround vertices are on half pixels (%s)" % [off_grid])
	var not_asphalt := PackedStringArray()
	for p in BEND_CENTRE:
		var top := _top_polygon(p)
		if top == null or top.texture == null or not top.texture.resource_path.contains("asphalt"):
			not_asphalt.append("%s %s" % [p, top.name if top != null else "nothing"])
	check(not_asphalt.is_empty(), "The bend's centreline is asphalt on top (%s)" % [not_asphalt])
	var north := PackedStringArray()
	for x in range(-2080, -2019, 4):
		if _top_polygon(Vector2(x, -1767)) != null:
			north.append(str(x))
	check(north.is_empty(), "The bend keeps south of the badminton court entry, y -1767 at x -2080..-2020 (%s)" % [north])


## The top-most ParkingGround polygon at a world point, or null.
func _top_polygon(at: Vector2) -> Polygon2D:
	var top: Polygon2D = null
	for node in ground.find_children("*", "Polygon2D", true, false):
		var poly := node as Polygon2D
		if poly.is_visible_in_tree() and Geometry2D.is_point_in_polygon(poly.to_local(at), poly.polygon):
			top = poly
	return top


func _test_structure() -> void:
	var parking := main.get_node("World/Landscape/Parking") as Node2D
	var occlusion := main.get_node("BuildingOcclusion")
	var missing := PackedStringArray()
	var low := PackedStringArray()
	var unregistered := PackedStringArray()
	for path in CANOPIES:
		var fade := parking.get_node_or_null(path) as CanopyFade
		if fade == null:
			missing.append(path)
			continue
		if fade.roof == null or fade.roof.z_index < 1:
			low.append(path)
		if not (occlusion.canopies as Array).has(fade):
			unregistered.append(path)
	check(missing.is_empty(), "Every parking roof fades over the player (missing %s)" % [missing])
	check(low.is_empty(), "Every parking roof draws above the player (%s)" % [low])
	check(unregistered.is_empty(), "Every parking roof shows the player's silhouette (%s)" % [unregistered])
	var all_fades := parking.find_children("*", "CanopyFade", true, false).size()
	check_eq(all_fades, CANOPIES.size(), "No other parking roof fades (the net stays)")

	var reader := parking.get_node_or_null("Gate1/Sign/Reader") as ReadableSign
	check(reader != null and reader.closeup != null and reader.subject_id == &"sign_nha_xe",
		"The orange sign at checkpoint 1 is readable with its close-up")
	var facade := main.get_node("LevelFacade")
	check(reader != null and (facade.readable_signs as Array).has(reader), "The level lists the orange sign")

	var mesh := main.get_node("World/Landscape/Parking/Lane/Net/Mesh") as Polygon2D
	var image := mesh.texture.get_image()
	var solid := 0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.5:
				solid += 1
	var share := float(solid) / (image.get_width() * image.get_height())
	check(share <= NET_MAX_SOLID, "The shade net is see-through (%d %% solid)" % roundi(share * 100.0))
	check(mesh.z_index + (mesh.get_parent() as CanvasItem).z_index >= 1, "The shade net draws above the player")

	var bank := main.get_node("World/Boundary/WestBank") as Node2D
	check(bank.find_children("*", "CollisionObject2D", true, false).is_empty(), "The west bank is display only (Edge0 blocks)")
	var nodes := parking.find_children("*", "", true, false).size() + bank.find_children("*", "", true, false).size()
	var bodies := parking.find_children("*", "StaticBody2D", true, false).size()
	check(nodes <= NODE_BUDGET, "The parking keeps to the Web node budget (%d nodes)" % nodes)
	check(bodies <= BODY_BUDGET, "The parking keeps to the Web body budget (%d bodies)" % bodies)


func _test_reach() -> void:
	var cut := PackedStringArray()
	for label in REACH:
		if not _reached(REACH[label]):
			cut.append(label)
	check(cut.is_empty(), "The player reaches every part of the parking (not %s)" % [cut])
	var leak := PackedStringArray()
	for label in OUT_OF_REACH:
		if _reached(OUT_OF_REACH[label]):
			leak.append(label)
	check(leak.is_empty(), "The bikes, the bank and the wall stay solid (reached %s)" % [leak])
	var nha_xe := main.get_node("World/Locations/NhaXe") as Node2D
	check(_reached(nha_xe.global_position), "The Nhà xe place in the hall is reachable")


func _test_fade() -> void:
	var player := main.get_node("World/Player") as Node2D
	var parking := main.get_node("World/Landscape/Parking")
	for path in UNDER_ROOF:
		var fade := parking.get_node(path) as CanopyFade
		player.global_position = UNDER_ROOF[path]
		await ticks(4)
		check(fade.is_faded(), "%s fades with the player under it" % path)
		player.global_position = Vector2(-1237, -1818)
		await ticks(4)
		check(not fade.is_faded(), "%s comes back when the player leaves" % path)


func _occupied(at: Vector2) -> bool:
	var shape := RectangleShape2D.new()
	shape.size = PLAYER_BOX
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, at)
	query.collision_mask = WORLD_LAYER
	return not main.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _centre(c: Vector2i) -> Vector2:
	return area.position + (Vector2(c) + Vector2(0.5, 0.5)) * CELL


func _flood(from: Vector2) -> void:
	seen.resize(cols * rows)
	seen.fill(0)
	var start := Vector2i(((from - area.position) / CELL).floor())
	var queue: Array[Vector2i] = [start]
	seen[start.y * cols + start.x] = 1
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= cols or n.y >= rows or seen[n.y * cols + n.x] != 0:
				continue
			seen[n.y * cols + n.x] = 2
			if _occupied(_centre(n)):
				continue
			seen[n.y * cols + n.x] = 1
			queue.append(n)


func _reached(p: Vector2, reach: int = 0) -> bool:
	var c := Vector2i(((p - area.position) / CELL).floor())
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var q := c + Vector2i(dx, dy)
			if q.x >= 0 and q.y >= 0 and q.x < cols and q.y < rows and seen[q.y * cols + q.x] == 1:
				return true
	return false


func _test_route() -> void:
	var cut := PackedStringArray()
	for p in ROUTE:
		if not _reached(p):
			cut.append(str(p))
	check(cut.is_empty(), "The video's walk from the junction to the parking is open (%s)" % [cut])
	var sign := main.get_node("World/BadmintonCourts/Sign2") as Node2D
	check(_reached(sign.global_position, 1), "The badminton court 2 entry beside the bend stays reachable")
