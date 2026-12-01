extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/ui_audio_test.gd
## Audit 2026-11-24: UiAudio (the cues and their streams, one cue per frame by importance, the buttons it watches)
## and the shell's events that have a sound: a notice, an item, a finished quest, a door but not the first level.

const GAME_SCENE := "res://scenes/main/game.tscn"


func run_tests() -> void:
	await _test_cues()
	await _test_buttons()
	await _test_shell()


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
	game.level_host.enter(&"level_toa_a", &"entrance")
	await ticks(2)
	check_eq(audio.played.back(), &"door", "Going through a door thumps")
	await ticks(1)
	var tracker := game.gameplay.quest_tracker
	for id: StringName in [&"npc_gate_guard", &"npc_guide_an", &"npc_desk_staff"]:
		tracker.record_event(QuestTracker.TALKED_TO, id)
	tracker.record_event(QuestTracker.VISITED, &"loc_toa_a_piano")
	check_eq(game.gameplay.state.status_of(&"quest_orientation_day"), GameState.QuestStatus.COMPLETED, "The quest completes")
	check_eq(audio.played.back(), &"quest_done", "and its fanfare sounds over the items of the same frame")
	game.queue_free()
	await ticks(2)
