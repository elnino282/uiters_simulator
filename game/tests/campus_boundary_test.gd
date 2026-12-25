extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/campus_boundary_test.gd
## The map edge on the real main scene (P3a): lawn below the ground tiles hides the clear colour, an invisible
## blocker keeps the player on painted ground, tree rows mark the edge, and the campus stays fully reachable.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const WORLD_LAYER := 2
const PLAYER_BOX := Vector2(13, 14)
const CELL := 16.0
const HIDDEN: Array[String] = [
	"Phase02/Gate/gate_structure_804867fd", "Phase02/Gate/gate_structure_c037ff82", "Phase02/Gate/gate_structure_2e96adff",
	"Phase02/GroundLayer/court_marking_fe5cea6a", "Phase02/Details/site_furniture_7f3a8d56",
	"Phase02/Details/site_furniture_b121ddfa", "Phase02/Details/site_furniture_ebc0c200",
]

var main: Node2D
var area: Rect2
var cols: int
var rows: int
var seen := PackedByteArray()


func run_tests() -> void:
	main = (load(MAIN_SCENE) as PackedScene).instantiate() as Node2D
	root.add_child(main)
	current_scene = main
	await ticks(3)
	area = main.get_meta(&"demo_area")
	cols = int(area.size.x / CELL)
	rows = int(area.size.y / CELL)
	_test_underlay()
	_test_server_copies()
	_test_edge_nodes()
	_flood(main.get_node("World/Locations/ArrivalGateA").global_position)
	_test_player_stays_on_ground()
	_test_campus_reachable()
	_test_lawns_reachable()
	var camera := main.get_node("Camera2D") as Camera2D
	var player := main.get_node("World/Player") as Node2D
	for at in [Vector2(-2160, -2460), Vector2(-2110, -200), Vector2(700, -2410)]:
		player.global_position = at
		await ticks(3)
		check(camera.limit_left >= -2288 and camera.limit_right == 816, "Crop the outer lawn at %s" % at)
		check(camera.limit_top <= at.y - 90 and camera.limit_left <= at.x - 64, "Leave room for the player at %s" % at)
		if at.x > 0:
			check(camera.limit_top > -2600, "Follow the northeast tree line")
		elif at.y > -500:
			check(camera.limit_left > -2240, "Follow the southwest tree line")


func _test_underlay() -> void:
	var lawn := main.get_node_or_null("CampusBoundaryGround") as Node2D
	var ground := main.get_node("Ground") as TileMapLayer
	check(lawn != null, "The boundary lawn is in the main scene")
	if lawn == null:
		return
	check(lawn.z_index < ground.z_index, "The lawn draws below the ground tiles (%d < %d)" % [lawn.z_index, ground.z_index])
	check(lawn.find_children("*", "CollisionObject2D", true, false).is_empty(), "The lawn is display only")
	var poly := (lawn.get_node("Lawn") as Polygon2D).polygon
	var covered := true
	for corner in [area.position, area.end, Vector2(area.end.x, area.position.y), Vector2(area.position.x, area.end.y)]:
		covered = covered and Geometry2D.is_point_in_polygon(corner, poly)
	check(covered, "The lawn covers the whole camera frame")


## The server has no level loaded: its copies of the campus frame and of the gate check must match the scene (NET-16).
func _test_server_copies() -> void:
	check_eq(NetMovementRules.CAMPUS_AREA, area, "The server keeps positions in the campus frame")
	var gate := main.get_node("World/GateA/Checkpoint") as Node2D
	check_eq(NetMovementRules.GATE, gate.global_position, "The server checks check-ins at Gate A's check")


