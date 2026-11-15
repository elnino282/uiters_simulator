extends SceneTreeTest
## godot --headless --path game --script res://tests/album_test.gd
## PR 1.4 (PD-035, PD-021): PhotoRules, the PHOTOGRAPH quest step, JournalSystem and the authored album data.
## Photo mode and the album are out of the game flow since G0b; the code and data are kept and checked here.


func run_tests() -> void:
	_test_rules()
	_test_photograph_step()
	_test_any_of_step()
	_test_journal()
	_test_authored_album()
	await _test_album_fits()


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


## The six album locations as authored (the Sổ tay order of CHAPTER_1 §4). main.tscn no longer lists them (G0b).
const ALBUM_PATHS: Array[String] = [
	"res://data/locations/loc_toa_e_door.tres", "res://data/locations/loc_gate_a_arrival.tres",
	"res://data/locations/loc_toa_b_door.tres", "res://data/locations/loc_toa_c_door.tres",
	"res://data/locations/loc_nha_an_door.tres", "res://data/locations/loc_cafe_voi.tres",
]


## The album copy fits the Sổ tay at its measured widths (G2f): the title in a slot, one line each on the card.
func _test_album_fits() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var screen := (load("res://scenes/ui/journal_screen.tscn") as PackedScene).instantiate() as JournalScreen
	cell.add_child(screen)
	screen.open()
	await ticks(2)
	var panel := screen.get_node("Panel") as Control
	var frame := panel.get_global_rect()
	for i in ALBUM_PATHS.size():
		var location := load(ALBUM_PATHS[i]) as CampusLocation
		screen.set_place(i, location.album_title, true, null, location.album_appearance, location.album_note)
	for i in ALBUM_PATHS.size():
		screen.select_place(i)
		await ticks(2)
		var labels: Array[Label] = [screen.get_node("%CardTitle"), screen.get_node("%CardAppearance"), screen.get_node("%CardNote")]
		labels.append((screen.get_node("%PlacesGrid").get_child(i) as Control).get_node("%Title") as Label)
		# A label without wrapping grows to its text, so text that does not fit pushes the Sổ tay frame wider.
		check_eq(panel.get_global_rect(), frame, "The Sổ tay keeps its frame with " + ALBUM_PATHS[i].get_file())
		for label in labels:
			check(frame.encloses(label.get_global_rect()), "%s fits: '%s' (%s)" % [label.name, label.text, ALBUM_PATHS[i].get_file()])
	cell.free()


func _test_authored_album() -> void:
	for path in ALBUM_PATHS:
		var location := load(path) as CampusLocation
		var where := path.get_file()
		check(location != null and location.is_photographable(), "Photographable album location: " + where)
		if location == null:
			continue
		check(not location.album_title.is_empty() and not location.album_appearance.is_empty() and not location.album_note.is_empty(), "Album copy is filled in: " + where)
		check(location.fact_verified and location.fact_source_url.begins_with("https://"), "Album facts have a checked source: " + where)
		var image := location.album_image as AtlasTexture
		check(image != null and image.get_size() == Vector2(160, 96), "Curated 160x96 picture cut from the album sheet: " + where)
