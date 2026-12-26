extends SceneTreeTest
## godot --headless --path game --script res://tests/quest_tracker_test.gd
## QuestTracker/GameState rules, emitted signals, and integrity of the authored quests
## (every target refers to an existing NPC or location id).


func run_tests() -> void:
	_test_flow()
	_test_any_game()
	_test_dialogue_overrides()
	_test_authored_quests()


func _dialogue(id: StringName) -> DialogueData:
	var data := DialogueData.new()
	data.dialogue_id = id
	var line := DialogueLine.new()
	line.speaker = "S"
	line.text = String(id)
	data.lines.append(line)
	return data


func _objective(kind: QuestObjective.Kind, target: StringName, dialogue: DialogueData = null) -> QuestObjective:
	var objective := QuestObjective.new()
	objective.kind = kind
	objective.target_id = target
	objective.description = String(target)
	objective.dialogue = dialogue
	return objective


func _quest() -> QuestDefinition:
	var quest := QuestDefinition.new()
	quest.quest_id = &"quest_test"
	quest.title = "Test"
	quest.giver_id = &"npc_giver"
	quest.offer_dialogue = _dialogue(&"offer")
	quest.completed_dialogue = _dialogue(&"done")
	quest.objectives.append(_objective(QuestObjective.Kind.VISIT, &"loc_place"))
	quest.objectives.append(_objective(QuestObjective.Kind.TALK_TO, &"npc_friend", _dialogue(&"friend_quest")))
	quest.objectives.append(_objective(QuestObjective.Kind.TALK_TO, &"npc_giver", _dialogue(&"giver_return")))
	return quest


func _test_flow() -> void:
	var state := GameState.new()
	var quest := _quest()
	var tracker := QuestTracker.new(state, [quest] as Array[QuestDefinition])
	var started := record(tracker.quest_started)
	var updated := record(tracker.quest_updated)
	var completed := record(tracker.quest_completed)
	check_eq(state.status_of(quest.quest_id), GameState.QuestStatus.NOT_STARTED, "Starts not started")
	tracker.record_event(QuestTracker.VISITED, &"loc_place")
	check_eq(state.status_of(quest.quest_id), GameState.QuestStatus.NOT_STARTED, "Events before start do not count")
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_friend")
	check(started.is_empty(), "Talking to a non-giver does not start the quest")
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	check_eq(started.size(), 1, "Talking to the giver starts the quest")
	check_eq(state.step_of(quest.quest_id), 0, "Starting event does not also satisfy step 0")
	check_eq(tracker.current_objective(quest).target_id, &"loc_place", "First objective is current")
	tracker.record_event(QuestTracker.TALKED_TO, &"loc_place")
	check_eq(state.step_of(quest.quest_id), 0, "Wrong event kind for a VISIT objective is ignored")
	tracker.record_event(QuestTracker.VISITED, &"loc_place")
	check_eq(updated.size(), 1, "VISIT advances")
	check_eq(updated[0][1], 1, "quest_updated reports the new step")
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	check_eq(state.step_of(quest.quest_id), 1, "Out-of-order talk does not skip a step")
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_friend")
	check_eq(state.step_of(quest.quest_id), 2, "TALK_TO advances")
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	check_eq(completed.size(), 1, "Final objective completes the quest")
	check_eq(state.status_of(quest.quest_id), GameState.QuestStatus.COMPLETED, "Status completed")
	check(tracker.current_objective(quest) == null, "No current objective once completed")
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	check_eq(completed.size() + started.size(), 2, "Completed quests do not restart or re-complete")
	check_eq(state.count_of(QuestTracker.TALKED_TO, &"npc_giver"), 4, "GameState counts every event")


