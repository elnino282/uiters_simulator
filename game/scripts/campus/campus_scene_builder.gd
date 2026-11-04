class_name CampusSceneBuilder
extends RefCounted
## Builds and reconciles Campus2DPrototype from an imported layout (CampusLayoutImporter.Result)
## and a CampusCoordinateConverter. Deterministic and idempotent:
##   - objects are matched by stable id (node name = meta campus_id) inside their layer;
##   - only importer-owned data is written (see docs/campus/LAYOUT_WORKFLOW.md);
##   - a second run with unchanged inputs reports no changes and writes nothing.

const BUILDING_SCENE: PackedScene = preload("res://scenes/campus/placeholders/BuildingPlaceholder.tscn")
const GATE_SCENE: PackedScene = preload("res://scenes/campus/placeholders/GatePlaceholder.tscn")
const FENCE_SCENE: PackedScene = preload("res://scenes/campus/placeholders/FencePlaceholder.tscn")

const LAYER_OF: Dictionary = {
	"lawn": "GroundLayer", "court_or_plaza": "GroundLayer", "court_marking": "GroundLayer",
	"ground_surface_unidentified": "GroundLayer",
	"road": "RoadLayer",
	"pavement": "PavementLayer", "walkway": "PavementLayer",
	"building": "Buildings",
	"gate": "Gate", "gate_structure": "Gate",
	"fence": "Fences",
	"tree": "Vegetation", "vegetation": "Vegetation",
	"street_lamp": "Details", "site_furniture": "Details",
	"structure_unidentified": "ReviewLayer", "unclassified": "ReviewLayer",
}
const GENERATED_LAYERS: PackedStringArray = [
	"GroundLayer", "RoadLayer", "PavementLayer", "Buildings", "Gate", "Fences", "Vegetation", "Details", "ReviewLayer",
]
## Placeholder colours only (not art): they just make categories distinguishable.
const FILL: Dictionary = {
	"lawn": Color(0.33, 0.55, 0.30), "court_or_plaza": Color(0.45, 0.66, 0.85), "court_marking": Color(0.80, 0.90, 1.0),
	"ground_surface_unidentified": Color(0.85, 0.45, 0.80, 0.55), "road": Color(0.30, 0.30, 0.33),
	"pavement": Color(0.78, 0.78, 0.76), "walkway": Color(0.62, 0.62, 0.62), "building": Color(0.95, 0.60, 0.20, 0.85),
	"tree": Color(0.16, 0.45, 0.20, 0.85), "vegetation": Color(0.45, 0.70, 0.25, 0.8), "site_furniture": Color(0.95, 0.85, 0.30),
	"street_lamp": Color(1.0, 0.85, 0.1), "gate_structure": Color(0.95, 0.25, 0.25), "structure_unidentified": Color(1.0, 0.0, 0.8),
	"unclassified": Color(1, 1, 1),
}
const Z_OF: Dictionary = {
	"GroundLayer": -40, "PavementLayer": -35, "RoadLayer": -30, "ReviewLayer": -25, "Buildings": -20,
	"Gate": -15, "Fences": -15, "Vegetation": -10, "Details": -10,
}
## Bump when the generated node layout changes so the next re-import regenerates every object.
const GENERATOR_VERSION := "3"
const FENCE_THICKNESS_PX := 6.0
const POS_EPS := 0.01
const ROT_EPS := 1e-5

var result: CampusLayoutImporter.Result
var conv: CampusCoordinateConverter
## Optional: limit the build to some records (e.g. the area around one gate). Callable(record: Dictionary) -> bool.
## Records it rejects are neither created nor reported; generated nodes outside it are left alone.
var record_filter: Callable = Callable()
## Optional: the node that owns (saves) generated nodes when `root` is not the scene root (e.g. a sub-node).
var scene_owner: Node = null


func _init(import_result: CampusLayoutImporter.Result, converter: CampusCoordinateConverter) -> void:
	result = import_result
	conv = converter


# ------------------------------------------------------------------ planning

