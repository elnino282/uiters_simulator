extends SceneTree
## godot --headless --path game --fixed-fps 60 --script res://tests/campus_2d_prototype_test.gd
## Phase 02: schema, coordinate conversion, deterministic/idempotent import, manual-edit preservation,
## footprint integrity, gates, scale, paved connectivity, collision and reachability.

const SCENE: PackedScene = preload("res://scenes/campus/Campus2DPrototype.tscn")
const LAYERS: PackedStringArray = [
	"ReferenceOverlay", "GroundLayer", "RoadLayer", "PavementLayer", "Buildings", "Gate", "Fences",
	"Vegetation", "Details", "ReviewLayer", "ManualOverrides", "DebugMarkers",
]
const PLAYER_SIZE := Vector2(13, 14)

var checks: int = 0
var failures: int = 0
var inputs: CampusReimport.Inputs
var conv: CampusCoordinateConverter


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	inputs = CampusReimport.load_inputs()
	_check(inputs.errors.is_empty(), "Phase 01 data and conversion config validate (%s)" % [inputs.errors])
	if not inputs.errors.is_empty():
		_finish()
		return
	conv = inputs.converter
	_test_schema()
	_test_converter()
	_test_import_determinism()
	_test_manual_preservation()
	var scene := SCENE.instantiate() as Node2D
	_test_saved_scene_current(scene)
	_test_footprints_and_scale(scene)
	_test_paved_connectivity(scene)
	root.add_child(scene)
	for i in 3:
		await physics_frame
	await _test_collision(scene)
	_finish()


