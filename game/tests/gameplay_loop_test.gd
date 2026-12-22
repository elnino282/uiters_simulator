extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/gameplay_loop_test.gd
## Integration on the real main scene: wiring, NPC/location placement, and the first step of "Trở thành Uiter" (show
## the admission letter at gate A, which unlocks the map and sends the player to the Tòa A door) via the interact
## action, then the gate check for the other papers (card -> no dialogue; no papers -> refused). The Tòa A part of the
## quest (G5) is in orientation_quest_test.

const QUEST_ID := &"quest_orientation_day"
const TEST_SETTINGS := "user://test_gameplay_loop_settings.cfg"

## The shell (PD-018) and the campus level under its LevelHost.
var game: Node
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	game = (load("res://scenes/main/game.tscn") as PackedScene).instantiate()
	(game as GameShell).settings_path = TEST_SETTINGS
	root.add_child(game)
	await ticks(3)
	main = game.get_node("LevelHost/Main") as Node2D
	gameplay = game.get_node("Gameplay") as GameplayRoot
	player = main.get_node("World/Player") as Player
	box = game.get_node("HUD/DialogueBox") as DialogueBox
	prompt = game.get_node("HUD/InteractionPrompt") as InteractionPrompt
	hud = game.get_node("HUD/QuestHud") as QuestHud
	locations = main.get_node("World/Locations") as CampusLocations
	checkpoint = main.get_node("World/GateA/Checkpoint") as GateCheckpoint
	barrier = main.get_node("World/GateA/Barrier") as GateBarrier
	_test_wiring()
	_test_placement()
	await _test_loop()
	await _test_gate()
	await _test_modes()
	await _test_reopen_delay()
	await _test_inspection_lock()
	game.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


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
	check(gameplay.inventory != null and gameplay.inventory.state == gameplay.state, "InventorySystem writes the gameplay GameState")
	check(gameplay.inventory.definition(GameState.STUDENT_CARD) != null, "The student card is a known item")
	check(gameplay.state.has_admission_letter and not gameplay.state.has_student_card, "Game starts with the letter, no card")


func _npc(id: StringName) -> NPC:
	for npc in main.get_node("World/NPCs").get_children():
		if npc is NPC and (npc as NPC).npc_id() == id:
			return npc
	return null


func _blocked(space: PhysicsDirectSpaceState2D, shape: Shape2D, at: Vector2) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0, at)
	query.collision_mask = 2
	return not space.intersect_shape(query, 1).is_empty()


## Flood fill on an 8 px grid with the player's body: can it walk from `from` to within 8 px of `to`?
func _reachable(from: Vector2, to: Vector2) -> bool:
	var space := player.get_world_2d().direct_space_state
	var shape := (player.get_node("CollisionShape2D") as CollisionShape2D).shape
	var area := Rect2(from, Vector2.ZERO).expand(to).grow(160)
	var seen := {from: true}
	var open: Array[Vector2] = [from]
	while not open.is_empty():
		var cell: Vector2 = open.pop_back()
		if cell.distance_to(to) <= 8.0:
			return true
		for step in [Vector2(8, 0), Vector2(-8, 0), Vector2(0, 8), Vector2(0, -8)]:
			var next: Vector2 = cell + step
			if seen.has(next) or not area.has_point(next):
				continue
			seen[next] = true
			if not _blocked(space, shape, next):
				open.append(next)
	return false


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
	for id in [&"npc_student_binh", &"npc_gate_guard"]:
		check(ids.has(id), "NPC placed: " + id)
	for id in [&"npc_guide_an", &"npc_desk_staff"]:
		check(not ids.has(id), "The counter staff are inside Tòa A, not on the campus (G5): " + id)
	check(main.get_node_or_null("World/CardDesk") == null, "No card desk in the A–E courtyard (G0b)")
	var door := main.get_node("World/ToaADoor") as LevelExit
	var spawn := main.get_node("World/Spawns/toa_a_door") as Marker2D
	check(door != null and door.target_level == &"level_toa_a" and door.prompt == "Vào tòa A", "The Tòa A door leads into Tòa A")
	check(_reachable(Vector2(-720, -640), spawn.global_position), "The door's spawn is reachable from the forecourt path")
	check(spawn.global_position.distance_to(door.global_position) <= 30.0, "Coming out, the player stands at the door")
	var guard := _npc(&"npc_gate_guard")
	check(not guard.interactive and guard.interactable.collision_layer == 0, "The gate guard is display only")
	check(_reachable(locations.get_location_anchor(&"loc_gate_a_check").global_position + Vector2(0, 14), main.get_node("SpawnPoint").global_position), "The guard leaves the way from the spawn to the gate check open")
	for id in [&"loc_gate_a_arrival", &"loc_toa_a_front"]:
		check(locations.get_location_ids().has(id) and locations.get_location_anchor(id) != null, "Location anchor exists: " + id)
	check(not locations.get_location_ids().has(&"loc_courtyard_a_e"), "The card desk location is gone (G0b)")
	for pair in [[&"npc_student_binh", &"loc_cafe_voi"]]:
		var npc := _npc(pair[0])
		var anchor := locations.get_location_anchor(pair[1]).global_position
		check(npc.global_position.distance_to(anchor) <= 48.0, "%s stands at %s" % pair)
		check(_reachable(anchor, npc.global_position + Vector2(0, 24)), "%s can be reached from %s" % pair)


