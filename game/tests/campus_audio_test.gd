extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/campus_audio_test.gd
## CampusAudio and its data (data/audio/campus_audio.tres): every level and campus anchor finds its zone, the walk
## Cổng A → Sân bóng rổ → Tòa A changes zone, Nhà xe never has music; the mix levels (minigame, dialogue, jingle, piano,
## rest, the court's drum layer) and how fast they move and come back; the music clips and their transitions; the
## ambience cross-fade; footsteps; the Web press gate; missing files play nothing and break nothing; the
## sounds that arrive after the start (PD-121), and the WebPack that brings them; the Music and SFX
## defaults and a saved slider; the UI clicks are short and vary in pitch.

const CONFIG: CampusAudioConfig = preload("res://data/audio/campus_audio.tres")
const CAMPUS_SCENE := "res://scenes/main/main.tscn"
const GAME_MENU_SCENE := "res://scenes/ui/game_menu.tscn"
const CREDITS := "res://assets/audio/campus/README.md"
const TEST_SETTINGS := "user://test_campus_audio_settings.cfg"


func run_tests() -> void:
	_test_data()
	await _test_campus_walk()
	_test_lookup()
	_test_levels()
	await _test_fades()
	await _test_route()
	await _test_rest()
	await _test_clips()
	await _test_sources()
	await _test_footsteps()
	await _test_web_gate()
	await _test_missing_files()
	_test_late_sounds()
	await _test_web_pack()
	await _test_sliders()
	await _test_ui_clicks()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


## A silent clip `seconds` long (a stand-in for the owner's files).
func _wav(seconds: float = 1.0) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 8000
	var data := PackedByteArray()
	data.resize(int(seconds * wav.mix_rate) * 2)
	wav.data = data
	return wav


func _zone(id: StringName, music: bool, ambience: bool) -> CampusAudioZone:
	var zone := CampusAudioZone.new()
	zone.zone_id = id
	zone.music = _wav() if music else null
	zone.ambience = _wav() if ambience else null
	return zone


## A config with music and ambience everywhere but the parking (ambience only) and a drum layer on the court.
func _config() -> CampusAudioConfig:
	var config := CampusAudioConfig.new()
	var courtyard := _zone(&"courtyard", true, true)
	var court := _zone(&"basketball", true, true)
	court.layer = _wav()
	court.anchors = [&"court"] as Array[StringName]
	court.radius = 100.0
	var toa_a := _zone(&"toa_a", true, true)
	toa_a.level_ids = [&"level_toa_a"] as Array[StringName]
	toa_a.quiet_for_piano = true
	var parking := _zone(&"parking", false, true)
	parking.anchors = [&"parking"] as Array[StringName]
	parking.radius = 100.0
	config.zones = [courtyard, court, toa_a, parking] as Array[CampusAudioZone]
	# The clips are a second long: no rest unless a check asks for one.
	config.loops_before_rest_min = 1000
	config.loops_before_rest_max = 1000
	return config


func _audio(config: CampusAudioConfig) -> CampusAudio:
	var audio := CampusAudio.new()
	audio.config = config
	audio.web_gate = false
	root.add_child(audio)
	audio.set_process(false)
	return audio


## Steps the audio `seconds` in frames of 1/60 s.
func _run(audio: CampusAudio, seconds: float) -> void:
	for index in roundi(seconds * 60.0):
		audio.advance(1.0 / 60.0)


## _run for a long walk, with a real frame after each simulated second: all the volume changes of ten minutes left to one
## frame made that frame take about 19 s (locally).
func _run_long(audio: CampusAudio, seconds: float) -> void:
	for second in roundi(seconds):
		_run(audio, 1.0)
		await process_frame


func _near(actual: float, expected: float) -> bool:
	return absf(actual - expected) < 0.05