func _active(rec: Dictionary) -> bool:
	return not record_filter.is_valid() or bool(record_filter.call(rec))


func active_records() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rec in result.records:
		if _active(rec):
			out.append(rec)
	return out


func _owner_of(root: Node) -> Node:
	return scene_owner if scene_owner != null else root

## Hash of everything that determines an object's generated content.
func source_hash(rec: Dictionary) -> String:
	return (JSON.stringify(rec, "", true, true) + "|" + conv.config_signature + "|gen" + GENERATOR_VERSION).sha256_text()


func target_transform(rec: Dictionary) -> Transform2D:
	var pos := conv.position_to_2d(rec.transform.position)
	var rot := 0.0 if rec.transform.kind == "landmark" else conv.rotation_to_2d(float(rec.transform.rotationY))
	return Transform2D(rot, pos)


static func _same_transform(a: Transform2D, b: Transform2D) -> bool:
	return a.origin.distance_to(b.origin) <= POS_EPS and absf(angle_difference(a.get_rotation(), b.get_rotation())) <= ROT_EPS


func _layer(root: Node, name: String) -> Node2D:
	return root.get_node_or_null(NodePath(name)) as Node2D


## Lists generated nodes currently in the scene: id → node.
func existing_generated(root: Node) -> Dictionary:
	var out := {}
	for layer_name in GENERATED_LAYERS:
		var layer := _layer(root, layer_name)
		if layer == null:
			continue
		for child in layer.get_children():
			if child.has_meta(&"campus_id") and child.get_meta(&"campus_generated", false):
				out[String(child.get_meta(&"campus_id"))] = child
	return out


## Dry run: what apply() would do. Returns {changes: Array[Dictionary], summary: Dictionary, errors: PackedStringArray}.
func plan(root: Node) -> Dictionary:
	var changes: Array[Dictionary] = []
	var errors := PackedStringArray()
	for layer_name in GENERATED_LAYERS:
		if _layer(root, layer_name) == null:
			errors.append("Scene is missing layer node %s" % layer_name)
	var existing := existing_generated(root)
	for rec in active_records():
		var id: String = rec.id
		var node: Node = existing.get(id)
		var target := target_transform(rec)
		var h := source_hash(rec)
		if node == null:
			changes.append({"kind": "added", "id": id, "category": rec.category, "position": target.origin})
			continue
		if node is CampusPlaceholder and (node as CampusPlaceholder).lock_import:
			changes.append({"kind": "locked", "id": id, "category": rec.category})
			continue
		var stored: Transform2D = node.get_meta(&"campus_generated_transform", Transform2D.IDENTITY)
		var current := (node as Node2D).transform
		if not _same_transform(stored, current):
			var kind := "manual_drift_kept" if node is CampusPlaceholder else "manual_move_reset"
			changes.append({"kind": kind, "id": id, "category": rec.category, "delta": current.origin - stored.origin})
		if node.get_meta(&"campus_source_hash", "") != h:
			var delta := target.origin - stored.origin
			var kind := "moved" if delta.length() > POS_EPS or absf(angle_difference(target.get_rotation(), stored.get_rotation())) > ROT_EPS else "geometry_changed"
			changes.append({"kind": kind, "id": id, "category": rec.category, "delta": delta})
	for id in existing:
		if result.by_id.has(id):  # still in the data (filtered-out records are left alone, never removed)
			continue
		var node: Node = existing[id]
		var keep: bool = node is CampusPlaceholder and (node as CampusPlaceholder).has_manual_art()
		changes.append({"kind": "stale_kept" if keep else "removed", "id": id, "category": String(node.get_meta(&"campus_category", ""))})
	var summary := {}
	for c in changes:
		summary[c.kind] = int(summary.get(c.kind, 0)) + 1
	return {"changes": changes, "summary": summary, "errors": errors}


# ------------------------------------------------------------------ apply

