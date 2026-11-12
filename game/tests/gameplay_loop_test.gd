extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/gameplay_loop_test.gd
## Integration on the real main scene: wiring, NPC/location placement, and the Chapter 1 steps 0–3 via the
## interact action (gate letter check -> card desk in the A–E courtyard -> An gives the student card -> photo of the
## Tòa E entrance and the Sổ tay album), then the gate check for the other papers (card -> no dialogue; no papers
## -> refused).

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
	await _test_modes()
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
	for id in [&"npc_guide_an", &"npc_desk_staff", &"npc_student_binh", &"npc_student_chi", &"npc_gate_guard"]:
		check(ids.has(id), "NPC placed: " + id)
	var guard := _npc(&"npc_gate_guard")
	check(not guard.interactive and guard.interactable.collision_layer == 0, "The gate guard is display only")
	check(_reachable(locations.get_location_anchor(&"loc_gate_a_check").global_position + Vector2(0, 14), main.get_node("SpawnPoint").global_position), "The guard leaves the way from the spawn to the gate check open")
	for id in [&"loc_gate_a_arrival", &"loc_toa_a_front", &"loc_courtyard_a_e"]:
		check(locations.get_location_ids().has(id) and locations.get_location_anchor(id) != null, "Location anchor exists: " + id)
	var an := _npc(&"npc_guide_an")
	var desk := main.get_node("World/CardDesk") as Node2D
	check(desk != null and desk.y_sort_enabled, "The card desk is a Y-sorted world prop")
	check(an.global_position.distance_to(locations.get_location_anchor(&"loc_courtyard_a_e").global_position) <= 48.0, "An stands at the courtyard desk")
	var talk_spot := an.global_position + Vector2(0, 30)
	var player_shape := (player.get_node("CollisionShape2D") as CollisionShape2D).shape
	check(not _blocked(space, player_shape, talk_spot), "The player fits in front of the desk")
	var arrival := locations.get_location_anchor(&"loc_gate_a_arrival").global_position
	check(_reachable(arrival, talk_spot), "The desk is reachable on foot from the gate")
	for pair in [[&"npc_student_binh", &"loc_cafe_voi"], [&"npc_student_chi", &"loc_nha_an_door"]]:
		var npc := _npc(pair[0])
		var anchor := locations.get_location_anchor(pair[1]).global_position
		check(npc.global_position.distance_to(anchor) <= 48.0, "%s stands at %s" % pair)
		check(_reachable(anchor, npc.global_position + Vector2(0, 24)), "%s can be reached from %s" % pair)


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
	check_eq(state.status_of(QUEST_ID), GameState.QuestStatus.ACTIVE, "Chapter 1 starts with the game")
	check_eq(state.step_of(QUEST_ID), 0, "Step 0 is current")
	check(hud.visible and hud.text.contains("Trình giấy báo ở cổng A"), "HUD shows the gate step at once")
	var pointer := gameplay.objective_pointer
	var map := main.get_node("HUD/CampusMap") as CampusPixelMap
	check(pointer != null and gameplay.interact_hints != null, "GameplayRoot resolves the guidance views")
	check(pointer.target == locations.get_location_anchor(&"loc_gate_a_check"), "Step 0 guides to the gate check")
	check(map.has_objective(), "The map marks the current objective")
	var toast := main.get_node("HUD/Toast") as Toast
	check(gameplay.toast == toast and map.locked, "The map is locked before the student card")
	await _tap_key(KEY_M)
	check(not map.visible and toast.current() == Toast.MAP_LOCKED, "M explains where to get the map")
	check(not CampusPixelMap.TITLE.contains("chưa xác minh"), "The map title has no unverified-north note")

	# Talking to An before the gate check is a default line and does not skip a step.
	await _go_to(an, Vector2(0, 30))
	check(prompt.visible and prompt.text.contains("An"), "Prompt names the NPC in reach")
	await tap_action(&"interact")
	check(box.visible and gameplay.dialogue.current_line() != null, "E opens the dialogue")
	check_eq(an.mode, NPC.Mode.TALKING, "NPC is TALKING during dialogue")
	var before := player.global_position
	Input.action_press(&"move_left")
	await ticks(6)
	Input.action_release(&"move_left")
	check(player.global_position.is_equal_approx(before), "Movement keys ignored during dialogue")
	await _next_line()
	check(not box.visible and an.mode == NPC.Mode.IDLE, "Default dialogue finished; NPC idle again")
	check_eq(state.step_of(QUEST_ID), 0, "Talking to An early does not skip the gate")
	check(not state.has_student_card, "No card before the steps")

	# Step 0: the letter check at the gate.
	await _go_to(checkpoint, Vector2(0, 14))
	check(prompt.visible and prompt.text.contains(checkpoint.prompt), "Prompt offers the gate check")
	await tap_action(&"interact")
	check(box.visible and box.get_node("%Text").text.contains("Tân sinh viên"), "The guard greets the new student")
	await _input_unlocked()
	if box.is_typing():
		await tap_action(&"interact")
		await _input_unlocked()
	await ticks(1)
	check(box.is_choosing(), "The guard's question offers choices")
	await tap_action(&"ui_down")
	await tap_action(&"interact")
	await ticks(2)
	check(box.get_node("%Text").text.contains("Năm không"), "The guard answers the chosen joke")
	for i in 3:
		await _next_line()
	check(not box.visible and player.controls_enabled, "The gate dialogue ends after the reply and two lines")
	check(barrier.is_open(), "Letter: barrier opens after gate_no_card")
	check_eq(state.count_of(QuestTracker.TALKED_TO, &"npc_gate_guard"), 1, "Letter: talking to the guard is recorded")
	check_eq(state.step_of(QUEST_ID), 1, "The gate check completes step 0")
	check(hud.text.contains("bàn phát thẻ"), "HUD shows the desk step")
	check(pointer.target == locations.get_location_anchor(&"loc_courtyard_a_e"), "Step 1 guides to the card desk")
	await ticks(2)
	check_eq(pointer.shown, ObjectivePointer.Shown.ARROW, "From the gate the desk is off screen: edge arrow")
	check(pointer.arrow_direction.y < 0, "The arrow points up the campus (%s)" % pointer.arrow_direction)
	var arrow_box := Rect2(pointer.mark_position - Vector2.ONE * ObjectivePointer.ARROW_EXTENT, Vector2.ONE * ObjectivePointer.ARROW_EXTENT * 2.0)
	check(hud.visible and not arrow_box.intersects(hud.get_global_rect()), "The quest card does not hide the arrow (%s)" % pointer.mark_position)
	check_eq(map.player_marker_position(), map.player_marker_position().round(), "The map pin sits on whole pixels")

	# Step 1: reach the desk in the A–E courtyard.
	await _go_to(locations.get_location_anchor(&"loc_courtyard_a_e"), Vector2.ZERO)
	check_eq(state.step_of(QUEST_ID), 2, "Reaching the courtyard desk advances the quest")
	check(hud.text.contains("chị An"), "HUD shows the talk step")
	check(pointer.target == an, "Step 2 guides to An herself")
	await _go_to(an, Vector2(0, 30))
	check_eq(pointer.shown, ObjectivePointer.Shown.NONE, "In front of An the [E] prompt replaces the !")
	var hinted := gameplay.interact_hints.shown_targets()
	check(hinted.has(_npc(&"npc_desk_staff").interactable), "Huy, near but not focused, gets a talk icon")
	check(not hinted.has(an.interactable), "An (focused and guided) gets no icon")

	# Step 2: An takes the letter, hands over the card and the map.
	await _go_to(an, Vector2(0, 30))
	await _talk("giấy báo nhập học", 5)  # 4 lines + the reply to the first (default) choice
	check(state.has_student_card and state.has_admission_letter, "An gives the card; the letter stays")
	check(state.has_flag(&"map_unlocked") and state.has_flag(&"letter_processed"), "Map unlocked and letter processed")
	check(not map.locked, "The map unlocks with the card")
	var notices: Array[String] = [toast.current()]
	while toast.pending() > 0 or notices.size() < 3:
		await ticks(10)
		if toast.current() != notices.back() and toast.current() != "":
			notices.append(toast.current())
		if not toast.visible:
			break
	check(notices.has("Nhận: Thẻ sinh viên"), "A notice for the card (%s)" % [notices])
	check(notices.has(Toast.MAP_UNLOCKED), "A notice that the map is available (%s)" % [notices])
	check_eq(state.step_of(QUEST_ID), 3, "The card step leads to the Tòa E photo")
	check(hud.text.contains("Tòa E"), "HUD shows the photo step")
	var door := locations.get_location_anchor(&"loc_toa_e_door")
	check(pointer.target == door, "Step 3 guides to the Tòa E entrance")
	await _test_photo(door)
	check_eq(state.step_of(QUEST_ID), 4, "The Tòa E photo leads to step 4")
	await _test_three_landmarks()
	check_eq(state.step_of(QUEST_ID), 5, "Three landmarks lead back to An")
	check(hud.text.contains("Quay lại gặp chị An"), "HUD shows the return step")
	check(pointer.target == an, "Step 5 guides to An")
	await _test_album(door)
	# Step 5: An gives the shirt.
	await _go_to(an, Vector2(0, 30))
	await _talk("ảnh", 2)
	check(state.items.has(&"item_uit_shirt"), "An gives the UIT shirt")
	check_eq(state.step_of(QUEST_ID), 6, "Step 6: wear it")
	check(hud.text.contains("nhấn I"), "HUD says how to open the bag")
	await ticks(2)
	check(pointer.target == null and not map.has_objective(), "Nothing to walk to for the EQUIP step")
	await _test_bag_and_chapter_end()
	check_eq(state.status_of(QUEST_ID), GameState.QuestStatus.COMPLETED, "Wearing the shirt completes Chapter 1")
	check(state.has_flag(&"chapter_1_completed"), "Chapter 1 flag set")
	check(hud.text.begins_with("Hoàn thành"), "HUD shows completion")
	await ticks(2)
	check(pointer.target == null and pointer.shown == ObjectivePointer.Shown.NONE, "No guidance once the quest is done")
	check(not map.has_objective(), "No map marker once the quest is done")

	await _go_to(an, Vector2(0, 30))
	await _talk("thoải mái", 1)
	check_eq(state.status_of(QUEST_ID), GameState.QuestStatus.COMPLETED, "Completed quest stays completed")
	await _go_to(_npc(&"npc_desk_staff"), Vector2(0, 30))
	await _talk("chị An", 2)


