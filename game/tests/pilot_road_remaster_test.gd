extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/pilot_road_remaster_test.gd
## Phase 2B.3A visual remaster (Nha An -> Toa B pilot route): verifies display-only PD-031 scene setup,
## lossless palette-exact textures, CAD concentric geometry, valid triangulation across all layers,
## grass-mask repair of legacy SW peninsula triangles, untouched outer campus, and >= 18.0 px
## perpendicular + 2D continuous swept physics clearance on every sidewalk branch and doorway.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const CB := Vector2(-778.19, -1831.38)
const R_IN_ROAD := 435.0
const R_OUT_ROAD := 485.0
const MIN_CLEAR_PX := 18.0
const WORLD_LAYER := 2

const REQUIRED_LAYERS: Array[String] = [
	"GrassMask",
	"Sidewalks",
	"Asphalt",
	"TransitionThresholds",
	"GrassBorders",
	"KerbShadow",
	"KerbRiserMid",
	"KerbRiserDark",
	"KerbCopingShade",
	"KerbCopingSun",
	"KerbJoints",
]

const ALLOWED_PALETTE_HEX: Array[String] = [
	"222034", # ink
	"3f3f55", # ink2
	"696a6a", # n1
	"9b9c91", # n2
	"c7c7b3", # n3
	"eee5cf", # n4
]


func run_tests() -> void:
	var main := (load(MAIN_SCENE) as PackedScene).instantiate() as Node2D
	root.add_child(main)
	current_scene = main
	await ticks(4)

	var pilot := main.get_node_or_null("PilotRoadRemasterGround") as Node2D
	check(pilot != null, "PilotRoadRemasterGround exists in main.tscn")
	if pilot == null:
		return

	_test_scene_and_layers(pilot)
	_test_textures(pilot)
	_test_geometry_and_scope(pilot)
	_test_architectural_kerbs_and_transitions(main, pilot)
	_test_physics_clearance(main, pilot)

	main.queue_free()
	await ticks(2)


func _test_scene_and_layers(pilot: Node2D) -> void:
	check(pilot.visible, "PilotRoadRemasterGround is visible")
	check_eq(pilot.z_index, -48, "PilotRoadRemasterGround renders between CampusGroundV02 (-49) and buildings")
	check_eq(pilot.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "Pixel Perfect nearest-neighbor filtering enforced")
	var bodies := pilot.find_children("*", "CollisionObject2D", true, false)
	check_eq(bodies.size(), 0, "Display-only overlay owns zero CollisionObject2D nodes (PD-031)")

	var empty_tris := PackedStringArray()
	var outside_tris := PackedStringArray()
	for layer_name in REQUIRED_LAYERS:
		var node := pilot.get_node_or_null(layer_name) as Polygon2D
		check(node != null, "Layer %s exists" % layer_name)
		if node == null:
			continue
		var verts := node.polygon
		check(verts.size() >= 3, "Layer %s has valid vertices (%d)" % [layer_name, verts.size()])
		if not node.vertex_colors.is_empty():
			check_eq(node.vertex_colors.size(), verts.size(), "Layer %s vertex_colors matches vertex count" % layer_name)
		var polys := node.polygons if not node.polygons.is_empty() else [PackedInt32Array(range(verts.size()))]
		for k in range(polys.size()):
			var arr := PackedVector2Array()
			for idx in polys[k]:
				arr.append(verts[idx])
			var tris := Geometry2D.triangulate_polygon(arr)
			if tris.is_empty():
				empty_tris.append("%s#%d" % [layer_name, k])
				continue
			for ti in range(0, tris.size(), 3):
				var cent := (arr[tris[ti]] + arr[tris[ti + 1]] + arr[tris[ti + 2]]) / 3.0
				if not Geometry2D.is_point_in_polygon(cent, arr):
					outside_tris.append("%s#%d@%.1f,%.1f" % [layer_name, k, cent.x, cent.y])
	check_eq(empty_tris, PackedStringArray(), "All Polygon2D layers triangulate cleanly")
	check_eq(outside_tris, PackedStringArray(), "Zero degenerate/outside ear-clipped triangles across all 11 layers")