func _go_to(target: Node2D, offset: Vector2) -> void:
	player.global_position = target.global_position + offset
	await ticks(4)
	await _after_dialogue()


## E interacts again only GameplayRoot.REOPEN_DELAY after a dialogue closed (GF-09).
func _after_dialogue() -> void:
	await create_timer(GameplayRoot.REOPEN_DELAY).timeout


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
	await _after_dialogue()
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
	var binh := _npc(&"npc_student_binh")
	check_eq(state.status_of(QUEST_ID), GameState.QuestStatus.ACTIVE, "The quest starts with the game")
	check_eq(gameplay.quest_tracker.quests()[0].objectives.size(), 4, "Gate, card, polo, piano")
	check_eq(state.step_of(QUEST_ID), 0, "Step 0 is current")
	check(hud.visible and hud.text.contains("Trình giấy báo ở cổng A"), "HUD shows the gate step at once")
	var pointer := gameplay.objective_pointer
	var map := main.get_node("HUD/CampusMap") as CampusPixelMap
	check(pointer != null and gameplay.interact_hints != null, "GameplayRoot resolves the guidance views")
	check(pointer.target == locations.get_location_anchor(&"loc_gate_a_check"), "Step 0 guides to the gate check")
	check(map.has_objective(), "The map marks the current objective")
	var toast := game.get_node("HUD/Toast") as Toast
	check(gameplay.toast == toast and map.locked, "The map is locked before the gate")
	await _tap_key(KEY_M)
	check(not map.visible and toast.current() == Toast.MAP_LOCKED, "M explains where to get the map")
	check(not CampusPixelMap.TITLE.contains("chưa xác minh"), "The map title has no unverified-north note")

	# Talking to an NPC before the gate check is a default line and does not skip a step.
	await _go_to(binh, Vector2(0, 24))
	check(prompt.visible and prompt.text.contains("Bình"), "Prompt names the NPC in reach")
	await tap_action(&"interact")
	check(box.visible and gameplay.dialogue.current_line() != null, "E opens the dialogue")
	check_eq(binh.mode, NPC.Mode.TALKING, "NPC is TALKING during dialogue")
	var before := player.global_position
	Input.action_press(&"move_left")
	await ticks(6)
	Input.action_release(&"move_left")
	check(player.global_position.is_equal_approx(before), "Movement keys ignored during dialogue")
	for i in 4:  # 3 lines + the reply to the first choice
		await _next_line()
	check(not box.visible and binh.mode == NPC.Mode.IDLE, "Default dialogue finished; NPC idle again")
	check_eq(state.step_of(QUEST_ID), 0, "Talking to Bình does not skip the gate")

	# Step 0: the letter check at the gate.
	await _go_to(checkpoint, Vector2(0, 14))
	check(prompt.visible and prompt.text.contains(checkpoint.prompt), "Prompt offers the gate check")
	await tap_action(&"interact")
	check(box.visible and box.get_node("%Text").text.contains("tân sinh viên"), "The guard greets the new student")
	check(not box.is_choosing(), "The guard asks nothing: the gate check has no choices")
	for i in 2:
		await _next_line()
	check(not box.visible, "The gate dialogue ends after two lines")
	# The gate's opening scene (gate_opening_test) holds the player until a key skips it.
	check((game as GameShell).gate_opening.is_playing() and not player.controls_enabled, "The gate opens with its scene")
	await ticks(ceili(GateOpening.SKIP_AFTER * 60.0))
	await _tap_key(KEY_SPACE)
	check(player.controls_enabled, "A key skips it")
	check(barrier.is_open(), "Letter: barrier opens after gate_no_card")
	check_eq(state.count_of(QuestTracker.TALKED_TO, &"npc_gate_guard"), 1, "Letter: talking to the guard is recorded")
	check(state.status_of(QUEST_ID) == GameState.QuestStatus.ACTIVE and state.step_of(QUEST_ID) == 1, "The gate check moves on to the card")
	check(state.has_admission_letter and not state.has_student_card, "The letter stays until the counter in Tòa A")
	check(state.has_flag(&"map_unlocked") and not map.locked, "The gate step unlocks the map")
	var notices: Array[String] = [toast.current()]
	while toast.pending() > 0 or notices.size() < 2:
		await ticks(10)
		if toast.current() != notices.back() and toast.current() != "":
			notices.append(toast.current())
		if not toast.visible:
			break
	check(notices.has(Toast.MAP_UNLOCKED), "A notice that the map is available (%s)" % [notices])
	check(hud.text.contains("Vào tòa A nhận thẻ sinh viên"), "HUD shows the card step")
	await ticks(2)
	check(pointer.target == main.get_node("World/ToaADoor"), "The guidance points at the Tòa A door")
	check(map.has_objective(), "The map marks the door")
	check_eq(map.player_marker_position(), map.player_marker_position().round(), "The map pin sits on whole pixels")
	await _go_to(checkpoint, Vector2(0, 72))
	var facade := (game as GameShell).level_host.facade()
	check(facade.hint_sensor.nearby().has(checkpoint) and gameplay.detector.focus != checkpoint,
			"The player is in hint range but outside interaction range")
	check(not gameplay.interact_hints.shown_targets().has(checkpoint), "The eye disappears when the guard opens the gate")

	# Bình waits at the Canteen: one-level choice, no state change.
	await _go_to(binh, Vector2(0, 24))
	await _talk("Bình", 4)  # 3 lines + the reply to the first choice
	check_eq(state.step_of(QUEST_ID), 1, "Talking to Bình does not move the quest")