## Step 6 (VS5): the bag (I) lists the items; "Mặc" puts the shirt on, which ends the chapter.
func _test_bag_and_chapter_end() -> void:
	var state := gameplay.state
	var bag := main.get_node("HUD/BagScreen") as BagScreen
	var chapter := main.get_node("HUD/ChapterCompleteScreen") as ChapterCompleteScreen
	check(gameplay.bag_screen == bag and gameplay.chapter_screen == chapter, "GameplayRoot resolves the bag and the chapter screen")
	var toast := main.get_node("HUD/Toast") as Toast
	await _wait_toast_idle(toast)
	await _tap_key(KEY_I)
	check(bag.visible and gameplay.modes.current() == ModeController.Mode.MENU, "I opens the bag")
	var items := bag.get_node("%Items") as VBoxContainer
	check_eq(items.get_child_count(), 3, "Letter, card and shirt are in the bag")
	var shirt_row := state.items.find(&"item_uit_shirt")
	(items.get_child(shirt_row) as Control).grab_focus()
	await ticks(1)
	check_eq(bag.selected_item(), &"item_uit_shirt", "Focusing a row selects it")
	var action := bag.get_node("%Action") as UiMenuButton
	check(action.visible and action.text == BagScreen.WEAR and not action.disabled, "The shirt offers Mặc")
	check(not player.is_wearing_uniform(), "The player starts in the default clothes")
	var started := state.play_seconds
	check(started > 0.0, "Play time is counted (%s s)" % started)
	action.grab_focus()
	await tap_action(&"ui_accept")
	await ticks(2)
	check_eq(state.outfit, &"item_uit_shirt", "The shirt is worn")
	check(player.is_wearing_uniform(), "The player shows the uniform")
	check(not bag.visible and chapter.visible, "The bag closes and the chapter screen opens")
	check_eq(gameplay.modes.current(), ModeController.Mode.MENU, "The chapter screen holds the controls")
	check_eq((chapter.get_node("%Photos") as Label).text, "Ảnh: 4/6", "The screen counts the photos")
	check((chapter.get_node("%Time") as Label).text.begins_with("Thời gian: "), "and shows the play time")
	await tap_action(&"ui_accept")
	check(chapter.visible, "The key press that ended the chapter cannot close it at once")
	await create_timer(ChapterCompleteScreen.ARM_SECONDS + 0.1).timeout
	await tap_action(&"ui_accept")
	check(not chapter.visible and gameplay.modes.is_exploring(), "Tiếp tục khám phá returns to the campus")
	await _tap_key(KEY_I)
	check(bag.visible, "The bag opens again")
	check(action.text == BagScreen.WORN and action.disabled, "The shirt now shows Đang mặc (locked)")
	await _tap_key(KEY_ESCAPE)
	check(not bag.visible and gameplay.modes.is_exploring(), "Esc closes the bag")