## Applies the plan to an editable scene root. `owner` is the scene root that will be saved.
func apply(root: Node2D) -> Dictionary:
	var p := plan(root)
	if not (p.errors as PackedStringArray).is_empty():
		return p
	var existing := existing_generated(root)
	var unsupported := PackedStringArray()
	for change in p.changes:
		var id: String = change.id
		match change.kind:
			"removed":
				var gone: Node = existing[id]
				gone.get_parent().remove_child(gone)
				gone.free()
			"stale_kept":
				(existing[id] as Node).set_meta(&"campus_stale", true)
	var dirty := {}
	for c in p.changes:
		if c.kind in ["added", "moved", "geometry_changed", "manual_move_reset", "manual_drift_kept"]:
			dirty[c.id] = true
	for rec in active_records():
		if not dirty.has(rec.id):
			continue
		var layer := _layer(root, LAYER_OF[rec.category])
		var node: Node2D = existing.get(rec.id)
		match String(rec.category):
			"building":
				node = _apply_placeholder(root, layer, node, rec, BUILDING_SCENE, unsupported)
			"gate":
				node = _apply_placeholder(root, layer, node, rec, GATE_SCENE, unsupported)
			"fence":
				node = _apply_placeholder(root, layer, node, rec, FENCE_SCENE, unsupported)
			_:
				node = _apply_plain(root, layer, node, rec, unsupported)
	_sort_layers(root)
	_apply_scene_frame(root)
	p["unsupported"] = unsupported
	return p


func _sort_layers(root: Node) -> void:
	for layer_name in GENERATED_LAYERS:
		var layer := _layer(root, layer_name)
		layer.z_index = Z_OF.get(layer_name, 0)
		var generated: Array[Node] = []
		for child in layer.get_children():
			if child.get_meta(&"campus_generated", false):
				generated.append(child)
		generated.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
		for i in generated.size():
			layer.move_child(generated[i], i)


func _set_common_meta(node: Node, rec: Dictionary, target: Transform2D) -> void:
	node.set_meta(&"campus_id", StringName(rec.id))
	node.set_meta(&"campus_category", StringName(rec.category))
	node.set_meta(&"campus_generated", true)
	node.set_meta(&"campus_source_hash", source_hash(rec))
	node.set_meta(&"campus_generated_transform", target)
	node.set_meta(&"campus_needs_review", bool(rec.needsReview))
	if node.has_meta(&"campus_stale"):
		node.remove_meta(&"campus_stale")


static func _own(node: Node, owner: Node) -> void:
	node.owner = owner
	if node.scene_file_path != "" and node != owner:
		return
	for child in node.get_children():
		_own(child, owner)


static func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.free()


func _local_rings(rec: Dictionary, target: Transform2D, key: String = "polygons") -> Array[PackedVector2Array]:
	var inv := target.affine_inverse()
	var out: Array[PackedVector2Array] = []
	var polys: Array = rec.footprint.polygons if key == "polygons" else (rec.get("roofOutline", []) if rec.get("roofOutline") != null else [])
	for poly in polys:
		out.append(inv * conv.ring_to_2d(poly.outer))
	return out


## Outer ring with every hole bridged in (keyhole polygon), for filled drawing. Collision uses outer rings only.
func _local_filled(rec: Dictionary, target: Transform2D) -> Array[PackedVector2Array]:
	var inv := target.affine_inverse()
	var out: Array[PackedVector2Array] = []
	for poly in rec.footprint.polygons:
		var holes: Array[PackedVector2Array] = []
		for h in poly.get("holes", []):
			holes.append(inv * conv.ring_to_2d(h))
		out.append(bridge_holes(inv * conv.ring_to_2d(poly.outer), holes))
	return out


