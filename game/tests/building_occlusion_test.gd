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
const TOA_E_BEHIND := Vector2(71, -1308)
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
	await _test_other_buildings_behind()
	await _test_toa_b_courtyard()
	await _test_canopy_sync()
	current_scene.queue_free()
	await ticks(1)


func _test_registration_and_materials() -> void:
	check_eq(controller.building_count(), 7, "All 7 campus buildings are registered")
	for building_path in ["World/ToaB", "World/ToaE", "World/ToaC", "World/ToaD", "World/NhaAn", "World/CafeVoi"]:
		var node := main.get_node(building_path) as Node2D
		var base := node.get_node("Base") as Sprite2D
		var apron := node.get_node("Apron") as Sprite2D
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
	var toa_a := main.get_node("World/BuildingArt/building_07") as Sprite2D
	var toa_a_mat := toa_a.material as ShaderMaterial
	check(toa_a_mat != null and toa_a_mat.shader != null and toa_a_mat.shader.resource_path == SHADER_PATH,
			"Tòa A (building_07) uses building_occlusion.gdshader")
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


func _test_behind_toa_e_and_exit() -> void:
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

	player.global_position = TOA_E_IN_FRONT
	await ticks(FADE_TICKS)
	check(not controller.is_occluded(), "Walking back in front of Tòa E clears occlusion")
	check(is_equal_approx(controller.building_fade(toa_e_index), 0.0),
			"ToaE returns to 0.0 fade in front (got %.3f)" % controller.building_fade(toa_e_index))
	check(not silhouette.visible, "PlayerSilhouette hides again in front of Tòa E")
	check_eq(events, [[true], [false]], "occluded_changed fires once on enter and once on exit")


func _test_other_buildings_behind() -> void:
	# Verify behind Tòa B (north of UpperB1/B2 arc) and Tòa A (north wing behind pivot -459) trigger their own building.
	var toa_b_index := _building_index("ToaB")
	var toa_b_upper := main.get_node("World/ToaB/UpperB1") as Sprite2D
	var toa_b_behind := Vector2(-860, -1620)
	player.global_position = toa_b_behind
	await ticks(FADE_TICKS)
	if toa_b_upper.is_visible_in_tree():
		check(controller.building_occluded(toa_b_index), "ToaB detects occlusion behind its upper tower")
		check(controller.building_fade(toa_b_index) > 0.9, "ToaB fades when player stands behind it")
	else:
		check(not controller.building_occluded(toa_b_index), "Hidden ToaB upper tower skips occlusion")
		check(is_equal_approx(controller.building_fade(toa_b_index), 0.0), "Hidden ToaB keeps zero fade")

	var toa_a_index := _building_index("building_07")
	var toa_a_behind := Vector2(-716, -860)
	player.global_position = toa_a_behind
	await ticks(FADE_TICKS)
	check(controller.building_occluded(toa_a_index), "Tòa A detects occlusion behind its north wing")
	check(controller.building_fade(toa_a_index) > 0.9, "Tòa A fades when player stands behind it")
	check(controller.building_fade(toa_b_index) < 0.05, "ToaB fades back out after leaving")

	player.global_position = SPAWN
	await ticks(FADE_TICKS)


func _test_toa_b_courtyard() -> void:
	var toa_b_index := _building_index("ToaB")
	var court := main.get_node("World/ToaB/StageCourt") as Node2D
	var upper := main.get_node("World/ToaB/UpperB2") as Sprite2D
	var mat := upper.material as ShaderMaterial
	var other := (main.get_node("World/BuildingArt/building_07") as Sprite2D).material as ShaderMaterial
	var approach := court.global_position + Vector2(90, -197)
	player.global_position = approach
	await ticks(FADE_TICKS)
	check_eq(mat.get_shader_parameter(&"courtyard_open_radius"), 0.0, "Tòa B keeps courtyard_open_radius at 0 on approach")

	var open_court := court.global_position + Vector2(-20, -120)
	player.global_position = open_court
	await ticks(FADE_TICKS)
	check_eq(mat.get_shader_parameter(&"courtyard_open_radius"), 0.0,
			"Open stage walkway stays normal with courtyard_open_radius at 0")
	check(not controller.building_occluded(toa_b_index), "Exposed NE court walk does not trigger building occlusion")
	check(not silhouette.visible, "Player on the exposed NE court stays unoccluded")

	for covered_pos in [court.global_position + Vector2(0, 92), court.global_position + Vector2(-90, 155)]:
		player.global_position = covered_pos
		await ticks(FADE_TICKS)
		check_eq(mat.get_shader_parameter(&"courtyard_open_radius"), 0.0,
				"Covered Tòa B area at %s keeps full courtyard reveal closed" % covered_pos)
		check(controller.building_occluded(toa_b_index),
				"Standing behind Tòa B at %s triggers small player occlusion window" % covered_pos)
		check(controller.building_fade(toa_b_index) > 0.9,
				"Tòa B fades only the local window around the player at %s" % covered_pos)
		check(silhouette.visible, "PlayerSilhouette shows inside the small occlusion window at %s" % covered_pos)
	check_eq(other.get_shader_parameter(&"courtyard_open_radius"), 0.0, "Other buildings are unaffected")

	player.global_position = approach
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