## Takes a photo from where the player stands (C, E) and waits for the view to close.
func _shoot() -> void:
	await _tap_key(KEY_C)
	await tap_action(&"interact")
	await ticks(12)


## Step 4 (VS4): any three of five landmarks, with x/3 on the HUD; a repeat photo does not count.
func _test_three_landmarks() -> void:
	var state := gameplay.state
	var pointer := gameplay.objective_pointer
	var map := main.get_node("HUD/CampusMap") as CampusPixelMap
	check(hud.text.contains("Chụp ảnh 3 địa điểm (0/3)"), "HUD shows step 4 with its progress (%s)" % hud.text)
	check_eq(map.objective_count(), 5, "The map marks all five landmarks")
	var gate := locations.get_location_anchor(&"loc_gate_a_arrival")
	await _go_to(gate, Vector2.ZERO)
	gameplay.guidance.refresh()
	check(pointer.target == gate, "The ! points at the nearest landmark not yet photographed")
	await _shoot()
	check(hud.text.contains("(1/3)") and state.step_of(QUEST_ID) == 4, "One landmark: 1/3")
	check_eq(map.objective_count(), 4, "The photographed landmark leaves the map")
	check(pointer.target != gate, "The ! moves to another landmark")
	await _shoot()
	check(hud.text.contains("(1/3)"), "A repeat photo does not count")
	await _go_to(locations.get_location_anchor(&"loc_nha_an_door"), Vector2.ZERO)
	await _shoot()
	check(hud.text.contains("(2/3)"), "Two landmarks: 2/3")
	# Bình waits at the Canteen: one-level choice, no state change.
	var binh := _npc(&"npc_student_binh")
	var cafe := locations.get_location_anchor(&"loc_cafe_voi")
	check(binh.global_position.distance_to(cafe.global_position) <= 48.0, "Bình waits at the Canteen")
	await _go_to(binh, Vector2(0, 24))
	await _talk("Bình", 4)  # 3 lines + the reply to the first choice
	check_eq(state.step_of(QUEST_ID), 4, "Talking to Bình changes no quest step")
	await _go_to(cafe, Vector2.ZERO)
	await _shoot()


