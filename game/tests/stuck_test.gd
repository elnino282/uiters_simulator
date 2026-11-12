extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/stuck_test.gd
## VS7 (CHAPTER_1 §7): "Về bàn phát thẻ" in the pause menu (locked until the gate check, moves the player to the
## desk, saves) and a VISIT step that completes at once when the player already stands in its area.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const QUEST := &"quest_orientation_day"


func _game() -> GameplayRoot:
	var main := (load(MAIN_SCENE) as PackedScene).instantiate()
	var gameplay := main.get_node("Gameplay") as GameplayRoot
	gameplay.save_path = SaveService.default_path()
	root.add_child(main)
	await ticks(3)
	return gameplay


func run_tests() -> void:
	await _test_desk_button()
	await _test_visit_when_inside()
	await _test_visit_when_outside()


func _test_desk_button() -> void:
	var gameplay := await _game()
	var menu := gameplay.pause_menu
	var desk := menu.get_node("%Desk") as UiMenuButton
	var anchor := gameplay.locations.get_location_anchor(StuckWiring.DESK_LOCATION)
	var start := gameplay.player.global_position
	menu.open()
	await ticks(1)
	check(desk.disabled, "Before the gate check the desk button is locked")
	gameplay.stuck_wiring.go_to_desk()
	check(gameplay.player.global_position.is_equal_approx(start), "and the move is refused")
	menu.close()
	# Step 0 done (the letter shown at the gate): the button unlocks.
	gameplay.quest_tracker.record_event(QuestTracker.TALKED_TO, &"npc_gate_guard")
	await ticks(2)
	var saves := gameplay.save_wiring.saves
	menu.open()
	await ticks(1)
	check(not desk.disabled, "After the gate check it unlocks")
	desk.grab_focus()
	await tap_action(&"ui_accept")
	check(not menu.visible and not paused, "The menu closes and the game runs")
	check(gameplay.player.global_position.is_equal_approx(anchor.global_position), "The player stands at the desk")
	await ticks(1)
	check_eq(gameplay.save_wiring.saves, saves + 1, "The move is saved")
	for i in 6:
		await physics_frame
	check_eq(gameplay.state.step_of(QUEST), 2, "Arriving at the desk counts for step 1")
	# A dialogue holds the controls: the button locks again.
	gameplay.modes.request(ModeController.Mode.DIALOGUE)
	menu.open()
	await ticks(1)
	check(desk.disabled, "Locked while another mode holds the controls")
	menu.close()
	gameplay.modes.release(ModeController.Mode.DIALOGUE)
	gameplay.get_parent().free()
	await ticks(1)


func _test_visit_when_inside() -> void:
	var gameplay := await _game()
	var courtyard := gameplay.locations.get_location_anchor(StuckWiring.DESK_LOCATION)
	gameplay.player.global_position = courtyard.global_position
	for i in 4:
		await physics_frame
	check_eq(gameplay.state.step_of(QUEST), 0, "Standing at the desk early does not skip the gate")
	check(gameplay.locations.is_occupied(StuckWiring.DESK_LOCATION), "The facade reports the player in the courtyard")
	gameplay.quest_tracker.record_event(QuestTracker.TALKED_TO, &"npc_gate_guard")
	check_eq(gameplay.state.step_of(QUEST), 1, "Step 1 becomes current")
	for i in 4:
		await physics_frame
	check_eq(gameplay.state.step_of(QUEST), 2, "Already in the courtyard: step 1 completes at once")
	gameplay.get_parent().free()
	await ticks(1)


func _test_visit_when_outside() -> void:
	var gameplay := await _game()
	check(not gameplay.locations.is_occupied(StuckWiring.DESK_LOCATION), "At the spawn the courtyard is empty")
	check(not gameplay.locations.is_occupied(&"loc_no_such_place"), "Unknown locations are never occupied")
	gameplay.quest_tracker.record_event(QuestTracker.TALKED_TO, &"npc_gate_guard")
	for i in 4:
		await physics_frame
	check_eq(gameplay.state.step_of(QUEST), 1, "Away from the courtyard step 1 waits")
	gameplay.get_parent().free()
	await ticks(1)
