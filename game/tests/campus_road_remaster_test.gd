extends SceneTreeTest
## Full-campus Phase 2B.3B Revision road, 3/4 kerb, plaza & clearance regression suite.
## Covers:
## - CampusRoadRemasterGround across all 4 spatial sectors & z-index layering (Plazas/CourtyardLawns z=-1).
## - P0 regressions: San Co asphalt continuity (0 plaza-over-asphalt), East 1436 clean lawn & zero sliver,
##   zero static props on asphalt (Lamp_street_lamp_11 off asphalt), SW Parking Hall tree landmark intact.
## - Rigorous 18.0 px swept-disk clearance audit (<= 3.0 px station spacing, both paving borders checked,
##   never skipping failed stations, DP reachability across consecutive stations, exact coordinate-bounded
##   architectural/boundary exceptions only — zero blanket whitelists).

const MAIN_SCENE := "res://scenes/main/main.tscn"
const WORLD_LAYER := 2
const MIN_CLEAR_PX := 18.0
const MAX_STEP_PX := 3.0
const GRID_CELL := 64.0

const SECTORS := [
	"SectorNorthToaCD",
	"SectorEastToaEAxis",
	"SectorSouthGateA",
	"SectorWestParkingSports",
]


func suite_name() -> String:
	return "CAMPUS_ROAD_REMASTER_TEST"


func _extract_node_polys(node: Polygon2D) -> Array[PackedVector2Array]:
	var res: Array[PackedVector2Array] = []
	if node == null or not node.is_visible_in_tree():
		return res
	var verts := node.polygon
	if verts.is_empty():
		return res
	if node.polygons.is_empty():
		res.append(verts)
	else:
		for p in node.polygons:
			var arr := PackedVector2Array()
			for idx in p:
				arr.append(verts[idx])
			res.append(arr)
	return res


func _point_in_any(pt: Vector2, polys: Array[PackedVector2Array]) -> bool:
	for poly in polys:
		if Geometry2D.is_point_in_polygon(pt, poly):
			return true
	return false


func _bisect_edge(space: PhysicsDirectSpaceState2D, pq: PhysicsPointQueryParameters2D, kp: Vector2, dir: Vector2, d_clear: float, d_hit: float) -> float:
	var lo := d_clear
	var hi := d_hit
	for _i in range(8):
		var mid := 0.5 * (lo + hi)
		pq.position = kp + dir * mid
		if space.intersect_point(pq, 2).is_empty():
			lo = mid
		else:
			hi = mid
	return lo


func _build_edge_grid(edges: PackedVector2Array) -> Dictionary:
	var grid: Dictionary = {}
	for i in range(0, edges.size(), 2):
		var a := edges[i]
		var b := edges[i + 1]
		var x0 := int(floor(minf(a.x, b.x) / GRID_CELL))
		var x1 := int(floor(maxf(a.x, b.x) / GRID_CELL))
		var y0 := int(floor(minf(a.y, b.y) / GRID_CELL))
		var y1 := int(floor(maxf(a.y, b.y) / GRID_CELL))
		for gx in range(x0, x1 + 1):
			for gy in range(y0, y1 + 1):
				var key := Vector2i(gx, gy)
				if not grid.has(key):
					grid[key] = PackedInt32Array()
				(grid[key] as PackedInt32Array).append(i)
	return grid


func _on_paving(start: Vector2, end: Vector2, edges: PackedVector2Array, edge_grid: Dictionary) -> bool:
	var radius := MIN_CLEAR_PX * 0.5 - 0.001
	var gx0 := int(floor((minf(start.x, end.x) - radius - 0.5) / GRID_CELL))
	var gx1 := int(floor((maxf(start.x, end.x) + radius + 0.5) / GRID_CELL))
	var gy0 := int(floor((minf(start.y, end.y) - radius - 0.5) / GRID_CELL))
	var gy1 := int(floor((maxf(start.y, end.y) + radius + 0.5) / GRID_CELL))
	for gx in range(gx0, gx1 + 1):
		for gy in range(gy0, gy1 + 1):
			var key := Vector2i(gx, gy)
			if not edge_grid.has(key):
				continue
			var idxs: PackedInt32Array = edge_grid[key]
			for i in idxs:
				var pair := Geometry2D.get_closest_points_between_segments(start, end, edges[i], edges[i + 1])
				if pair[0].distance_to(pair[1]) < radius:
					return false
	return true


