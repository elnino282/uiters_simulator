extends SceneTreeTest
## godot --headless --path game --script res://tests/inventory_system_test.gd
## Key items (PD-034) and quest-step rewards (PD-032): GameState items and story flags, InventorySystem
## rules and signals, QuestTracker auto-start and rewards, and the authored item data.


func run_tests() -> void:
	_test_state_items()
	_test_story_flags()
	_test_inventory()
	_test_auto_start()
	_test_rewards()
	_test_authored_items()
	_test_wear()


func _item(id: StringName) -> ItemDefinition:
	var item := ItemDefinition.new()
	item.item_id = id
	item.display_name = String(id)
	return item


func _test_state_items() -> void:
	var state := GameState.new()
	check_eq(state.items, [GameState.ADMISSION_LETTER] as Array[StringName], "A new game owns the admission letter only")
	check(state.has_admission_letter and not state.has_student_card, "Item flags follow the items")
	state.has_student_card = true
	check(state.items.has(GameState.STUDENT_CARD), "Setting the card flag adds the card item")
	state.has_student_card = true
	check_eq(state.items.count(GameState.STUDENT_CARD), 1, "Setting it twice adds it once")
	state.has_admission_letter = false
	check(not state.items.has(GameState.ADMISSION_LETTER) and not state.has_flag(&"has_admission_letter"), "Clearing the letter flag removes the item")
	var other := GameState.new()
	check(not other.has_student_card and other.has_admission_letter, "Each GameState has its own items")


func _test_story_flags() -> void:
	var state := GameState.new()
	check(GameState.is_known_flag(&"map_unlocked") and GameState.is_known_flag(&"has_student_card"), "Story and item flags are known")
	check(not GameState.is_known_flag(&"no_such_flag"), "Unknown flags are not known")
	check(not state.has_flag(&"map_unlocked"), "Story flags start unset")
	state.set_flag(&"map_unlocked")
	check(state.has_flag(&"map_unlocked") and state.flags.get(&"map_unlocked", false), "set_flag sets a story flag")
	state.set_flag(&"map_unlocked", false)
	check(not state.has_flag(&"map_unlocked"), "set_flag can clear it")
	expect_error("unknown story flag 'has_student_card'")
	state.set_flag(&"has_student_card")
	check(not state.has_student_card and not state.flags.has(&"has_student_card"), "Item flags cannot be set as story flags")


func _test_inventory() -> void:
	var state := GameState.new()
	var inventory := InventorySystem.new(state, [_item(GameState.ADMISSION_LETTER), _item(GameState.STUDENT_CARD)] as Array[ItemDefinition])
	var added := record(inventory.item_added)
	var removed := record(inventory.item_removed)
	check_eq(inventory.definition(GameState.STUDENT_CARD).item_id, GameState.STUDENT_CARD, "Definitions by id")
	check(inventory.definition(&"item_missing") == null, "Unknown definition is null")
	check(inventory.has_item(GameState.ADMISSION_LETTER), "has_item reads GameState")
	check(inventory.give(GameState.STUDENT_CARD), "Giving a new item changes the bag")
	check(state.has_student_card, "The card is in GameState")
	check(not inventory.give(GameState.STUDENT_CARD), "Giving an owned item changes nothing")
	expect_error("unknown item 'item_missing'")
	check(not inventory.give(&"item_missing"), "Unknown items are refused")
	check_eq(added, [[GameState.STUDENT_CARD]], "item_added once, with the id")
	check(inventory.take(GameState.ADMISSION_LETTER), "Taking an owned item")
	check(not inventory.take(GameState.ADMISSION_LETTER), "Taking a missing item changes nothing")
	check_eq(removed, [[GameState.ADMISSION_LETTER]], "item_removed once, with the id")
	check_eq(state.items, [GameState.STUDENT_CARD] as Array[StringName], "Bag holds the card only")


