extends SceneTreeTest
## godot --headless --path game --script res://tests/album_test.gd
## PR 1.4 (PD-035, PD-021): PhotoRules, the PHOTOGRAPH quest step, JournalSystem and the authored album data.


func run_tests() -> void:
	_test_rules()
	_test_photograph_step()
	_test_any_of_step()
	_test_journal()
	_test_authored_album()


func _test_rules() -> void:
	var subjects := PackedVector2Array([Vector2(0, 0), Vector2(1000, 0), Vector2(50, 0)])
	var radii := PackedFloat32Array([96.0, 96.0, 0.0])
	var near := PhotoRules.evaluate(Vector2(60, 0), subjects, radii)
	check_eq(near["verdict"], PhotoRules.Verdict.OK, "Within the radius: OK")
	check_eq(near["index"], 0, "The nearest photographable landmark (a radius 0 one is skipped)")
	check_eq(PhotoRules.evaluate(Vector2(96, 0), subjects, radii)["verdict"], PhotoRules.Verdict.OK, "On the radius: OK")
	var far := PhotoRules.evaluate(Vector2(0, 200), subjects, radii)
	check(far["verdict"] == PhotoRules.Verdict.TOO_FAR and far["index"] == 0, "Within 3 radii: TOO_FAR, naming the landmark")
	check_eq(PhotoRules.evaluate(Vector2(990, 0), subjects, radii)["index"], 1, "The other landmark when it is nearer")
	var nothing := PhotoRules.evaluate(Vector2(500, 0), subjects, radii)
	check(nothing["verdict"] == PhotoRules.Verdict.NOTHING and nothing["index"] == -1, "Beyond 3 radii: NOTHING")
	check_eq(PhotoRules.evaluate(Vector2.ZERO, PackedVector2Array(), PackedFloat32Array())["verdict"], PhotoRules.Verdict.NOTHING, "No landmarks: NOTHING")


func _location(id: StringName, photographable: bool = true) -> CampusLocation:
	var location := CampusLocation.new()
	location.location_id = id
	location.album_title = String(id)
	location.photo_radius = 96.0 if photographable else 0.0
	return location


func _quest(steps: Array[QuestObjective]) -> QuestDefinition:
	var quest := QuestDefinition.new()
	quest.quest_id = &"quest_photo"
	quest.auto_start = true
	quest.objectives = steps
	return quest


func _objective(kind: QuestObjective.Kind, target: StringName) -> QuestObjective:
	var objective := QuestObjective.new()
	objective.kind = kind
	objective.target_id = target
	objective.description = "x"
	return objective


func _test_photograph_step() -> void:
	var state := GameState.new()
	var quest := _quest([_objective(QuestObjective.Kind.VISIT, &"loc_a"), _objective(QuestObjective.Kind.PHOTOGRAPH, &"loc_b"),
		_objective(QuestObjective.Kind.VISIT, &"loc_c")] as Array[QuestObjective])
	var tracker := QuestTracker.new(state, [quest] as Array[QuestDefinition])
	tracker.start_auto_quests()
	tracker.record_event(QuestTracker.VISITED, &"loc_a")
	check_eq(state.step_of(quest.quest_id), 1, "The photo step is current")
	tracker.record_event(QuestTracker.VISITED, &"loc_b")
	check_eq(state.step_of(quest.quest_id), 1, "Visiting is not photographing")
	tracker.record_event(QuestTracker.PHOTOGRAPHED, &"loc_x")
	check_eq(state.step_of(quest.quest_id), 1, "Another landmark's photo does not count")
	tracker.record_event(QuestTracker.PHOTOGRAPHED, &"loc_b")
	check_eq(state.step_of(quest.quest_id), 2, "Photographing the target completes the step")
	# A landmark photographed before its step came up counts at once (CHAPTER_1 §7).
	var early := GameState.new()
	var quest2 := _quest([_objective(QuestObjective.Kind.VISIT, &"loc_a"), _objective(QuestObjective.Kind.PHOTOGRAPH, &"loc_b"),
		_objective(QuestObjective.Kind.VISIT, &"loc_c")] as Array[QuestObjective])
	var tracker2 := QuestTracker.new(early, [quest2] as Array[QuestDefinition])
	var updates := record(tracker2.quest_updated)
	tracker2.start_auto_quests()
	tracker2.record_event(QuestTracker.PHOTOGRAPHED, &"loc_b")
	tracker2.record_event(QuestTracker.VISITED, &"loc_a")
	check_eq(early.step_of(quest2.quest_id), 2, "An earlier photo skips the photo step")
	check_eq(updates.size(), 2, "Both steps are announced")


