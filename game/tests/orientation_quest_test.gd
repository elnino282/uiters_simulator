extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/orientation_quest_test.gd
## G5, GDD §2a: the whole first quest "Trở thành Uiter" offline in the shell, through the interact action. After the
## gate check the guidance points at the Tòa A door; E on it goes inside, where the "!" is over An. An takes the
## admission letter and gives the student card, and the lanyard shows on the player at once. Other buildings and games
## are locked during this step, and the reminder leaves the quest arrow pointing to the card desk. Huy unlocks the UIT polo
## and freshman cap. The arrow leads to the piano until a song finishes. Opening and closing the song menu keeps the
## objective in place. After the song and piano close, An asks "Thử 3 cú ném" or "Tiếp tục khám phá" on a card, and the
## first answer leads the arrow out to the shootout court (owner review item 2). E on the way out returns to the campus at the
## door, and the card now opens the gate with no conversation.

const QUEST_ID := &"quest_orientation_day"
const TEST_SETTINGS := "user://test_orientation_quest_settings.cfg"

var game: GameShell
var gameplay: GameplayRoot
var box: DialogueBox
var prompt: InteractionPrompt
var hud: QuestHud
var toast: Toast


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	game = (load("res://scenes/main/game.tscn") as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	current_scene = game
	await ticks(3)
	gameplay = game.gameplay
	box = game.get_node("HUD/DialogueBox") as DialogueBox
	prompt = game.get_node("HUD/InteractionPrompt") as InteractionPrompt
	hud = game.get_node("HUD/QuestHud") as QuestHud
	toast = game.get_node("HUD/Toast") as Toast
	_test_data()
	await _test_chain()
	check(true, "Ran to the end")
	game.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _test_data() -> void:
	var quest := gameplay.quest_tracker.quests()[0]
	check_eq(quest.objectives.map(func(o: QuestObjective) -> StringName: return o.target_id),
			[&"npc_gate_guard", &"npc_guide_an", &"npc_desk_staff", &"loc_toa_a_piano"], "Gate, An, Huy, the piano")
	check_eq(quest.objectives[3].kind, QuestObjective.Kind.VISIT, "The finished song uses the existing quest progress event")
	check_eq(quest.objectives.map(func(o: QuestObjective) -> StringName: return o.level()),
			[&"level_campus", &"level_toa_a", &"level_toa_a", &"level_toa_a"], "The card, polo and piano steps are inside Tòa A")
	check_eq(quest.objectives[1].give_items, [GameState.STUDENT_CARD] as Array[StringName], "An gives the student card")
	check_eq(quest.objectives[1].take_items, [GameState.ADMISSION_LETTER] as Array[StringName], "and keeps the letter")
	check_eq(quest.objectives[2].give_items, [&"item_uit_shirt", &"item_freshman_cap"] as Array[StringName], "Huy gives the polo and the cap")
	check_eq(gameplay.inventory.definition(&"item_uit_shirt").avatar_option, &"uit_polo", "The shirt unlocks the UIT polo")
	check_eq(gameplay.inventory.definition(&"item_freshman_cap").avatar_option, &"freshman_cap", "The cap unlocks the freshman cap")


func _input_unlocked() -> void:
	while box.is_input_locked():
		await ticks(1)


## Plays a whole conversation with E: finishes typing, takes the first choice, and moves on until the box closes.
func _talk_through() -> void:
	await _after_dialogue()
	await tap_action(&"interact")
	var guard := 0
	while box.visible and guard < 40:
		guard += 1
		await _input_unlocked()
		if box.is_typing():
			await tap_action(&"interact")
			await _input_unlocked()
		await ticks(1)
		await tap_action(&"interact")
		await ticks(2)


## E interacts again only GameplayRoot.REOPEN_DELAY after a dialogue closed (GF-09).
func _after_dialogue() -> void:
	await create_timer(GameplayRoot.REOPEN_DELAY).timeout


func _stand(at: Vector2) -> void:
	gameplay.player.global_position = at
	await ticks(6)


func _use_door(door: LevelExit) -> void:
	var text := door.prompt
	await _stand(door.global_position + Vector2(0, 14))
	check(prompt.visible and prompt.text.contains(text), "The prompt offers '%s'" % text)
	var loads := record(game.level_host.level_loaded)
	await _after_dialogue()
	await tap_action(&"interact")
	await ticks(4)
	if game.scene_transition.is_playing():
		await game.scene_transition.transition_finished
	check_eq(loads.size(), 1, "E on '%s' changes the level" % text)


func _npc(id: StringName) -> NPC:
	for npc in gameplay.npcs.get_children():
		if npc is NPC and (npc as NPC).npc_id() == id:
			return npc
	return null


func _test_card_reminder(campus: LevelFacade) -> void:
	var reminder := gameplay.student_card_reminder
	var pointer := gameplay.objective_pointer
	var route := pointer.route.duplicate()
	var blocked_door := campus.exit_to(&"level_toa_b_g")
	await _stand(blocked_door.global_position + Vector2(0, 14))
	check(gameplay.detector.focus == blocked_door, "The player can walk to Tòa B before getting a card")
	await _after_dialogue()
	await tap_action(&"interact")
	check(game.level_host.facade() == campus, "The Tòa B door keeps the player on campus until they get a card")
	check(reminder.visible and reminder.text() == GameplayRoot.CARD_REQUIRED_TEXT, "The door shows the student-card reminder")
	check(gameplay.modes.is_exploring() and gameplay.player.controls_enabled, "The reminder leaves movement available")
	check(pointer.target == campus.exits[0] and pointer.route == route, "The existing arrow still guides the player to Tòa A")
	(reminder.get_node("%Decline") as Button).pressed.emit()
	check(not reminder.visible, "Đóng dismisses the reminder")

	var court := campus.minigame_entries[0]
	court.minigame_requested.emit(court.game_id, court.court_id)
	check(reminder.visible and gameplay.modes.is_exploring(), "A minigame request shows the reminder instead of opening a menu")
	game.hud.sync_touch_ui(true, false)
	game.apply_safe_area({"left": 24.0, "top": 12.0})
	await ticks(2)
	var close := reminder.get_node("%Decline") as Button
	check(not (reminder.get_node("%Accept") as Button).visible, "The reminder has no separate directions button")
	check(close.visible and close.text == InviteCard.CLOSE and close.size.y >= 44.0, "Đóng has a full-height mobile button")
	check(reminder.get_global_rect().position.y >= hud.get_global_rect().end.y and reminder.position.x >= 32.0,
			"The reminder fits below the quest and inside the cutout inset")
	var emulate_mouse := Input.emulate_mouse_from_touch
	Input.emulate_mouse_from_touch = true
	for pressed: bool in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.pressed = pressed
		tap.position = root.get_final_transform() * close.get_global_rect().get_center()
		Input.parse_input_event(tap)
		await ticks(2)
	Input.emulate_mouse_from_touch = emulate_mouse
	TouchSettings.reset_session_touch()
	game.hud.sync_touch_ui(false, false)
	check(not reminder.visible and pointer.target == campus.exits[0] and pointer.route == route,
			"Tapping Đóng hides the reminder and leaves the quest arrow active")


func _test_chain() -> void:
	var state := gameplay.state
	var campus := game.level_host.facade()
	var door := campus.exits[0]
	# Step 0 is played through in gameplay_loop_test; here its event comes straight from the dialogue's end.
	gameplay._on_dialogue_finished(&"npc_gate_guard")
	await ticks(2)
	check_eq(state.step_of(QUEST_ID), 1, "After the gate the card step is current")
	check(gameplay.objective_pointer.target == door, "The guidance points at the Tòa A door")
	check(hud.text.contains("Vào tòa A nhận thẻ sinh viên"), "HUD: Vào tòa A nhận thẻ sinh viên")
	await _test_card_reminder(campus)

	await _use_door(door)
	var inside := game.level_host.facade()
	check(inside.level_id == &"level_toa_a" and gameplay.player == inside.player, "The player is inside Tòa A")
	var an := _npc(&"npc_guide_an")
	var huy := _npc(&"npc_desk_staff")
	check(an != null and huy != null, "An and Huy stand at the counter")
	await ticks(2)
	check(gameplay.objective_pointer.target == an, "The guidance points at An")
	var stairs := inside.exit_to(&"level_toa_a_f2")
	stairs.exit_requested.emit(stairs.target_level, stairs.target_spawn)
	check(gameplay.student_card_reminder.visible and game.level_host.facade() == inside, "The floor above the desk also needs the card")
	check(gameplay.allow_student_activity(&"level_campus"), "The way back outdoors stays available")
	var doll := gameplay.player.paperdoll()
	check(not doll.look.lanyard, "No lanyard before the card")

	await _stand(an.global_position + Vector2(0, 30))
	check(prompt.visible and prompt.text.contains("An"), "In front of the counter the prompt names An")
	await _talk_through()
	check(state.has_student_card and not state.has_admission_letter, "An takes the letter and gives the card")
	check(not gameplay.student_card_reminder.visible and gameplay.allow_student_activity(stairs.target_level), "An's card unlocks the other floors immediately")
	check_eq(state.step_of(QUEST_ID), 2, "The polo step is current")
	check(doll.look.lanyard and doll.layer_texture(&"lanyard") != null, "The lanyard shows on the player at once")
	check(toast.current() == Toast.ITEM_FORMAT % "Thẻ sinh viên" or toast.pending() > 0, "A notice names the card")
	check(gameplay.objective_pointer.target == huy, "The guidance moves to Huy")
	check(hud.text.contains("Nhận áo polo UIT ở quầy"), "HUD: Nhận áo polo UIT ở quầy")

	await _stand(huy.global_position + Vector2(0, 30))
	check(prompt.visible and prompt.text.contains("Huy"), "The prompt names Huy")
	var before_reward := doll.look.duplicate_look()
	await _talk_through()
	check(state.items.has(&"item_uit_shirt") and state.items.has(&"item_freshman_cap"), "Huy gives the polo and the cap")
	# ONB-03: the clothes show in the reward box, whose Mặc ngay puts both on.
	await ticks(2)
	var reward := game.reward_dialog
	check(reward.visible and gameplay.modes.current() == ModeController.Mode.MENU, "The polo and the cap show in the reward box")
	check(reward.find_child("Item_item_uit_shirt", true, false) != null and reward.find_child("Item_item_freshman_cap", true, false) != null,
			"with both of them")
	var wear := reward.find_child("WearNow", true, false) as Button
	check(wear.visible and wear.text == RewardDialog.WEAR_TEXT, "and Mặc ngay")
	check_eq((reward.find_child("Line", true, false) as Label).text, RewardDialog.QUEST_LINE_FORMAT % 2, "No milestone line: two new items")
	var panel := (reward.find_child("Panel", true, false) as Control).get_global_rect()
	check(Rect2(8, 8, 624, 344).encloses(panel), "The box with three buttons stays in the safe margin (%s)" % panel)
	check(doll.look.equals(before_reward), "The outfit stays the same while the reward box is open")
	wear.pressed.emit()
	await ticks(1)
	check(not reward.visible and gameplay.modes.is_exploring(), "Mặc ngay closes the box")
	check(doll.look.get_id(&"accessory") == &"freshman_cap" and doll.look.get_id(&"top") == &"uit_polo", "and the player wears the cap with the polo")
	check(doll.look.lanyard, "The lanyard stays on")
	# The last step walks the player to the first thing to play: the piano in this lobby.
	var piano := inside.minigame_entries[0]
	var spot := inside.locations.get_location_anchor(&"loc_toa_a_piano")
	check(state.status_of(QUEST_ID) == GameState.QuestStatus.ACTIVE and state.step_of(QUEST_ID) == 3, "After Huy the piano step is current")
	check(spot != null and gameplay.objective_pointer.target == spot, "The guidance points at the spot in front of the piano")
	check(gameplay.objective_pointer.shown != ObjectivePointer.Shown.NONE, "A visible marker guides the player after Huy")
	check(hud.text.contains("Chơi một bài piano ở sảnh Tòa A"), "HUD asks the player to finish a song")
	check(not gameplay.play_spots.touring, "The tour of the play spots waits for the quest")
	var reported := record(gameplay.quest_event)
	await _stand(spot.global_position + Vector2(18, 30))
	var offer := gameplay.offer_card
	await _stand(spot.global_position)
	check(state.status_of(QUEST_ID) == GameState.QuestStatus.ACTIVE and reported.is_empty(),
			"Reaching the piano keeps the quest active and sends no completion to the server")
	var nothing_opened := true
	for i in 30:
		nothing_opened = nothing_opened and not box.visible and not offer.visible and gameplay.modes.is_exploring()
		await ticks(10)
	check(nothing_opened, "Nothing opens at the piano for 5 seconds")
	check(prompt.visible and prompt.text.contains(piano.prompt), "There the prompt offers the piano")
	await tap_action(&"interact")
	await ticks(2)
	check(game.minigames.piano.is_open() and gameplay.modes.current() == ModeController.Mode.MINIGAME, "E opens the piano at once")
	game.minigames.piano.close()
	await ticks(2)
	check(not offer.visible and state.status_of(QUEST_ID) == GameState.QuestStatus.ACTIVE, "Closing the song list leaves the quest active")
	check(gameplay.objective_pointer.target == spot and reported.is_empty(), "The piano is still the target")
	await tap_action(&"interact")
	await tap_action(&"ui_accept")
	await ticks(2)
	var song := game.minigames.piano.screen as PianoScreen
	check(song != null, "A full piano song starts")
	if song == null:
		return
	song._finish()
	await ticks(2)
	check(game.minigames.piano.screen is PianoResult and not offer.visible, "An's question waits while the result is open")
	check_eq(reported, [[QuestTracker.VISITED, GameplayRoot.ORIENTATION_PIANO_TARGET]], "A completed song sends the existing progress event once")
	check(state.status_of(QUEST_ID) == GameState.QuestStatus.COMPLETED, "A completed song finishes the quest")
	game.minigames.piano.close()
	await ticks(2)
	check(gameplay.play_spots.touring and gameplay.play_spots.court_pending(), "The tour starts with the shootout court first")
	check(gameplay.objective_pointer.target == inside.exit_to(PlaySpots.COURT_LEVEL), "The arrow now points at the door out towards the court")
	check(hud.text.begins_with("Hoàn thành"), "HUD shows completion")
	check(offer.visible and gameplay.modes.is_exploring() and not box.visible, "Closing the finished song brings An's question")
	check(offer.text().contains("Ra thử vài cú ném") and (offer.get_node("%Accept") as Button).text == "Thử 3 cú ném"
			and (offer.get_node("%Decline") as Button).text == "Tiếp tục khám phá", "with An's line and the two answers")
	check(offer.get_global_rect().size.x <= 250.0 and Rect2(8, 8, 624, 344).encloses(offer.get_global_rect()),
			"The card stays narrow, inside the safe margin (%s)" % offer.get_global_rect())
	await tap_action(&"move_left")
	check(gameplay.player.controls_enabled, "The player keeps walking under it")
	(offer.get_node("%Accept") as Button).pressed.emit()
	check(not offer.visible and gameplay.play_spots.court_first, "\"Thử 3 cú ném\" closes the card and keeps the court first")
	await _stand(spot.global_position)
	await ticks(2)
	# The piano, where the player stands, is seen; the arrow still leads out towards the court.
	check(gameplay.play_spots.is_seen(piano), "The tour counts the piano as seen")
	check(gameplay.objective_pointer.target == inside.exits[0], "Inside Tòa A the arrow points at the door out")
	# The notices held during the dialogues (ONB-03) all show now, one after another.
	var notices := PackedStringArray()
	for i in 120:
		if toast.visible and not notices.has(toast.current()):
			notices.append(toast.current())
		await ticks(10)
		if not toast.visible and toast.pending() == 0:
			break
	check(notices.has(Toast.ITEM_FORMAT % "Mũ tân sinh viên"), "A notice names the freshman cap (%s)" % [notices])
	check(notices.has(Toast.PLAY_SPOTS), "A notice says the map marks the play spots (%s)" % [notices])
	check(notices.has(gameplay.court_offer.lines[1].choices[0].reply[0]), "and one gives An's answer to Thử 3 cú ném (%s)" % [notices])
	await _stand(huy.global_position + Vector2(0, 30))
	await _talk_through()
	check(state.status_of(QUEST_ID) == GameState.QuestStatus.COMPLETED, "Talking to Huy again changes nothing")

	await _use_door(inside.exits[0])
	var outside := game.level_host.facade()
	check(outside == campus and gameplay.player == campus.player, "Back on the campus")
	check(campus.player.global_position.distance_to(door.global_position) <= 30.0, "standing at the Tòa A door")
	check(campus.player.paperdoll().look.lanyard and campus.player.paperdoll().look.get_id(&"top") == &"uit_polo", "The campus player wears the lanyard and polo too")
	check_eq(campus.gate.outcome(), GateCheckpoint.Outcome.PASS, "The card now opens the gate")
	var next := gameplay.objective_pointer.target as Interactable
	check(next is MinigameEntry and (next as MinigameEntry).court_id == PlaySpots.COURT and campus.play_spots.has(next),
			"On the campus the guidance points at the shootout court")
	check_eq(campus.campus_map.play_spot_count(), campus.play_spots.size(), "The map marks every play spot of the campus")
	await _stand(next.global_position + Vector2(0, 14))
	check(gameplay.objective_pointer.target != next and gameplay.play_spots.is_seen(next), "Standing at it is enough: the guidance moves on")
	await _use_door(campus.exit_to(&"level_toa_b_g"))
	check_eq(game.level_host.facade().level_id, &"level_toa_b_g", "The same Tòa B door opens once the card is owned")