func _test_textures(pilot: Node2D) -> void:
	var asphalt := pilot.get_node("Asphalt") as Polygon2D
	var sidewalks := pilot.get_node("Sidewalks") as Polygon2D
	var grass := pilot.get_node("GrassMask") as Polygon2D
	for p in [asphalt, sidewalks, grass]:
		check_eq(p.texture_repeat, CanvasItem.TEXTURE_REPEAT_ENABLED, "%s enables texture repeat" % p.name)
		check(p.texture != null, "%s has assigned texture" % p.name)

	if asphalt.texture != null:
		check_eq(asphalt.texture.resource_path, "res://assets/tiles/uit_asphalt_v03.png", "Asphalt uses remastered v03 texture")
		var aim := asphalt.texture.get_image()
		check_eq(Vector2i(aim.get_width(), aim.get_height()), Vector2i(128, 128), "uit_asphalt_v03 is 128x128")
		var bad_a := 0
		var non_opaque_a := 0
		for y in range(aim.get_height()):
			for x in range(aim.get_width()):
				var c := aim.get_pixel(x, y)
				if c.a < 0.999:
					non_opaque_a += 1
				if not ALLOWED_PALETTE_HEX.has(c.to_html(false)):
					bad_a += 1
		check_eq(non_opaque_a, 0, "uit_asphalt_v03 pixels are 100% opaque")
		check_eq(bad_a, 0, "uit_asphalt_v03 uses strictly upl_core_v1 palette colors")

	if sidewalks.texture != null:
		check_eq(sidewalks.texture.resource_path, "res://assets/tiles/uit_paver_v03.png", "Sidewalks use remastered v03 texture")
		var pim := sidewalks.texture.get_image()
		check_eq(Vector2i(pim.get_width(), pim.get_height()), Vector2i(64, 64), "uit_paver_v03 is 64x64")
		var bad_p := 0
		var non_opaque_p := 0
		for y in range(pim.get_height()):
			for x in range(pim.get_width()):
				var c := pim.get_pixel(x, y)
				if c.a < 0.999:
					non_opaque_p += 1
				if not ALLOWED_PALETTE_HEX.has(c.to_html(false)):
					bad_p += 1
		check_eq(non_opaque_p, 0, "uit_paver_v03 pixels are 100% opaque")
		check_eq(bad_p, 0, "uit_paver_v03 uses strictly upl_core_v1 palette colors")


func _test_geometry_and_scope(pilot: Node2D) -> void:
	var asphalt := pilot.get_node("Asphalt") as Polygon2D
	var in_arc_err := 0.0
	var in_arc_n := 0
	var out_arc_err := 0.0
	var out_arc_n := 0
	for v in asphalt.polygon:
		var r := v.distance_to(CB)
		# Inner concentric arc sector west of Toa B
		if v.x < -1050.0 and v.y > -2100.0 and v.y < -1500.0 and absf(r - R_IN_ROAD) < 12.0:
			in_arc_err = maxf(in_arc_err, absf(r - R_IN_ROAD))
			in_arc_n += 1
		# Outer concentric arc sector west of Toa B (between Gate 1 fillets)
		if v.x > -1240.0 and v.x < -1050.0 and v.y > -1720.0 and v.y < -1440.0 and absf(r - R_OUT_ROAD) < 12.0:
			out_arc_err = maxf(out_arc_err, absf(r - R_OUT_ROAD))
			out_arc_n += 1
	check(in_arc_n >= 15 and in_arc_err <= 0.6, "Inner arc concentric with CB at R=435 px (n=%d, max_err=%.2f)" % [in_arc_n, in_arc_err])
	check(out_arc_n >= 10 and out_arc_err <= 0.6, "Outer arc concentric with CB at R=485 px (n=%d, max_err=%.2f)" % [out_arc_n, out_arc_err])

	# Verify GrassMask covers legacy SW peninsula defect while leaving non-pilot landmarks untouched
	var grass_node := pilot.get_node("GrassMask") as Polygon2D
	var gv := grass_node.polygon
	var masks: Array[PackedVector2Array] = []
	for idxs in grass_node.polygons:
		var arr := PackedVector2Array()
		for idx in idxs:
			arr.append(gv[idx])
		masks.append(arr)
	var covers_sw_defect := false
	for m in masks:
		if Geometry2D.is_point_in_polygon(Vector2(-978.0, -1318.0), m):
			covers_sw_defect = true
			break
	check(covers_sw_defect, "GrassMask covers legacy SW peninsula artifact (-978, -1318)")

	for outside_pt in [Vector2(-163.0, -1008.0), Vector2(72.0, -100.0), Vector2(-380.0, -2000.0), Vector2(-1700.0, -2000.0)]:
		var touched := Geometry2D.is_point_in_polygon(outside_pt, asphalt.polygon)
		if not touched:
			for m in masks:
				if Geometry2D.is_point_in_polygon(outside_pt, m):
					touched = true
					break
		check(not touched, "Area outside pilot route %s left untouched" % outside_pt)