## PX-09: a step that accepts any game ends with a game played, or when the server's progress is past it.
func _test_any_game() -> void:
	var quest := _quest()
	quest.objectives[0].any_game = true
	quest.auto_start = true
	var state := GameState.new()
	var tracker := QuestTracker.new(state, [quest] as Array[QuestDefinition])
	tracker.start_auto_quests()
	check(tracker.record_event(QuestTracker.PLAYED, &"") and state.step_of(quest.quest_id) == 1, "A game played ends the step that accepts any")
	check(not tracker.record_event(QuestTracker.PLAYED, &"") and state.step_of(quest.quest_id) == 1, "and no other step")
	var saved := GameState.new()
	saved.quest_status[quest.quest_id] = GameState.QuestStatus.ACTIVE
	saved.quest_step[quest.quest_id] = 2
	tracker.follow_played(saved)
	check_eq(state.step_of(quest.quest_id), 1, "The server being past a talk ends nothing here")
	state.quest_step[quest.quest_id] = 0
	saved.quest_step[quest.quest_id] = 0
	tracker.follow_played(saved)
	check_eq(state.step_of(quest.quest_id), 0, "The server at the same step ends nothing")
	var updated := record(tracker.quest_updated)
	saved.quest_step[quest.quest_id] = 1
	tracker.follow_played(saved)
	check(state.step_of(quest.quest_id) == 1 and updated.size() == 1, "The server past it ends it here, with the signal")
	state.quest_step[quest.quest_id] = 0
	check(tracker.record_event(QuestTracker.VISITED, &"loc_place") and state.step_of(quest.quest_id) == 1, "Its own target still counts")


func _test_dialogue_overrides() -> void:
	var state := GameState.new()
	var quest := _quest()
	var tracker := QuestTracker.new(state, [quest] as Array[QuestDefinition])
	check_eq(tracker.dialogue_for(&"npc_giver").dialogue_id, &"offer", "Giver offers before start")
	check(tracker.dialogue_for(&"npc_friend") == null, "Others use their default before start")
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	check(tracker.dialogue_for(&"npc_giver") == null, "Giver falls back to default while the quest points elsewhere")
	tracker.record_event(QuestTracker.VISITED, &"loc_place")
	check_eq(tracker.dialogue_for(&"npc_friend").dialogue_id, &"friend_quest", "Current TALK_TO target gets objective lines")
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_friend")
	check_eq(tracker.dialogue_for(&"npc_giver").dialogue_id, &"giver_return", "Return objective lines")
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_giver")
	check_eq(tracker.dialogue_for(&"npc_giver").dialogue_id, &"done", "Completed lines after the quest")