func _test_data() -> void:
	var ids: Array[StringName] = []
	for zone in CONFIG.zones:
		check(not ids.has(zone.zone_id), "Zone IDs are unique: " + zone.zone_id)
		ids.append(zone.zone_id)
		check(zone.anchors.is_empty() or zone.radius > 0.0, "An anchored zone has a radius: " + zone.zone_id)
		for anchor in zone.anchors:
			check(FileAccess.file_exists("res://data/locations/%s.tres" % anchor), "Its anchors are campus locations: " + anchor)
	for id: StringName in [&"courtyard", &"toa_a", &"buildings", &"canteen", &"basketball", &"parking"]:
		check(CONFIG.zone(id) != null, "The zone of the brief exists: " + id)
	check(CONFIG.zone(CONFIG.default_zone) != null and CONFIG.zone(CONFIG.default_zone).anchors.is_empty(), "The default zone is the open courtyard")
	check(CONFIG.zone(&"parking").music == null, "Nhà xe has no music")
	check(CONFIG.zone(&"toa_a").quiet_for_piano, "Tòa A falls quiet for its piano")
	check(_near(CONFIG.ambience_offset_db + CONFIG.zone(&"courtyard").ambience_db, -6.0)
			and _near(CONFIG.ambience_offset_db + CONFIG.zone(&"basketball").ambience_db, -6.0), "Outdoors the ambience is 6 dB under the music")
	for id: StringName in [&"toa_a", &"buildings", &"canteen"]:
		var under := CONFIG.ambience_offset_db + CONFIG.zone(id).ambience_db
		check(under <= -6.0 and under >= -9.0, "Indoors a little lower (%s: %.0f dB)" % [id, under])
	check(CONFIG.loops_before_rest_min == 1 and CONFIG.loops_before_rest_max == 2, "The music rests after one or two loops")
	for path in DirAccess.get_files_at("res://data/levels"):
		var level := load("res://data/levels/" + path.trim_suffix(".remap")) as LevelDefinition
		check(level.level_id == CONFIG.campus_level or CONFIG.zone_for(level.level_id, Vector2.ZERO, {}) != null,
				"Every level has a zone: " + level.level_id)
	var credits := FileAccess.get_file_as_string(CREDITS)
	check(credits.contains("| File |"), "The campus audio README has its credits table")
	check_eq(CONFIG.streams().size(), 15, "All campus sounds")
	for stream in CONFIG.streams():
		var ogg := stream as AudioStreamOggVorbis
		check(ogg != null and ogg.resource_path.begins_with("res://assets/audio/campus/"), "Release ogg")
		var file := stream.resource_path.get_file()
		check(ogg.loop == (not file.begins_with("step")), "Only footsteps are one shots")
		if file.begins_with("music"):
			var beats := 128 if file.contains("courtyard") else 96
			check(ogg.bpm == 96 and ogg.beat_count == beats and ogg.bar_beats == 4, "Musical grid")
			check(_near(ogg.get_length(), beats * 0.625), "Exact phrase duration")
		elif file.begins_with("step"):
			check(ogg.get_length() < 0.15, "Short shoe contact")
		else:
			check(_near(ogg.get_length(), 47.0), "Room loop")
		check(credits.contains(stream.resource_path.get_file()), "Every file is credited: " + stream.resource_path)


## The acceptance walk on the real campus: Cổng A → Sân bóng rổ → Tòa A, and Nhà xe.
func _test_campus_walk() -> void:
	var campus := (load(CAMPUS_SCENE) as PackedScene).instantiate()
	root.add_child(campus)
	await ticks(1)
	var locations := (campus.get_node("LevelFacade") as LevelFacade).locations
	var anchors := {}
	for id in locations.get_location_ids():
		anchors[id] = locations.get_location_anchor(id).global_position
	for zone in CONFIG.zones:
		for anchor in zone.anchors:
			check(anchors.has(anchor), "The campus has the anchor: " + anchor)
	var walk: Array[StringName] = []
	for id: StringName in [&"loc_gate_a_arrival", &"loc_basketball_court_1", &"loc_toa_a_front"]:
		walk.append(CONFIG.zone_for(CONFIG.campus_level, anchors[id], anchors).zone_id)
	walk.append(CONFIG.zone_for(&"level_toa_a", Vector2.ZERO, anchors).zone_id)
	check_eq(walk, [&"courtyard", &"basketball", &"toa_a", &"toa_a"] as Array[StringName], "Cổng A → Sân bóng rổ → Tòa A changes zone")
	check_eq(CONFIG.zone_for(CONFIG.campus_level, anchors[&"loc_nha_xe"], anchors).zone_id, &"parking", "Nhà xe is its own zone")
	check_eq(CONFIG.zone_for(CONFIG.campus_level, anchors[&"loc_cafe_voi"], anchors).zone_id, &"canteen", "Café Voi is the canteen's")
	check_eq(CONFIG.zone_for(CONFIG.campus_level, anchors[&"loc_toa_c_door"], anchors).zone_id, &"buildings", "Tòa C's door is the buildings'")
	campus.free()