## Exact coordinate-bounded documented exception regions (Categories B & C only).
## Every exception is verified against live collision geometry in Phase 2B.3B Revision.
## No blanket prop whitelists are allowed.
func _is_documented_exception(sec_name: String, kp: Vector2) -> bool:
	if sec_name == "SectorSouthGateA":
		# CL-01..CL-03: Gate A pillars, barrier, fence, and GateGuard NPC checkpoint
		if kp.x >= -85.0 and kp.x <= 72.0 and kp.y >= -36.0 and kp.y <= 8.0:
			return true
		# CL-04: Parking Hall SE corner post
		if kp.x >= -1946.0 and kp.x <= -1934.0 and kp.y >= 90.0 and kp.y <= 100.0:
			return true
		# CL-05: Parking Hall NE corner & HallEast0 bike-rack end-cap
		if kp.x >= -1956.0 and kp.x <= -1946.0 and kp.y >= -85.0 and kp.y <= -74.0:
			return true
		return false
	if sec_name == "SectorWestParkingSports":
		# CL-06: Parking Hall north bike block & scanner Kiosk1
		if kp.x >= -2076.0 and kp.x <= -1978.0 and kp.y >= -86.0 and kp.y <= -75.0:
			return true
		# CL-07..CL-08: Far SW corner fence pinch against GateFrontage/FenceRunLeft
		if kp.x >= -2114.0 and kp.x <= -2075.0 and kp.y >= 270.0 and kp.y <= 304.0:
			return true
		# CL-09: Inaccessible west perimeter technical strip behind Boundary/Blocker (1999 px)
		if kp.x <= -2130.0 and kp.y >= -1705.0 and kp.y <= 305.0:
			return true
		# CL-10..CL-11: Parking Gate 1 booth, shed, cabinet & scanner
		if kp.x >= -1560.0 and kp.x <= -1465.0 and kp.y >= -1828.0 and kp.y <= -1752.0:
			return true
		# CL-12..CL-14: Parking Lane L1 covered motorbike bays & roof posts
		if kp.x >= -2128.0 and kp.x <= -2032.0 and kp.y >= -1550.0 and kp.y <= -1108.0:
			return true
		# CL-15: Parking Lane L4 guard checkpoint desk/chair/extinguisher
		if kp.x >= -2098.0 and kp.x <= -2088.0 and kp.y >= -276.0 and kp.y <= -234.0:
			return true
		return false
	return false