func _extract_node_polys(node: Polygon2D) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if node == null or not node.visible:
		return out
	var verts := node.polygon
	var polys := node.polygons if not node.polygons.is_empty() else [PackedInt32Array(range(verts.size()))]
	for idxs in polys:
		var arr := PackedVector2Array()
		for idx in idxs:
			arr.append(verts[idx])
		out.append(arr)
	return out


func _point_in_any(pt: Vector2, polys: Array[PackedVector2Array]) -> bool:
	for poly in polys:
		if Geometry2D.is_point_in_polygon(pt, poly):
			return true
	return false


func _bisect_edge(space: PhysicsDirectSpaceState2D, pq: PhysicsPointQueryParameters2D, kp: Vector2, dir_out: Vector2, d_clear: float, d_blocked: float) -> float:
	var lo := d_clear
	var hi := d_blocked
	for _it in 5:
		var mid := 0.5 * (lo + hi)
		pq.position = kp + dir_out * mid
		if space.intersect_point(pq, 1).is_empty():
			lo = mid
		else:
			hi = mid
	return lo


func _test_architectural_kerbs_and_transitions(main: Node2D, pilot: Node2D) -> void:
	# 1. Continuous contact shadow ribbons (3 unbroken road edges) & masonry block joints (>= 100 stone divisions)
	var shadow_node := pilot.get_node("KerbShadow") as Polygon2D
	var joints_node := pilot.get_node("KerbJoints") as Polygon2D
	check_eq(shadow_node.polygons.size(), 3, "KerbShadow renders as 3 unbroken continuous ribbons along all road sides")
	check(joints_node.polygons.size() >= 100, "KerbJoints includes radial masonry block joints along pilot route (%d)" % joints_node.polygons.size())

	# 2. Directional 3/4 vertical kerb thickness: south-facing road drop is significantly deeper than north-facing back edge
	var riser_polys := _extract_node_polys(pilot.get_node("KerbRiserMid") as Polygon2D)
	riser_polys.append_array(_extract_node_polys(pilot.get_node("KerbRiserDark") as Polygon2D))
	# Probe along vertical scanline at x=-940 across outer_ne south-facing riser (y=-2288.5..-2286.6) vs inner north-facing riser (y=-2235.6..-2235.2)
	var south_riser_px := 0.0
	var y_s := -2291.0
	while y_s <= -2284.0:
		if _point_in_any(Vector2(-940.0, y_s), riser_polys):
			south_riser_px += 0.05
		y_s += 0.05
	var north_riser_px := 0.0
	var y_n := -2237.0
	while y_n <= -2234.2:
		if _point_in_any(Vector2(-940.0, y_n), riser_polys):
			north_riser_px += 0.05
		y_n += 0.05
	check(south_riser_px >= 1.4 and north_riser_px >= 0.25 and south_riser_px > north_riser_px * 2.5,
		"Kerb vertical riser follows 3/4 view angle (south=%.2f px > 2.5x north=%.2f px)" % [south_riser_px, north_riser_px])

	# 3. Deliberate flush TransitionThresholds: permanent NhaAnArchSill remains while temporary v02/v03 seam thresholds are removed
	var th_polys := _extract_node_polys(pilot.get_node("TransitionThresholds") as Polygon2D)
	check(th_polys.size() == 4, "TransitionThresholds keeps permanent NhaAnArchSill only (%d quads)" % th_polys.size())
	var legacy_seams := {
		"CUT_W_top": Vector2(-1396.4, -1843.6),
		"CUT_W_bot": Vector2(-1387.0, -1764.1),
		"CUT_NE_out": Vector2(-618.8, -2218.5),
		"CUT_NE_in": Vector2(-670.4, -2164.5),
		"CUT_S_SW": Vector2(-983.6, -1292.9),
	}
	for th_name in legacy_seams:
		var c: Vector2 = legacy_seams[th_name]
		var found := false
		for oy in range(-6, 7, 2):
			for ox in range(-6, 7, 2):
				if _point_in_any(c + Vector2(ox, oy), th_polys):
					found = true
					break
			if found:
				break
		check(not found, "Temporary v02/v03 seam band removed near %s (%s)" % [th_name, c])
	var sill_found := false
	var sill_c := Vector2(-1130.8, -2198.4)
	for oy in range(-6, 7, 2):
		for ox in range(-6, 7, 2):
			if _point_in_any(sill_c + Vector2(ox, oy), th_polys):
				sill_found = true
				break
		if sill_found:
			break
	check(sill_found, "Permanent architectural stone sill present near NhaAnArchSill (%s)" % sill_c)

	# 4. Benches and bin integrated cleanly on Sidewalks brick rest alcoves (zero floating on raw lawn)
	var sw_polys := _extract_node_polys(pilot.get_node("Sidewalks") as Polygon2D)
	for prop_path in [
		"World/Landscape/North/BenchB0",
		"World/Landscape/North/BenchB1",
		"World/Landscape/North/BenchNhaAn0",
		"World/Landscape/North/BenchNhaAn1",
		"World/Landscape/North/DolphinBinNhaAn",
	]:
		var prop := main.get_node_or_null(prop_path) as Node2D
		check(prop != null, "Bench/prop %s exists in main.tscn" % prop_path)
		if prop != null:
			var grounded := _point_in_any(prop.global_position, sw_polys)
			check(grounded, "%s (%s) grounded inside Sidewalks brick bay" % [prop.name, prop.global_position])
	var b_na0 := main.get_node_or_null("World/Landscape/North/BenchNhaAn0") as Node2D
	var b_na1 := main.get_node_or_null("World/Landscape/North/BenchNhaAn1") as Node2D
	if b_na0 != null and b_na1 != null:
		check(b_na0.global_position.distance_to(b_na1.global_position) >= 26.0,
			"BenchNhaAn0 and BenchNhaAn1 separated cleanly without overlap (dist=%.1f)" % b_na0.global_position.distance_to(b_na1.global_position))


