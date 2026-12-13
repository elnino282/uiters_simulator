extends SceneTreeTest
## godot --headless --path game --script res://tests/pingpong_audio_test.gd
## The sound of table tennis (PD-104; PoolAudio with pingpong_sounds.tres): the sound list is the paddle and the
## table only, every file is
## mono, uncompressed, starts and ends at zero with no offset and leaves headroom, the two paddle recordings are
## equally loud, a harder hit is louder and brighter, a hit sounds on its side, and a match played by the screen
## sounds its strokes and its bounces and nothing else, and is silent while paused.

const SOUNDS: PoolSounds = preload("res://data/minigames/pingpong/pingpong_sounds.tres")
const CUES: Array[StringName] = [&"paddle", &"table"]


func run_tests() -> void:
	_test_list_and_files()
	_test_levels()
	await _test_match()
	check(true, "Ran to the end")


func _samples(stream: AudioStreamWAV) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var data := stream.data
	for at in range(0, data.size() - 1, 2):
		out.append(data.decode_s16(at) / 32768.0)
	return out


func _test_list_and_files() -> void:
	for cue in CUES:
		check(not (SOUNDS.cues.get(cue, []) as Array).is_empty() and SOUNDS.cue_db.has(cue), "The list has %s and its level" % cue)
	check_eq(SOUNDS.cues.size(), CUES.size(), "And nothing else: the match's sound is kept to its core")
	check(SOUNDS.roll == null, "No sound runs under the match")
	var on_disk := Array(DirAccess.get_files_at("res://assets/audio/pingpong")).filter(func(file: String) -> bool: return file.ends_with(".wav"))
	check_eq(on_disk.size(), 3, "Three files: two paddle recordings and the table (%s)" % [on_disk])
	var louds: Array[float] = []
	for cue: StringName in SOUNDS.cues:
		for variant: AudioStreamWAV in SOUNDS.cues[cue]:
			var file := variant.resource_path.get_file()
			check(variant.format == AudioStreamWAV.FORMAT_16_BITS and not variant.stereo and variant.loop_mode == AudioStreamWAV.LOOP_DISABLED,
					"%s is uncompressed, mono, not looped" % file)
			var samples := _samples(variant)
			var window := int(0.03 * variant.mix_rate)
			var sum := 0.0
			var energy := 0.0
			var peak := 0.0
			for index in samples.size():
				sum += samples[index]
				peak = maxf(peak, absf(samples[index]))
				if index < window:
					energy += samples[index] * samples[index]
			check(absf(samples[0]) < 0.005 and absf(samples[samples.size() - 1]) < 0.005, "%s starts and ends at zero: no click" % file)
			check(absf(sum / samples.size()) < 0.005, "%s has no offset" % file)
			check(peak > 0.3 and peak <= 0.81, "%s's peak leaves headroom (%.2f)" % [file, peak])
			if cue == &"paddle":
				louds.append(10.0 * log(energy / window) / log(10.0))
	check(louds.size() == 2 and absf(louds[0] - louds[1]) <= 1.0, "The paddle recordings are equally loud (%s dB)" % [louds])


func _test_levels() -> void:
	var table := _energy_db(&"table", 0)
	for variant in 2:
		var gap := _energy_db(&"paddle", variant) - table
		check(gap >= 3.0 and gap <= 5.0, "The paddle leads the table by 3 to 5 dB (%.2f)" % gap)

	var audio := PoolAudio.new()
	root.add_child(audio)
	audio.setup(SOUNDS, 1)
	check(audio.play(&"paddle", 0.1, -0.4) and audio.play(&"paddle", 1.0, 0.4), "A paddle hit plays")
	var soft: Dictionary = audio.log[0]
	var hard: Dictionary = audio.log[1]
	check(float(hard.db) > float(soft.db) + 5.0 and float(hard.pitch) > float(soft.pitch), "A harder hit is louder and brighter")
	check(soft.variant != hard.variant, "The recording changes from one hit to the next")
	check(float(soft.pan) < 0.0 and float(hard.pan) > 0.0, "A hit sounds on its side")
	check(not audio.play(&"no_such_cue"), "A cue the list lacks plays nothing")
	audio.queue_free()


## Compare the first 80 ms at equal power, including the playback gain.
func _energy_db(cue: StringName, variant: int) -> float:
	var stream := SOUNDS.cues[cue][variant] as AudioStreamWAV
	var samples := _samples(stream)
	var window := int(stream.mix_rate * 0.08)
	var energy := 0.0
	for index in window:
		energy += samples[index] * samples[index]
	return 10.0 * log(energy / window) / log(10.0) + SOUNDS.cue_db[cue]


func _test_match() -> void:
	var screen := (load("res://scenes/minigames/pingpong/pingpong_match.tscn") as PackedScene).instantiate() as PingpongScreen
	root.add_child(screen)
	await process_frame
	screen.begin(&"normal", 1)
	check(screen.audio != null and screen.audio.sounds == SOUNDS and screen.audio.played.is_empty(), "The screen has the sound set, silent before play")
	# A serve by hand: the paddle swings through the waiting ball.
	var spot := screen.game.serve_spot()
	for tick in 60:
		var depth := spot.z + 0.5 - tick * 0.05
		screen.game.step(PingpongInput.pack(spot.x, maxf(depth, PingpongScreen.PARAMS.near_depth), tick == 0), screen.ai.input(screen.game))
		screen._read_play()
		if screen.game.phase != PingpongMatch.Phase.SERVE:
			break
	check(screen.audio.played.has(&"paddle"), "The serve sounds the paddle")
	for tick in 600:
		if screen.game.phase == PingpongMatch.Phase.POINT:
			break
		await physics_frame
	check(screen.audio.played.has(&"table"), "A bounce sounds the table (%s)" % [screen.audio.played])
	check(screen.audio.played.all(func(cue: StringName) -> bool: return cue in CUES), "And nothing but the paddle and the table sounded (%s)" % [screen.audio.played])
	var heard := screen.audio.played.size()
	screen.pause()
	check(not screen.audio.play(&"paddle"), "Nothing sounds while the match is paused")
	screen.resume()
	check(screen.audio.play(&"paddle") and screen.audio.played.size() == heard + 1, "And it sounds again after")
	screen.queue_free()
	await process_frame
