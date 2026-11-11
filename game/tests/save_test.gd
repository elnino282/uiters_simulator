extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/save_test.gd
## VS6 (PD-019/022): GameState snapshots, SaveService file I/O, autosave triggers and resuming a real game.

const MAIN_SCENE := "res://scenes/main/main.tscn"
const PATH := "user://test_save_suite.json"


func run_tests() -> void:
	_test_round_trip()
	_test_rejects()
	_test_service()
	await _test_autosave_and_resume()
	await _test_unreadable_save()
	SaveService.new(PATH).delete()
	DirAccess.remove_absolute(PATH.get_basename() + SaveService.BAD_SUFFIX)


func _sample_state() -> GameState:
	var state := GameState.new()
	state.has_student_card = true
	state.set_flag(&"map_unlocked")
	state.set_flag(&"letter_processed")
	state.outfit = &"item_uit_shirt"
	state.play_seconds = 754.5
	state.quest_status[&"quest_orientation_day"] = GameState.QuestStatus.ACTIVE
	state.quest_step[&"quest_orientation_day"] = 4
	state.record(QuestTracker.PHOTOGRAPHED, &"loc_toa_e_door")
	state.record(QuestTracker.TALKED_TO, &"npc_guide_an")
	state.record(QuestTracker.TALKED_TO, &"npc_guide_an")
	state.player_position = Vector2(-220.5, -812)
	return state


func _test_round_trip() -> void:
	var state := _sample_state()
	var json := JSON.stringify(state.to_snapshot())
	var parsed: Dictionary = JSON.parse_string(json)
	check_eq(int(parsed["schema_version"]), GameState.SCHEMA_VERSION, "The snapshot carries its schema version")
	var copy := GameState.new()
	check(copy.restore(parsed), "A JSON round trip restores")
	check_eq(copy.items, state.items, "Items")
	check(copy.has_flag(&"map_unlocked") and copy.has_flag(&"letter_processed"), "Story flags")
	check_eq(copy.outfit, &"item_uit_shirt", "Outfit")
	check_eq(copy.play_seconds, 754.5, "Play time")
	check_eq(copy.status_of(&"quest_orientation_day"), GameState.QuestStatus.ACTIVE, "Quest status")
	check_eq(copy.step_of(&"quest_orientation_day"), 4, "Quest step")
	check_eq(copy.count_of(QuestTracker.PHOTOGRAPHED, &"loc_toa_e_door"), 1, "Album progress (event counts)")
	check_eq(copy.count_of(QuestTracker.TALKED_TO, &"npc_guide_an"), 2, "Talk counts")
	check_eq(copy.player_position, Vector2(-220.5, -812), "Player position")
	check_eq(JSON.stringify(copy.to_snapshot()), json, "Snapshot -> JSON -> restore -> snapshot is stable")
	var types_ok := true
	for value in state.to_snapshot().values():
		types_ok = types_ok and typeof(value) in [TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_ARRAY, TYPE_DICTIONARY]
	check(types_ok, "Plain JSON types only")


func _test_rejects() -> void:
	var good := _sample_state().to_snapshot()
	for broken: Dictionary in [{}, {"schema_version": GameState.SCHEMA_VERSION + 1}, _with(good, "schema_version", 99),
			_with(good, "level_id", "moon"), _with(good, "items", "x"), _with(good, "player_position", [1]),
			_with(good, "quest_step", [])]:
		var state := GameState.new()
		check(not state.restore(broken) and state.has_admission_letter and not state.has_student_card, "Rejected, state untouched: %s" % [broken.keys()])
	var odd := _with(good, "flags", ["map_unlocked", "no_such_flag", "has_student_card"])
	odd["quest_status"] = {"quest_orientation_day": "ACTIVE", "quest_other": "WHATEVER"}
	var state := GameState.new()
	check(state.restore(odd), "Unknown flags and statuses do not reject a save")
	check(state.has_flag(&"map_unlocked") and not state.flags.has(&"no_such_flag") and not state.flags.has(&"has_student_card"), "Only story flags are restored")
	check(not state.quest_status.has(&"quest_other"), "Unknown statuses are dropped")


func _with(snapshot: Dictionary, key: String, value: Variant) -> Dictionary:
	var copy := snapshot.duplicate(true)
	copy[key] = value
	return copy


