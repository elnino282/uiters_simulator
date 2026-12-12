extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/building_occlusion_test.gd
## BuildingOcclusionController + PlayerSilhouette (PD-073) on the real main scene:
## Each building or board fades as a unit only when its art covers the player.

const MAIN_SCENE := "res://scenes/main/main.tscn"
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
	await _test_signs()
	await _test_no_false_positives()
	await _test_behind_toa_e_and_exit()
	await _test_other_buildings_behind()
	await _test_toa_b_stage_court()
	await _test_canopy_sync()
	current_scene.queue_free()
	await ticks(1)


func _test_signs() -> void:
	check_eq(controller.building_count(), 19, "Seven buildings, six notice boards and six sports signs")
	check_eq(controller.minigame_signs.size(), 6, "All six sports signs are registered")
	for sign in controller.minigame_signs:
		player.global_position = sign.global_position - Vector2(0, 10)
		controller.refresh_now()
		check(is_equal_approx(sign.modulate.a, BuildingOcclusionController.OCCLUDED_ALPHA),
				"The entire sign fades behind %s" % sign.title)
		player.global_position = sign.global_position + Vector2(0, 8)
		controller.refresh_now()
		check(is_equal_approx(sign.modulate.a, 1.0), "The sign is opaque in front")
	player.global_position = SPAWN
	await ticks(FADE_TICKS)
	check_eq(silhouette.z_index, 50, "PlayerSilhouette draws above buildings (0) and canopies (1) and under OverheadLabels (100)")


func _test_no_false_positives() -> void:
	for offset in [0, 5, 10, 15, 20]:
		player.global_position = main.get_node("World/ToaADoor").global_position + Vector2(0, offset)
		controller.refresh_now()
		check(not controller.building_occluded(_building_index("building_07")),
				"Tòa A remains opaque on the open front steps at offset %d" % offset)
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
	for child in main.get_node("World/ToaE").get_children():
		if child is Sprite2D and (child.name == &"Base" or String(child.name).begins_with("Upper")):
			check(is_equal_approx(child.modulate.a, BuildingOcclusionController.OCCLUDED_ALPHA),
					"The whole building fades including %s" % child.name)
	check_eq(main.get_node("World/ToaE/Apron").modulate.a, 1.0, "The pavement stays opaque")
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
	var toa_b_behind := Vector2(-860, -1620)
	player.global_position = toa_b_behind
	await ticks(FADE_TICKS)
	check(controller.building_occluded(toa_b_index), "ToaB detects occlusion behind its upper tower")
	check(controller.building_fade(toa_b_index) > 0.9, "ToaB fades when player stands behind it")

	var toa_a_index := _building_index("building_07")
	var toa_a_behind := Vector2(-716, -860)
	player.global_position = toa_a_behind
	await ticks(FADE_TICKS)
	check(controller.building_occluded(toa_a_index), "Tòa A detects occlusion behind its north wing")
	check(controller.building_fade(toa_a_index) > 0.9, "Tòa A fades when player stands behind it")
	check(controller.building_fade(toa_b_index) < 0.05, "ToaB fades back out after leaving")

	player.global_position = SPAWN
	await ticks(FADE_TICKS)


## The stage court in front of Tòa B stays clear; behind its blocks the whole building fades (PD-073).
func _test_toa_b_stage_court() -> void:
	var toa_b_index := _building_index("ToaB")
	var court := main.get_node("World/ToaB/StageCourt") as Node2D
	var other := _building_index("building_07")
	var open_court := court.global_position + Vector2(-20, -120)
	player.global_position = open_court
	await ticks(FADE_TICKS)
	check(not controller.building_occluded(toa_b_index), "Exposed NE court walk does not trigger building occlusion")
	check(not silhouette.visible, "Player on the exposed NE court stays unoccluded")

	for covered_pos: Vector2 in [court.global_position + Vector2(0, 92), court.global_position + Vector2(-90, 155)]:
		player.global_position = covered_pos
		await ticks(FADE_TICKS)
		check(controller.building_occluded(toa_b_index),
				"Standing behind Tòa B at %s fades the whole building" % covered_pos)
		check(controller.building_fade(toa_b_index) > 0.9,
				"Tòa B fades at %s" % covered_pos)
		check(silhouette.visible, "PlayerSilhouette shows behind the building at %s" % covered_pos)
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