func _test_lookup() -> void:
	var config := _config()
	var anchors := {&"court": Vector2(1000, 0), &"parking": Vector2(1150, 0)}
	check_eq(config.zone_for(&"level_campus", Vector2(0, 0), anchors).zone_id, &"courtyard", "Far from every anchor: the courtyard")
	check_eq(config.zone_for(&"level_campus", Vector2(950, 0), anchors).zone_id, &"basketball", "Within an anchor's radius: its zone")
	check_eq(config.zone_for(&"level_campus", Vector2(1080, 0), anchors).zone_id, &"parking", "Where two reach, the nearer anchor wins")
	var court := config.zone(&"basketball")
	check_eq(config.zone_for(&"level_campus", Vector2(880, 0), anchors, court).zone_id, &"basketball", "Just past the edge the current zone stays")
	check_eq(config.zone_for(&"level_campus", Vector2(850, 0), anchors, court).zone_id, &"courtyard", "Past the margin it changes")
	check_eq(config.zone_for(&"level_toa_a", Vector2(1000, 0), anchors).zone_id, &"toa_a", "An interior is its zone wherever the player stands")
	check(config.zone_for(&"level_unknown", Vector2.ZERO, anchors) == null, "A level no zone holds is silent")
	check(config.zone_for(&"level_campus", Vector2(950, 0), {}).zone_id == &"courtyard", "An anchor the level lacks is skipped")


func _test_levels() -> void:
	var config := _config()
	var yard := config.zone(&"courtyard")
	var silent := CampusAudio.SILENT_DB
	var at := func(zone: CampusAudioZone, doing: CampusAudio.Situation, piano: bool = false, rest: bool = false,
			jingle: bool = false) -> Dictionary:
		return CampusAudio.levels(config, zone, doing, piano, rest, jingle)
	var walking: Dictionary = at.call(yard, CampusAudio.Situation.EXPLORE)
	check(walking.music == 0.0 and walking.ambience == -10.0 and walking.layer == silent, "Walking: the music, the ambience 10 dB under it, no layer")
	var playing: Dictionary = at.call(yard, CampusAudio.Situation.MINIGAME)
	check(playing.music == -12.0 and playing.ambience == -22.0, "In a minigame the campus drops 12 dB")
	check_eq((at.call(yard, CampusAudio.Situation.DIALOGUE) as Dictionary).music, -6.0, "A dialogue ducks the music 6 dB")
	check_eq((at.call(yard, CampusAudio.Situation.EXPLORE, false, false, true) as Dictionary).music, -6.0, "So does a jingle")
	check_eq((at.call(yard, CampusAudio.Situation.MINIGAME, false, false, true) as Dictionary).music, -12.0, "Ducks do not add up")
	check_eq((at.call(yard, CampusAudio.Situation.PIANO) as Dictionary).music, silent, "One's own piano silences the music")
	check_eq((at.call(config.zone(&"toa_a"), CampusAudio.Situation.EXPLORE, true) as Dictionary).music, silent, "Someone playing the piano in Tòa A silences it")
	check_eq((at.call(yard, CampusAudio.Situation.EXPLORE, true) as Dictionary).music, 0.0, "but not outside")
	var rest: Dictionary = at.call(yard, CampusAudio.Situation.EXPLORE, false, true)
	check(rest.music == silent and rest.ambience == -10.0, "A rest leaves the ambience alone")
	var parking: Dictionary = at.call(config.zone(&"parking"), CampusAudio.Situation.EXPLORE)
	check(parking.music == silent and parking.ambience == -10.0, "Nhà xe: ambience only")
	var court := config.zone(&"basketball")
	check_eq((at.call(court, CampusAudio.Situation.EXPLORE) as Dictionary).layer, silent, "The court's drums wait for a match")
	check_eq((at.call(court, CampusAudio.Situation.MINIGAME) as Dictionary).layer, silent, "No drums on menus")
	check_eq((at.call(court, CampusAudio.Situation.SHOOTOUT) as Dictionary).layer, 0.0, "Drums follow the ducked parent")
	check_eq((at.call(court, CampusAudio.Situation.SCORED_MATCH) as Dictionary).music, silent, "One score at a time")
	var nothing: Dictionary = at.call(null, CampusAudio.Situation.EXPLORE)
	check(nothing.music == silent and nothing.ambience == silent, "No zone: silence")