func _audit_sector(sec: Node2D, space: PhysicsDirectSpaceState2D) -> Dictionary:
	var sec_name := sec.name
	var sw_node := sec.get_node_or_null("Sidewalks") as Polygon2D
	var asphalt_node := sec.get_node_or_null("Asphalt") as Polygon2D
	var verts := sw_node.polygon
	var asphalt_polys := _extract_node_polys(asphalt_node)
	var kerb_polys: Array[PackedVector2Array] = []
	for knm in ["KerbShadow", "KerbRiserMid", "KerbRiserDark", "KerbCopingSun", "KerbCopingShade", "KerbJoints"]:
		kerb_polys.append_array(_extract_node_polys(sec.get_node_or_null(knm) as Polygon2D))

	var slice_list: Array[PackedInt32Array] = []
	if sw_node.polygons.is_empty():
		var all_idx := PackedInt32Array()
		for k in verts.size():
			all_idx.append(k)
		slice_list.append(all_idx)
	else:
		for p in sw_node.polygons:
			slice_list.append(p)

	var pq := PhysicsPointQueryParameters2D.new()
	pq.collision_mask = WORLD_LAYER
	var disk := CircleShape2D.new()
	disk.radius = MIN_CLEAR_PX * 0.5
	var dq := PhysicsShapeQueryParameters2D.new()
	dq.shape = disk
	dq.collision_mask = WORLD_LAYER

	var min_clear_valid := 999.0
	var overhang_violations := 0
	var below_18_valid := 0
	var below_18_documented := 0
	var sweep_fails := 0
	var unexplained_pts := PackedStringArray()

	for b_idx in slice_list.size():
		var idxs: PackedInt32Array = slice_list[b_idx]
		var half := idxs.size() / 2
		if half < 2:
			continue
		var mid_i := half / 2
		var p_mid := verts[idxs[mid_i]]
		var q_mid := verts[idxs[idxs.size() - 1 - mid_i]]
		var edge_is_first := _point_in_any(p_mid, asphalt_polys) or not _point_in_any(q_mid, asphalt_polys)

		# Build BOTH paving borders (kerb edge + outer grass/verge edge)
		var border_edges := PackedVector2Array()
		for k in range(half - 1):
			border_edges.append(verts[idxs[k]])
			border_edges.append(verts[idxs[k + 1]])
			border_edges.append(verts[idxs[-1 - k]])
			border_edges.append(verts[idxs[-2 - k]])
		var border_grid := _build_edge_grid(border_edges)

		# Resolve the tight clearances at the parking hall and fence without rounding the kerb down by half a pixel.
		var parking := sec_name == "SectorWestParkingSports"
		var kerb_step := 0.125 if parking else 0.5
		var disk_step := 0.5 if parking else 1.0
		var stations: Array[Dictionary] = []
		for i in range(half - 1):
			var i0 := i if edge_is_first else (idxs.size() - 1 - i)
			var i1 := (i + 1) if edge_is_first else (idxs.size() - 2 - i)
			var j0 := (idxs.size() - 1 - i) if edge_is_first else i
			var j1 := (idxs.size() - 2 - i) if edge_is_first else (i + 1)
			var p0 := verts[idxs[i0]]
			var p1 := verts[idxs[i1]]
			var q0 := verts[idxs[j0]]
			var q1 := verts[idxs[j1]]
			var seg_len := maxf(p0.distance_to(p1), q0.distance_to(q1))
			var sub_n := maxi(1, int(ceil(seg_len / MAX_STEP_PX)))
			for s in range(sub_n + 1 if i == half - 2 else sub_n):
				var t := float(s) / float(sub_n)
				var kp := p0.lerp(p1, t)
				var vp := q0.lerp(q1, t)
				var dir_out := (vp - kp).normalized()
				var span := kp.distance_to(vp)
				var d_start := 0.0
				var dk := kerb_step
				while dk <= minf(span, 6.5):
					var ptk := kp + dir_out * dk
					if _point_in_any(ptk, asphalt_polys) or _point_in_any(ptk, kerb_polys):
						d_start = dk
					dk += kerb_step
				var paver_span := maxf(0.0, span - d_start)

				var max_clear := 0.0
				var run_start := -1.0
				var prev_d := d_start
				var was_open := false
				var d := d_start
				while true:
					var di := minf(d, span)
					pq.position = kp + dir_out * di
					if space.intersect_point(pq, 2).is_empty():
						if not was_open:
							run_start = _bisect_edge(space, pq, kp, dir_out, di, prev_d) if di > d_start + 0.0001 else d_start
							was_open = true
						max_clear = maxf(max_clear, di - run_start)
					else:
						if was_open:
							var exact_end := _bisect_edge(space, pq, kp, dir_out, prev_d, di)
							max_clear = maxf(max_clear, exact_end - run_start)
							was_open = false
					prev_d = di
					if di >= span - 0.0001:
						break
					d += 0.5

				if max_clear > paver_span + 0.001:
					overhang_violations += 1

				var disk_ds: Array[float] = []
				var disk_pts: Array[Vector2] = []
				var dd := d_start + disk.radius
				while dd <= span - disk.radius + 0.01:
					var cand_d := clampf(dd, d_start + disk.radius, span - disk.radius)
					var cpos := kp + dir_out * cand_d
					dq.transform = Transform2D(0.0, cpos)
					dq.motion = Vector2.ZERO
					if space.intersect_shape(dq, 1).is_empty() and _on_paving(cpos, cpos, border_edges, border_grid):
						disk_ds.append(cand_d)
						disk_pts.append(cpos)
					dd += disk_step

				var ok := (max_clear >= MIN_CLEAR_PX - 0.01) and (not disk_ds.is_empty())
				if not ok:
					if _is_documented_exception(sec_name, kp):
						below_18_documented += 1
					else:
						below_18_valid += 1
						if unexplained_pts.size() < 12:
							unexplained_pts.append("(%.1f,%.1f clr=%.1f)" % [kp.x, kp.y, max_clear])
				else:
					min_clear_valid = minf(min_clear_valid, max_clear)
				stations.append({"ok": ok, "ds": disk_ds, "pts": disk_pts})

		# DP reachability across consecutive stations — NEVER skip failed stations!
		var reach: Array[int] = []
		for si in range(stations.size()):
			var st: Dictionary = stations[si]
			if not bool(st["ok"]):
				reach.clear()
				continue
			var ds: Array = st["ds"]
			var pts: Array = st["pts"]
			if si == 0 or not bool(stations[si - 1]["ok"]):
				reach.clear()
				for k in range(ds.size()):
					reach.append(k)
				continue
			var prev_st: Dictionary = stations[si - 1]
			var prev_ds: Array = prev_st["ds"]
			var prev_pts: Array = prev_st["pts"]
			var next_reach: Array[int] = []
			for c_idx in range(ds.size()):
				var c_d := float(ds[c_idx])
				var c_pos: Vector2 = pts[c_idx]
				# Fast-path: test closest reachable p_idx first (avoids O(|reach|) cast_motion calls)
				var best_r := 0
				var best_diff := absf(float(prev_ds[reach[0]]) - c_d)
				for r_i in range(1, reach.size()):
					var diff := absf(float(prev_ds[reach[r_i]]) - c_d)
					if diff < best_diff:
						best_diff = diff
						best_r = r_i
				var found := false
				# Test best_r first, then remaining reachable indices if needed
				var p0: Vector2 = prev_pts[reach[best_r]]
				dq.transform = Transform2D(0.0, p0)
				dq.motion = c_pos - p0
				if space.cast_motion(dq)[0] == 1.0 and _on_paving(p0, c_pos, border_edges, border_grid):
					found = true
				else:
					for r_i in range(reach.size()):
						if r_i == best_r:
							continue
						var p_pos: Vector2 = prev_pts[reach[r_i]]
						dq.transform = Transform2D(0.0, p_pos)
						dq.motion = c_pos - p_pos
						if space.cast_motion(dq)[0] == 1.0 and _on_paving(p_pos, c_pos, border_edges, border_grid):
							found = true
							break
				if found:
					next_reach.append(c_idx)
			if next_reach.is_empty():
				sweep_fails += 1
				reach.clear()
				for k in range(ds.size()):
					reach.append(k)
			else:
				reach = next_reach

	return {
		"min_clear_valid": min_clear_valid,
		"overhang": overhang_violations,
		"below_18_valid": below_18_valid,
		"below_18_documented": below_18_documented,
		"sweep_fails": sweep_fails,
		"unexplained_pts": unexplained_pts,
	}