## CHAPTER_1 step 4: any 2 of 3 landmarks; progress comes from the photo counts, so no new state.
func _test_any_of_step() -> void:
	var state := GameState.new()
	var step := _objective(QuestObjective.Kind.PHOTOGRAPH, &"")
	step.target_ids = [&"loc_a", &"loc_b", &"loc_c"] as Array[StringName]
	step.required_count = 2
	var quest := _quest([_objective(QuestObjective.Kind.VISIT, &"loc_start"), step] as Array[QuestObjective])
	var tracker := QuestTracker.new(state, [quest] as Array[QuestDefinition])
	var updates := record(tracker.quest_updated)
	tracker.start_auto_quests()
	tracker.record_event(QuestTracker.PHOTOGRAPHED, &"loc_b")
	tracker.record_event(QuestTracker.VISITED, &"loc_start")
	check_eq(state.step_of(quest.quest_id), 1, "The any-of step is current")
	check_eq(tracker.progress(step), 1, "A photo taken before the step counts")
	check_eq(tracker.pending_targets(step), [&"loc_a", &"loc_c"] as Array[StringName], "Pending landmarks in authored order")
	check(not tracker.is_satisfied(step), "1 of 2 is not enough")
	updates.clear()
	tracker.record_event(QuestTracker.PHOTOGRAPHED, &"loc_b")
	check(updates.is_empty(), "A repeat photo announces nothing")
	tracker.record_event(QuestTracker.PHOTOGRAPHED, &"loc_x")
	check(updates.is_empty() and tracker.progress(step) == 1, "Another landmark does not count")
	var completed := record(tracker.quest_completed)
	tracker.record_event(QuestTracker.PHOTOGRAPHED, &"loc_c")
	check_eq(state.status_of(quest.quest_id), GameState.QuestStatus.COMPLETED, "The second landmark completes the step")
	check_eq(completed.size(), 1, "quest_completed once")
	check_eq(step.targets(), step.target_ids, "targets() is the list when there is one")
	check_eq(_objective(QuestObjective.Kind.PHOTOGRAPH, &"loc_q").targets(), [&"loc_q"] as Array[StringName], "else the single target")
	# A partial step announces its progress on the same step.
	var state2 := GameState.new()
	var step2 := _objective(QuestObjective.Kind.PHOTOGRAPH, &"")
	step2.target_ids = [&"loc_a", &"loc_b", &"loc_c"] as Array[StringName]
	step2.required_count = 3
	var quest2 := _quest([step2] as Array[QuestObjective])
	var tracker2 := QuestTracker.new(state2, [quest2] as Array[QuestDefinition])
	tracker2.start_auto_quests()
	var progress := record(tracker2.quest_updated)
	tracker2.record_event(QuestTracker.PHOTOGRAPHED, &"loc_a")
	check_eq(progress, [[quest2, 0]], "Progress re-announces the same step")
	var hud_text := QuestHud.PROGRESS_FORMAT % [step2.description, tracker2.progress(step2), step2.required_count]
	check_eq(hud_text, "x (1/3)", "HUD progress format")


func _test_journal() -> void:
	var state := GameState.new()
	var quest := _quest([_objective(QuestObjective.Kind.PHOTOGRAPH, &"loc_a")] as Array[QuestObjective])
	var tracker := QuestTracker.new(state, [quest] as Array[QuestDefinition])
	tracker.start_auto_quests()
	var album: Array[CampusLocation] = [_location(&"loc_a"), _location(&"loc_b"), _location(&"loc_c", false)]
	var journal := JournalSystem.new(state, tracker, album)
	var unlocked := record(journal.entry_unlocked)
	check_eq(journal.entries(), album, "Entries in album order")
	check(not journal.has_photo(&"loc_a") and journal.photo_count() == 0 and journal.percent() == 0, "Starts empty")
	check(journal.photograph(&"loc_a"), "The first photo is new")
	check(journal.has_photo(&"loc_a") and state.count_of(QuestTracker.PHOTOGRAPHED, &"loc_a") == 1, "Stored as the PHOTOGRAPHED count in GameState")
	check_eq(state.status_of(quest.quest_id), GameState.QuestStatus.COMPLETED, "Quests see the photo")
	check(not journal.photograph(&"loc_a"), "A second photo is not new")
	check_eq(unlocked, [[&"loc_a"]], "entry_unlocked once, with the id")
	check_eq(journal.photo_count(), 1, "One entry")
	check_eq(journal.percent(), 33, "1 of 3 is 33%")
	check_eq(JournalSystem.new(state, tracker, [] as Array[CampusLocation]).percent(), 0, "An empty album is 0%")


func _test_authored_album() -> void:
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	var gameplay := main.get_node("Gameplay") as GameplayRoot
	var album := gameplay.album
	var ids: Array[StringName] = []
	for location in album:
		ids.append(location.location_id)
	check_eq(ids, [&"loc_toa_e_door", &"loc_gate_a_arrival", &"loc_toa_b_door", &"loc_toa_c_door", &"loc_nha_an_door", &"loc_cafe_voi"] as Array[StringName], "Album slots follow CHAPTER_1 §4")
	var locations := main.get_node("World/Locations") as CampusLocations
	for location in album:
		if not location.is_photographable():
			continue
		var where := String(location.location_id)
		check(not location.album_title.is_empty() and location.album_title.length() <= 16, "Title fits a slot: " + where)
		check(not location.album_appearance.is_empty() and location.album_appearance.length() <= 44, "Appearance fits the card: " + where)
		var note := JournalScreen.FICTION_FORMAT % location.album_note
		check(not location.album_note.is_empty() and note.length() <= 44, "Fictional note fits the card: " + where)
		check(location.fact_verified and location.fact_source_url.begins_with("https://"), "Album facts have a checked source: " + where)
		# The album facts are about the landmark (a UIT 360 scene); the anchor itself may be a game-only point
		# (gate A arrival, the Tòa B door), so its identity_verified flag is not required here.
		var image := location.album_image as AtlasTexture
		check(image != null and image.get_size() == Vector2(160, 96), "Curated 160x96 picture cut from the album sheet: " + where)
		var anchor := locations.get_location_anchor(location.location_id)
		check(anchor.global_position.distance_to(anchor.global_position + location.photo_subject) <= location.photo_radius, "The anchor is close enough to take the photo: " + where)
	check(album[0].is_photographable(), "The Tòa E entrance can be photographed (step 3)")
	var quest := gameplay.quests[0]
	for objective in quest.objectives:
		if objective.kind == QuestObjective.Kind.PHOTOGRAPH:
			for id in objective.targets():
				var target: CampusLocation = null
				for location in album:
					if location.location_id == id:
						target = location
				check(target != null and target.is_photographable(), "Photo step target is a photographable album slot: " + id)
	main.free()