func _test_fades() -> void:
	var config := _config()
	var audio := _audio(config)
	var yard := config.zone(&"courtyard")
	audio.set_state(yard, CampusAudio.Situation.EXPLORE)
	_run(audio, 0.5)
	check(audio.music_db() > CampusAudio.SILENT_DB and audio.music_db() < 0.0, "The first zone fades in")
	_run(audio, config.crossfade_seconds)
	check(_near(audio.music_db(), 0.0) and _near(audio.ambience_db(), -10.0), "and is full after the cross-fade")
	audio.set_state(yard, CampusAudio.Situation.MINIGAME)
	_run(audio, 0.75)
	check(_near(audio.music_db(), -12.0), "Entering a minigame: -12 dB within 0.75 s (%.1f)" % audio.music_db())
	audio.set_state(yard, CampusAudio.Situation.EXPLORE)
	_run(audio, 0.75)
	check(_near(audio.music_db(), 0.0), "and back within 0.75 s on leaving")
	audio.duck_for(0.5)
	_run(audio, config.duck_seconds)
	check(_near(audio.music_db(), -6.0), "A jingle ducks 6 dB at once (%.1f)" % audio.music_db())
	_run(audio, 0.5)
	_run(audio, 1.0)
	check(_near(audio.music_db(), 0.0), "and the music is back within 1 s after it (%.1f)" % audio.music_db())
	audio.set_state(yard, CampusAudio.Situation.DIALOGUE)
	_run(audio, config.duck_seconds)
	check(_near(audio.music_db(), -6.0), "A dialogue ducks 6 dB")
	audio.set_state(yard, CampusAudio.Situation.EXPLORE)
	_run(audio, 1.0)
	check(_near(audio.music_db(), 0.0), "and restores within 1 s")
	audio.set_state(yard, CampusAudio.Situation.DIALOGUE)
	audio.hold_music(true)
	audio.set_state(yard, CampusAudio.Situation.EXPLORE)
	_run(audio, 1.0)
	check(audio.music_db() <= CampusAudio.SILENT_DB and not audio._music_player.playing and _near(audio.ambience_db(), -10.0),
			"Held for the gate's opening the music stays out after the dialogue, the ambience plays on")
	audio.hold_music(false)
	_run(audio, config.duck_seconds)
	check(_near(audio.music_db(), 0.0) and audio._music_player.playing, "Let in, it is there at once")
	audio.set_state(yard, CampusAudio.Situation.PIANO)
	_run(audio, config.piano_fade_seconds)
	check(audio.music_db() <= CampusAudio.SILENT_DB, "One's own piano fades the music out")
	audio.set_state(yard, CampusAudio.Situation.EXPLORE)
	_run(audio, config.piano_fade_seconds)
	var court := config.zone(&"basketball")
	audio.set_state(court, CampusAudio.Situation.EXPLORE)
	_run(audio, 0.4)
	check(audio.clip() == yard, "Brief visit keeps the music")
	audio.set_state(yard, CampusAudio.Situation.EXPLORE)
	_run(audio, config.crossfade_seconds)
	check(audio.clip() == yard, "Turning back cancels the change")
	audio.set_state(court, CampusAudio.Situation.EXPLORE)
	_run(audio, config.crossfade_seconds / 2.0)
	check(audio.clip() == court, "A stable zone switches the clip")
	var faders := audio._ambience_faders
	for fader in faders:
		check(_near(fader.now, -13.01), "Each ambience carries half the power at midpoint")
	check(faders[0].now > CampusAudio.SILENT_DB and faders[1].now > CampusAudio.SILENT_DB, "The two ambiences overlap mid-fade")
	_run(audio, config.crossfade_seconds / 2.0 + 0.1)
	check(_near(audio.ambience_db(), -10.0) and faders[1 - audio._ambience_on].now <= CampusAudio.SILENT_DB, "then only the new one plays")
	audio.set_state(court, CampusAudio.Situation.SHOOTOUT)
	_run(audio, 0.75)
	check(_near(audio.layer_db(), 0.0) and _near(audio._syncs[court].get_sync_stream_volume(1), 0.0), "A match on the court brings in the drum layer")
	audio.set_state(court, CampusAudio.Situation.EXPLORE)
	_run(audio, 0.75)
	audio.set_state(config.zone(&"parking"), CampusAudio.Situation.EXPLORE)
	_run(audio, config.crossfade_seconds + 0.1)
	check(audio.music_db() <= CampusAudio.SILENT_DB and _near(audio.ambience_db(), -10.0), "Nhà xe fades the music out, the ambience stays")
	check(not audio._music_player.playing, "and the music player stops")
	audio.free()