func _test_authored_quests() -> void:
	var npc_ids := {}
	for file in DirAccess.get_files_at("res://data/npcs"):
		var npc := load("res://data/npcs/" + file) as NPCDefinition
		if npc == null:
			continue
		check(String(npc.npc_id).begins_with("npc_") and String(npc.npc_id) == file.get_basename(), "NPC id matches file: " + file)
		check(not npc_ids.has(npc.npc_id), "Unique NPC id: " + file)
		check(npc.dialogue != null and not npc.display_name.is_empty(), "NPC has name and default dialogue: " + file)
		npc_ids[npc.npc_id] = true
	var location_ids := {}
	for file in DirAccess.get_files_at("res://data/locations"):
		var location := load("res://data/locations/" + file) as CampusLocation
		if location != null and String(location.location_id).begins_with("loc_"):
			check(not location.placement_verified, "New game locations stay provisional: " + file)
			location_ids[location.location_id] = true
	var item_ids := {}
	for file in DirAccess.get_files_at("res://data/items"):
		if file.ends_with(".tres"):
			item_ids[StringName(file.get_basename())] = true
	var levels := {}
	for file in DirAccess.get_files_at("res://data/levels"):
		var level := load("res://data/levels/" + file) as LevelDefinition
		if level != null:
			check(String(level.level_id) == file.get_basename() and level.scene != null, "Level id matches file and has a scene: " + file)
			levels[level.level_id] = level
	var quest_ids := {}
	for file in DirAccess.get_files_at("res://data/quests"):
		var quest := load("res://data/quests/" + file) as QuestDefinition
		check(quest != null, "Loads as QuestDefinition: " + file)
		if quest == null:
			continue
		check(String(quest.quest_id) == file.get_basename() and not quest_ids.has(quest.quest_id), "Unique quest id matches file: " + file)
		quest_ids[quest.quest_id] = true
		check(npc_ids.has(quest.giver_id), "Quest giver exists: " + file)
		check(quest.auto_start or quest.offer_dialogue != null, "Quest has an offer unless it starts by itself: " + file)
		check(not quest.objectives.is_empty(), "Quest has objectives: " + file)
		for objective in quest.objectives:
			var known := npc_ids if objective.kind == QuestObjective.Kind.TALK_TO else location_ids
			if objective.kind == QuestObjective.Kind.EQUIP:
				known = item_ids
			for target in objective.targets():
				check(known.has(target), "Objective target exists: %s in %s" % [target, file])
			check(objective.required_count >= 1 and objective.required_count <= objective.targets().size(), "Required count fits the targets: " + file)
			check(not objective.description.is_empty(), "Objective has a description: " + file)
			check(levels.has(objective.level()), "Objective level exists: %s in %s" % [objective.level(), file])
			if objective.level() != QuestObjective.CAMPUS and objective.kind == QuestObjective.Kind.TALK_TO and levels.has(objective.level()):
				# Interiors are small: check the NPC really stands in the level the guidance sends the player to.
				var scene := (levels[objective.level()] as LevelDefinition).scene.instantiate()
				var npcs := (scene.get_node("LevelFacade") as LevelFacade).npcs
				var found := npcs.get_children().any(func(n: Node) -> bool: return n is NPC and (n as NPC).definition.npc_id == objective.target_id)
				check(found, "%s stands in %s (%s)" % [objective.target_id, objective.level(), file])
				scene.free()
			# The HUD card's text is 304 px wide (320 minus 8 px padding a side); one line keeps it two rows tall
			# (docs/art/UI_STYLE.md).
			if not objective.marker_location_id.is_empty():
				check(location_ids.has(objective.marker_location_id), "Marker location exists: %s in %s" % [objective.marker_location_id, file])
			var row := objective.description
			if objective.required_count > 1:
				row = QuestHud.PROGRESS_FORMAT % [row, objective.required_count, objective.required_count]
			check(text_width(row) <= 304.0, "Objective fits one HUD line: '%s' in %s" % [row, file])
	check(quest_ids.size() >= 1, "At least one authored quest")
	var dau_quest := load("res://data/quests/quest_dau_dau_tour.tres") as QuestDefinition
	check(dau_quest != null and not dau_quest.auto_start and dau_quest.giver_id == &"npc_dau_dau",
			"Đậu Đậu quest is offered by npc_dau_dau instead of auto-starting")
	if dau_quest != null:
		var state := GameState.new()
		var tracker := QuestTracker.new(state, [dau_quest] as Array[QuestDefinition])
		tracker.start_auto_quests()
		check_eq(state.status_of(dau_quest.quest_id), GameState.QuestStatus.NOT_STARTED, "Đậu Đậu quest waits for talk")
		check_eq(tracker.dialogue_for(&"npc_dau_dau").dialogue_id, &"dau_dau_offer", "Đậu Đậu offers quest before start")
		tracker.record_event(QuestTracker.TALKED_TO, &"npc_dau_dau")
		check_eq(state.status_of(dau_quest.quest_id), GameState.QuestStatus.ACTIVE, "Talking to Đậu Đậu starts the quest")
		tracker.record_event(QuestTracker.VISITED, &"loc_toa_a_front")
		tracker.record_event(QuestTracker.TALKED_TO, &"npc_student_binh")
		check_eq(state.status_of(dau_quest.quest_id), GameState.QuestStatus.COMPLETED, "Tour quest completes after visiting Tòa A and talking to Bình")
		check_eq(tracker.dialogue_for(&"npc_dau_dau").dialogue_id, &"dau_dau_done", "Đậu Đậu shows completion line afterward")
