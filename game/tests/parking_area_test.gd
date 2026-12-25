extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/parking_area_test.gd
## The motorbike parking (nhà xe) on the real main scene, after the owner's parking video (2026-12-05,
## docs/CAMPUS_REFERENCE.md "Motorbike parking"): the bend from the west road into the west lane, the walk from the
## junction by Tòa B to the parking that the video follows, the roofs that fade over the player, the readable sign,
## the see-through net, the node budget for the Web build, which aisles the player reaches between the bikes, and the
## character scale of the bikes, the roofs, the props and the tall wall beside the player (owner, 2026-12-05/06).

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
	"Gate1/Shed/CanopyFade", "Lane/L1/CanopyFade", "Hall/CanopyFade",
	"SouthStrip/Roof0/CanopyFade", "SouthStrip/Roof1/CanopyFade", "SouthStrip/Roof2/CanopyFade",
	"SouthStrip/Roof3/CanopyFade", "SouthStrip/Roof4/CanopyFade",
]
## The south strip's long roof: its segments, laid edge to edge (owner, 2026-12-05).
const STRIP_SEGMENTS := 5
const STRIP_SEGMENT := 192.0
## A bike's ground point lies in its yellow bay: a 14 px bay, 34 px deep (uit_parking_bay_row_v02), and in the hall a
## 68 x 12 module of two bays nose to nose with the ground points at (17, 9) and (51, 9) (uit_parking_bay_row_ns_v02).
const BAY := Vector2(14, 34)
const HALL_BAY := Vector2(68, 12)
const HALL_BAY_X: Array[float] = [17.0, 51.0]
## Character scale (docs/art/STYLE_GUIDE.md): the player's height in px is measured from the paperdoll body frame.
const PAPERDOLL_BODY := "res://assets/characters/char_paperdoll_v04/char_paperdoll_v04_body.png"
const PAPERDOLL_FRAME := Rect2i(0, 0, 24, 32)
const BIKES_ATLAS := "uit_parking_bikes_v02"
## How far each prop's sprite rises above its ground line, in player heights (the 1.7 m player): its real height plus
## its top face in the 3/4 projection. Desk 1.0 m, cabinet 1.2 m, fan 1.25 m, umbrella 2.4 m, barriers 1 m (the
## north-south one also shows its 24 px top rail), fee machine 1.5 m, sign board up to 2.1 m.
const PROP_RISE := {
	"parking_desk.tscn": [0.8, 1.0],
	"parking_cabinet.tscn": [0.9, 1.1],
	"parking_fan.tscn": [0.7, 0.85],
	"parking_umbrella.tscn": [1.3, 1.6],
	"parking_rail_ns.tscn": [1.3, 1.55],
	"parking_kiosk.tscn": [0.8, 0.95],
	"parking_sign.tscn": [1.15, 1.35],
}
## Web budget for the whole parking (World/Landscape/Parking and World/Boundary/WestBank).
const NODE_BUDGET := 1200
const BODY_BUDGET := 150
const NET_MAX_SOLID := 0.30
## Where the player must get to: under the roofs, the aisles beside and between the bikes, the hall and the strip.
const REACH := {
	"under checkpoint 1": Vector2(-1512, -1790),
	"past checkpoint 2": Vector2(-2150, -1560),
	"the L1 aisle beside the bikes": Vector2(-2026, -1330),
	"the L1 aisle at its south end": Vector2(-2026, -1140),
	"a way between the L1 bike blocks": Vector2(-2082, -1390),
	"the second way across L1": Vector2(-2060, -1256),
	"the parking lot east of L1": Vector2(-1900, -1480),
	"the path beside the tree row from Gate1": Vector2(-1794, -1664),
	"the bend into the northeast corner of the lot": Vector2(-1856, -1640),
	"the second widening aisle": Vector2(-1950, -800),
	"the aisle in the widening (L3)": Vector2(-2045, -700),
	"the lane past the wall bikes (L4)": Vector2(-2112, -300),
	"the hall's west aisle": Vector2(-2060, -40),
	"the hall's cross aisle by the tree": Vector2(-2000, 36),
	"the hall's east aisle": Vector2(-1967, 50),
	"the strip's aisle": Vector2(-1720, 24),
	"the strip's aisle at its east end": Vector2(-1010, 24),
	"a way in to the strip from the verge": Vector2(-1634, 60),
	"the strip's east way in by the fee machine": Vector2(-976, -10),
	"the hall's north way in by the fee machine": Vector2(-2044, -84),
}
## Where the player must not get to: inside the bike rows and beyond the bank and the wall.
const OUT_OF_REACH := {
	"inside the L1 bikes": Vector2(-2093, -1480),
	"inside the hall bikes": Vector2(-2007, -50),
	"inside the strip's road-side row": Vector2(-1500, -20),
	"inside the strip's eave row": Vector2(-1900, 50),
	"inside the fourth row": Vector2(-1921, -800),
	"inside the overflow row": Vector2(-1545, -68),
	"inside the L3 bikes": Vector2(-2084, -960),
	"inside the wall bikes": Vector2(-2141, -420),
	"the bank west of L1": Vector2(-2190, -1300),
	"behind the white wall": Vector2(-2170, -400),
}
## Where a roof must fade over the player standing there.
const UNDER_ROOF := {
	"Lane/L1/CanopyFade": Vector2(-2082, -1390),
	"Hall/CanopyFade": Vector2(-2060, -40),
	"Gate1/Shed/CanopyFade": Vector2(-1512, -1790),
	"SouthStrip/Roof2/CanopyFade": Vector2(-1490, 24),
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
		if poly.texture != null:
			var tp := poly.texture.resource_path
			if not CampusGroundV02Builder.TEXTURES.values().has(tp) and tp != "res://assets/tiles/uit_paver_v03.png" and tp != "res://assets/tiles/uit_asphalt_v03.png":
				off_kit.append(tp)
		for v in poly.polygon:
			if v * 2.0 != (v * 2.0).round():
				off_grid.append("%s %s" % [poly.name, v])
				break
	check(off_kit.is_empty(), "ParkingGround uses only ground v02/v03 textures (%s)" % [off_kit])
	check(off_grid.is_empty(), "ParkingGround vertices are on half pixels (%s)" % [off_grid])
	var not_asphalt := PackedStringArray()
	for p in BEND_CENTRE:
		var top := _top_polygon_or_campus_v03(p)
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


## Top-most ParkingGround polygon, falling back to the Phase 2B.3B CAD road overlay when ParkingGround bend layers are hidden.
func _top_polygon_or_campus_v03(at: Vector2) -> Polygon2D:
	var top := _top_polygon(at)
	if top != null:
		return top
	var campus := main.get_node_or_null("CampusRoadRemasterGround") as Node2D
	if campus == null:
		return null
	for node in campus.find_children("*", "Polygon2D", true, false):
		var poly := node as Polygon2D
		if not poly.is_visible_in_tree():
			continue
		var lp := poly.to_local(at)
		var verts := poly.polygon
		if poly.polygons.is_empty():
			if Geometry2D.is_point_in_polygon(lp, verts):
				top = poly
		else:
			for sl in poly.polygons:
				var ring := PackedVector2Array()
				for idx in sl:
					ring.append(verts[idx])
				if Geometry2D.is_point_in_polygon(lp, ring):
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

	var old_gate := parking.get_node("Gate2")
	check(old_gate.get_child_count() == 1 and old_gate.has_node("Reader/Offline"),
		"Only the retired reader remains at the old checkpoint")
	check(parking.has_node("Gate1/Reader/Ready") and not parking.has_node("Gate1/Reader/Offline")
		and not parking.has_node("Gate1/Barrier") and not parking.has_node("Gate1/Rail"),
		"The working reader is by the first checkpoint")
	check(parking.get_node("RoadSide/Kiosk1").global_position == Vector2(-2035, -76),
		"The hall reader is at the marked entrance")
	for block in ["BikesD", "BikesE", "BikesF", "BikesG"]:
		check(parking.has_node("Lane/L3/" + block + "/Bike00"), "The asphalt apron has row " + block)
	var branch := ground.get_node("NorthLotPath") as Polygon2D
	var source := main.get_node("CampusGroundV02/Pavement/pavement_d535c37d_0") as Polygon2D
	check(branch.texture != null and branch.texture.resource_path.ends_with("uit_paver_v03.png") and not Geometry2D.intersect_polygons(branch.polygon, source.polygon).is_empty(),
		"The link continues the tree-lined pavement from Gate1 with v03 tiles")
	var uneven := PackedInt32Array()
	for x in range(-1820, -1489, 8):
		# Midpoints of the two tangent sections after snapping the corners to half pixels.
		var middle := remap(float(x), -1829.75, -1486.25, -1661.75, -1704.25)
		for offset in [-16, -14, 0, 14, 16]:
			var inside := Geometry2D.is_point_in_polygon(Vector2(x, middle + offset), branch.polygon)
			if inside != (absi(offset) <= 14):
				uneven.append(x)
				break
	check(uneven.is_empty(), "Even width along the tree-lined path (irregular x positions %s)" % [uneven])
	for point in [Vector2(-1824, -1661), Vector2(-1848, -1650), Vector2(-1856, -1630)]:
		check(_top_polygon(point) == branch, "The bend reaches the northeast edge of the lot at %s" % point)
	check(_top_polygon(Vector2(-1998, -1600)) == null, "No concrete link from the retired reader")
	check(_top_polygon(Vector2(-1910, -1650)) == null, "No driveway cuts the lawn north of the lot")
	for point in [Vector2(-1910, -908), Vector2(-1990, -785)]:
		var top := _top_polygon(point)
		check(top != null and top.texture != null and top.texture.resource_path.ends_with("uit_asphalt_v03.png"),
			"Asphalt connects the parking at %s" % point)
	_test_strip(parking)
	_test_hall(parking)
	_test_scale(parking)

	var bank := main.get_node("World/Boundary/WestBank") as Node2D
	check(bank.find_children("*", "CollisionObject2D", true, false).is_empty(), "The west bank is display only (Edge0 blocks)")
	var nodes := parking.find_children("*", "", true, false).size() + bank.find_children("*", "", true, false).size()
	var bodies := parking.find_children("*", "StaticBody2D", true, false).size()
	check(nodes <= NODE_BUDGET, "The parking keeps to the Web node budget (%d nodes)" % nodes)
	check(bodies <= BODY_BUDGET, "The parking keeps to the Web body budget (%d bodies)" % bodies)


func _test_strip(parking: Node2D) -> void:
	var strip := parking.get_node("SouthStrip") as Node2D
	var gaps := PackedStringArray()
	for i in range(1, STRIP_SEGMENTS):
		var step := (strip.get_node("Roof%d" % i) as Node2D).position - (strip.get_node("Roof%d" % (i - 1)) as Node2D).position
		if step != Vector2(STRIP_SEGMENT, 0):
			gaps.append("Roof%d %s" % [i, step])
	check(strip.get_node_or_null("Roof%d" % STRIP_SEGMENTS) == null and gaps.is_empty(),
		"The strip's roof is one long roof of %d segments edge to edge (%s)" % [STRIP_SEGMENTS, gaps])
	var bays: Array[Rect2] = []
	for node in parking.get_node("Marks").get_children():
		if String(node.name).begins_with("StripBays"):
			bays.append(_rect_of(node as Sprite2D))
	var off_bay := PackedStringArray()
	var count := 0
	for block in strip.get_children():
		if not String(block.name).begins_with("Bikes"):
			continue
		for bike in block.get_children():
			if bike is Sprite2D:
				count += 1
				var at := (block as Node2D).position + (bike as Sprite2D).position
				if not _in_bay(at, bays):
					off_bay.append("%s/%s %s" % [block.name, bike.name, at])
	check(count >= 140 and off_bay.is_empty(), "Every bike of the strip (%d) stands in a yellow bay (%s)" % [count, off_bay])
	var side := parking.get_node("RoadSide")
	var kiosks := side.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Kiosk"))
	check_eq(kiosks.size(), 2, "A parking fee machine stands at each way in")


## Whether a bike's ground point is in a bay: inside a bay row, at least 3 px from the bay's side lines.
func _in_bay(at: Vector2, bays: Array[Rect2]) -> bool:
	for r in bays:
		if r.grow(-0.5).has_point(at):
			var x := fposmod(at.x - r.position.x, BAY.x)
			if x >= 3.0 and x <= BAY.x - 3.0 and at.y - r.position.y >= BAY.y / 2.0:
				return true
	return false


## Whether a hall bike's ground point is in a bay of the double column: within 3 px of a bay's ground point across
## and inside its 12 px pitch along.
func _in_hall_bay(at: Vector2, bays: Array[Rect2]) -> bool:
	for r in bays:
		if r.grow(-0.5).has_point(at):
			var x := at.x - r.position.x
			var y := fposmod(at.y - r.position.y, HALL_BAY.y)
			for bx in HALL_BAY_X:
				if absf(x - bx) <= 3.0 and y >= 3.0 and y <= HALL_BAY.y - 1.0:
					return true
	return false


func _rect_of(sprite: Sprite2D) -> Rect2:
	return Rect2(sprite.position, sprite.region_rect.size)


func _test_hall(parking: Node2D) -> void:
	var bays: Array[Rect2] = []
	for node in parking.get_node("Marks").get_children():
		if String(node.name).begins_with("HallBays"):
			bays.append(_rect_of(node as Sprite2D))
	var off_bay := PackedStringArray()
	var count := 0
	for block in parking.get_node("HallBikes").get_children():
		for bike in block.get_children():
			if bike is Sprite2D:
				count += 1
				var at := (bike as Sprite2D).global_position
				if not _in_hall_bay(at, bays):
					off_bay.append("%s/%s %s" % [block.name, bike.name, at])
	check(count >= 16 and off_bay.is_empty(), "Every bike of the hall (%d) stands in a yellow bay (%s)" % [count, off_bay])


## Character scale (owner, 2026-12-05; docs/art/STYLE_GUIDE.md): a 1.9 m bike beside the 1.7 m player, eaves well
## above the player's head, posts as tall as the eave they carry, and no bike on another bike, a post or the tree.
func _test_scale(parking: Node2D) -> void:
	var doll := (load(PAPERDOLL_BODY) as Texture2D).get_image().get_region(PAPERDOLL_FRAME).get_used_rect()
	var h := float(doll.size.y)
	check(h >= 26.0 and h <= 32.0, "The player is about 29 px tall (%d)" % h)
	var bikes: Array[Sprite2D] = []
	for node in parking.find_children("*", "Sprite2D", true, false):
		var sprite := node as Sprite2D
		if sprite.texture != null and sprite.texture.resource_path.contains(BIKES_ATLAS):
			bikes.append(sprite)
	check(bikes.size() >= 251, "The parking holds the existing bikes and the extra rows (%d)" % bikes.size())
	var atlas: Image = null if bikes.is_empty() else bikes[0].texture.get_image()
	var off_scale := PackedStringArray()
	var plans: Array[Rect2] = []
	for bike in bikes:
		var region := Rect2i(bike.region_rect)
		var used := atlas.get_region(region).get_used_rect()
		var side := region.size.x > region.size.y
		var ok := false
		if side:
			ok = used.size.x >= h and used.size.x <= 1.2 * h and used.size.y >= 0.9 * h and used.size.y <= h
		else:
			ok = used.size.x <= 14 and used.size.y >= 1.4 * h and used.size.y <= 1.65 * h
		if not ok and off_scale.size() < 5:
			off_scale.append("%s %s" % [bike.get_path(), used.size])
		var at := bike.global_position
		plans.append(Rect2(at.x - 16, at.y - 6, 32, 12) if side else Rect2(at.x - 6, at.y - 27, 12, 31))
	check(off_scale.is_empty(), "Every bike is drawn at character scale (%s)" % [off_scale])
	var stacked := PackedStringArray()
	for i in plans.size():
		for j in range(i + 1, plans.size()):
			if plans[i].grow(-0.5).intersects(plans[j].grow(-0.5)) and stacked.size() < 5:
				stacked.append("%s %s" % [bikes[i].get_path(), bikes[j].get_path()])
	check(stacked.is_empty(), "No bike stands on another (%s)" % [stacked])

	var eaves := {}
	var low := PackedStringArray()
	for node in parking.find_children("*", "", true, false):
		if node.has_meta(&"eave_px"):
			var eave := float(node.get_meta(&"eave_px"))
			eaves[parking.get_path_to(node)] = eave
			if eave < 1.5 * h:
				low.append("%s %d" % [parking.get_path_to(node), eave])
	check(eaves.size() >= CANOPIES.size() and low.is_empty(),
		"Every roof's eave (%d) is at least 1.5x the player above the ground (%s)" % [eaves.size(), low])
	var net := float(parking.get_node("Lane/Net").get_meta(&"height_px", 0))
	check(net >= eaves.values().max(), "The shade net (%d px) is no lower than the eaves" % net)
	var heights: Array = [net]
	heights.append_array(eaves.values())
	var off_post := PackedStringArray()
	var blocked := PackedStringArray()
	for node in parking.find_children("*", "Sprite2D", true, false):
		var sprite := node as Sprite2D
		if sprite.texture == null:
			continue
		var path := sprite.texture.resource_path
		var post := path.contains("parking_post_h")
		if post and not heights.has(float(sprite.texture.get_height() - 1)):
			off_post.append("%s %d" % [sprite.get_path(), sprite.texture.get_height()])
		if post or path.contains("parking_tree_trunk"):
			for i in plans.size():
				if plans[i].has_point(sprite.global_position) and blocked.size() < 5:
					blocked.append("%s on %s" % [bikes[i].get_path(), sprite.get_path()])
	check(off_post.is_empty(), "Every post is as tall as the eave or the net it carries (%s)" % [off_post])
	check(blocked.is_empty(), "No bike stands on a post or the tree (%s)" % [blocked])
	_test_prop_scale(parking, h)


## The props beside the player at their real size (owner, 2026-12-06): how far each sprite rises above its ground
## line (front face plus top face, 3/4 projection), and the tall
## white wall above the shade net.
func _test_prop_scale(parking: Node2D, h: float) -> void:
	var off_scale := PackedStringArray()
	var seen_props := {}
	for node in parking.find_children("*", "StaticBody2D", true, false):
		var file := (node as Node).scene_file_path.get_file()
		if not PROP_RISE.has(file):
			continue
		seen_props[file] = true
		var sprite := node.get_node("Sprite2D") as Sprite2D
		var rise := float(_used_height(sprite))
		var span: Array = PROP_RISE[file]
		if rise < span[0] * h or rise > span[1] * h:
			off_scale.append("%s %d px" % [parking.get_path_to(node), rise])
	check_eq(seen_props.size(), PROP_RISE.size(), "Every kind of parking prop stands in the parking")
	check(off_scale.is_empty(), "Every parking prop is drawn at its real size beside the player (%s)" % [off_scale])

	var bank := main.get_node("World/Boundary/WestBank") as Node2D
	var wall := float(bank.get_meta(&"wall_px", 0))
	var end := bank.get_node("WallEnd") as Sprite2D
	var net := float(parking.get_node("Lane/Net").get_meta(&"height_px", 0))
	check(wall >= 3.0 * h and wall > net and end.texture.get_height() - 1 == int(wall),
		"The tall white wall (%d px, its end face %d) rises well above the player and the net (%d)" % [wall, end.texture.get_height(), net])


## The height of a sprite's drawn pixels, from its region of the atlas or its whole texture.
func _used_height(sprite: Sprite2D) -> int:
	var image := sprite.texture.get_image()
	if sprite.region_enabled:
		image = image.get_region(Rect2i(sprite.region_rect))
	return image.get_used_rect().size.y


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
	check(_reached(sign.global_position, 1), "The badminton court 2 entry stays reachable")