func run_tests() -> void:
	var packed := load(MAIN_SCENE) as PackedScene
	var main := packed.instantiate() as Node2D
	root.add_child(main)
	await ticks(2)

	var campus := main.get_node_or_null("CampusRoadRemasterGround") as Node2D
	check(campus != null, "Main scene instantiates CampusRoadRemasterGround (Phase 2B.3B Revision)")
	if campus == null:
		main.queue_free()
		return

	check(campus.visible, "CampusRoadRemasterGround is visible")
	check_eq(campus.z_index, -48, "CampusRoadRemasterGround draws at ground overlay layer (z_index = -48)")
	check_eq(campus.global_position, Vector2.ZERO, "CampusRoadRemasterGround sits at world origin")
	check_eq(campus.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "CampusRoadRemasterGround uses Nearest filtering")
	check(campus.find_children("*", "CollisionObject2D", true, false).is_empty(), "CampusRoadRemasterGround has zero collision bodies")

	# Legacy road/verge/kerb layers hidden cleanly without breaking Lawn or props
	var cg := main.get_node_or_null("CampusGroundV02") as Node2D
	check(cg != null, "CampusGroundV02 exists for Lawn + metadata preservation")
	if cg != null:
		for hidden_layer in ["Pavement", "Verges", "Kerbs", "Roads"]:
			var ln := cg.get_node_or_null(hidden_layer) as CanvasItem
			check(ln != null and not ln.visible, "Legacy CampusGroundV02/%s is hidden" % hidden_layer)
		# Without this line an exported build drops the overrides and draws the old layers again.
		check(FileAccess.get_file_as_string("res://scenes/main/main.tscn").contains("[editable path=\"CampusGroundV02\"]"),
			"main.tscn keeps CampusGroundV02 editable, so exports hide its legacy layers")
		var lawn := cg.get_node_or_null("Lawn") as CanvasItem
		check(lawn != null and lawn.visible, "CampusGroundV02/Lawn stays visible underneath CampusRoadRemasterGround")

	var kerb_old := main.get_node_or_null("ToaCJunctionKerb") as CanvasItem
	check(kerb_old != null and not kerb_old.visible, "Legacy ToaCJunctionKerb is hidden")

	# All 4 spatial sectors & layers present with v03 textures locked to world coords + z_index layering
	var all_asphalts: Array[PackedVector2Array] = []
	for sec_name in SECTORS:
		var sec := campus.get_node_or_null(sec_name) as Node2D
		check(sec != null and sec.visible, "Sector %s exists and is visible" % sec_name)
		if sec == null:
			continue
		for lnm in ["Plazas", "Sidewalks", "Asphalt", "GrassBorders", "KerbShadow", "KerbRiserMid", "KerbRiserDark", "KerbCopingSun", "KerbCopingShade", "KerbJoints"]:
			var poly := sec.get_node_or_null(lnm) as Polygon2D
			check(poly != null and poly.polygon.size() >= 3, "%s/%s populated (%d verts)" % [sec_name, lnm, poly.polygon.size() if poly != null else 0])
			if poly != null:
				check(poly.global_transform.is_equal_approx(Transform2D.IDENTITY), "%s/%s transform locked to world origin" % [sec_name, lnm])
		var pl := sec.get_node("Plazas") as Polygon2D
		check_eq(pl.z_index, -1, "%s/Plazas renders at z_index=-1 (strictly below all sectors' Asphalt/Sidewalks/Kerbs)" % sec_name)
		var cl := sec.get_node_or_null("CourtyardLawns") as Polygon2D
		if cl != null:
			check_eq(cl.z_index, -1, "%s/CourtyardLawns renders at z_index=-1" % sec_name)
		var asph := sec.get_node("Asphalt") as Polygon2D
		check(asph.texture != null and asph.texture.resource_path == "res://assets/tiles/uit_asphalt_v03.png"
			and asph.texture_repeat == CanvasItem.TEXTURE_REPEAT_ENABLED, "%s/Asphalt tiles uit_asphalt_v03" % sec_name)
		all_asphalts.append_array(_extract_node_polys(asph))
		for pnm in ["Sidewalks", "Plazas"]:
			var pn := sec.get_node(pnm) as Polygon2D
			check(pn.texture != null and pn.texture.resource_path == "res://assets/tiles/uit_paver_v03.png"
				and pn.texture_repeat == CanvasItem.TEXTURE_REPEAT_ENABLED, "%s/%s tiles uit_paver_v03" % [sec_name, pnm])

	# P0 Regression: San Co Plaza NEVER overlaps Axis A-E Asphalt (3_6.png)
	var sanco_plazas := _extract_node_polys(campus.get_node("SectorSouthGateA/Plazas") as Polygon2D)
	var east_asphalt := _extract_node_polys(campus.get_node("SectorEastToaEAxis/Asphalt") as Polygon2D)
	for road_pt in [Vector2(-40.0, -750.0), Vector2(0.0, -750.0), Vector2(20.0, -775.0), Vector2(-60.0, -720.0)]:
		check(_point_in_any(road_pt, east_asphalt), "San Co road continuity: %s lies on Asphalt" % road_pt)
		check(not _point_in_any(road_pt, sanco_plazas), "San Co P0 fix: %s NOT covered by SectorSouthGateA/Plazas" % road_pt)

	# P0 Regression: East 1436 clean lawn & zero diagonal paver sliver
	var east_plazas := _extract_node_polys(campus.get_node("SectorEastToaEAxis/Plazas") as Polygon2D)
	var north_plazas := _extract_node_polys(campus.get_node("SectorNorthToaCD/Plazas") as Polygon2D)
	check(not _point_in_any(Vector2(555.0, -1436.0), east_plazas), "East 1436 P0 fix: lawn interior (555,-1436) NOT covered by sliver")
	check(not _point_in_any(Vector2(530.0, -1480.0), east_plazas), "East 1436 P0 fix: lawn (530,-1480) stays clean green grass")
	check(_point_in_any(Vector2(525.0, -1525.0), north_plazas), "East 1436 P0 fix: Toa C east apron (525,-1525) paved cleanly to wall")

	var west_plazas := _extract_node_polys(campus.get_node("SectorWestParkingSports/Plazas") as Polygon2D)
	var north_walks := _extract_node_polys(campus.get_node("SectorNorthToaCD/Sidewalks") as Polygon2D)
	for pt in [Vector2(-1989, -1803), Vector2(-1901, -2035)]:
		check(_point_in_any(pt, west_plazas), "West sports apron reaches %s" % pt)
	check(not _point_in_any(Vector2(-1664, -2120), west_plazas), "No lattice across the canteen lawn")
	for pt in [Vector2(-844, -1196), Vector2(-1137, -866)]:
		check(_point_in_any(pt, east_plazas), "Toa A approach reaches %s" % pt)
	check(not _point_in_any(Vector2(-1230, -773), sanco_plazas),
		"Grass separates the west perimeter paving from the diagonal road")
	check(_point_in_any(Vector2(-1145, -843), sanco_plazas) and _point_in_any(Vector2(-1145, -843), east_plazas),
		"West perimeter paving joins the Toa A entrance branch")
	var west_paving := main.get_node("World/ToaB/WestPaving") as Polygon2D
	check(Geometry2D.is_point_in_polygon(Vector2(-1184, -1902), west_paving.polygon),
		"West sidewalk meets the Toa B apron without a grass seam")
	check(_point_in_any(Vector2(102, -1038), sanco_plazas), "San Co paving extends beyond the east bin")
	check(not _point_in_any(Vector2(230, -1120), north_plazas), "No paver spur through the Toa E lawn")
	check(not _point_in_any(Vector2(358, -2185), north_walks), "No sidewalk loop between the two sports grounds")
	for pt in [Vector2(-138, -2577), Vector2(-86, -2621), Vector2(-32, -2700), Vector2(-32, -2760)]:
		check(_point_in_any(pt, all_asphalts), "Gate B asphalt reaches %s" % pt)
	var parking_link := main.get_node("ParkingGround/NorthLotPath") as Polygon2D
	check(Geometry2D.is_point_in_polygon(Vector2(-1457, -1743), parking_link.polygon),
		"Parking footpath joins the scanner sidewalk")

	# P1 Regression: Lamp_street_lamp_11 off asphalt + SW Parking Hall intentional tree preserved
	var lamp11 := main.get_node_or_null("World/DataProps/Lamp_street_lamp_11") as Node2D
	check(lamp11 != null and not _point_in_any(lamp11.global_position, all_asphalts),
		"P1 fix: Lamp_street_lamp_11 %s sits cleanly off Asphalt" % [lamp11.global_position if lamp11 != null else Vector2.ZERO])
	var hall_tree := main.get_node_or_null("World/Landscape/Parking/Hall/TreeTrunk") as Node2D
	var hall_crown := main.get_node_or_null("World/Landscape/Parking/Hall/CanopyFade/Roof/Crown") as Node2D
	check(hall_tree != null and hall_crown != null, "P1 landmark preserved: SW Parking Hall intentional roof-cutout tree intact")

	# Upgraded hand-owned ground overlays use v03 tiles seamlessly
	for node_path in [
		"FootballPitchGround/Apron",
		"SanCoGround/PlanterPaverPatch",
		"GateBApron/Apron",
		"GateBApron/Verge",
		"World/ToaB/StageCourt/Ground/ForecourtPaving",
		"World/NhaAn/Apron/CourtPath",
		"World/NhaAn/Apron/NorthPaving",
		"World/ToaB/WestPaving",
		"ToaAForecourtGround/Plaza",
	]:
		var np := main.get_node_or_null(node_path) as Polygon2D
		check(np != null and np.texture != null and np.texture.resource_path.ends_with("uit_paver_v03.png"),
			"%s uses uit_paver_v03.png" % node_path)

	# Mild prop nudges (<= 16 px) + zero ghost collisions left at old positions
	var prop_moves := [
		["World/Landscape/Parking/Gate1/Sign", Vector2(-1458, -1827), Vector2(-1458, -1830), true],
		["World/Landscape/GateA/SignJunction", Vector2(-120, -202), Vector2(-118, -196), false],
		["World/DataProps/Lamp_street_lamp_01", Vector2(-588, -2179), Vector2(-573, -2178), true],
		["World/DataProps/Lamp_street_lamp_07", Vector2(212, -1011), Vector2(223, -1001), true],
		["World/BadmintonCourts/Sign2", Vector2(-1919, -1873), Vector2(-1908, -1884), true],
	]
	var space := main.get_world_2d().direct_space_state
	var gp_pq := PhysicsPointQueryParameters2D.new()
	gp_pq.collision_mask = WORLD_LAYER
	for item in prop_moves:
		var node := main.get_node_or_null(item[0]) as Node2D
		var expected_pos: Vector2 = item[1]
		var old_pos: Vector2 = item[2]
		var check_ghost_clear: bool = item[3]
		check(node != null and node.global_position.distance_to(expected_pos) < 0.5,
			"%s moved cleanly to %s" % [item[0], expected_pos])
		check(expected_pos.distance_to(old_pos) <= 16.01,
			"%s nudge within 16 px budget (%.2f px)" % [item[0], expected_pos.distance_to(old_pos)])
		if check_ghost_clear:
			gp_pq.position = old_pos
			check(space.intersect_point(gp_pq, 2).is_empty(),
				"Zero ghost collision left at old position %s of %s" % [old_pos, item[0]])

	# Rigorous live 18.0 px DP swept-disk clearance audit across ALL 4 sectors
	for sec_name in SECTORS:
		var res := _audit_sector(campus.get_node(sec_name) as Node2D, space)
		check(res["overhang"] == 0, "%s zero overhang violations (%d)" % [sec_name, res["overhang"]])
		check(res["min_clear_valid"] >= MIN_CLEAR_PX - 0.01,
			"%s valid pedestrian corridors min clear >= 18.0 px (%.2f)" % [sec_name, res["min_clear_valid"]])
		check(res["below_18_valid"] == 0,
			"%s zero unexplained narrow stations (valid_below18=%d, documented_exc=%d, pts=%s)" % [
				sec_name, res["below_18_valid"], res["below_18_documented"], res["unexplained_pts"]])
		check(res["sweep_fails"] == 0,
			"%s zero DP swept-disk transition failures (%d)" % [sec_name, res["sweep_fails"]])

	main.queue_free()
	await ticks(1)
