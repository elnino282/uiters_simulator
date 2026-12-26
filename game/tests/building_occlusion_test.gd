extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/building_occlusion_test.gd
## BuildingOcclusionController + PlayerSilhouette (PD-073) on the real main scene:
## all 7 campus buildings get a shared radial-cutout ShaderMaterial on their Upper*/Porch sprites (Base/Apron stay
## opaque), standing in front or inside concave courtyards never triggers occlusion, walking behind a building fades
## only that building and reveals PlayerSilhouette, and walking under CanopyFade also syncs PlayerSilhouette.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const SHADER_PATH := "res://assets/campus/building_occlusion.gdshader"
const FADE_TICKS := 30
## Known coordinates from toa_e_area_test and toa_a_forecourt_test.
const SPAWN := Vector2(-4, 70)
const TOA_A_FORECOURT := Vector2(-720, -640)
const TOA_E_IN_FRONT := Vector2(7, -1153)
const TOA_E_SW_PODIUM := Vector2(-120, -1280)
const TOA_E_BEHIND := Vector2(71, -1308)
const TOA_D_PORCH_FRONT := Vector2(164, -2460)
const TOA_D_UNDER_PORCH := Vector2(165, -2485)
## Inside the LinkCE canopy ground polygon (main.tscn).
const LINK_CE_UNDER := Vector2(-100, -1440)

var main: Node2D
var controller: BuildingOcclusionController
var player: Player
var silhouette: PlayerSilhouette