func _quest(auto: bool) -> QuestDefinition:
	var quest := QuestDefinition.new()
	quest.quest_id = &"quest_auto"
	quest.giver_id = &"npc_giver"
	quest.auto_start = auto
	var objective := QuestObjective.new()
	objective.kind = QuestObjective.Kind.TALK_TO
	objective.target_id = &"npc_giver"
	objective.description = "Talk"
	quest.objectives.append(objective)
	return quest


func _test_auto_start() -> void:
	var state := GameState.new()
	var auto := _quest(true)
	var manual := _quest(false)
	manual.quest_id = &"quest_manual"
	var tracker := QuestTracker.new(state, [auto, manual] as Array[QuestDefinition])
	var started := record(tracker.quest_started)
	check_eq(state.status_of(auto.quest_id), GameState.QuestStatus.NOT_STARTED, "Nothing starts before start_auto_quests")
	tracker.start_auto_quests()
	check_eq(started, [[auto]], "Only the auto_start quest starts")
	check_eq(state.step_of(auto.quest_id), 0, "Auto-started quest is at step 0")
	tracker.start_auto_quests()
	check_eq(started.size(), 1, "Calling it again does not restart")
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	check_eq(state.status_of(auto.quest_id), GameState.QuestStatus.COMPLETED, "The giver talk satisfies step 0 of the running quest")
	check_eq(state.status_of(manual.quest_id), GameState.QuestStatus.ACTIVE, "The same talk starts the manual quest")


func _test_rewards() -> void:
	var state := GameState.new()
	var inventory := InventorySystem.new(state, [_item(GameState.ADMISSION_LETTER), _item(GameState.STUDENT_CARD)] as Array[ItemDefinition])
	var quest := _quest(true)
	var first := quest.objectives[0]
	first.take_items = [GameState.ADMISSION_LETTER] as Array[StringName]
	first.give_items = [GameState.STUDENT_CARD] as Array[StringName]
	first.set_flags = [&"map_unlocked", &"letter_processed"] as Array[StringName]
	var second := QuestObjective.new()
	second.kind = QuestObjective.Kind.VISIT
	second.target_id = &"loc_place"
	second.description = "Visit"
	quest.objectives.append(second)
	var tracker := QuestTracker.new(state, [quest] as Array[QuestDefinition], inventory)
	var seen_at_update: Array = []
	tracker.quest_updated.connect(func(_q: QuestDefinition, _s: int) -> void:
		seen_at_update.append(state.has_student_card and state.has_flag(&"map_unlocked")))
	tracker.start_auto_quests()
	check(not state.has_student_card and not state.has_flag(&"map_unlocked"), "No rewards before the step completes")
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	check(state.has_student_card and not state.has_admission_letter, "Step rewards: card given, letter taken")
	check(state.has_flag(&"map_unlocked") and state.has_flag(&"letter_processed"), "Step rewards: flags set")
	check_eq(seen_at_update, [true], "Rewards are applied before quest_updated")
	tracker.record_event(QuestTracker.VISITED, &"loc_place")
	check_eq(state.status_of(quest.quest_id), GameState.QuestStatus.COMPLETED, "A step without rewards still completes")
	# Without an InventorySystem, flag rewards still apply (item rewards log an authoring error).
	var bare_state := GameState.new()
	var flags_only := _quest(true)
	flags_only.objectives[0].set_flags = [&"map_unlocked"] as Array[StringName]
	var bare := QuestTracker.new(bare_state, [flags_only] as Array[QuestDefinition])
	bare.start_auto_quests()
	bare.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	check(bare_state.has_flag(&"map_unlocked"), "Flag rewards need no inventory")


