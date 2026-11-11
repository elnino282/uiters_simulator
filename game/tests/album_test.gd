extends SceneTreeTest
## godot --headless --path game --script res://tests/album_test.gd
## PR 1.4 (PD-035, PD-021): PhotoRules, the PHOTOGRAPH quest step, JournalSystem and the authored album data.


func run_tests() -> void:
	_test_rules()
	_test_photograph_step()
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
		check(location.identity_verified, "Only verified landmarks go in the album: " + where)
		var image := location.album_image as AtlasTexture
		check(image != null and image.get_size() == Vector2(160, 96), "Curated 160x96 picture cut from the album sheet: " + where)
		var anchor := locations.get_location_anchor(location.location_id)
		check(anchor.global_position.distance_to(anchor.global_position + location.photo_subject) <= location.photo_radius, "The anchor is close enough to take the photo: " + where)
	check(album[0].is_photographable(), "The Tòa E entrance can be photographed (step 3)")
	var quest := gameplay.quests[0]
	for objective in quest.objectives:
		if objective.kind == QuestObjective.Kind.PHOTOGRAPH:
			var target: CampusLocation = null
			for location in album:
				if location.location_id == objective.target_id:
					target = location
			check(target != null and target.is_photographable(), "Photo step target is a photographable album slot: " + objective.target_id)
	main.free()