func _barrier_blocks_opening() -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = barrier.global_position
	query.collision_mask = 2
	return not player.get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()


func _test_gate() -> void:
	var state := gameplay.state
	var dialogue_starts := record(gameplay.dialogue.started)
	barrier.close()
	await ticks(2)
	check(_barrier_blocks_opening(), "Closed barrier blocks the gate opening")
	await _go_to(checkpoint, Vector2(0, 72))
	check(gameplay.interact_hints.shown_targets().has(checkpoint), "The eye shows again at the closed gate")
	await _go_to(checkpoint, Vector2(0, 14))

	# Student card (given in Tòa A, orientation_quest_test): no dialogue at all, the barrier opens at once.
	state.has_student_card = true
	await tap_action(&"interact")
	check(not box.visible and not gameplay.dialogue.is_active(), "Card: no dialogue box")
	check(dialogue_starts.is_empty(), "Card: no conversation started")
	check(barrier.is_open(), "Card: barrier opens at once")
	check(prompt.visible and prompt.text.ends_with("] " + GateCheckpoint.TALK_PROMPT), "The focused prompt changes to Nói chuyện as soon as the gate opens")
	check(player.controls_enabled and gameplay.detector.enabled, "Card: player keeps control")
	check_eq(state.count_of(QuestTracker.TALKED_TO, &"npc_gate_guard"), 1, "Card: showing the card is not a conversation")
	await ticks(2)
	check(not _barrier_blocks_opening(), "Open barrier leaves the opening passable")
	var card_checks := record(checkpoint.card_shown)
	var grants := record(checkpoint.passage_granted)
	await _talk("thong thả khám phá trường", 1)
	check(card_checks.is_empty() and grants.is_empty(), "Greeting at an open gate does not show the card or grant passage again")

	# No papers: refused, barrier stays closed.
	barrier.close()
	state.has_student_card = false
	state.has_admission_letter = false
	await ticks(2)
	check(prompt.visible and prompt.text.ends_with("] Trình giấy tờ"), "Closing the gate restores the paper prompt")
	await _talk("thẻ sinh viên hoặc giấy báo", 2)
	await ticks(2)
	check(not barrier.is_open() and _barrier_blocks_opening(), "No papers: barrier stays closed")
	check_eq(state.step_of(QUEST_ID), 1, "Gate checks leave the quest alone")