func run_tests() -> void:
	var scene := (load(MAIN_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await ticks(3)
	main = scene as Node2D
	controller = main.get_node("BuildingOcclusion") as BuildingOcclusionController
	player = main.get_node("World/Player") as Player
	silhouette = player.get_node("PlayerSilhouette") as PlayerSilhouette
	check(controller != null, "Main has BuildingOcclusion controller")
	check(silhouette != null, "Player has PlayerSilhouette child")
	if controller == null or silhouette == null:
		current_scene.queue_free()
		await ticks(1)
		return
	_test_registration_and_materials()
	await _test_no_false_positives()
	await _test_behind_toa_e_and_exit()
	await _test_porch_and_podium_no_false_positives()
	await _test_other_buildings_behind()
	_test_front_of_toa_a()
	await _test_toa_b_stage_court()
	await _test_canopy_sync()
	current_scene.queue_free()
	await ticks(1)


func _test_registration_and_materials() -> void:
	check_eq(controller.building_count(), 7, "All 7 campus buildings are registered")
	check_eq(controller.read_image_count(), 0, "At the spawn no building picture has been read back from the GPU")
	for building_path in ["World/ToaB", "World/ToaE", "World/ToaC", "World/ToaD", "World/NhaAn", "World/CafeVoi"]:
		var node := main.get_node(building_path) as Node2D
		var base := node.get_node("Base") as Sprite2D
		var apron := node.get_node("Apron") as CanvasItem
		check(base.material == null, "%s/Base keeps no occlusion shader" % building_path)
		check(apron.material == null, "%s/Apron keeps no occlusion shader" % building_path)
		var upper_count := 0
		for child in node.get_children():
			if child is Sprite2D and (String(child.name).begins_with("Upper") or String(child.name).begins_with("Porch")):
				var mat := (child as Sprite2D).material as ShaderMaterial
				check(mat != null and mat.shader != null and mat.shader.resource_path == SHADER_PATH,
						"%s/%s uses building_occlusion.gdshader" % [building_path, child.name])
				upper_count += 1
		check(upper_count > 0, "%s has Upper sprites" % building_path)
	var toa_a := main.get_node("World/ToaA/UpperC31") as Sprite2D
	var toa_a_mat := toa_a.material as ShaderMaterial
	check(toa_a_mat != null and toa_a_mat.shader != null and toa_a_mat.shader.resource_path == SHADER_PATH,
			"Tòa A uses building_occlusion.gdshader")
	# Owner, 2026-11-28: a small pixel window with a dithered rim, not a soft blurred hole.
	var radii: Vector2 = toa_a_mat.get_shader_parameter(&"outer_radii")
	check(radii.x <= 32.0 and radii.y <= 40.0, "The window is small: it keeps the building readable (%s)" % radii)
	var code := BuildingOcclusionController.SHADER.code
	check(code.contains("BAYER") and not code.contains("smoothstep") and not code.contains("mix("), "Its rim is an ordered dither: no pixel is blended or half transparent")
	check_eq(silhouette.z_index, 50, "PlayerSilhouette draws above buildings (0) and canopies (1) and under OverheadLabels (100)")


func _test_no_false_positives() -> void:
	for label_pos in [["spawn", SPAWN], ["Tòa A open forecourt", TOA_A_FORECOURT], ["in front of Tòa E", TOA_E_IN_FRONT]]:
		player.global_position = label_pos[1]
		await ticks(FADE_TICKS)
		check(not controller.is_occluded(), "Not occluded at %s" % label_pos[0])
		check(not silhouette.visible, "Silhouette hidden at %s" % label_pos[0])
		for i in controller.building_count():
			check(is_equal_approx(controller.building_fade(i), 0.0),
					"%s fade stays 0 at %s (got %.3f)" % [controller.building_name(i), label_pos[0], controller.building_fade(i)])


func _test_porch_and_podium_no_false_positives() -> void:
	for label_pos in [["Tòa E SW podium", TOA_E_SW_PODIUM], ["Tòa D porch entrance", TOA_D_PORCH_FRONT]]:
		player.global_position = label_pos[1]
		await ticks(FADE_TICKS)
		check(not controller.is_occluded(), "Not occluded at %s" % label_pos[0])
		check(not silhouette.visible, "Silhouette hidden at %s" % label_pos[0])
		for i in controller.building_count():
			check(is_equal_approx(controller.building_fade(i), 0.0),
					"%s fade stays 0 at %s (got %.3f)" % [controller.building_name(i), label_pos[0], controller.building_fade(i)])
	# The roof covers both points, but the wall strips behind the player must not.
	var boundary := Vector2(157, -2498)
	for ground: Vector2 in [TOA_D_UNDER_PORCH, boundary]:
		player.global_position = ground
		await ticks(FADE_TICKS)
		check(controller.building_occluded(_building_index("ToaD")), "The porch covers the player at %s" % ground)
		check(silhouette.visible, "The silhouette stays visible under the porch at %s" % ground)
	for strip: String in ["UpperS05", "UpperS06"]:
		var wall := main.get_node("World/ToaD/" + strip) as Sprite2D
		check(wall.global_position.y < boundary.y, "%s sorts behind the player at the porch boundary" % strip)
	player.global_position = Vector2(-114, -1280)
	await ticks(FADE_TICKS)
	check(not controller.is_occluded(), "Not occluded at the Tòa E S01/S02 boundary")
	check(not silhouette.visible, "Silhouette hidden at the Tòa E S01/S02 boundary")
	# Behind adjusted ToaD (north of UpperS05..S16) and ToaE (north of UpperS01..S02): still occludes, fades and shows silhouette.
	var toa_d_index := _building_index("ToaD")
	var toa_e_index := _building_index("ToaE")
	var toa_d_behind_pos := Vector2(104, -2560)
	player.global_position = toa_d_behind_pos
	await ticks(FADE_TICKS)
	check(controller.building_occluded(toa_d_index), "Standing behind adjusted ToaD strips triggers occlusion")
	check(controller.building_fade(toa_d_index) > 0.9, "ToaD fades behind adjusted strips (got %.3f)" % controller.building_fade(toa_d_index))
	check(silhouette.visible, "PlayerSilhouette visible behind adjusted ToaD strips")
	var toa_d_strip := main.get_node("World/ToaD/UpperS09") as Sprite2D
	check(toa_d_strip.position.y > toa_d_behind_pos.y, "Adjusted ToaD/UpperS09 pivot stays south of player behind wall")
	var toa_e_behind_strip := Vector2(-114, -1330)
	player.global_position = toa_e_behind_strip
	await ticks(FADE_TICKS)
	check(controller.building_occluded(toa_e_index), "Standing behind adjusted ToaE strips triggers occlusion")
	check(controller.building_fade(toa_e_index) > 0.9, "ToaE fades behind adjusted strips (got %.3f)" % controller.building_fade(toa_e_index))
	check(silhouette.visible, "PlayerSilhouette visible behind adjusted ToaE strips")
	var toa_e_strip := main.get_node("World/ToaE/UpperS02") as Sprite2D
	check(toa_e_strip.position.y > toa_e_behind_strip.y, "Adjusted ToaE/UpperS02 pivot stays south of player behind wall")
	# Exact region_rect split coverage checks for ToaC/UpperS54+UpperS54East and ToaD/UpperS00+UpperS00East.
	var c_w := main.get_node("World/ToaC/UpperS54") as Sprite2D
	var c_e := main.get_node("World/ToaC/UpperS54East") as Sprite2D
	check_eq(c_w.texture, c_e.texture, "ToaC UpperS54 split shares source texture")
	check_eq(c_w.region_rect, Rect2(1267, 0, 16, 260), "ToaC UpperS54 west region exact")
	check_eq(c_e.region_rect, Rect2(1283, 0, 153, 260), "ToaC UpperS54East region exact")
	check_eq(c_w.region_rect.size.x + c_e.region_rect.size.x, 169.0, "ToaC UpperS54 split preserves exact 169 px width")
	check_eq(c_w.position + c_w.offset, Vector2(-273, -2211), "ToaC UpperS54 west top-left world pos unchanged")
	check_eq(c_e.position + c_e.offset, Vector2(-257, -2211), "ToaC UpperS54East joins west edge seamlessly")
	var d_w := main.get_node("World/ToaD/UpperS00") as Sprite2D
	var d_e := main.get_node("World/ToaD/UpperS00East") as Sprite2D
	check_eq(d_w.texture, d_e.texture, "ToaD UpperS00 split shares source texture")
	check_eq(d_w.region_rect, Rect2(184, 399, 12, 144), "ToaD UpperS00 west region exact")
	check_eq(d_e.region_rect, Rect2(196, 399, 46, 144), "ToaD UpperS00East region exact")
	check_eq(d_w.region_rect.size.x + d_e.region_rect.size.x, 58.0, "ToaD UpperS00 split preserves exact 58 px width")
	check_eq(d_w.position + d_w.offset, Vector2(224, -2629), "ToaD UpperS00 west top-left world pos unchanged")
	check_eq(d_e.position + d_e.offset, Vector2(236, -2629), "ToaD UpperS00East joins west edge seamlessly")
	# Behavior check at split points: ToaC UpperS54 pivot is north of (-272,-1957); ToaD UpperS00 pivot is north of (225,-2471).
	check(c_w.position.y < -1957.0, "ToaC/UpperS54 pivot stays north of player at (-272,-1957)")
	check(d_w.position.y < -2471.0, "ToaD/UpperS00 pivot stays north of player at (225,-2471)")
	player.global_position = SPAWN
	await ticks(FADE_TICKS)


func _test_behind_toa_e_and_exit() -> void:
	var read_before := controller.read_image_count()
	var events := record(controller.occluded_changed)
	var toa_e_index := _building_index("ToaE")
	check(toa_e_index >= 0, "ToaE is registered")
	player.global_position = TOA_E_BEHIND
	await ticks(FADE_TICKS)
	check(controller.is_occluded(), "Player behind Tòa E is occluded")
	check(controller.building_occluded(toa_e_index), "ToaE detects occlusion behind slab")
	check(is_equal_approx(controller.building_fade(toa_e_index), 1.0),
			"ToaE fade reaches 1.0 behind slab (got %.3f)" % controller.building_fade(toa_e_index))
	for i in controller.building_count():
		if i != toa_e_index:
			check(is_equal_approx(controller.building_fade(i), 0.0),
					"Unrelated building %s stays opaque while behind Tòa E" % controller.building_name(i))
	check(silhouette.visible, "PlayerSilhouette becomes visible behind Tòa E")
	check(is_equal_approx(silhouette.strength(), 1.0),
			"PlayerSilhouette reaches full strength (got %.3f)" % silhouette.strength())

	var read_behind := controller.read_image_count()
	check(read_behind > read_before, "Standing behind Tòa E reads its picture (%d before, %d now)" % [read_before, read_behind])
	player.global_position = TOA_E_IN_FRONT
	await ticks(FADE_TICKS)
	check(not controller.is_occluded(), "Walking back in front of Tòa E clears occlusion")
	check(is_equal_approx(controller.building_fade(toa_e_index), 0.0),
			"ToaE returns to 0.0 fade in front (got %.3f)" % controller.building_fade(toa_e_index))
	check(not silhouette.visible, "PlayerSilhouette hides again in front of Tòa E")
	check_eq(events, [[true], [false]], "occluded_changed fires once on enter and once on exit")


func _test_other_buildings_behind() -> void:
	# Verify behind Tòa B (north of UpperB1/B2 arc) and Tòa A (north wing) trigger their own building.
	var toa_b_index := _building_index("ToaB")
	var toa_b_behind := Vector2(-860, -1620)
	player.global_position = toa_b_behind
	await ticks(FADE_TICKS)
	check(controller.building_occluded(toa_b_index), "ToaB detects occlusion behind its upper tower")
	check(controller.building_fade(toa_b_index) > 0.9, "ToaB fades when player stands behind it")

	var toa_a_index := _building_index("ToaA")
	var toa_a_behind := Vector2(-716, -860)
	player.global_position = toa_a_behind
	await ticks(FADE_TICKS)
	check(controller.building_occluded(toa_a_index), "Tòa A detects occlusion behind its north wing")
	check(controller.building_fade(toa_a_index) > 0.9, "Tòa A fades when player stands behind it")
	check(controller.building_fade(toa_b_index) < 0.05, "ToaB fades back out after leaving")

	player.global_position = SPAWN
	await ticks(FADE_TICKS)


## Tòa A's front is concave: the main door stands 270 px north of its southernmost wall. A player anywhere along it is
## in front of the building, the door included (PD-118); one pivot for the whole picture hid a quarter of the forecourt.
func _test_front_of_toa_a() -> void:
	var toa_a_index := _building_index("ToaA")
	var shape := player.get_node("CollisionShape2D") as CollisionShape2D
	var tried := 0
	var covered := PackedVector2Array()
	for x in range(-1212, -218, 4):
		var from_y := INF
		for column: Sprite2D in main.get_node("World/ToaA").get_children():
			if x >= column.position.x and x < column.position.x + column.region_rect.size.x:
				from_y = column.position.y
		for depth in range(0, 64, 4):
			var at := Vector2(x, from_y + depth)
			var query := PhysicsShapeQueryParameters2D.new()
			query.shape = shape.shape
			query.transform = Transform2D(0.0, at + shape.position)
			query.collision_mask = 2
			if not main.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
				continue
			tried += 1
			player.global_position = at
			controller.refresh_now()
			if controller.building_occluded(toa_a_index):
				covered.append(at)
	check(tried > 1000, "Tòa A's front is open ground (%d places)" % tried)
	check(covered.is_empty(), "Tòa A never covers a player in front of it (%d of %d, first: %s)" % [covered.size(), tried, covered.slice(0, 5)])
	player.global_position = SPAWN
	controller.refresh_now()


## The stage court in front of Tòa B stays clear; behind its blocks only the player's own window opens (PD-073).
func _test_toa_b_stage_court() -> void:
	var toa_b_index := _building_index("ToaB")
	var court := main.get_node("World/ToaB/StageCourt") as Node2D
	var other := _building_index("ToaA")
	var open_court := court.global_position + Vector2(-20, -120)
	player.global_position = open_court
	await ticks(FADE_TICKS)
	check(not controller.building_occluded(toa_b_index), "Exposed NE court walk does not trigger building occlusion")
	check(not silhouette.visible, "Player on the exposed NE court stays unoccluded")

	for covered_pos: Vector2 in [court.global_position + Vector2(0, 92), court.global_position + Vector2(-90, 155)]:
		player.global_position = covered_pos
		await ticks(FADE_TICKS)
		check(controller.building_occluded(toa_b_index),
				"Standing behind Tòa B at %s triggers the small player occlusion window" % covered_pos)
		check(controller.building_fade(toa_b_index) > 0.9,
				"Tòa B opens the window around the player at %s" % covered_pos)
		check(silhouette.visible, "PlayerSilhouette shows inside the small occlusion window at %s" % covered_pos)
		check(controller.building_fade(other) < 0.05, "Other buildings stay opaque at %s" % covered_pos)

	player.global_position = open_court
	await ticks(FADE_TICKS)
	check(is_equal_approx(controller.building_fade(toa_b_index), 0.0), "Leaving Tòa B restores opaque building")
	check(not silhouette.visible, "Leaving Tòa B clears PlayerSilhouette")
	player.global_position = SPAWN
	await ticks(FADE_TICKS)


func _test_canopy_sync() -> void:
	var link_canopy := main.get_node("World/LinkCE/CanopyFade") as CanopyFade
	player.global_position = LINK_CE_UNDER
	await ticks(FADE_TICKS)
	check(link_canopy.is_faded(), "LinkCE canopy fades when player stands under it")
	check(controller.is_occluded(), "Canopy fade reports occluded to controller")
	check(silhouette.visible, "PlayerSilhouette shows while under LinkCE canopy")

	player.global_position = SPAWN
	await ticks(FADE_TICKS)
	check(not link_canopy.is_faded(), "Leaving LinkCE restores canopy")
	check(not controller.is_occluded(), "Leaving LinkCE clears occluded state")
	check(not silhouette.visible, "Leaving LinkCE hides PlayerSilhouette")


func _building_index(target_name: String) -> int:
	for i in controller.building_count():
		if controller.building_name(i) == target_name:
			return i
	return -1