func _photo_result(photo: PhotoView) -> String:
	var label := photo.get_node("%Result") as Label
	return label.text if label.visible else ""


func _wait_toast_idle(toast: Toast) -> void:
	while toast.visible:
		await ticks(10)


## Step 3 (PD-035): C opens photo mode with the zoom locked at 1:1; a shot counts only near the landmark.
func _test_photo(door: Node2D) -> void:
	var photo := main.get_node("HUD/PhotoView") as PhotoView
	var camera := main.get_node("Camera2D") as PrototypeCamera
	var toast := main.get_node("HUD/Toast") as Toast
	var state := gameplay.state
	check(gameplay.photo_view == photo and gameplay.camera == camera, "GameplayRoot resolves the photo view and camera")
	# At the desk, far from every landmark: the shot fails and says why, and nothing is recorded.
	await _tap_key(KEY_C)
	check(photo.visible and gameplay.modes.current() == ModeController.Mode.PHOTO, "C opens photo mode")
	check(not player.controls_enabled and not gameplay.detector.enabled and not hud.visible, "Photo mode freezes the player and hides the tracker")
	await tap_action(&"interact")
	check(photo.visible and _photo_result(photo) == PhotoView.NOTHING, "Far away: '%s'" % _photo_result(photo))
	await _tap_key(KEY_C)
	check(not photo.visible and gameplay.modes.is_exploring(), "C closes photo mode")
	# In sight of the entrance but too far: come closer.
	await _go_to(door, Vector2(0, 150))
	await _tap_key(KEY_C)
	await tap_action(&"interact")
	check_eq(_photo_result(photo), PhotoView.TOO_FAR % "Lối vào Tòa E", "Too far: the view names the landmark")
	check_eq(state.count_of(QuestTracker.PHOTOGRAPHED, &"loc_toa_e_door"), 0, "Failed shots record nothing")
	check_eq(state.step_of(QUEST_ID), 3, "Failed shots do not advance the quest")
	await _tap_key(KEY_C)
	# At the entrance: debug zoom locked to 1:1 while photo mode is open, and the shot is valid.
	camera.set_zoom_level(2.0)
	await _go_to(door, Vector2.ZERO)
	await _wait_toast_idle(toast)
	await _tap_key(KEY_C)
	check(camera.zoom_locked and camera.zoom == Vector2.ONE, "Photo mode locks the zoom at 1:1")
	await _tap_key(KEY_EQUAL)
	check_eq(camera.zoom, Vector2.ONE, "Zoom keys do nothing in photo mode")
	await tap_action(&"interact")
	check(photo.is_flashing(), "A valid shot flashes")
	await ticks(12)
	check(not photo.visible and gameplay.modes.is_exploring(), "The view closes after the flash")
	check_eq(state.count_of(QuestTracker.PHOTOGRAPHED, &"loc_toa_e_door"), 1, "The photo is recorded once")
	check(gameplay.journal.has_photo(&"loc_toa_e_door"), "JournalSystem has the photo")
	check_eq(toast.current(), Toast.PHOTO_SAVED % "Lối vào Tòa E", "A notice names the album entry")
	check(not camera.zoom_locked, "The zoom unlocks after photo mode")
	await _tap_key(KEY_EQUAL)
	check(camera.zoom.x > 1.0, "The debug zoom works again")
	camera.set_zoom_level(1.0)