func _test_edge_nodes() -> void:
	for path in HIDDEN:
		var node := main.get_node_or_null(path) as CanvasItem
		check(node != null and not node.visible, "%s is hidden" % path)
	var blocker := main.get_node_or_null("World/Boundary/Blocker") as StaticBody2D
	check(blocker != null and blocker.collision_layer == WORLD_LAYER and blocker.collision_mask == 0, "The edge blocker is a world-layer body")
	var trees := 0
	var on_paving := PackedStringArray()
	for row in main.get_node("World/Boundary/Trees").get_children():
		trees += row.get_child_count()
		for tree in row.get_children():
			var at := (tree as Node2D).global_position
			for layer in ["Roads", "Kerbs", "Verges"]:
				for child in main.get_node("CampusGroundV02/%s" % layer).get_children():
					var surface := child as Polygon2D
					if surface != null and surface.is_visible_in_tree() and Geometry2D.is_point_in_polygon(surface.to_local(at), surface.polygon):
						on_paving.append("%s/%s" % [row.name, tree.name])
	check(trees > 200, "Tree rows line the map edge (%d trees)" % trees)
	check(on_paving.is_empty(), "Edge trees stand on the lawn, not on a road or its verge (%s)" % [on_paving])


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


func _test_player_stays_on_ground() -> void:
	var ground := main.get_node("Ground") as TileMapLayer
	var reached := 0
	var off_ground: Array[Vector2] = []
	for j in rows:
		for i in cols:
			if seen[j * cols + i] != 1:
				continue
			reached += 1
			if ground.get_cell_source_id(Vector2i(i, j)) == -1 and not _is_pocket(ground, Vector2i(i, j)) and off_ground.size() < 8:
				off_ground.append(_centre(Vector2i(i, j)))
	check(reached > 15000, "The player can roam the campus (%d cells)" % reached)
	check(off_ground.is_empty(), "No reachable cell lies beyond the painted ground (first: %s)" % [off_ground])


## A cell without tiles that has painted ground further along all four directions: a small gap in the data inside
## the campus (the lawn below shows through), not the map edge.
func _is_pocket(ground: TileMapLayer, c: Vector2i) -> bool:
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var q: Vector2i = c + d
		var found := false
		while q.x >= 0 and q.y >= 0 and q.x < cols and q.y < rows:
			if ground.get_cell_source_id(q) != -1:
				found = true
				break
			q += d
		if not found:
			return false
	return true


func _near(p: Vector2, reach: int) -> bool:
	var c := Vector2i(((p - area.position) / CELL).floor())
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var q := c + Vector2i(dx, dy)
			if q.x >= 0 and q.y >= 0 and q.x < cols and q.y < rows and seen[q.y * cols + q.x] == 1:
				return true
	return false


## Locations that stand outside the closed gate on purpose. GateACheck is the gate check itself (PD-037 step 0 target);
## gameplay_loop_test walks it from the spawn.
const OUTSIDE_GATE: Array[String] = ["GateACheck"]


func _test_campus_reachable() -> void:
	for trigger in main.get_node("World/Locations").get_children():
		if OUTSIDE_GATE.has(String(trigger.name)):
			continue
		check(_near((trigger as Node2D).global_position, 1), "%s is reachable from inside Gate A" % trigger.name)
	check(_near((main.get_node("Phase02/Gate/gate_b") as Node2D).global_position, 3), "Gate B is still reachable")
	for entry in main.get_node("LevelFacade").minigame_entries:
		check(_near((entry as Node2D).global_position, 3), "%s remains reachable" % entry.name)


## The lawns inside the campus are open to walk on (owner, 2026-12-22), one cell of slack for a trunk on the point.
func _test_lawns_reachable() -> void:
	for at in [Vector2(-967, -2681), Vector2(-1567, -1156), Vector2(-1207, -331), Vector2(-377, -491), Vector2(483, -506),
			Vector2(-2020, -250), Vector2(-1950, -275)]:
		check(_near(at, 1), "The lawn at %s is reachable from Gate A" % at)
	for at in [Vector2(-2090, -350), Vector2(-1870, -250)]:
		check(_near(at, 0), "Pavement beside the west lawn remains reachable at %s" % at)