func _test_authored_items() -> void:
	var ids := {}
	for file in DirAccess.get_files_at("res://data/items"):
		if not file.ends_with(".tres"):
			continue
		var resource := load("res://data/items/" + file)
		if resource is ItemCatalog:
			continue
		var item := resource as ItemDefinition
		check(item != null, "Loads as ItemDefinition: " + file)
		if item == null:
			continue
		check(String(item.item_id).begins_with("item_") and String(item.item_id) == file.get_basename(), "Item id matches file: " + file)
		check(not item.display_name.is_empty() and not item.description.is_empty(), "Item has a name and description: " + file)
		ids[item.item_id] = true
	check(ids.has(GameState.ADMISSION_LETTER) and ids.has(GameState.STUDENT_CARD), "Letter and card are authored")
	for file in DirAccess.get_files_at("res://data/quests"):
		var quest := load("res://data/quests/" + file) as QuestDefinition
		if quest == null:
			continue
		for objective in quest.objectives:
			for item_id in objective.take_items + objective.give_items:
				check(ids.has(item_id), "Reward item exists: %s in %s" % [item_id, file])
			for flag in objective.set_flags:
				check(GameState.STORY_FLAGS.has(flag), "Reward flag is a story flag: %s in %s" % [flag, file])
	var game := load("res://scenes/main/game.tscn") as PackedScene
	var gameplay := game.instantiate()
	var root := gameplay.get_node("Gameplay") as GameplayRoot
	# PD-079: the root reads the shared ItemCatalog unless its own list is set.
	var root_items: Array[ItemDefinition] = root.items if not root.items.is_empty() else root.item_catalog.items
	var wired := {}
	for item in root_items:
		wired[item.item_id] = true
	check_eq(wired.size(), ids.size(), "GameplayRoot knows every authored item")
	var catalog := load("res://data/items/item_catalog.tres") as ItemCatalog
	check(catalog != null and catalog.items.all(func(i: ItemDefinition) -> bool: return ids.has(i.item_id)),
			"The ItemCatalog lists only authored items")
	gameplay.free()


## VS5: only an owned wearable item can be put on; EQUIP steps listen for EQUIPPED.
func _test_wear() -> void:
	var state := GameState.new()
	var shirt := _item(&"item_shirt")
	shirt.wearable = true
	var inventory := InventorySystem.new(state, [_item(GameState.STUDENT_CARD), shirt] as Array[ItemDefinition])
	var changes := record(inventory.outfit_changed)
	check_eq(state.outfit, &"", "A new game wears the starting clothes")
	check(not inventory.wear(&"item_shirt"), "A shirt not owned cannot be worn")
	inventory.give(GameState.STUDENT_CARD)
	check(not inventory.wear(GameState.STUDENT_CARD), "A card is not wearable")
	inventory.give(&"item_shirt")
	check(inventory.wear(&"item_shirt") and inventory.is_worn(&"item_shirt"), "An owned shirt can be worn")
	check(not inventory.wear(&"item_shirt"), "Wearing it again changes nothing")
	check_eq(changes, [[&"item_shirt"]], "outfit_changed once, with the id")
	var quest := QuestDefinition.new()
	quest.quest_id = &"quest_wear"
	quest.auto_start = true
	var step := QuestObjective.new()
	step.kind = QuestObjective.Kind.EQUIP
	step.target_id = &"item_shirt"
	step.description = "Wear"
	quest.objectives.append(step)
	var tracker := QuestTracker.new(state, [quest] as Array[QuestDefinition])
	tracker.start_auto_quests()
	tracker.record_event(QuestTracker.EQUIPPED, &"item_other")
	check_eq(state.status_of(quest.quest_id), GameState.QuestStatus.ACTIVE, "Another item does not count")
	tracker.record_event(QuestTracker.EQUIPPED, &"item_shirt")
	check_eq(state.status_of(quest.quest_id), GameState.QuestStatus.COMPLETED, "EQUIPPED completes the EQUIP step")
	var authored := load("res://data/items/item_uit_shirt.tres") as ItemDefinition
	check(authored != null and authored.wearable, "The UIT shirt is wearable")
	check(not (load("res://data/items/item_student_card.tres") as ItemDefinition).wearable, "The card is not")