static func _segments_cross(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	if a == c or a == d or b == c or b == d:
		return false
	return Geometry2D.segment_intersects_segment(a, b, c, d) != null


## Merges holes into the outer ring with zero-width bridges (as in earcut). Holes must have the
## opposite winding to the outer ring (true for Phase 01 data: outer > 0, holes < 0, preserved by the
## similarity transform). Deterministic: holes by descending max x, nearest visible vertex.
static func bridge_holes(outer: PackedVector2Array, holes: Array[PackedVector2Array]) -> PackedVector2Array:
	if holes.is_empty():
		return outer
	var order := range(holes.size())
	var max_x := func(ring: PackedVector2Array) -> float:
		var m := -INF
		for v in ring:
			m = maxf(m, v.x)
		return m
	order.sort_custom(func(i: int, j: int) -> bool:
		var a: float = max_x.call(holes[i])
		var b: float = max_x.call(holes[j])
		return a > b if a != b else i < j)
	var merged := outer
	for hi in order:
		var hole: PackedVector2Array = holes[hi]
		var m_index := 0
		for k in hole.size():
			if hole[k].x > hole[m_index].x:
				m_index = k
		var m := hole[m_index]
		# Candidate vertices of the merged ring, nearest first.
		var cand: Array = range(merged.size())
		cand.sort_custom(func(i: int, j: int) -> bool:
			var di := m.distance_squared_to(merged[i])
			var dj := m.distance_squared_to(merged[j])
			return di < dj if di != dj else i < j)
		var bridge := -1
		for ci in cand:
			var p: Vector2 = merged[ci]
			var blocked := false
			for k in merged.size():
				if _segments_cross(m, p, merged[k], merged[(k + 1) % merged.size()]):
					blocked = true
					break
			if not blocked:
				for other in holes:
					for k in other.size():
						if _segments_cross(m, p, other[k], other[(k + 1) % other.size()]):
							blocked = true
							break
					if blocked:
						break
			if not blocked:
				bridge = ci
				break
		if bridge < 0:
			continue
		var next := PackedVector2Array()
		for k in bridge + 1:
			next.append(merged[k])
		for k in hole.size() + 1:
			next.append(hole[(m_index + k) % hole.size()])
		for k in range(bridge, merged.size()):
			next.append(merged[k])
		merged = next
	return merged


func _polygon_node(points: PackedVector2Array, fill: Color, rec_id: String, unsupported: PackedStringArray) -> Node2D:
	if not Geometry2D.triangulate_polygon(points).is_empty():
		return _fill(points, fill)
	# Self-intersecting after Phase 01 simplification: union the ring with itself (Clipper) to split it
	# into simple pieces. Display only; the source data is unchanged and the case is reported.
	var group := Node2D.new()
	var drawn := 0
	for piece in Geometry2D.merge_polygons(points, points):
		if Geometry2D.is_polygon_clockwise(piece) != Geometry2D.is_polygon_clockwise(points):
			continue
		if Geometry2D.triangulate_polygon(piece).is_empty():
			continue
		var f := _fill(piece, fill)
		f.name = "Piece%d" % drawn
		group.add_child(f)
		drawn += 1
	if drawn == 0:
		unsupported.append("%s: ring with %d points is self-intersecting and cannot be repaired; drawn as outline only" % [rec_id, points.size()])
		group.free()
		return _outline(points, fill, 1.5)
	unsupported.append("%s: self-intersecting ring with %d points drawn as %d repaired piece(s) (display only)" % [rec_id, points.size(), drawn])
	return group


func _fill(points: PackedVector2Array, fill: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	poly.polygon = points
	poly.color = fill
	poly.antialiased = false
	return poly


func _outline(points: PackedVector2Array, color: Color, width: float) -> Line2D:
	var line := Line2D.new()
	line.points = points
	line.closed = true
	line.width = width
	line.default_color = color
	line.joint_mode = Line2D.LINE_JOINT_SHARP
	return line


func _label(text: String, rotation_to_cancel: float) -> Label:
	var label := Label.new()
	label.name = "Label"
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override(&"font_color", Color.WHITE)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", 4)
	label.size = Vector2(240, 24)
	label.position = Vector2(-120, -12)
	label.pivot_offset = Vector2(120, 12)
	label.rotation = -rotation_to_cancel
	label.z_index = 50
	label.z_as_relative = false
	return label


func _apply_placeholder(root: Node2D, layer: Node2D, node: Node2D, rec: Dictionary, scene: PackedScene, unsupported: PackedStringArray) -> Node2D:
	var target := target_transform(rec)
	var ph: CampusPlaceholder
	if node == null:
		ph = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as CampusPlaceholder
		ph.name = rec.id
		layer.add_child(ph)
		ph.owner = _owner_of(root)
	else:
		ph = node as CampusPlaceholder
		# Keep a manual drag of the root: fold it into the manual transform (Adjust).
		var stored: Transform2D = ph.get_meta(&"campus_generated_transform", ph.transform)
		if not _same_transform(stored, ph.transform):
			ph.set_manual_transform(stored.affine_inverse() * ph.transform * ph.manual_transform())
	# Editable children: generated nodes under Adjust/ are saved with the scene, and Adjust/Art is reachable in the editor.
	_owner_of(root).set_editable_instance(ph, true)
	ph.campus_id = StringName(rec.id)
	ph.campus_category = StringName(rec.category)
	ph.source_layout_path = result.data_dir.path_join("campus_layout.json")
	ph.transform = target
	_set_common_meta(ph, rec, target)
	var generated := ph.get_node(^"Adjust/Generated")
	_clear(generated)
	var fill: Color = FILL.get(rec.category, Color.WHITE)
	match String(rec.category):
		"building":
			var rings := _local_rings(rec, target)
			var filled := _local_filled(rec, target)
			for i in rings.size():
				var shape := _polygon_node(filled[i], fill, rec.id, unsupported)
				shape.name = "Footprint%d" % i
				generated.add_child(shape)
				var line := _outline(rings[i], Color(0.55, 0.25, 0.0), 2.0)
				line.name = "Outline%d" % i
				generated.add_child(line)
			var roofs := _local_rings(rec, target, "roof")
			for i in roofs.size():
				var roof := _outline(roofs[i], Color(1, 1, 1, 0.55), 1.0)
				roof.name = "RoofOutline%d" % i
				generated.add_child(roof)
			var inv := target.affine_inverse()
			var hitboxes: Array = rec.get("extras", {}).get("hitboxPolygons", [])
			for i in hitboxes.size():
				var hb := _outline(inv * conv.ring_to_2d(hitboxes[i]), Color(0, 1, 1, 0.5), 1.0)
				hb.name = "Hitbox%d" % i
				hb.visible = false
				generated.add_child(hb)
			generated.add_child(_label("%s\n%s" % [rec.id, rec.name], target.get_rotation()))
			if not ph.use_custom_collision:
				var body := ph.get_node(^"Adjust/Collision")
				_clear(body)
				for i in rings.size():
					if Geometry2D.decompose_polygon_in_convex(rings[i]).is_empty():
						unsupported.append("%s: footprint %d cannot be decomposed for collision" % [rec.id, i])
						continue
					var col := CollisionPolygon2D.new()
					col.name = "Footprint%d" % i
					col.build_mode = CollisionPolygon2D.BUILD_SOLIDS
					col.polygon = rings[i]
					body.add_child(col)
		"gate":
			var cross := Line2D.new()
			cross.name = "Marker"
			cross.points = PackedVector2Array([Vector2(-14, 0), Vector2(14, 0), Vector2(0, 0), Vector2(0, -14), Vector2(0, 14)])
			cross.width = 3.0
			cross.default_color = Color(0.1, 1.0, 0.4)
			generated.add_child(cross)
			var label := _label("%s\n%s" % [rec.id, rec.name], 0.0)
			label.position = Vector2(-120, -52)
			generated.add_child(label)
			ph.set_meta(&"campus_child_ids", rec.childIds)
		"fence":
			var inv := target.affine_inverse()
			var body := ph.get_node(^"Adjust/Collision")
			if not ph.use_custom_collision:
				_clear(body)
			var lines: Array = rec.get("extras", {}).get("polylines", [])
			if lines.is_empty():
				unsupported.append("%s: fence has no polyline; no collision generated" % rec.id)
			for li in lines.size():
				var pts := inv * conv.ring_to_2d(lines[li])
				var line := Line2D.new()
				line.name = "Line%d" % li
				line.points = pts
				line.width = FENCE_THICKNESS_PX
				line.default_color = Color(0.9, 0.2, 0.2)
				generated.add_child(line)
				if ph.use_custom_collision:
					continue
				for si in pts.size() - 1:
					var a := pts[si]
					var b := pts[si + 1]
					if a.distance_to(b) < 0.5:
						continue
					var rect := RectangleShape2D.new()
					rect.size = Vector2(a.distance_to(b) + FENCE_THICKNESS_PX, FENCE_THICKNESS_PX)
					var col := CollisionShape2D.new()
					col.name = "Segment%d_%d" % [li, si]
					col.shape = rect
					col.position = (a + b) * 0.5
					col.rotation = (b - a).angle()
					body.add_child(col)
	for child in generated.get_children():
		_own(child, _owner_of(root))
	for child in ph.get_node(^"Adjust/Collision").get_children():
		if child.owner == null:
			_own(child, _owner_of(root))
	ph._apply_label()
	return ph


func _apply_plain(root: Node2D, layer: Node2D, node: Node2D, rec: Dictionary, unsupported: PackedStringArray) -> Node2D:
	var target := target_transform(rec)
	if node == null:
		node = Node2D.new()
		node.name = rec.id
		layer.add_child(node)
	node.transform = target
	_set_common_meta(node, rec, target)
	_clear(node)
	var fill: Color = FILL.get(rec.category, Color.WHITE)
	var rings := _local_rings(rec, target)
	match String(rec.category):
		"street_lamp":
			var dot := Polygon2D.new()
			dot.name = "Lamp"
			var pts := PackedVector2Array()
			for i in 8:
				pts.append(Vector2.from_angle(TAU * i / 8.0) * 4.0)
			dot.polygon = pts
			dot.color = fill
			node.add_child(dot)
		"structure_unidentified", "unclassified":
			for i in rings.size():
				var line := _outline(rings[i], fill, 2.0)
				line.name = "Outline%d" % i
				node.add_child(line)
		_:
			var filled := _local_filled(rec, target)
			for i in filled.size():
				var shape := _polygon_node(filled[i], fill, rec.id, unsupported)
				shape.name = "Shape%d" % i
				node.add_child(shape)
	_own(node, _owner_of(root))
	return node


## Reference overlay transform, spawn point, frame bounds and camera limits (all derived from metadata).
func _apply_scene_frame(root: Node2D) -> void:
	var size := Vector2(conv.image_size)
	var a := conv.image_px_to_2d(Vector2.ZERO)
	var b := conv.image_px_to_2d(size)
	var frame := Rect2(a, Vector2.ZERO).expand(b).expand(conv.image_px_to_2d(Vector2(size.x, 0))).expand(conv.image_px_to_2d(Vector2(0, size.y)))
	var overlay := root.get_node_or_null(^"ReferenceOverlay") as Node2D
	if overlay != null:
		overlay.transform = conv.image_transform()
	root.set_meta(&"campus_frame_rect", frame)
	root.set_meta(&"campus_converter", conv.describe())
	var markers := root.get_node_or_null(^"DebugMarkers") as Node2D
	if markers != null:
		var spawn := markers.get_node_or_null(^"SpawnPoint") as Marker2D
		if spawn == null:
			spawn = Marker2D.new()
			spawn.name = "SpawnPoint"
			markers.add_child(spawn)
			spawn.owner = root
		spawn.position = spawn_point()
		var outline := markers.get_node_or_null(^"FrameOutline") as Line2D
		if outline == null:
			outline = Line2D.new()
			outline.name = "FrameOutline"
			markers.add_child(outline)
			outline.owner = root
		outline.points = PackedVector2Array([frame.position, Vector2(frame.end.x, frame.position.y), frame.end, Vector2(frame.position.x, frame.end.y)])
		outline.closed = true
		outline.width = 2.0
		outline.default_color = Color(1, 1, 1, 0.4)
	var bounds := root.get_node_or_null(^"PrototypeBounds") as StaticBody2D
	if bounds != null:
		_clear(bounds)
		var t := 64.0
		var walls := [
			Rect2(frame.position.x - t, frame.position.y - t, frame.size.x + 2 * t, t),
			Rect2(frame.position.x - t, frame.end.y, frame.size.x + 2 * t, t),
			Rect2(frame.position.x - t, frame.position.y, t, frame.size.y),
			Rect2(frame.end.x, frame.position.y, t, frame.size.y),
		]
		for i in walls.size():
			var rect := RectangleShape2D.new()
			rect.size = walls[i].size
			var col := CollisionShape2D.new()
			col.name = "Wall%d" % i
			col.shape = rect
			col.position = walls[i].get_center()
			bounds.add_child(col)
			col.owner = root


## Deterministic spawn: walk from gate B toward the campus centre until standing on a paved surface.
func spawn_point() -> Vector2:
	var gate: Dictionary = result.by_id.get("gate_b", result.by_id.get("gate_a", {}))
	if gate.is_empty():
		return Vector2.ZERO
	var start := conv.position_to_2d(gate.transform.position)
	var bounds: Dictionary = result.metadata.bounds.campusGround
	var centre := conv.xz_to_2d((float(bounds.min[0]) + float(bounds.max[0])) * 0.5, (float(bounds.min[2]) + float(bounds.max[2])) * 0.5)
	var dir := (centre - start).normalized()
	var paved: Array[PackedVector2Array] = []
	for rec in result.records_in(["road", "pavement", "walkway"]):
		for poly in rec.footprint.polygons:
			paved.append(conv.ring_to_2d(poly.outer))
	for step in range(24, 600, 4):
		var p := start + dir * float(step)
		for ring in paved:
			if Geometry2D.is_point_in_polygon(p, ring):
				return p.round()
	return (start + dir * 48.0).round()


## Stable text snapshot of generated state (ids, transforms, geometry) for determinism checks.
static func snapshot(root: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for layer_name in GENERATED_LAYERS:
		var layer := root.get_node_or_null(NodePath(layer_name))
		if layer == null:
			continue
		for child in layer.get_children():
			if not child.get_meta(&"campus_generated", false):
				continue
			var parts := PackedStringArray([layer_name, String(child.name), var_to_str((child as Node2D).transform), String(child.get_meta(&"campus_source_hash", ""))])
			var geo := PackedStringArray()
			_collect_geometry(child, geo)
			parts.append(";".join(geo).sha256_text())
			out.append("|".join(parts))
	return out


static func _collect_geometry(node: Node, out: PackedStringArray) -> void:
	for c in node.get_children():
		if c is Polygon2D:
			out.append("%s:%s" % [c.name, var_to_str((c as Polygon2D).polygon)])
		elif c is Line2D:
			out.append("%s:%s" % [c.name, var_to_str((c as Line2D).points)])
		elif c is CollisionPolygon2D:
			out.append("%s:%s" % [c.name, var_to_str((c as CollisionPolygon2D).polygon)])
		_collect_geometry(c, out)


static func report_markdown(p: Dictionary, header: String) -> String:
	var lines := PackedStringArray(["# %s" % header, ""])
	var summary: Dictionary = p.get("summary", {})
	lines.append("Summary: %s" % (JSON.stringify(summary, "", true) if not summary.is_empty() else "no changes"))
	for e in p.get("errors", []):
		lines.append("- ERROR: %s" % e)
	lines.append("")
	lines.append("| Change | Id | Category | Detail |")
	lines.append("|---|---|---|---|")
	for c in p.get("changes", []):
		var detail := ""
		if c.has("delta"):
			detail = "Δ %s px" % [c.delta]
		elif c.has("position"):
			detail = "at %s" % [c.position]
		lines.append("| %s | %s | %s | %s |" % [c.kind, c.id, c.category, detail])
	var unsupported: PackedStringArray = p.get("unsupported", PackedStringArray())
	if not unsupported.is_empty():
		lines.append("")
		lines.append("Unsupported geometry during apply:")
		for u in unsupported:
			lines.append("- %s" % u)
	return "\n".join(lines) + "\n"
