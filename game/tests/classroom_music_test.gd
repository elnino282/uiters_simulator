extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/classroom_music_test.gd
## The hot seat's music (PD-112): which bed plays in each part of the ladder and how it rises, the cross-fade and the
## duck, one sting per event and none for a repeated or a first snapshot, and silence back in the lobby.
const STATE := {"phase": "lobby", "number": 0, "run": 1, "ms": 0, "used": []}


func run_tests() -> void:
	check_eq(MillionaireAudioController.bed_of(1), [&"bed_1", 0], "Question 1 has the first bed")
	check_eq(MillionaireAudioController.bed_of(5), [&"bed_1", 0], "which does not rise up to question 5")
	check_eq(MillionaireAudioController.bed_of(6), [&"bed_2", 0], "Question 6 changes the bed")
	check_eq(MillionaireAudioController.bed_of(8), [&"bed_2", 2], "and every question after raises it a half step")
	check_eq(MillionaireAudioController.bed_of(14), [&"bed_3", 3], "Question 14 is the third bed, three half steps up")
	check_eq(MillionaireAudioController.bed_of(15), [&"bed_4", 0], "Question 15 has its own")
	for cue: StringName in MillionaireAudioController.BEDS:
		var stream := MillionaireAudioController.BEDS[cue] as AudioStreamOggVorbis
		check(stream != null and stream.loop and stream.loop_offset == 0.0, "%s is compressed and loops" % cue)
		_check_join(cue, stream)
	for cue: StringName in MillionaireAudioController.STINGS:
		var stream := MillionaireAudioController.STINGS[cue] as AudioStreamWAV
		check(stream != null and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s plays once" % cue)

	var music := MillionaireAudioController.new()
	root.add_child(music)
	music.set_process(false)
	music.apply(STATE)
	check(not music.in_turn() and music.bed == &"" and music.played.is_empty(), "The lobby is silent: the campus music plays there")
	music.apply(_at("intro", 0))
	check(music.in_turn() and music.played == ([&"intro"] as Array[StringName]), "Into the seat: the opening sting")
	music.apply(_at("question", 1))
	check(music.bed == &"bed_1" and music._beds[music._on].playing, "The first question starts its bed")
	check(music._beds[music._on].bus == &"Music" and music._beds[music._on].playback_type == AudioServer.PLAYBACK_TYPE_STREAM,
			"on the Music bus, mixed by the engine")
	music.advance(MillionaireAudioController.CROSSFADE)
	check_eq(music.bed_db(), MillionaireAudioController.BED_DB, "It is up after the fade")
	music.apply(_at("question", 1))
	music.apply(_at("question", 1, {"ms": 5000}))
	check_eq(music.played.size(), 1, "A snapshot sent again plays nothing")
	music.apply(_at("question", 1, {"used": [ClassRules.Action.HALF]}))
	check_eq(music.played.back(), &"fifty", "50:50 has its sting")
	music.apply(_at("question", 1, {"used": [ClassRules.Action.HALF]}))
	check_eq(music.played.count(&"fifty"), 1, "once")
	music.apply(_at("help", 1, {"used": [ClassRules.Action.HALF, ClassRules.Action.POLL]}))
	check(music.bed == &"bed_help" and music.crossfading(), "A lifeline that waits cross-fades to its own bed")
	music.advance(1.0)
	check(not music.crossfading(), "and the question's bed stops when it is silent")
	music.apply(_at("question", 1, {"used": [ClassRules.Action.HALF, ClassRules.Action.POLL]}))
	music.advance(1.0)
	check(music.bed == &"bed_1" and music.bed_db() == MillionaireAudioController.BED_DB, "The question's bed comes back after")
	var player := music._beds[music._on]
	music.apply(_at("locked", 1, {"choice": 2}))
	music.advance(MillionaireAudioController.DUCK)
	check(music.played.back() == &"final" and is_equal_approx(music.bed_db(), MillionaireAudioController.BED_DB + MillionaireAudioController.DUCK_DB),
			"Locking in: the sting, and the bed ducks under it")
	music.apply(_at("reveal", 1, {"choice": 2, "answer": 2}))
	check_eq(music.played.back(), &"correct", "A right answer")
	music.apply(_at("question", 2))
	music.advance(1.0)
	check(music._beds[music._on] == player and music.bed_db() == MillionaireAudioController.BED_DB and not music.crossfading(),
			"The next question of the same part keeps the bed running, back up")
	music.apply(_at("reveal", 5, {"choice": 1, "answer": 1}))
	check_eq(music.played.back(), &"safe", "A safe step has the longer sting")
	music.apply(_at("question", 6))
	check(music.bed == &"bed_2" and music.crossfading() and is_equal_approx(music.bed_pitch, 1.0), "Question 6 cross-fades to the second bed")
	music.advance(1.0)
	music.apply(_at("question", 7))
	check(music.bed == &"bed_2" and is_equal_approx(music._beds[music._on].pitch_scale, pow(2.0, 1.0 / 12.0)) and music.crossfading(),
			"Question 7 plays it a half step higher")
	var stings := music.played.size()
	music.apply(_at("reveal", 7, {"choice": 0, "answer": 3}))
	check(music.played.back() == &"wrong" and music.played.size() == stings + 1 and music.bed == &"", "A wrong answer: one sting, and the bed goes out")
	music.advance(1.0)
	check(not music._beds[0].playing and not music._beds[1].playing, "to silence")
	music.apply(_at("result", 7, {"result": {"step": 5, "score": 1000}}))
	check_eq(music.played.back(), &"end_points", "The turn ends on the major motif with points kept")
	music.apply(STATE.merged({"run": 2}))
	check(not music.in_turn(), "Back in the lobby the campus music may return")
	music.apply(_at("result", 3, {"run": 3, "result": {"step": 0, "score": 0}}))
	check_eq(music.played.back(), &"end_zero", "A turn that ends at zero has the minor one")
	music.apply(_at("result", 15, {"run": 4, "result": {"step": 15, "score": 1000000}}))
	check_eq(music.played.back(), &"win", "The top step has the fanfare")
	check(not music._sting.playing or music._sting.stream == MillionaireAudioController.STINGS[&"win"], "on the one sting player: the sting before stopped")
	check(music._sting.bus == &"SFX", "which is on the SFX bus")
	music.queue_free()

	var late := MillionaireAudioController.new()
	root.add_child(late)
	late.set_process(false)
	late.apply(_at("locked", 12, {"choice": 1}))
	check(late.played.is_empty() and late.bed == &"", "Opening the screen in the middle of a turn plays no sting")
	late.apply(_at("question", 13))
	check(late.bed == &"bed_3" and is_equal_approx(late.bed_pitch, pow(2.0, 2.0 / 12.0)), "and the next question starts its bed")
	late.queue_free()
	await ticks(1)


## The bed runs over its own end without a gap or a click: after `get_length()` the start plays again, sample for sample,
## and no step between two samples at the join is larger than the bed's own.
func _check_join(cue: StringName, stream: AudioStreamOggVorbis) -> void:
	var rate := AudioServer.get_mix_rate()
	var length := roundi(stream.get_length() * rate)
	var playback := stream.instantiate_playback()
	playback.start(0.0)
	var frames := playback.mix_audio(1.0, length + roundi(rate))
	var largest := 0.0
	for index in range(roundi(rate), length - roundi(rate)):
		largest = maxf(largest, absf(frames[index + 1].x - frames[index].x))
	var step := 0.0
	var drift := 0.0
	for index in range(-100, 100):
		step = maxf(step, absf(frames[length + index + 1].x - frames[length + index].x))
	for index in range(1000, 20000):
		drift = maxf(drift, absf(frames[length + index].x - frames[index].x))
	check(step <= largest and drift < 0.01, "%s joins its own start (step %.4f of %.4f, drift %.4f)" % [cue, step, largest, drift])


func _at(phase: String, number: int, more: Dictionary = {}) -> Dictionary:
	return STATE.merged({"phase": phase, "number": number}, true).merged(more, true)