func _finish() -> void:
	print("CAMPUS PHASE 02: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


# ------------------------------------------------------------------ schema

func _mutated(fn: Callable) -> CampusLayoutImporter.Result:
	var layout: Dictionary = inputs.result.layout.duplicate(true)
	var metadata: Dictionary = inputs.result.metadata.duplicate(true)
	fn.call(layout, metadata)
	return CampusLayoutImporter.from_dictionaries(layout, metadata, inputs.result.manifest)


func _expect_error(fn: Callable, fragment: String, label: String) -> void:
	var r := _mutated(fn)
	var hit := false
	for e in r.errors:
		if fragment in e:
			hit = true
	_check(not r.ok and hit, "Schema rejects %s (expects '%s'; got %s)" % [label, fragment, r.errors.slice(0, 3)])


func _test_schema() -> void:
	var r := inputs.result
	_check(r.ok and r.records.size() == 620, "Real export: 620 valid records")
	_check(r.counts.get("building", 0) == 7 and r.counts.get("gate", 0) == 2, "7 buildings and 2 gates in data")
	var sorted := true
	for i in range(1, r.records.size()):
		sorted = sorted and String(r.records[i - 1].id) < String(r.records[i].id)
	_check(sorted, "Records are sorted by id (deterministic order)")
	_expect_error(func(l: Dictionary, _m: Dictionary) -> void: l.schemaVersion = "9.9.9", "schemaVersion", "unsupported schema version")
	_expect_error(func(l: Dictionary, _m: Dictionary) -> void: l.records[0].erase("footprint"), "missing fields", "missing field")
	_expect_error(func(l: Dictionary, _m: Dictionary) -> void: l.records.append(l.records[0].duplicate(true)), "Duplicate id", "duplicate id")
	_expect_error(func(l: Dictionary, _m: Dictionary) -> void: l.records[0].category = "castle", "unknown category", "unknown category")
	_expect_error(func(l: Dictionary, _m: Dictionary) -> void: l.records[0].id = "", "empty id", "empty id")
	_expect_error(func(l: Dictionary, _m: Dictionary) -> void: l.records[0].footprint.polygons = [{"outer": [[0, 0], [1, 0]], "holes": []}], "fewer than 3", "degenerate ring")
	_expect_error(func(l: Dictionary, _m: Dictionary) -> void: l.records[0].footprint.polygons = [{"outer": [[0, 0], [0, 1], [1, 0]], "holes": []}], "signed area", "mirrored outer ring")
	_expect_error(func(l: Dictionary, _m: Dictionary) -> void: l.records[0].transform.position = [0, NAN, 0], "non-finite", "NaN coordinate")
	_expect_error(func(l: Dictionary, m: Dictionary) -> void: m.exportedAt = "other", "exportedAt", "mixed export runs")
	var bad_axes := inputs.result.metadata.duplicate(true)
	bad_axes.axes.worldUp = [0, 0, 1]
	_check(not CampusCoordinateConverter.from_metadata(bad_axes, inputs.config).errors.is_empty(), "Converter rejects a non +Y world-up")


# ------------------------------------------------------------------ converter

func _test_converter() -> void:
	_check(conv.pixels_per_unit == inputs.config.pixels_per_unit, "pixels_per_unit comes from campus_conversion.tres")
	_check(conv.xz_to_2d(conv.image_min_x, conv.image_min_z).is_equal_approx(Vector2.ZERO), "Image frame corner maps to the 2D origin")
	_check(conv.determinant() > 0.0, "Similarity transform keeps orientation (no mirroring)")
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var worst := 0.0
	for i in 200:
		var w := Vector2(rng.randf_range(-10, 7), rng.randf_range(-8, 9))
		worst = maxf(worst, conv.to_world_xz(conv.xz_to_2d(w.x, w.y)).distance_to(w))
	_check(worst < 1e-4, "World→2D→world round trip error %s < 1e-4 units" % str(worst))
	var a := conv.xz_to_2d(1.0, 2.0)
	var b := conv.xz_to_2d(4.0, 6.0)
	_check(absf(a.distance_to(b) - 5.0 * conv.pixels_per_unit) < 1e-3, "Distances scale by exactly pixels_per_unit")
	_check(conv.xz_to_2d(1.0, 2.0) == a, "Same input → identical output")
	_check(is_equal_approx(conv.rotation_to_2d(0.5), -0.5) and is_equal_approx(conv.rotation_to_world(conv.rotation_to_2d(0.3)), 0.3), "Yaw converts as φ = −θ and back")
	# Three.js yaw θ maps local +X to (cos θ, −sin θ) in X/Z; Godot rotation φ must map +X to the same 2D direction.
	var theta := 0.7
	var world_dir := conv.xz_to_2d(cos(theta), -sin(theta)) - conv.xz_to_2d(0, 0)
	_check(world_dir.normalized().is_equal_approx(Vector2.RIGHT.rotated(conv.rotation_to_2d(theta))), "Rotation direction matches the 3D yaw")
	var px := Vector2(1234.5, 987.25)
	_check(conv.to_image_px(conv.image_px_to_2d(px)).distance_to(px) < 1e-2, "Image pixel ↔ 2D mapping round-trips")
	var rotated := CampusConversionConfig.new()
	rotated.rotation_degrees = 30.0
	rotated.pixels_per_unit = 100.0
	var c2 := CampusCoordinateConverter.from_metadata(inputs.result.metadata, rotated)
	_check(c2.to_world_xz(c2.xz_to_2d(1.5, -2.5)).distance_to(Vector2(1.5, -2.5)) < 1e-4 and c2.determinant() > 0, "Configurable rotation/scale stays invertible and unmirrored")


# ------------------------------------------------------------------ import

func _skeleton() -> Node2D:
	var s := Node2D.new()
	s.name = "Skeleton"
	for n in LAYERS:
		var layer := Node2D.new()
		layer.name = n
		s.add_child(layer)
		layer.owner = s
	var bounds := StaticBody2D.new()
	bounds.name = "PrototypeBounds"
	s.add_child(bounds)
	bounds.owner = s
	return s


func _count_nodes(n: Node) -> int:
	var c := 1
	for child in n.get_children():
		c += _count_nodes(child)
	return c


func _test_import_determinism() -> void:
	var b := CampusSceneBuilder.new(inputs.result, conv)
	var s1 := _skeleton()
	var s2 := _skeleton()
	var p1 := b.apply(s1)
	b.apply(s2)
	_check((p1.summary as Dictionary).get("added", 0) == 620, "First import adds 620 objects")
	_check(CampusSceneBuilder.snapshot(s1) == CampusSceneBuilder.snapshot(s2), "Two fresh imports produce identical snapshots")
	var count := _count_nodes(s1)
	var snap := CampusSceneBuilder.snapshot(s1)
	_check((b.plan(s1).changes as Array).is_empty(), "Re-planning an imported scene reports no changes")
	b.apply(s1)
	_check(_count_nodes(s1) == count and CampusSceneBuilder.snapshot(s1) == snap, "Second import creates no duplicates and changes nothing")
	var names := {}
	var dup := false
	for layer_name in CampusSceneBuilder.GENERATED_LAYERS:
		for child in s1.get_node(layer_name).get_children():
			if names.has(child.name):
				dup = true
			names[child.name] = true
			if child.get_meta(&"campus_generated", false):
				_check(String(child.name) == String(child.get_meta(&"campus_id")), "Node name equals stable id %s" % child.name)
	_check(not dup and names.size() == 620, "620 uniquely named generated objects")
	for id in ["building_01", "building_02", "building_03", "building_04", "building_05", "building_06", "building_07"]:
		_check(s1.get_node_or_null("Buildings/" + id) is CampusPlaceholder, "Building %s is a BuildingPlaceholder instance" % id)
	s1.free()
	s2.free()


func _test_manual_preservation() -> void:
	var b := CampusSceneBuilder.new(inputs.result, conv)
	var s := _skeleton()
	b.apply(s)
	var e := s.get_node("Buildings/building_04") as CampusPlaceholder
	e.manual_offset = Vector2(10, 5)
	e.manual_rotation_degrees = 3.0
	var art := Sprite2D.new()
	art.name = "MyArt"
	e.get_node("Adjust/Art").add_child(art)
	art.owner = s
	var hand := Node2D.new()
	hand.name = "HandPlaced"
	s.get_node("ManualOverrides").add_child(hand)
	hand.owner = s
	var c := s.get_node("Buildings/building_02") as CampusPlaceholder
	c.use_custom_collision = true
	CampusSceneBuilder._clear(c.get_node("Adjust/Collision"))
	var custom := CollisionShape2D.new()
	custom.name = "CustomShape"
	custom.shape = CircleShape2D.new()
	c.get_node("Adjust/Collision").add_child(custom)
	var cafe := s.get_node("Buildings/building_03") as CampusPlaceholder
	cafe.lock_import = true
	var cafe_xf := cafe.transform
	var dining := s.get_node("Buildings/building_05") as CampusPlaceholder
	var adjust_of := func(ph: CampusPlaceholder) -> Transform2D: return ph.transform * (ph.get_node("Adjust") as Node2D).transform
	var dining_adjust_before: Transform2D = adjust_of.call(dining)
	dining.position += Vector2(30, -12) # drag in the editor
	var dining_adjust_dragged: Transform2D = adjust_of.call(dining)
	var tree_id := String(inputs.result.records_in(["tree"])[0].id)
	var b6 := s.get_node("Buildings/building_06") as CampusPlaceholder
	var b6_art := Node2D.new()
	b6_art.name = "KeepMe"
	b6.get_node("Adjust/Art").add_child(b6_art)
	# Updated data: building_04 and building_03 moved +0.1 units in X; one tree and building_06 removed.
	var changed := _mutated(func(l: Dictionary, _m: Dictionary) -> void:
		var keep: Array = []
		for rec in l.records:
			if rec.id == tree_id or rec.id == "building_06":
				continue
			if rec.id == "building_04" or rec.id == "building_03":
				rec.transform.position[0] = float(rec.transform.position[0]) + 0.1
				for poly in rec.footprint.polygons:
					for pt in poly.outer:
						pt[0] = float(pt[0]) + 0.1
			keep.append(rec)
		l.records = keep)
	_check(changed.ok, "Mutated fixture validates")
	var b2 := CampusSceneBuilder.new(changed, conv)
	var p := b2.plan(s)
	var kinds := {}
	for ch in p.changes:
		kinds["%s:%s" % [ch.kind, ch.id]] = true
	_check(kinds.has("moved:building_04"), "Preview reports building_04 moved")
	_check(kinds.has("removed:" + tree_id), "Preview reports the removed tree")
	_check(kinds.has("stale_kept:building_06"), "Removed building with hand-made art is kept as stale, not deleted")
	_check(kinds.has("locked:building_03"), "Locked building is reported and skipped")
	_check(kinds.has("manual_drift_kept:building_05"), "Dragged building is detected as a manual move")
	var old_pos := e.position
	b2.apply(s)
	_check(e.position.distance_to(old_pos + Vector2(0.1 * conv.pixels_per_unit, 0)) < 0.01, "Generated transform follows the updated data")
	_check(e.manual_offset == Vector2(10, 5) and is_equal_approx(e.manual_rotation_degrees, 3.0), "Manual offset/rotation preserved")
	_check(e.get_node_or_null("Adjust/Art/MyArt") != null, "Hand-made art preserved")
	_check(s.get_node_or_null("ManualOverrides/HandPlaced") != null, "ManualOverrides untouched")
	_check(c.get_node_or_null("Adjust/Collision/CustomShape") != null and c.get_node("Adjust/Collision").get_child_count() == 1, "Custom collision preserved")
	_check(cafe.transform == cafe_xf, "Locked building not moved")
	_check((adjust_of.call(dining) as Transform2D).origin.distance_to(dining_adjust_dragged.origin) < 0.01 and dining.transform == dining.get_meta(&"campus_generated_transform"), "Editor drag folded into manual_offset; generated transform restored")
	_check(dining_adjust_before.origin.distance_to(dining_adjust_dragged.origin) > 1.0, "Drag fixture actually moved the building")
	_check(s.get_node_or_null("Buildings/building_06/Adjust/Art/KeepMe") != null and b6.get_meta(&"campus_stale", false), "Stale building kept with its art")
	_check(s.get_node_or_null("Vegetation/" + tree_id) == null, "Removed generated tree deleted")
	_check((b2.plan(s).changes as Array).filter(func(ch: Dictionary) -> bool: return ch.kind != "locked" and ch.kind != "stale_kept").is_empty(), "Re-import after the update is idempotent")
	s.free()


func _test_saved_scene_current(scene: Node2D) -> void:
	var p := CampusSceneBuilder.new(inputs.result, conv).plan(scene)
	_check((p.changes as Array).is_empty(), "Saved Campus2DPrototype.tscn is up to date with the data (%s)" % [p.summary])


# ------------------------------------------------------------------ geometry

func _signed_area(points: PackedVector2Array) -> float:
	var s := 0.0
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		s += a.x * b.y - b.x * a.y
	return s * 0.5


func _test_footprints_and_scale(scene: Node2D) -> void:
	var ppu2 := conv.pixels_per_unit * conv.pixels_per_unit
	var centres := {}
	for rec in inputs.result.records_in(["building"]):
		var node := scene.get_node("Buildings/" + rec.id) as CampusPlaceholder
		var area := 0.0
		var oriented := true
		for child in node.get_node("Adjust/Generated").get_children():
			if child is Polygon2D and String(child.name).begins_with("Footprint"):
				var a := _signed_area((child as Polygon2D).polygon)
				oriented = oriented and a > 0.0
				area += a
		var expected := float(rec.footprint.area) * ppu2
		_check(absf(area - expected) / expected < 0.005, "%s footprint area %.0f px² vs data %.0f px² (within 0.5 percent)" % [rec.id, area, expected])
		_check(oriented, "%s footprint winding preserved (not mirrored)" % rec.id)
		_check(node.position.distance_to(conv.position_to_2d(rec.transform.position)) < 0.01, "%s placed at its converted data position" % rec.id)
		_check(absf(angle_difference(node.rotation, conv.rotation_to_2d(float(rec.transform.rotationY)))) < 1e-5, "%s rotation = −rotationY" % rec.id)
		_check(node.get_node("Adjust/Collision").get_child_count() >= 1, "%s has footprint collision" % rec.id)
		centres[rec.id] = rec.transform.position
	var ids := centres.keys()
	var worst := 0.0
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var pa: Array = centres[ids[i]]
			var pb: Array = centres[ids[j]]
			var world := Vector2(float(pa[0]) - float(pb[0]), float(pa[2]) - float(pb[2])).length()
			var d2 := (scene.get_node("Buildings/" + ids[i]) as Node2D).position.distance_to((scene.get_node("Buildings/" + ids[j]) as Node2D).position)
			worst = maxf(worst, absf(d2 / world / conv.pixels_per_unit - 1.0))
	_check(worst < 1e-5, "Pairwise building distances keep the same scale (max deviation %s)" % str(worst))
	for g in inputs.result.metadata.gates:
		var node := scene.get_node("Gate/" + g.id) as Node2D
		var p := Vector3(float(g.position[0]), float(g.position[1]), float(g.position[2]))
		_check(node != null and node.position.distance_to(conv.to_2d(p)) < 0.01, "%s at its converted anchor %s" % [g.id, conv.to_2d(p)])
		_check(node.get_meta(&"campus_child_ids", []).size() > 0, "%s keeps its gate-structure children" % g.id)


func _global_rings(scene: Node2D, layer: String) -> Dictionary:
	var out := {}
	for node in scene.get_node(layer).get_children():
		var rings: Array[PackedVector2Array] = []
		for child in node.get_children():
			if child is Polygon2D:
				rings.append((node as Node2D).transform * (child as Polygon2D).polygon)
		out[String(node.name)] = rings
	return out


func _adjacent(a: Array, b: Array, tol: float) -> bool:
	for ra in a:
		var grown := Geometry2D.offset_polygon(ra, tol)
		for g in grown:
			for rb in b:
				if not Geometry2D.intersect_polygons(g, rb).is_empty():
					return true
	return false


func _bbox(rings: Array) -> Rect2:
	var r := Rect2()
	var first := true
	for ring in rings:
		for p in ring:
			if first:
				r = Rect2(p, Vector2.ZERO)
				first = false
			else:
				r = r.expand(p)
	return r


## Converted data rings with holes bridged in, exactly as the importer draws them.
func _data_rings(rec: Dictionary) -> Array:
	var rings: Array = []
	for poly in rec.footprint.polygons:
		var holes: Array[PackedVector2Array] = []
		for h in poly.holes:
			holes.append(conv.ring_to_2d(h))
		rings.append(CampusSceneBuilder.bridge_holes(conv.ring_to_2d(poly.outer), holes))
	return rings


func _test_paved_connectivity(scene: Node2D) -> void:
	# Adjacency of paved surfaces computed from the data (converted) and from the generated scene must match.
	var from_data := {}
	for rec in inputs.result.records_in(["road", "pavement", "walkway"]):
		from_data[rec.id] = _data_rings(rec)
	var from_scene := {}
	for layer in ["RoadLayer", "PavementLayer"]:
		from_scene.merge(_global_rings(scene, layer))
	var ids := from_data.keys()
	ids.sort()
	# Rings that cannot be triangulated are drawn as repaired pieces (reported by the importer); compare the rest.
	var excluded := PackedStringArray()
	for layer in ["RoadLayer", "PavementLayer"]:
		for node in scene.get_node(layer).get_children():
			for child in node.get_children():
				if not (child is Polygon2D):
					excluded.append(String(node.name))
					ids.erase(String(node.name))
					break
	_check(excluded.size() <= 1, "At most one paved ring needed display repair (%s)" % [excluded])
	print("Connectivity check excludes repaired self-intersecting rings: %s" % [excluded])
	var edges_data := 0
	var mismatches := PackedStringArray()
	var tol := 2.0
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: Array = from_data[ids[i]]
			var b: Array = from_data[ids[j]]
			if not _bbox(a).grow(tol * 2).intersects(_bbox(b)):
				continue
			var d := _adjacent(a, b, tol)
			var s := _adjacent(from_scene.get(ids[i], []), from_scene.get(ids[j], []), tol)
			if d:
				edges_data += 1
			if d != s:
				mismatches.append("%s–%s" % [ids[i], ids[j]])
	_check(mismatches.is_empty(), "Paved-surface connectivity preserved: %d adjacencies, mismatches %s" % [edges_data, mismatches])


# ------------------------------------------------------------------ physics

func _occupied(at: Vector2, size: Vector2 = PLAYER_SIZE) -> bool:
	var shape := RectangleShape2D.new()
	shape.size = size
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.transform = Transform2D(0, at)
	q.collision_mask = 2
	return not root.get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


func _collider_at(at: Vector2) -> String:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(2, 2)
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.transform = Transform2D(0, at)
	q.collision_mask = 2
	var hits := root.get_world_2d().direct_space_state.intersect_shape(q, 4)
	return ", ".join(hits.map(func(h: Dictionary) -> String: return str((h.collider as Node).get_path()).get_slice("Campus2DPrototype/", 1)))


func _interior_point(points: PackedVector2Array) -> Vector2:
	var tris := Geometry2D.triangulate_polygon(points)
	var best := Vector2.ZERO
	var best_area := -1.0
	for i in range(0, tris.size(), 3):
		var a := points[tris[i]]
		var b := points[tris[i + 1]]
		var c := points[tris[i + 2]]
		var area := absf((b - a).cross(c - a))
		if area > best_area:
			best_area = area
			best = (a + b + c) / 3.0
	return best


func _test_collision(scene: Node2D) -> void:
	for rec in inputs.result.records_in(["building"]):
		var node := scene.get_node("Buildings/" + rec.id) as Node2D
		var col := node.get_node("Adjust/Collision").get_child(0) as CollisionPolygon2D
		var inside := (col.get_parent() as Node2D).global_transform * _interior_point(col.polygon)
		_check(_occupied(inside, Vector2(2, 2)), "%s interior is solid" % rec.id)
	# Walkable share of the road network: sample every 8 px inside road polygons (holes respected).
	var samples := 0
	var blocked := 0
	var blockers := {}
	for rec in inputs.result.records_in(["road"]):
		for ring in _data_rings(rec):
			var box := _bbox([ring])
			var y := box.position.y + 4.0
			while y < box.end.y:
				var x := box.position.x + 4.0
				while x < box.end.x:
					var at := Vector2(x, y)
					if Geometry2D.is_point_in_polygon(at, ring):
						samples += 1
						if _occupied(at, Vector2(2, 2)):
							blocked += 1
							var who := _collider_at(at).get_slice("/", 1)
							blockers[who] = int(blockers.get(who, 0)) + 1
					x += 8.0
				y += 8.0
	var free_share := 1.0 - float(blocked) / maxf(1.0, float(samples))
	print("Road samples: %d, blocked: %d, blockers: %s" % [samples, blocked, blockers])
	_check(samples > 1000 and free_share >= 0.97, "Road network is walkable: %.2f percent of %d samples free (blocked by %s)" % [free_share * 100.0, samples, blockers])
	for fence in inputs.result.records_in(["fence"]):
		var line: Array = fence.extras.polylines[0]
		var mid := (conv.ring_to_2d([line[0]])[0] + conv.ring_to_2d([line[1]])[0]) * 0.5
		_check(_occupied(mid, Vector2(2, 2)), "%s blocks movement" % fence.id)
	# Flood fill of player-sized free cells from the spawn point.
	var frame: Rect2 = scene.get_meta(&"campus_frame_rect")
	var cell := 16.0
	var cols := int(ceil(frame.size.x / cell))
	var rows := int(ceil(frame.size.y / cell))
	var spawn := (scene.get_node("DebugMarkers/SpawnPoint") as Node2D).global_position
	_check(not _occupied(spawn), "Spawn point is free")
	var start := Vector2i(int((spawn.x - frame.position.x) / cell), int((spawn.y - frame.position.y) / cell))
	var seen := PackedByteArray()
	seen.resize(cols * rows)
	var queue: Array[Vector2i] = [start]
	seen[start.y * cols + start.x] = 1
	var reached := 0
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		reached += 1
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= cols or n.y >= rows or seen[n.y * cols + n.x] != 0:
				continue
			seen[n.y * cols + n.x] = 2
			if _occupied(frame.position + (Vector2(n) + Vector2(0.5, 0.5)) * cell):
				continue
			seen[n.y * cols + n.x] = 1
			queue.append(n)
	var near := func(p: Vector2, radius: float) -> bool:
		var r := int(ceil(radius / cell))
		var c := Vector2i(int((p.x - frame.position.x) / cell), int((p.y - frame.position.y) / cell))
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var q := c + Vector2i(dx, dy)
				if q.x >= 0 and q.y >= 0 and q.x < cols and q.y < rows and seen[q.y * cols + q.x] == 1:
					return true
		return false
	for rec in inputs.result.records_in(["building"]):
		var ok := false
		for v in conv.ring_to_2d(rec.footprint.polygons[0].outer):
			if near.call(v, 32.0):
				ok = true
				break
		_check(ok, "Player can walk up to %s" % rec.id)
	for g in inputs.result.metadata.gates:
		_check(near.call(conv.to_2d(Vector3(g.position[0], g.position[1], g.position[2])), 32.0), "Player can reach %s" % g.id)
	_check(reached > 1000, "Walkable area from spawn: %d cells of %dpx" % [reached, int(cell)])
	# Real movement with the standard input actions.
	var player := scene.get_node("Player") as CharacterBody2D
	var before := player.global_position
	var into_campus := (frame.get_center() - spawn).normalized()
	var action := &"move_up" if absf(into_campus.y) >= absf(into_campus.x) and into_campus.y < 0 else (&"move_left" if into_campus.x < 0 else &"move_right")
	Input.action_press(action)
	for i in 60:
		await physics_frame
	Input.action_release(action)
	_check(player.global_position.distance_to(before) > 60.0, "Player walks into the campus with '%s' (moved %.0f px)" % [action, player.global_position.distance_to(before)])
