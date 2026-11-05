extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/gameplay_loop_test.gd
## Integration on the real main scene: wiring, NPC/location placement, and the full Week 1 loop
## (walk up -> E -> dialogue -> quest -> visit place -> talk -> return -> complete) via the interact action,
## then the gate check (letter -> gate_no_card -> barrier opens; no papers -> refused; card -> no dialogue).

const QUEST_ID := &"quest_orientation_day"

var main: Node2D
var gameplay: GameplayRoot
var player: Player
var box: DialogueBox
var prompt: InteractionPrompt
var hud: QuestHud
var locations: CampusLocations
var checkpoint: GateCheckpoint
var barrier: GateBarrier


func run_tests() -> void:
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate() as Node2D
	root.add_child(main)
	await ticks(3)
	gameplay = main.get_node("Gameplay") as GameplayRoot
	player = main.get_node("World/Player") as Player
	box = main.get_node("HUD/DialogueBox") as DialogueBox
	prompt = main.get_node("HUD/InteractionPrompt") as InteractionPrompt
	hud = main.get_node("HUD/QuestHud") as QuestHud
	locations = main.get_node("World/Locations") as CampusLocations
	checkpoint = main.get_node("World/GateA/Checkpoint") as GateCheckpoint
	barrier = main.get_node("World/GateA/Barrier") as GateBarrier
	_test_wiring()
	_test_placement()
	await _test_loop()
	await _test_gate()
	main.queue_free()
	await ticks(1)


func _test_wiring() -> void:
	check(gameplay != null and gameplay.player == player, "GameplayRoot resolves Player")
	check(gameplay.detector == player.get_node("InteractionDetector"), "GameplayRoot resolves the player's detector")
	check(gameplay.locations == locations and gameplay.dialogue_box == box, "GameplayRoot resolves facade and dialogue box")
	check(gameplay.prompt == prompt and gameplay.quest_hud == hud, "GameplayRoot resolves prompt and quest HUD")
	check_eq(gameplay.quest_tracker.quests().size(), 1, "One quest registered")
	check(main.get_node("World").y_sort_enabled and main.get_node("World/NPCs").y_sort_enabled, "NPCs Y-sort with the player")
	check(checkpoint != null and gameplay.gate == checkpoint, "GameplayRoot resolves the gate checkpoint")
	check(barrier != null and not barrier.is_open(), "Gate barrier starts closed")
	check(gameplay.dialogue.state == gameplay.state, "DialogueRunner reads the gameplay GameState")
	check(gameplay.state.has_admission_letter and not gameplay.state.has_student_card, "Game starts with the letter, no card")


func _npc(id: StringName) -> NPC:
	for npc in main.get_node("World/NPCs").get_children():
		if npc is NPC and (npc as NPC).npc_id() == id:
			return npc
	return null


func _test_placement() -> void:
	var space := player.get_world_2d().direct_space_state
	var ids := {}
	for npc in main.get_node("World/NPCs").get_children():
		var n := npc as NPC
		check(n != null and n.definition != null, "NPC has a definition: " + npc.name)
		check(not ids.has(n.npc_id()), "Unique NPC id in scene: " + npc.name)
		ids[n.npc_id()] = true
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = (n.get_node("CollisionShape2D") as CollisionShape2D).shape
		query.transform = Transform2D(0, n.global_position)
		query.collision_mask = 2
		query.exclude = [n.get_rid()]
		check(space.intersect_shape(query, 1).is_empty(), "NPC does not overlap campus solids: " + npc.name)
	for id in [&"npc_guide_an", &"npc_student_binh", &"npc_student_chi"]:
		check(ids.has(id), "NPC placed: " + id)
	for id in [&"loc_gate_a_arrival", &"loc_toa_a_front"]:
		check(locations.get_location_ids().has(id) and locations.get_location_anchor(id) != null, "Location anchor exists: " + id)


func _go_to(target: Node2D, offset: Vector2) -> void:
	player.global_position = target.global_position + offset
	await ticks(4)


func _input_unlocked() -> void:
	while box.is_input_locked():
		await ticks(1)


## One E finishes the typing and the next moves on; the box ignores presses during its input lock.
func _next_line() -> void:
	await _input_unlocked()
	if box.is_typing():
		await tap_action(&"interact")
		await _input_unlocked()
	await tap_action(&"interact")


func _talk(expected_first_line: String, line_count: int) -> void:
	await tap_action(&"interact")
	check(box.visible, "Dialogue box opens")
	check(box.get_node("%Text").text.contains(expected_first_line), "First line: " + expected_first_line)
	check(not player.controls_enabled and not gameplay.detector.enabled, "Player frozen during dialogue")
	for i in line_count:
		await _next_line()
	check(not box.visible and not gameplay.dialogue.is_active(), "Dialogue closes after %d lines" % line_count)
	check(player.controls_enabled and gameplay.detector.enabled, "Player released after dialogue")


