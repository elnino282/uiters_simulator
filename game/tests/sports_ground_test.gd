extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/sports_ground_test.gd
## The display-only sports overlays on the real main scene: the painted lines and hoop stands sit on the two
## basketball courts behind Tòa C and on the long one opposite the badminton courts, and the football pitch near them clears the courts, the roads and verges, the campus edge and the
## lawn trees (docs/CAMPUS_REFERENCE.md).

const MAIN_SCENE := "res://scenes/main/main.tscn"
const OVERLAYS: Array[String] = [
	"FootballPitchGround", "BasketballCourtMarkings1", "BasketballCourtMarkings2", "BasketballCourtMarkings3",
	"NorthwestCourtWest", "NorthwestCourtEast", "BadmintonCourtMarkings1", "BadmintonCourtMarkings2",
]
## Overlay -> [the court's ground v02 centre (CAMPUS_REFERENCE.md; the entry stands at the court's sign since
## 2026-12-02), generated court node that gives the court's rotation].
const COURTS := {
	"BasketballCourtMarkings1": [Vector2(478, -1886), "Phase02/GroundLayer/court_or_plaza_f087a84d"],
	"BasketballCourtMarkings2": [Vector2(324, -2032), "Phase02/GroundLayer/court_or_plaza_ea31bca0"],
	"BasketballCourtMarkings3": [Vector2(-1739, -2018), "Phase02/GroundLayer/court_or_plaza_96fd0bea"],
}
const COURT_IDS: Array[String] = ["court_or_plaza_f087a84d", "court_or_plaza_ea31bca0"]
const EDGE_CLEARANCE := 16.0

var main: Node2D


func run_tests() -> void:
	main = (load(MAIN_SCENE) as PackedScene).instantiate() as Node2D
	root.add_child(main)
	current_scene = main
	await ticks(3)
	_test_overlays()
	_test_canteen_paths()
	_test_court_markings()
	var pitch := _pitch_polygon()
	check(pitch.size() == 4, "The pitch apron is a four-corner polygon")
	if pitch.size() == 4:
		_test_pitch_clearances(pitch)


func _test_overlays() -> void:
	for overlay_name in OVERLAYS:
		var overlay := main.get_node_or_null(overlay_name) as Node2D
		check(overlay != null, "%s is in the main scene" % overlay_name)
		if overlay == null:
			continue
		check_eq(overlay.z_index, -48, "%s draws above the ground and below the props" % overlay_name)
		check(overlay.find_children("*", "CollisionObject2D", true, false).is_empty(), "%s is display only" % overlay_name)


func _test_canteen_paths() -> void:
	for path_name in ["CourtPath", "NorthPaving", "SouthLawn"]:
		var paving := main.get_node("World/NhaAn/Apron/" + path_name) as Polygon2D
		check(paving.global_transform.is_equal_approx(Transform2D.IDENTITY),
			"%s uses the same tile origin as the campus" % path_name)
		var expected_tex := CampusGroundV02Builder.TEXTURES["grass"] if path_name == "SouthLawn" else "res://assets/tiles/uit_paver_v03.png"
		check(paving.texture.resource_path == expected_tex
			and paving.texture_repeat == CanvasItem.TEXTURE_REPEAT_ENABLED,
			"%s continues the campus ground pattern" % path_name)


func _test_court_markings() -> void:
	for overlay_name: String in COURTS:
		var overlay := main.get_node_or_null(overlay_name) as Node2D
		var court := main.get_node_or_null(COURTS[overlay_name][1]) as Node2D
		if overlay == null or court == null:
			check(false, "%s and its court exist" % overlay_name)
			continue
		check(overlay.global_position.distance_to(COURTS[overlay_name][0]) <= 1.0, "%s is centred on its court" % overlay_name)
		check(is_equal_approx(overlay.global_rotation, court.global_rotation), "%s is turned like its court" % overlay_name)
		check(overlay.get_node("Hoops").get_child_count() == 2, "%s has a hoop stand at each end" % overlay_name)
		var band := overlay.get_node("Surface/Band") as Polygon2D
		var band_poly := band.global_transform * band.polygon
		var court_id := String(court.name)
		for node in main.get_node("CampusGroundV02/Courts").get_children():
			var fill := node as Polygon2D
			if fill == null or String(fill.get_meta("campus_id", "")) != court_id:
				continue
			var uncovered := Geometry2D.clip_polygons(fill.global_transform * fill.polygon, band_poly)
			check(uncovered.is_empty(), "%s covers the generated fill %s" % [overlay_name, fill.name])


func _pitch_polygon() -> PackedVector2Array:
	var apron := main.get_node_or_null("FootballPitchGround/Apron") as Polygon2D
	if apron == null:
		return PackedVector2Array()
	return apron.global_transform * apron.polygon


func _test_pitch_clearances(pitch: PackedVector2Array) -> void:
	for node in main.get_node("CampusGroundV02/Courts").get_children():
		var court := node as Polygon2D
		if court == null or not COURT_IDS.has(String(court.get_meta("campus_id", ""))):
			continue
		var overlap := Geometry2D.intersect_polygons(pitch, court.global_transform * court.polygon)
		check(overlap.is_empty(), "The pitch keeps off %s" % court.name)
	for layer in ["Roads", "Verges"]:
		var touching := PackedStringArray()
		for node in main.get_node("CampusGroundV02/%s" % layer).get_children():
			var poly := node as Polygon2D
			if poly != null and not Geometry2D.intersect_polygons(pitch, poly.global_transform * poly.polygon).is_empty():
				touching.append(String(poly.name))
		check(touching.is_empty(), "The pitch keeps off the %s (%s)" % [layer.to_lower(), ", ".join(touching)])
	for edge_name in ["Edge3", "Edge4"]:
		var edge := main.get_node("World/Boundary/Blocker/%s" % edge_name) as CollisionShape2D
		var half := (edge.shape as RectangleShape2D).size * 0.5 + Vector2.ONE * EDGE_CLEARANCE
		var wall := edge.global_transform * PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
		check(Geometry2D.intersect_polygons(pitch, wall).is_empty(), "The pitch stays %d px inside %s" % [EDGE_CLEARANCE, edge_name])
	var inside := PackedStringArray()
	for body in main.get_node("World/Landscape/Lawns").find_children("*", "StaticBody2D", true, false):
		if Geometry2D.is_point_in_polygon((body as Node2D).global_position, pitch):
			inside.append(String(body.name))
	check(inside.is_empty(), "No lawn tree stands on the pitch (%s)" % ", ".join(inside))
	for entry_path in ["World/BasketballCourts/Court1", "World/BasketballCourts/Court2"]:
		var entry := main.get_node(entry_path) as Node2D
		check(not Geometry2D.is_point_in_polygon(entry.global_position, pitch), "%s stays off the pitch" % entry_path)
