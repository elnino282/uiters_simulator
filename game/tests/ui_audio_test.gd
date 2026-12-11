extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/ui_audio_test.gd
## Audit 2026-11-24: UiAudio (the cues and their streams, one cue per frame by importance, the buttons it watches)
## and the shell's events that have a sound: a notice, an item, a finished quest, a door but not the first level.
## AUD-02: the door's own sound plays when the player goes through it; a stair or a lift has none.

const GAME_SCENE := "res://scenes/main/game.tscn"
## The interiors, whose stairs and lifts are silent.
const LEVELS: Array[String] = [
	"res://scenes/levels/toa_a/toa_a_f1.tscn", "res://scenes/levels/toa_a/toa_a_f2.tscn",
	"res://scenes/levels/toa_b/toa_b_g.tscn", "res://scenes/levels/toa_b/toa_b_f1.tscn",
	"res://scenes/levels/toa_c/toa_c_f1.tscn", "res://scenes/levels/toa_c/toa_c_f2.tscn",
	"res://scenes/levels/toa_c/toa_c_f3.tscn", "res://scenes/levels/toa_c_classroom.tscn",
]


func run_tests() -> void:
	await _test_cues()
	await _test_buttons()
	await _test_shell()
	_test_exit_sounds()


func _make(parent: Node) -> UiAudio:
	var audio := UiAudio.new()
	parent.add_child(audio)
	return audio


func _test_cues() -> void:
	var hud := Control.new()
	root.add_child(hud)
	var audio := _make(hud)
	await ticks(1)
	check_eq(UiAudio.CUES.size(), UiAudio.PRIORITY.size(), "Every cue has its place in the order of importance")
	for cue: StringName in UiAudio.CUES:
		var stream := UiAudio.CUES[cue] as AudioStreamWAV
		check(stream != null and UiAudio.PRIORITY.has(cue), "The cue has a WAV: " + cue)
		check(stream.get_length() > 0.02 and stream.get_length() <= 1.2, "It is short (%.2f s): %s" % [stream.get_length(), cue])
	for player in audio.get_children():
		check((player as AudioStreamPlayer).bus == UiAudio.SFX_BUS, "The players are on the SFX bus")
	check(not audio.play(&"no_such_cue") and audio.played.is_empty(), "An unknown cue plays nothing")
	check(audio.play(&"notice"), "A cue plays")
	check(audio.play(&"item"), "A more important cue in the same frame takes over")
	check(not audio.play(&"focus"), "A lesser one in that frame is dropped")
	check_eq(audio.played, [&"item"] as Array[StringName], "One cue sounded for the frame")
	await ticks(1)
	check(audio.play(&"focus") and audio.played == ([&"item", &"focus"] as Array[StringName]), "The next frame is free again")
	for i in UiAudio.HISTORY + 4:
		await ticks(1)
		audio.play(&"confirm")
	check_eq(audio.played.size(), UiAudio.HISTORY, "The history is capped")
	hud.free()


func _test_buttons() -> void:
	var hud := Control.new()
	root.add_child(hud)
	var before := Button.new()
	hud.add_child(before)
	var audio := _make(hud)
	var outside := Button.new()
	root.add_child(outside)
	var after := Button.new()
	hud.add_child(after)
	await ticks(1)
	before.pressed.emit()
	check_eq(audio.played, [&"confirm"] as Array[StringName], "A button that was there before is heard")
	await ticks(1)
	after.grab_focus()
	check_eq(audio.played.back(), &"focus", "A button added later ticks when it takes the focus")
	await ticks(1)
	var count := audio.played.size()
	outside.pressed.emit()
	check_eq(audio.played.size(), count, "A button outside the HUD is not watched")
	hud.remove_child(after)
	hud.add_child(after)
	await ticks(1)
	after.pressed.emit()
	check_eq(audio.played.size(), count + 1, "A button that enters the tree again sounds once")
	hud.free()
	outside.free()


func _test_shell() -> void:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	root.add_child(game)
	current_scene = game
	await ticks(3)
	var audio := game.ui_audio
	check(audio != null and audio.get_parent() == game.get_node("HUD"), "The shell has its UiAudio under the HUD")
	check(not audio.played.has(&"door"), "The first level makes no door sound")
	game.toast.show_message(Toast.MAP_LOCKED)
	check_eq(audio.played.back(), &"notice", "A notice rings")
	await ticks(1)
	game.gameplay.inventory.give(&"item_student_card")
	check_eq(audio.played.back(), &"item", "An item chimes, over its own notice")
	await ticks(1)
	var campus_door := game.level_host.facade().exit_to(&"level_toa_a")
	campus_door.exit_requested.emit(campus_door.target_level, campus_door.target_spawn)
	check_eq(audio.played.back(), &"door", "Going through a campus door thumps at once")
	await ticks(2)
	check_eq(game.level_host.facade().level_id, &"level_toa_a", "and the player is in Tòa A")
	await ticks(1)
	var count := audio.played.size()
	var stair := game.level_host.facade().exit_to(&"level_toa_a_f2")
	check(stair != null and stair.subject_id.begins_with("stair_"), "Tòa A has a stair up (%s)" % [stair.subject_id if stair != null else &""])
	stair.exit_requested.emit(stair.target_level, stair.target_spawn)
	for i in 600:
		if game.level_host.facade().level_id == &"level_toa_a_f2" and not game.scene_transition.is_playing():
			break
		await ticks(1)
	check_eq(game.level_host.facade().level_id, &"level_toa_a_f2", "The stair takes the player up")
	check(not audio.played.slice(count).has(&"door"), "without a door's thump (played %s)" % [audio.played.slice(count)])
	await ticks(1)
	count = audio.played.size()
	game.level_host.enter(&"level_toa_a", &"entrance")
	await ticks(2)
	check(not audio.played.slice(count).has(&"door"), "A level loaded without a door is silent")
	await ticks(1)
	var tracker := game.gameplay.quest_tracker
	for id: StringName in [&"npc_gate_guard", &"npc_guide_an", &"npc_desk_staff"]:
		tracker.record_event(QuestTracker.TALKED_TO, id)
	tracker.record_event(QuestTracker.VISITED, &"loc_toa_a_piano")
	check_eq(game.gameplay.state.status_of(&"quest_orientation_day"), GameState.QuestStatus.COMPLETED, "The quest completes")
	check_eq(audio.played.back(), &"quest_done", "and its fanfare sounds over the items of the same frame")
	game.queue_free()
	await ticks(2)


## Every stair and lift of the interiors is silent; every other exit thumps like a door (AUD-02).
func _test_exit_sounds() -> void:
	var stairs := 0
	var doors := 0
	for path in LEVELS:
		var level := (load(path) as PackedScene).instantiate()
		var nodes: Array[Node] = [level]
		while not nodes.is_empty():
			var node: Node = nodes.pop_back()
			nodes.append_array(node.get_children())
			if not node is LevelExit:
				continue
			var door := node as LevelExit
			var silent := String(door.subject_id).begins_with("stair_") or String(door.subject_id).begins_with("elevator_")
			check_eq(door.sound, &"" if silent else &"door", "%s %s" % [path.get_file(), door.name])
			if silent:
				stairs += 1
			else:
				doors += 1
		level.free()
	check(stairs >= 30 and doors >= 8, "The stairs and lifts (%d) and the doors (%d) of the interiors were checked" % [stairs, doors])