func _tap_key(keycode: Key) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = keycode
	press.keycode = keycode
	press.pressed = true
	Input.parse_input_event(press)
	await ticks(1)
	var release := press.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await ticks(1)


func _wheel_down() -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_WHEEL_DOWN
	event.pressed = true
	event.position = Vector2(320, 180)
	event.global_position = event.position
	Input.parse_input_event(event)
	await ticks(1)


## GF-09: E pressed again and again (10 a second) as the dialogue closes does not open it again within
## GameplayRoot.REOPEN_DELAY; after it, E talks again.
func _test_reopen_delay() -> void:
	await _go_to(_npc(&"npc_student_binh"), Vector2(0, 24))
	var starts := record(gameplay.dialogue.started)
	await tap_action(&"interact")
	for i in 4:
		await _next_line()
	check(not box.visible and starts.size() == 1, "Reopen: Bình's dialogue opened once and closed")
	# Presses at 0, 0.1 and 0.2 s after the close (6 frames apart at 60 fps), all within 0.25 s.
	for i in 3:
		await tap_action(&"interact")
		check(not box.visible and not gameplay.dialogue.is_active(), "Reopen: E %d within 0.25 s does not open it again" % (i + 1))
		await ticks(4)
	check_eq(starts.size(), 1, "Reopen: still one conversation")
	await _after_dialogue()
	await tap_action(&"interact")
	check(box.visible and starts.size() == 2, "Reopen: after %.1f s E talks again" % GameplayRoot.REOPEN_DELAY)
	for i in 4:
		await _next_line()


## The inspection zoom and the campus debug keys act only while exploring: the mouse wheel and the keys of a
## minigame or a menu reach the level too (audit 2026-11-24).
func _test_inspection_lock() -> void:
	var camera := main.get_node("Camera2D") as PrototypeCamera
	var review := main.get_node("Phase02/ReviewLayer") as CanvasItem
	check(gameplay.modes.is_exploring() and camera.zoom == Vector2.ONE and not review.visible, "Exploring at 1:1 with the review layer off")
	for mode: ModeController.Mode in [ModeController.Mode.MINIGAME, ModeController.Mode.MENU]:
		check(gameplay.modes.request(mode), "Mode %d holds the controls" % mode)
		await _wheel_down()
		await _tap_key(KEY_MINUS)
		await _tap_key(KEY_F)
		await _tap_key(KEY_P)
		check_eq(camera.zoom, Vector2.ONE, "The wheel, − and F do not zoom the campus in mode %d" % mode)
		check(not review.visible, "P does not show the review layer in mode %d" % mode)
		gameplay.modes.release(mode)
	await _wheel_down()
	check(camera.zoom.x < 1.0, "Back in EXPLORE the wheel zooms again (debug builds)")
	await _tap_key(KEY_1)
	check_eq(camera.zoom, Vector2.ONE, "1 puts the zoom back to 1:1")


## PD-033: one overlay at a time. The map cannot open over a dialogue; an open map freezes the player and hides the
## quest tracker and the prompt, and closing it gives everything back.
func _test_modes() -> void:
	var map := main.get_node("HUD/CampusMap") as CampusPixelMap
	check(gameplay.campus_map == map, "GameplayRoot resolves the campus map")
	await _go_to(_npc(&"npc_student_binh"), Vector2(0, 24))
	await tap_action(&"interact")
	check_eq(gameplay.modes.current(), ModeController.Mode.DIALOGUE, "Talking enters DIALOGUE")
	check(not hud.visible, "The quest tracker hides during a dialogue")
	await _tap_key(KEY_M)
	check(not map.visible, "M does not open the map over a dialogue")
	for i in 4:
		await _next_line()
	check(gameplay.modes.is_exploring() and not box.visible, "The dialogue ends in EXPLORE")
	await _tap_key(KEY_M)
	check(map.visible and gameplay.modes.current() == ModeController.Mode.MAP, "M opens the map while exploring")
	check(not player.controls_enabled and not gameplay.detector.enabled, "The open map freezes the player")
	check(not hud.visible, "The open map hides the tracker")
	await ticks(8)
	check(not prompt.visible, "The open map hides the prompt")
	await tap_action(&"interact")
	check(not box.visible, "E does not start a dialogue under the map")
	await _tap_key(KEY_M)
	check(not map.visible and gameplay.modes.is_exploring(), "M closes the map")
	check(player.controls_enabled and gameplay.detector.enabled, "Closing the map gives the controls back")