## The Sổ tay (J) shows the photo in the album; a second shot is not a new entry.
func _test_album(door: Node2D) -> void:
	var screen := main.get_node("HUD/JournalScreen") as JournalScreen
	var toast := main.get_node("HUD/Toast") as Toast
	var location := (door as LocationTrigger).location
	check(gameplay.journal_screen == screen, "GameplayRoot resolves the Sổ tay")
	await _tap_key(KEY_J)
	check(screen.visible and gameplay.modes.current() == ModeController.Mode.MENU, "J opens the Sổ tay")
	var first := (screen.get_node("%PlacesGrid") as GridContainer).get_child(0)
	check_eq((first.get_node("%Title") as Label).text, "Lối vào Tòa E", "The first album slot is the Tòa E entrance")
	check((first.get_node("%Check") as UiCheckMark).checked, "It is checked")
	check_eq((screen.get_node("%CardTitle") as Label).text, "Lối vào Tòa E", "The card shows it")
	check((screen.get_node("%CardImage") as TextureRect).texture == location.album_image, "The card shows the curated picture")
	check((screen.get_node("%CardNote") as Label).text.begins_with("(Hư cấu)"), "The note is marked as fiction")
	check_eq((screen.get_node("%Percent") as Label).text, "67%", "4 of 6 places")
	var grid := screen.get_node("%PlacesGrid") as GridContainer
	check_eq((grid.get_child(1).get_node("%Title") as Label).text, "Cổng A", "The gate slot is filled")
	check_eq((grid.get_child(2).get_node("%Title") as Label).text, "???", "Tòa B, not photographed, stays ???")
	await _tap_key(KEY_J)
	check(not screen.visible and gameplay.modes.is_exploring(), "J closes the Sổ tay")
	await _wait_toast_idle(toast)
	await _tap_key(KEY_C)
	await tap_action(&"interact")
	await ticks(12)
	check_eq(toast.current(), Toast.PHOTO_AGAIN, "A second photo says it is already in the album")
	check_eq(gameplay.journal.photo_count(), 4, "Still four album entries")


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
	await _go_to(checkpoint, Vector2(0, 14))

	# Student card (given by An): no dialogue at all, the barrier opens at once.
	await tap_action(&"interact")
	check(not box.visible and not gameplay.dialogue.is_active(), "Card: no dialogue box")
	check(dialogue_starts.is_empty(), "Card: no conversation started")
	check(barrier.is_open(), "Card: barrier opens at once")
	check(player.controls_enabled and gameplay.detector.enabled, "Card: player keeps control")
	check_eq(state.count_of(QuestTracker.TALKED_TO, &"npc_gate_guard"), 1, "Card: showing the card is not a conversation")
	await ticks(2)
	check(not _barrier_blocks_opening(), "Open barrier leaves the opening passable")

	# No papers: refused, barrier stays closed.
	barrier.close()
	state.has_student_card = false
	state.has_admission_letter = false
	await ticks(2)
	await _talk("thẻ sinh viên hoặc giấy báo", 2)
	await ticks(2)
	check(not barrier.is_open() and _barrier_blocks_opening(), "No papers: barrier stays closed")
	check_eq(state.status_of(QUEST_ID), GameState.QuestStatus.COMPLETED, "Gate checks leave the quest alone")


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


## PD-033: one overlay at a time. The map cannot open over a dialogue; an open map freezes the player and hides the
## quest tracker and the prompt, and closing it gives everything back.
func _test_modes() -> void:
	var map := main.get_node("HUD/CampusMap") as CampusPixelMap
	check(gameplay.campus_map == map, "GameplayRoot resolves the campus map")
	await _go_to(_npc(&"npc_desk_staff"), Vector2(0, 30))
	await tap_action(&"interact")
	check_eq(gameplay.modes.current(), ModeController.Mode.DIALOGUE, "Talking enters DIALOGUE")
	check(not hud.visible, "The quest tracker hides during a dialogue")
	await _tap_key(KEY_M)
	check(not map.visible, "M does not open the map over a dialogue")
	await _next_line()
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