func _test_rest() -> void:
	var config := _config()
	config.loops_before_rest_min = 1
	config.loops_before_rest_max = 1
	config.rest_seconds_min = 20.0
	config.rest_seconds_max = 20.0
	var audio := _audio(config)
	var yard := config.zone(&"courtyard")
	audio.set_state(yard, CampusAudio.Situation.EXPLORE)
	_run(audio, 0.9)
	check(not audio.resting, "The music plays its loop")
	_run(audio, 0.2)
	check(audio.resting, "After the loop it rests")
	_run(audio, config.rest_fade_seconds)
	check(audio.music_db() <= CampusAudio.SILENT_DB and _near(audio.ambience_db(), -10.0), "with the ambience alone")
	_run(audio, 20.0 - config.rest_fade_seconds - 0.5)
	check(audio.resting, "for its 20 s")
	_run(audio, 1.0)
	check(not audio.resting and audio.music_db() > CampusAudio.SILENT_DB, "then the music comes back")
	_run(audio, 1.0)
	check(audio.resting, "and rests again after its loop")
	audio.hold_music(true)
	_run(audio, config.rest_fade_seconds)
	audio.hold_music(false)
	_run(audio, config.duck_seconds)
	check(not audio.resting and _near(audio.music_db(), 0.0), "Let in by hold_music() it does not finish the rest")
	audio.free()


func _test_clips() -> void:
	var config := _config()
	var audio := _audio(config)
	var stream := audio._music_stream
	check(stream != null and stream.clip_count == 3, "One clip per zone with music (Nhà xe has none)")
	check(stream.get_clip_stream(1) is AudioStreamSynchronized, "The court's clip is its music and its layer in sync")
	check(stream.has_transition(0, 1) and stream.get_transition_fade_mode(0, 1) == AudioStreamInteractive.FADE_CROSS, "Zones cross-fade")
	check(stream.get_transition_from_time(0, 1) == AudioStreamInteractive.TRANSITION_FROM_TIME_IMMEDIATE, "without a tempo, at once")
	check(is_equal_approx(stream.get_transition_fade_beats(0, 1), config.crossfade_seconds), "over the cross-fade's seconds")
	audio.free()
	var tempo := CampusAudioConfig.new()
	var first := _zone(&"a", false, false)
	var second := _zone(&"b", false, false)
	var third := _zone(&"c", false, false)
	for pair: Array in [[first, 120.0], [second, 120.0], [third, 90.0]]:
		var ogg := AudioStreamOggVorbis.new()
		ogg.bpm = pair[1]
		(pair[0] as CampusAudioZone).music = ogg
	tempo.zones = [first, second, third] as Array[CampusAudioZone]
	audio = _audio(tempo)
	stream = audio._music_stream
	check(stream.get_transition_from_time(0, 1) == AudioStreamInteractive.TRANSITION_FROM_TIME_NEXT_BAR, "Same tempo: on the next bar")
	check(is_equal_approx(stream.get_transition_fade_beats(0, 1), tempo.crossfade_seconds * 2.0), "the fade counted in beats (%s)" % stream.get_transition_fade_beats(0, 1))
	check(stream.get_transition_from_time(0, 2) == AudioStreamInteractive.TRANSITION_FROM_TIME_IMMEDIATE, "Another tempo: at once")
	audio.free()