func _test_service() -> void:
	var service := SaveService.new(PATH)
	service.delete()
	check(not service.has_save() and service.load().is_empty(), "No save yet")
	check(service.save({"schema_version": 1, "a": [1, 2]}), "save() writes")
	check(service.has_save() and not FileAccess.file_exists(PATH + SaveService.TEMP_SUFFIX), "The temp file is renamed away")
	check_eq(int(service.load()["schema_version"]), 1, "load() reads it back")
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("{not json")
	file.close()
	check(service.load().is_empty(), "A corrupt file loads as empty")
	check(service.quarantine() and not service.has_save(), "quarantine() moves it aside")
	check(FileAccess.file_exists(PATH.get_basename() + SaveService.BAD_SUFFIX), "The bad file is kept, not overwritten")
	check_eq(SaveService.default_path(), SceneTreeTest.TEST_SAVE_PATH, "Suites save to the test slot, never the real one")
	check(SaveService.DEFAULT_PATH == "user://save_slot_1.json", "The game's slot (PD-019)")


func _game(resume: bool) -> GameplayRoot:
	var main := (load(MAIN_SCENE) as PackedScene).instantiate()
	var gameplay := main.get_node("Gameplay") as GameplayRoot
	gameplay.save_path = PATH
	gameplay.resume_from_save = resume
	root.add_child(main)
	await ticks(3)
	return gameplay


func _test_autosave_and_resume() -> void:
	SaveService.new(PATH).delete()
	# A game without a save path never writes.
	var plain := (load(MAIN_SCENE) as PackedScene).instantiate()
	root.add_child(plain)
	await ticks(3)
	check(not (plain.get_node("Gameplay") as GameplayRoot).save_wiring.is_enabled(), "main.tscn run directly does not save")
	plain.free()
	await ticks(1)
	check(not FileAccess.file_exists(PATH), "Nothing written")

	var gameplay := await _game(false)
	var wiring := gameplay.save_wiring
	check(wiring.is_enabled() and FileAccess.file_exists(PATH), "The quest start autosaves a new game")
	var before := wiring.saves
	var tracker := gameplay.quest_tracker
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_gate_guard")
	tracker.record_event(QuestTracker.VISITED, &"loc_courtyard_a_e")
	tracker.record_event(QuestTracker.TALKED_TO, &"npc_guide_an")
	gameplay.journal.photograph(&"loc_toa_e_door")
	check_eq(wiring.saves, before, "Saves wait for the end of the frame")
	await ticks(1)
	check_eq(wiring.saves, before + 1, "Four triggers in one frame make one save")
	var spot := Vector2(-180, -800)
	gameplay.player.global_position = spot
	gameplay.pause_menu.title_requested.emit()
	check_eq(wiring.saves, before + 2, "Leaving for the title screen saves at once")
	var step := gameplay.state.step_of(&"quest_orientation_day")
	gameplay.get_parent().free()
	await ticks(1)

	var resumed := await _game(true)
	var state := resumed.state
	check_eq(state.step_of(&"quest_orientation_day"), step, "Resume: the quest step")
	check(state.has_student_card and state.has_flag(&"map_unlocked"), "Resume: the card and the map flag")
	check(resumed.journal.has_photo(&"loc_toa_e_door"), "Resume: the album photo")
	check(resumed.player.global_position.is_equal_approx(spot), "Resume: the player's position (%s)" % resumed.player.global_position)
	check(not resumed.campus_map.locked, "Resume: the map is unlocked")
	check(resumed.quest_hud.visible and resumed.quest_hud.text.contains("3 địa điểm"), "Resume: the HUD shows the current step (%s)" % resumed.quest_hud.text)
	check(not resumed.toast.current().begins_with("Nhận:"), "Resume: no item notices")
	resumed.get_parent().free()
	await ticks(1)


func _test_unreadable_save() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema_version": 99}))
	file.close()
	var gameplay := await _game(true)
	check_eq(gameplay.state.step_of(&"quest_orientation_day"), 0, "A newer save starts a fresh game")
	check_eq(gameplay.toast.current(), Toast.SAVE_UNREADABLE, "and says the save could not be read")
	check(FileAccess.file_exists(PATH.get_basename() + SaveService.BAD_SUFFIX), "The newer save is kept aside")
	gameplay.get_parent().free()
	await ticks(1)
