extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/c_e_link_test.gd
## The C-E link on the real main scene (PD-027): the scene loads with World/LinkCE; the terrace is a flat decal under
## the C and E aprons and blocks nothing (both 5-step flights can be walked); posts and umbrella poles have small
## footprints; beds and the wall edge block; the roof is drawn above the player and fades while the player stands
## under it, then comes back; the roof meets Tòa C's north face and runs along Tòa E's east face.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const ROOF_TEX := "res://assets/campus/c_e_link/c_e_link_roof_v01.png"
const PROPS_TEX := "res://assets/campus/c_e_link/c_e_link_props_v01.png"
const TERRACE_TEX := "res://assets/campus/c_e_link/c_e_link_terrace_v01.png"
const WORLD_LAYER := 2
## Tòa C's facade axes (building_c_geometry_v01.json): game point = u * LONG_AXIS + v * FRONT_NORMAL.
const LONG_AXIS := Vector2(-0.72345, -0.69038)
const FRONT_NORMAL := Vector2(-0.69038, 0.72345)
const C_FACE_V := -1224.0
const E_EAST_FACE_U := 1041.1
const FADE_TICKS := 30

var main: Node2D


func run_tests() -> void:
	var scene := (load(MAIN_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await ticks(3)
	main = scene as Node2D
	_test_nodes()
	_test_props()
	_test_plaza_depth()
	_test_retaining_wall()
	_test_diagonal_bed()
	_test_roof_edges()
	_test_walkable()
	await _test_fade()
	check(true, "Ran to the end")
	current_scene.queue_free()
	await ticks(1)


func _uv(u: float, v: float) -> Vector2:
	return LONG_AXIS * u + FRONT_NORMAL * v


func _link() -> Node2D:
	return main.get_node("World/LinkCE") as Node2D


func _test_nodes() -> void:
	var link := _link()
	check(link != null and link.y_sort_enabled, "World/LinkCE exists and sorts with the player")
	var terrace := link.get_node("Terrace") as Sprite2D
	check_eq(terrace.texture.resource_path, TERRACE_TEX, "The terrace uses its decal")
	var apron_c := main.get_node("World/ToaC/Apron") as Polygon2D
	var apron_e := main.get_node("World/ToaE/Apron") as Sprite2D
	check(terrace.z_index < apron_c.z_index and terrace.z_index < apron_e.z_index,
			"The terrace decal draws under the C and E aprons")
	check(terrace.find_children("*", "CollisionObject2D").is_empty(), "The terrace itself has no collision")
	var terrace_ext := link.get_node_or_null("TerraceNorthwestExt") as Polygon2D
	check(terrace_ext != null and terrace_ext.z_index == terrace.z_index,
			"TerraceNorthwestExt matches Terrace layer order")
	if terrace_ext != null:
		check_eq(terrace_ext.texture.resource_path, TERRACE_TEX, "TerraceNorthwestExt uses Terrace texture")
		check(terrace_ext.find_children("*", "CollisionObject2D").is_empty(),
				"TerraceNorthwestExt is display only")
	var terrace_trim := link.get_node_or_null("TerraceNorthwestTrimPaving") as Polygon2D
	check(terrace_trim != null and terrace_trim.z_index == terrace.z_index,
			"TerraceNorthwestTrimPaving matches Terrace layer order")
	var terrace_border := link.get_node_or_null("TerraceNorthwestBorder") as Line2D
	check(terrace_border != null and terrace_border.z_index == terrace.z_index,
			"TerraceNorthwestBorder matches Terrace layer order")
	var fade := link.get_node("CanopyFade") as CanopyFade
	var roof := fade.get_node("Roof") as Sprite2D
	check_eq(fade.roof, roof, "CanopyFade fades the roof sprite")
	check_eq(roof.texture.resource_path, ROOF_TEX, "The roof uses its layer")
	check(roof.z_index > 0, "The roof is drawn above the player")
	check_eq(fade.collision_mask, 1, "The fade area watches the player layer")


func _test_props() -> void:
	var posts := 0
	var hidden := 0
	for child in _link().get_children():
		if not child is StaticBody2D:
			continue
		var body := child as StaticBody2D
		check_eq(body.collision_layer, WORLD_LAYER, "%s blocks on the world layer" % body.name)
		var poly := body.get_node("Footprint") as CollisionPolygon2D
		var box := Rect2(poly.polygon[0], Vector2.ZERO)
		for p in poly.polygon:
			box = box.expand(p)
		var name := String(body.name)
		if name.begins_with("Post") or name.begins_with("Umbrella"):
			check(box.size.x <= 4.0 and box.size.y <= 4.0, "%s has a small footprint at its foot (%s)" % [name, box.size])
		if name.begins_with("Post"):
			posts += 1
		var sprites := body.find_children("*", "Sprite2D", false, false)
		if sprites.is_empty():
			hidden += 1
		for sprite: Sprite2D in sprites:
			check_eq(sprite.texture.resource_path, PROPS_TEX, "%s uses the props atlas" % name)
	check_eq(posts, 20, "20 canopy posts (2 rows x 10)")
	check(hidden > 0, "Parts hidden behind Tòa E keep their collision without a sprite")


## The plaza's overhead parts cover the player. Pots, trunks and poles sort at ground level.
func _test_plaza_depth() -> void:
	var player := main.get_node("World/Player") as Node2D
	for id: String in ["Bed0", "Planter2", "Planter3"]:
		var bed := _link().get_node(id) as StaticBody2D
		var sprite := bed.get_node("Sprite2D") as Sprite2D
		check(bed.z_index + sprite.z_index < player.z_index, "%s leaves the player visible on the plaza" % id)
	check(main.get_node("World").y_sort_enabled and main.get_node("World/Trees").y_sort_enabled,
			"The plaza trees sort with actors")
	for i in 6:
		_check_overhead(_link().get_node("Umbrella%d" % i), player, "Pole")
	var low := _link().get_node("Bed6") as StaticBody2D
	check(low.z_index + low.get_node("Sprite2D").z_index == player.z_index,
			"The planter beside the west umbrella covers feet behind its rim")
	var beds := {
		"Bed2": "9256628f", "Bed3": "732e0da8", "Bed4": "df3fc7d1",
		"Bed5": "5b086c25", "Planter3": "78f3515c",
	}
	var border := _link().get_node("Bed0/Sprite2D") as Sprite2D
	for id: String in beds:
		var tree := main.get_node("World/Trees/Tree_tree_" + beds[id]) as Node2D
		_check_overhead(tree, player, "Trunk")
		var bed := _link().get_node(id + "/Sprite2D") as Sprite2D
		check(tree.z_index > border.z_index and (bed.z_index < tree.z_index or bed.global_position.y < tree.global_position.y),
				"%s keeps the trunk above the planter and the diagonal border" % tree.name)
		if id != "Planter3":
			var pot := bed.get_parent() as StaticBody2D
			var footprint := pot.get_node("Footprint") as CollisionPolygon2D
			check(pot.y_sort_enabled and pot.z_index + bed.z_index == player.z_index
					and Geometry2D.is_point_in_polygon(footprint.to_local(bed.global_position), footprint.polygon),
					"%s changes depth inside its footprint, away from the path" % id)
			check(Geometry2D.is_point_in_polygon(footprint.to_local(tree.global_position), footprint.polygon)
					and not AreaChecks.is_free(main.get_world_2d().direct_space_state, tree.global_position),
					"%s blocks the ground at the foot of the tree" % id)


func _check_overhead(body: Node2D, player: Node2D, support: String) -> void:
	var top := body.get_node("Sprite2D") as Sprite2D
	var base := body.get_node_or_null(support) as Sprite2D
	check(body.z_index + top.z_index > player.z_index, "%s covers the player from above" % body.name)
	check(base != null and body.z_index + base.z_index == player.z_index, "%s sorts its support with actors" % body.name)
	if base != null:
		check(top.texture == base.texture and top.region_enabled and base.region_enabled
				and base.region_rect.position == top.region_rect.position + Vector2(0, top.region_rect.size.y)
				and base.region_rect.size.x == top.region_rect.size.x and base.offset.y + base.region_rect.size.y == 0
				and base.offset == top.offset + Vector2(0, top.region_rect.size.y),
				"%s has no gap between its top and support" % body.name)


## The grass side by the lamp and the terrace side must see opposite faces of the same diagonal.
func _test_retaining_wall() -> void:
	var bed := _link().get_node("Bed0") as StaticBody2D
	check(bed.y_sort_enabled and bed.z_index == 0, "The retaining wall sorts locally against actors")
	var pieces := bed.find_children("*", "Sprite2D", false, false)
	var atlas := (load(PROPS_TEX) as Texture2D).get_image()
	var uncovered := atlas.get_region(Rect2i(0, 0, 245, 396))
	for piece: Sprite2D in pieces:
		var region := Rect2i(piece.region_rect)
		var at := Vector2i(piece.position + piece.offset) - Vector2i(-5, -395)
		check(piece.region_enabled and not piece.centered and at == region.position, "Atlas alignment of " + piece.name)
		uncovered.fill_rect(region, Color.TRANSPARENT)
	# The importer extends RGB into transparent borders. Only uncovered visible pixels would leave a gap.
	check(not uncovered.get_used_rect().has_area(), "Every visible bed_0 pixel belongs to a piece")
	_check_depth(pieces, [Vector2(-378, -1415), Vector2(-365, -1429), Vector2(-258, -1515), Vector2(-208, -1568)],
			Vector2(-321, -1504))


## The diagonal bed beside the two umbrellas must sort locally on both sides of the wall.
func _test_diagonal_bed() -> void:
	var bed := _link().get_node("Bed1") as StaticBody2D
	check(bed.y_sort_enabled and bed.z_index == 0, "The planter sorts with the player along its length")
	var strips := bed.find_children("*", "Sprite2D", false, false)
	for strip: Sprite2D in strips:
		check_eq(strip.position + strip.offset - strip.region_rect.position, Vector2(-374, -141), "The planter keeps its original atlas alignment")
	_check_depth(strips, [Vector2(-546, -1540), Vector2(-533, -1522), Vector2(-483, -1474), Vector2(-438, -1431)],
			Vector2(-487, -1504))


func _check_depth(strips: Array[Node], front: Array[Vector2], behind: Vector2) -> void:
	for point: Vector2 in front + [behind]:
		var actor := Rect2(point + Vector2(-8, -24), Vector2(16, 32))
		var overlaps := false
		for strip: Sprite2D in strips:
			if not actor.intersects(strip.global_transform * strip.get_rect()):
				continue
			overlaps = true
			var in_front := strip.global_position.y < point.y
			check(strip.z_index == 0 and in_front == (point != behind), "Correct planter depth for a player at %s beside %s" % [point, strip.name])
		check(overlaps, "The player overlaps the planter at %s" % point)


func _test_roof_edges() -> void:
	var shape := _link().get_node("CanopyFade/Shape") as CollisionPolygon2D
	var u_min := INF
	var v_min := INF
	for p in shape.polygon:
		u_min = minf(u_min, p.dot(LONG_AXIS))
		v_min = minf(v_min, p.dot(FRONT_NORMAL))
	check(absf(v_min - C_FACE_V) <= 1.0, "The roof meets Tòa C's north face (v %.1f)" % v_min)
	check(absf(u_min - E_EAST_FACE_U) <= 1.0, "The roof runs along Tòa E's east face (u %.1f)" % u_min)


func _test_walkable() -> void:
	# up both 5-step flights (they rise north, +v) and along the path under the canopy, between the post rows
	_walk([_uv(1500, -1100), _uv(1500, -1040)], "east steps", true)
	_walk([_uv(1066, -1100), _uv(1066, -1040), _uv(1066, -780)], "canopy steps and path", true)
	# the bed on top of the retaining wall blocks a straight line from the walkway onto the plaza
	_walk([_uv(1350, -1100), _uv(1350, -1020)], "retaining wall", false)


func _walk(points: Array[Vector2], label: String, clear: bool) -> void:
	var free := AreaChecks.way_is_free(main.get_world_2d().direct_space_state, points)
	if clear:
		check(free, "The way over the %s is clear" % label)
	else:
		check(not free, "The %s blocks the way" % label)


func _test_fade() -> void:
	var fade := _link().get_node("CanopyFade") as CanopyFade
	var roof := fade.get_node("Roof") as Sprite2D
	var player := main.get_node("World/Player") as Node2D
	player.global_position = _uv(1066, -760)
	await ticks(FADE_TICKS)
	check(fade.is_faded(), "The player under the canopy fades the roof")
	check(is_equal_approx(roof.modulate.a, fade.faded_alpha), "The roof alpha is %s under it" % roof.modulate.a)
	player.global_position = _uv(1160, -760)
	await ticks(FADE_TICKS)
	check(not fade.is_faded(), "Leaving the canopy clears the fade")
	check(is_equal_approx(roof.modulate.a, 1.0), "The roof is opaque again (%s)" % roof.modulate.a)