## Painted edges have no physics body. Check the entire swept disk against
## the kerb faces and both long edges of the paving, leaving route ends open.
func _on_paving(start: Vector2, end: Vector2, edges: PackedVector2Array) -> bool:
	var radius := MIN_CLEAR_PX * 0.5
	var bounds := Rect2(start, Vector2.ZERO).expand(end).grow(radius)
	for i in range(0, edges.size(), 2):
		var a := edges[i]
		var b := edges[i + 1]
		if not bounds.intersects(Rect2(a, Vector2.ZERO).expand(b), true):
			continue
		var pair := Geometry2D.get_closest_points_between_segments(start, end, a, b)
		if pair[0].distance_to(pair[1]) < radius:
			return false
	return true


func _test_physics_clearance(main: Node2D, pilot: Node2D) -> void:
	var sw_node := pilot.get_node("Sidewalks") as Polygon2D
	var asphalt_node := pilot.get_node("Asphalt") as Polygon2D
	var verts := sw_node.polygon
	var asphalt_verts := asphalt_node.polygon
	var kerb_polys: Array[PackedVector2Array] = []
	for knm in ["KerbShadow", "KerbRiserMid", "KerbRiserDark", "KerbCopingSun", "KerbCopingShade", "KerbJoints"]:
		kerb_polys.append_array(_extract_node_polys(pilot.get_node_or_null(knm) as Polygon2D))
	var space := main.get_world_2d().direct_space_state

	var pq := PhysicsPointQueryParameters2D.new()
	pq.collision_mask = WORLD_LAYER
	pq.collide_with_bodies = true
	pq.collide_with_areas = false

	var disk := CircleShape2D.new()
	disk.radius = MIN_CLEAR_PX * 0.5 # Full 18.0 px rigid diameter
	var dq := PhysicsShapeQueryParameters2D.new()
	dq.shape = disk
	dq.collision_mask = WORLD_LAYER
	dq.collide_with_bodies = true
	dq.collide_with_areas = false

	var below_18 := 0
	var overhang_violations := 0
	var sweep_fails := 0
	var min_clear := 999.0
	var total_samples := 0
	var kerb_edges := PackedVector2Array()
	for poly in kerb_polys:
		for k in poly.size():
			kerb_edges.append(poly[k - 1])
			kerb_edges.append(poly[k])

	for b_idx in range(sw_node.polygons.size()):
		var idxs: PackedInt32Array = sw_node.polygons[b_idx]
		var half := idxs.size() / 2
		var mid_i := half / 2
		var p_mid := verts[idxs[mid_i]]
		var q_mid := verts[idxs[idxs.size() - 1 - mid_i]]
		var edge_is_first := Geometry2D.is_point_in_polygon(p_mid, asphalt_verts) or not Geometry2D.is_point_in_polygon(q_mid, asphalt_verts)

		var stations: Array[Dictionary] = []
		var edges := kerb_edges.duplicate()
		for k in range(half - 1):
			edges.append(verts[idxs[k]])
			edges.append(verts[idxs[k + 1]])
			edges.append(verts[idxs[-1 - k]])
			edges.append(verts[idxs[-2 - k]])
		for i in range(half - 1):
			var i0 := i if edge_is_first else (idxs.size() - 1 - i)
			var i1 := (i + 1) if edge_is_first else (idxs.size() - 2 - i)
			var j0 := (idxs.size() - 1 - i) if edge_is_first else i
			var j1 := (idxs.size() - 2 - i) if edge_is_first else (i + 1)
			var p0 := verts[idxs[i0]]
			var p1 := verts[idxs[i1]]
			var q0 := verts[idxs[j0]]
			var q1 := verts[idxs[j1]]
			var sub_n := maxi(1, int(ceil(p0.distance_to(p1) / 3.0)))
			# Include the final transition, which has no next segment.
			for s in range(sub_n + 1 if i == half - 2 else sub_n):
				var t := float(s) / float(sub_n)
				var kp := p0.lerp(p1, t)
				var vp := q0.lerp(q1, t)
				var dir_out := (vp - kp).normalized()
				var span := kp.distance_to(vp)
				var d_start := 0.0
				var dk := 0.25
				while dk <= minf(span, 6.5):
					var ptk := kp + dir_out * dk
					if Geometry2D.is_point_in_polygon(ptk, asphalt_verts) or _point_in_any(ptk, kerb_polys):
						d_start = dk
					dk += 0.25
				var paver_span := maxf(0.0, span - d_start)

				# Exact zero-overhang open interval tracker (includes exact `span` endpoint + bisected obstacle boundary)
				var dists := PackedFloat64Array()
				var d := d_start
				while d < span - 0.0001:
					dists.append(d)
					d += 0.25
				dists.append(span)

				var max_clear := 0.0
				var run_start := -1.0
				var prev_d := d_start
				var was_open := false
				for di in dists:
					pq.position = kp + dir_out * float(di)
					if space.intersect_point(pq, 2).is_empty():
						if not was_open:
							if di > d_start + 0.0001:
								run_start = _bisect_edge(space, pq, kp, dir_out, float(di), prev_d)
							else:
								run_start = d_start
							was_open = true
						max_clear = maxf(max_clear, float(di) - run_start)
					else:
						if was_open:
							var exact_end := _bisect_edge(space, pq, kp, dir_out, prev_d, float(di))
							max_clear = maxf(max_clear, exact_end - run_start)
							was_open = false
					prev_d = float(di)

				if max_clear > paver_span + 0.001:
					overhang_violations += 1

				var disk_ds: Array[float] = []
				var dd := d_start + disk.radius
				while dd <= span - disk.radius + 0.01:
					var cand_d := clampf(dd, d_start + disk.radius, span - disk.radius)
					dq.transform = Transform2D(0.0, kp + dir_out * cand_d)
					dq.motion = Vector2.ZERO
					if space.intersect_shape(dq, 1).is_empty():
						disk_ds.append(cand_d)
					dd += 0.25
				total_samples += 1
				min_clear = minf(min_clear, max_clear)
				if max_clear < MIN_CLEAR_PX - 0.01 or disk_ds.is_empty():
					below_18 += 1
				else:
					stations.append({"kp": kp, "dir": dir_out, "ds": disk_ds})

		if not stations.is_empty():
			var initial: Array = stations[0]["ds"]
			var last_d := float(initial[initial.size() / 2])
			var last_pos: Vector2 = stations[0]["kp"] + stations[0]["dir"] * last_d
			for si in range(1, stations.size()):
				var ds: Array = stations[si]["ds"]
				var ordered := ds.duplicate()
				ordered.sort_custom(func(a, b): return absf(float(a) - last_d) < absf(float(b) - last_d))
				var picked_pos := Vector2.ZERO
				var picked_d: float = float(ordered[0])
				var found := false
				for cand in ordered:
					var cand_pos: Vector2 = stations[si]["kp"] + stations[si]["dir"] * float(cand)
					dq.transform = Transform2D(0.0, last_pos)
					dq.motion = cand_pos - last_pos
					var frac := space.cast_motion(dq)
					if frac[0] == 1.0 and _on_paving(last_pos, cand_pos, edges):
						picked_pos = cand_pos
						picked_d = float(cand)
						found = true
						break
				if not found:
					sweep_fails += 1
					picked_pos = stations[si]["kp"] + stations[si]["dir"] * picked_d
				last_pos = picked_pos
				last_d = picked_d

	check(total_samples >= 1200, "Perpendicular sidewalk samples cover full pilot route (%d)" % total_samples)
	check_eq(overhang_violations, 0, "Zero +0.5 overhang violations (max_clear <= paver_span strictly)")
	check(min_clear >= MIN_CLEAR_PX, "Minimum perpendicular clearance across pilot route >= 18.0 px (got %.2f px)" % min_clear)
	check_eq(below_18, 0, "Zero pilot route cross-sections below 18.0 px clear width")
	check_eq(sweep_fails, 0, "Continuous 18.0 px rigid-disk sweeps pass with zero stalls on all 3 branches")

	# Verify specific doorways & relocated bench/prop front approaches stay clear of obstacles
	var check_pts := {
		"BenchB0_front": Vector2(-934.0, -2304.0),
		"BenchB1_front": Vector2(-860.0, -2316.0),
		"BenchNhaAn0_front": Vector2(-1096.0, -2231.0),
		"BenchNhaAn1_front": Vector2(-1067.0, -2233.0),
		"DolphinBinNhaAn_plaza_lane": Vector2(-1154.0, -2166.0),
		"CheekSw_curb_lane": Vector2(-1138.0, -2158.0),
		"StreetLamp2_curb_lane": Vector2(-1051.0, -2167.0),
		"StreetLamp2_walkway_landing": Vector2(-1032.0, -2148.0),
		"NhaAnDoor_landing": Vector2(-1125.0, -2186.0),
		"ToaBBackDoor_lane": Vector2(-1178.0, -1824.0),
		"ToaBFrontDoor_apron": Vector2(-849.0, -1425.0),
	}
	for label in check_pts:
		dq.transform = Transform2D(0.0, check_pts[label])
		dq.motion = Vector2.ZERO
		check(space.intersect_shape(dq, 1).is_empty(), "18.0 px circle stands clear at %s (%s)" % [label, check_pts[label]])