## The shell's sources: the piano played nearby and the jingles of UiAudio.
func _test_sources() -> void:
	var config := _config()
	var audio := _audio(config)
	var net := NetClient.new()
	var ui := UiAudio.new()
	var host := LevelHost.new()
	audio.bind(host, ModeController.new(), net, ui, func() -> bool: return false)
	audio.set_process(false)
	net.piano_session_received.emit(7, true, 0, "song:easy")
	check(audio.piano_heard(), "Someone starts playing the piano in the level")
	audio.set_state(config.zone(&"toa_a"), CampusAudio.Situation.EXPLORE)
	_run(audio, config.crossfade_seconds)
	check(audio.music_db() <= CampusAudio.SILENT_DB, "Tòa A's music stays out while they play")
	net.piano_finished_received.emit(7)
	check(not audio.piano_heard(), "They finish")
	audio.set_state(config.zone(&"toa_a"), CampusAudio.Situation.EXPLORE)
	_run(audio, config.piano_fade_seconds)
	check(_near(audio.music_db(), 0.0), "and the music comes back while the player stands still")
	net.piano_session_received.emit(9, true, 0, "song:easy")
	audio.set_state(config.zone(&"toa_a"), CampusAudio.Situation.EXPLORE)
	_run(audio, config.piano_fade_seconds)
	check(audio.music_db() <= CampusAudio.SILENT_DB, "Someone starting to play fades it out again")
	net.piano_finished_received.emit(9)
	net.piano_session_received.emit(8, true, 0, "song:easy")
	net.level_changed.emit(&"level_campus")
	check(not audio.piano_heard(), "Leaving the level forgets the pianists")
	ui.cue_played.emit(&"notice")
	check_eq(audio.jingle_left, 0.0, "A notice does not duck the music")
	ui.cue_played.emit(&"quest_done")
	check(is_equal_approx(audio.jingle_left, UiAudio.CUES[&"quest_done"].get_length()), "The quest jingle ducks it while it sounds")
	audio.free()
	net.free()
	ui.free()
	host.free()


func _test_footsteps() -> void:
	var config := _config()
	config.footsteps = [_wav(0.1), _wav(0.1), _wav(0.1)] as Array[AudioStream]
	var audio := _audio(config)
	audio.walk(config.footstep_stride - 1.0)
	check_eq(audio.steps, 0, "No step before a stride")
	var pitches := {}
	var previous: AudioStream
	for index in 20:
		audio.walk(config.footstep_stride)
		var sfx := audio._sfx
		check(sfx.stream != previous, "Alternate foot contacts")
		previous = sfx.stream
		check(absf(sfx.volume_db + 15.0) <= 1.21, "Footstep gain stays in range")
		check(sfx.bus == CampusAudio.SFX_BUS or AudioServer.get_bus_index(CampusAudio.SFX_BUS) < 0, "Steps are on the SFX bus")
		check(absf(sfx.pitch_scale - 1.0) <= config.footstep_pitch_jitter + 0.0001, "at a pitch within ±4%")
		pitches[snappedf(sfx.pitch_scale, 0.0001)] = true
	check_eq(audio.steps, 20, "A step each stride")
	check(pitches.size() > 1, "and the pitch varies")
	audio.free()
	audio = _audio(_config())
	audio.walk(100.0)
	check_eq(audio.steps, 0, "Without step files, no step")
	audio.free()


func _test_web_gate() -> void:
	var audio := CampusAudio.new()
	audio.config = _config()
	audio.web_gate = true
	root.add_child(audio)
	audio.set_process(false)
	check(not audio.unlocked, "On the Web the campus waits for a press")
	audio._process(1.0)
	check(audio.get_children().all(func(node: Node) -> bool: return not (node as AudioStreamPlayer).playing), "and plays nothing before")
	var motion := InputEventMouseMotion.new()
	audio._input(motion)
	check(not audio.unlocked, "A mouse move is no press")
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.pressed = true
	audio._input(key)
	check(audio.unlocked, "A key press lets the sound start")
	audio.free()


func _test_missing_files() -> void:
	var empty := CampusAudioConfig.new()
	for zone in CONFIG.zones:
		empty.zones.append(_zone(zone.zone_id, false, false))
	var audio := _audio(empty)
	check(audio._music_stream == null, "Without music files there is no music stream")
	for zone in empty.zones:
		audio.set_state(zone, CampusAudio.Situation.EXPLORE)
		_run(audio, 0.5)
		audio.set_state(zone, CampusAudio.Situation.MINIGAME)
		_run(audio, 0.5)
	audio.walk(500.0)
	check(audio.get_children().all(func(node: Node) -> bool: return not (node as AudioStreamPlayer).playing), "Every zone without its files stays silent")
	check(audio.music_db() <= CampusAudio.SILENT_DB, "and nothing breaks")
	audio.free()