func _test_loop() -> void:
	var state := gameplay.state
	var an := _npc(&"npc_guide_an")
	var binh := _npc(&"npc_student_binh")
	await _go_to(an, Vector2(0, 24))
	check(prompt.visible and prompt.text.contains("An"), "Prompt names the NPC in reach")
	# The interact press that opens the dialogue must not also advance it.
	await tap_action(&"interact")
	check(box.visible and gameplay.dialogue.current_line() != null, "E opens the dialogue")
	check_eq(gameplay.dialogue.current_line().text, (load("res://data/dialogue/an_offer.tres") as DialogueData).lines[0].text, "Opening press shows line 1")
	check_eq(an.mode, NPC.Mode.TALKING, "NPC is TALKING during dialogue")
	var before := player.global_position
	Input.action_press(&"move_left")
	await ticks(6)
	Input.action_release(&"move_left")
	check(player.global_position.is_equal_approx(before), "Movement keys ignored during dialogue")
	for i in 3:
		await _next_line()
	check(not box.visible and an.mode == NPC.Mode.IDLE, "Offer dialogue finished; NPC idle again")
	check_eq(state.status_of(QUEST_ID), GameState.QuestStatus.ACTIVE, "Quest started by talking to An")
	check(hud.visible and hud.text.contains("Tòa A"), "HUD shows the first objective")

	await _go_to(binh, Vector2(0, 24))
	await _talk("đợi", 1)
	check_eq(state.step_of(QUEST_ID), 0, "Talking to Bình early does not skip the visit")

	await _go_to(locations.get_location_anchor(&"loc_toa_a_front"), Vector2.ZERO)
	check_eq(state.step_of(QUEST_ID), 1, "Visiting the front of Tòa A advances the quest")
	check(hud.text.contains("Bình"), "HUD shows the next objective")

	await _go_to(binh, Vector2(0, 24))
	await _talk("An nhờ", 2)
	check_eq(state.step_of(QUEST_ID), 2, "Talking to Bình advances the quest")

	await _go_to(an, Vector2(0, 24))
	await _talk("tìm được Bình", 2)
	check_eq(state.status_of(QUEST_ID), GameState.QuestStatus.COMPLETED, "Quest completed")
	check(hud.text.begins_with("Hoàn thành"), "HUD shows completion")

	await _talk("thoải mái", 1)
	check_eq(state.status_of(QUEST_ID), GameState.QuestStatus.COMPLETED, "Completed quest stays completed")


func _barrier_blocks_opening() -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = barrier.global_position
	query.collision_mask = 2
	return not player.get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()


func _test_gate() -> void:
	var state := gameplay.state
	var dialogue_starts := record(gameplay.dialogue.started)
	check(_barrier_blocks_opening(), "Closed barrier blocks the gate opening")
	await _go_to(checkpoint, Vector2(0, -14))
	check(prompt.visible and prompt.text.contains(checkpoint.prompt), "Prompt offers the gate check")

	# Letter only: the guard explains, then lets the player in.
	await _talk("Tân sinh viên", 3)
	check(barrier.is_open(), "Letter: barrier opens after gate_no_card")
	check_eq(state.count_of(QuestTracker.TALKED_TO, &"npc_gate_guard"), 1, "Letter: talking to the guard is recorded")
	await ticks(2)
	check(not _barrier_blocks_opening(), "Open barrier leaves the opening passable")

	# No papers: refused, barrier stays closed.
	barrier.close()
	state.has_admission_letter = false
	await ticks(2)
	await _talk("thẻ sinh viên hoặc giấy báo", 2)
	await ticks(2)
	check(not barrier.is_open() and _barrier_blocks_opening(), "No papers: barrier stays closed")

	# Student card: no dialogue at all, the barrier opens at once.
	state.has_student_card = true
	var starts_before := dialogue_starts.size()
	await tap_action(&"interact")
	check(not box.visible and not gameplay.dialogue.is_active(), "Card: no dialogue box")
	check_eq(dialogue_starts.size(), starts_before, "Card: no conversation started")
	check(barrier.is_open(), "Card: barrier opens at once")
	check(player.controls_enabled and gameplay.detector.enabled, "Card: player keeps control")
	check_eq(state.count_of(QuestTracker.TALKED_TO, &"npc_gate_guard"), 2, "Card: showing the card is not a conversation")
	check_eq(state.status_of(QUEST_ID), GameState.QuestStatus.COMPLETED, "Gate checks leave the quest alone")