## The hosted Web page starts without the sounds: silence, then as if the player had just arrived.
func _test_late_sounds() -> void:
	var audio := _audio(CampusAudioConfig.new())
	audio.set_state(audio.config.zone_for(&"level_campus", Vector2.ZERO, {}), CampusAudio.Situation.EXPLORE)
	audio.walk(1000.0)
	audio.hold_music(true)
	audio.hold_music(false)
	_run(audio, 1.0)
	check(audio.zone == null and audio.steps == 0 and audio.music_db() <= CampusAudio.SILENT_DB, "Before the sounds arrive the campus is silent")
	var config := _config()
	audio.use_config(config)
	audio.set_state(config.zone(&"courtyard"), CampusAudio.Situation.EXPLORE)
	_run(audio, config.crossfade_seconds + 0.1)
	check(_near(audio.music_db(), 0.0) and audio._music_player.playing, "They arrive: the music fades in where the player stands")
	check(audio.ambience_db() > CampusAudio.SILENT_DB, "and the ambience")
	audio.free()
	audio = CampusAudio.new()
	root.add_child(audio)
	check(CampusAudio.is_complete() and audio.config == CONFIG, "A game that has the sounds uses them from the start")
	audio.free()


## WebPack against a small HTTP server: a failed answer is tried again, the pack's file can be loaded, an unreachable one ends.
func _test_web_pack() -> void:
	const FILE := "user://test_web_pack.pck"
	const INSIDE := "res://test_web_pack_inside.txt"
	var packer := PCKPacker.new()
	packer.pck_start(FILE)
	packer.add_file_from_buffer(INSIDE, "arrived".to_utf8_buffer())
	packer.flush()
	var content := FileAccess.get_file_as_bytes(FILE)
	var server := TCPServer.new()
	server.listen(0, "127.0.0.1")
	var asked := [0]
	var clients: Array[StreamPeerTCP] = []
	var answer := func() -> void:
		if not server.is_connection_available():
			return
		var client := server.take_connection()
		clients.append(client)
		asked[0] += 1
		var body: PackedByteArray = "no".to_utf8_buffer() if asked[0] == 1 else content
		client.put_data(("HTTP/1.1 %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % ["502 Bad Gateway" if asked[0] == 1 else "200 OK", body.size()]).to_utf8_buffer())
		client.put_data(body)
	process_frame.connect(answer)
	var arrived := [false]
	var pack := WebPack.new("http://127.0.0.1:%d/index.v1.campus_audio.pck" % server.get_local_port(), "user://test_web_pack_download.pck")
	pack.retry_seconds = 0.05
	pack.added.connect(func() -> void: arrived[0] = true)
	root.add_child(pack)
	for i in 600:
		if arrived[0]:
			break
		await process_frame
	check(arrived[0] and asked[0] == 2, "A failed download is tried again")
	check_eq(FileAccess.get_file_as_string(INSIDE), "arrived", "and the pack's files are in the game")
	process_frame.disconnect(answer)
	server.stop()
	var gone := WebPack.new("http://127.0.0.1:1/none.pck", "user://test_web_pack_download.pck")
	gone.retry_seconds = 0.01
	gone.added.connect(func() -> void: check(false, "Nothing arrives from nowhere"))
	root.add_child(gone)
	for i in 1200:
		if not is_instance_valid(gone):
			break
		await process_frame
	check(not is_instance_valid(gone), "A pack that never arrives is given up")
	for path: String in [FILE, "user://test_web_pack_download.pck"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_sliders() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var music_bus := AudioServer.get_bus_index(&"Music")
	var sfx_bus := AudioServer.get_bus_index(&"SFX")
	SettingsPage.apply_saved(LocalSettings.new(TEST_SETTINGS))
	check(is_equal_approx(AudioServer.get_bus_volume_db(music_bus), linear_to_db(0.6)), "Nhạc nền starts at 60%")
	check(is_equal_approx(AudioServer.get_bus_volume_db(sfx_bus), linear_to_db(0.8)), "Hiệu ứng starts at 80%")
	var menu := (load(GAME_MENU_SCENE) as PackedScene).instantiate() as GameMenu
	root.add_child(menu)
	await ticks(1)
	var page := menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	page.open(LocalSettings.new(TEST_SETTINGS), "Test")
	var music := page.get_node("%MusicSlider") as HSlider
	var sfx := page.get_node("%SfxSlider") as HSlider
	check(int(music.value) == 60 and int(sfx.value) == 80, "The sliders show the defaults")
	music.value = 35
	music.drag_ended.emit(true)
	sfx.value = 50
	sfx.drag_ended.emit(true)
	var saved := LocalSettings.new(TEST_SETTINGS)
	check(int(saved.value(SettingsPage.SECTION, "music", -1)) == 35 and int(saved.value(SettingsPage.SECTION, "sfx", -1)) == 50, "Both sliders are kept on this device")
	AudioServer.set_bus_volume_db(music_bus, 0.0)
	SettingsPage.apply_saved(LocalSettings.new(TEST_SETTINGS))
	check(is_equal_approx(AudioServer.get_bus_volume_db(music_bus), linear_to_db(0.35)), "and applied at the next start")
	page.open(LocalSettings.new(TEST_SETTINGS), "Test")
	check(int(music.value) == 35 and int(sfx.value) == 50, "The page opens with them")
	page.restore_defaults()
	check(int(music.value) == 60 and int(sfx.value) == 80, "Khôi phục mặc định puts 60% and 80% back")
	menu.free()
	for bus in [music_bus, sfx_bus]:
		AudioServer.set_bus_volume_db(bus, 0.0)
		AudioServer.set_bus_mute(bus, false)


func _test_ui_clicks() -> void:
	for cue: StringName in [&"focus", &"confirm"]:
		check(UiAudio.CUES[cue].get_length() < 0.15, "The UI click is under 150 ms: %s (%.3f s)" % [cue, UiAudio.CUES[cue].get_length()])
	var ui := UiAudio.new()
	root.add_child(Node.new())
	root.get_child(root.get_child_count() - 1).add_child(ui)
	await ticks(1)
	var pitches := {}
	var heard := record(ui.cue_played)
	for index in 12:
		await ticks(1)
		ui.play(&"confirm")
		var voice := ui._voice
		check(absf(voice.pitch_scale - 1.0) <= UiAudio.PITCH_JITTER[&"confirm"] + 0.0001, "A click's pitch stays within ±4%")
		pitches[snappedf(voice.pitch_scale, 0.0001)] = true
	check(pitches.size() > 1, "and varies from click to click")
	check_eq(heard.size(), 12, "Each cue is announced")
	ui.get_parent().free()


## Ten minutes of simulated walking, revisits, piano, matches and rests with the shipped resources.
func _test_route() -> void:
	var audio := _audio(CONFIG)
	var yard := CONFIG.zone(&"courtyard")
	var court := CONFIG.zone(&"basketball")
	audio.set_state(yard, CampusAudio.Situation.EXPLORE)
	_run(audio, 3.0)
	audio.set_state(court, CampusAudio.Situation.EXPLORE)
	_run(audio, 0.6)
	audio.set_state(CONFIG.zone(&"canteen"), CampusAudio.Situation.EXPLORE)
	_run(audio, 0.5)
	check(audio.clip() == yard, "Passing two zones does not change song")
	for cycle in 3:
		for zone in CONFIG.zones:
			audio.set_state(zone, CampusAudio.Situation.EXPLORE)
			await _run_long(audio, 5.0)
			check(_near(audio.ambience_db(), CONFIG.ambience_offset_db + zone.ambience_db), "Real ambience settles")
			if zone.music != null:
				check(audio.clip() == zone, "Correct track after dwell")
			if zone == court:
				audio.set_state(zone, CampusAudio.Situation.SHOOTOUT)
				await _run_long(audio, 5.0)
				check(_near(audio.layer_db(), 0.0), "Drums during shootout")
				audio.set_state(zone, CampusAudio.Situation.SCORED_MATCH)
				await _run_long(audio, 5.0)
				check(not audio._music_player.playing, "Match owns music")
			if zone.quiet_for_piano:
				audio.set_state(zone, CampusAudio.Situation.PIANO)
				await _run_long(audio, 5.0)
				check(not audio._music_player.playing, "Real piano zone quiet")
			audio.set_state(zone, CampusAudio.Situation.EXPLORE)
			await _run_long(audio, 100.0 if zone == yard else 11.0)
	check_eq(audio.enter_sounds, 0, "Doors are owned by the shell")
	audio.free()
