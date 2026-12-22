class_name CampusAudio
extends Node
## The campus's music, ambience and footsteps, by zone (CampusAudioConfig, data/audio/campus_audio.tres). A view of the
## shell: it reads where the player is (the level, and on the campus the nearest location anchor) and what the player
## does (ModeController), and never changes either.
## Music: one AudioStreamInteractive with a clip per zone that has music, so zone to zone is the stream's own
## cross-fade (on the next bar when both clips share a tempo). The basketball court's clip is an
## AudioStreamSynchronized of its music and its drum layer, the layer silent except during shootout play. The ambience
## is two players that cross-fade. Every player uses Stream playback, so the Web build mixes them in the engine (the
## browser's Sample playback plays neither stream type and restarts a loop with a gap).
## Levels follow levels(): a minigame lowers the music by minigame_duck_db, a dialogue or a jingle by jingle_duck_db,
## the piano (one's own, or someone playing nearby in a quiet zone) silences it; after a loop or two the music rests
## and only the ambience plays for rest_seconds. On the Web nothing starts before the first press (autoplay rule).
## Missing files leave their part silent. The hosted Web page leaves all of them out of its first download (PD-121):
## is_complete() is false then, and everything is silent until the shell's WebPack arrives and use_config() is called.

enum Situation { EXPLORE, DIALOGUE, MINIGAME, PIANO, SHOOTOUT, SCORED_MATCH }

const CONFIG := "res://data/audio/campus_audio.tres"
const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"
## A fader at this level is silent and its player stops.
const SILENT_DB := -60.0
## A jump longer than this between two frames is a teleport (a door, a spawn), not a walk.
const TELEPORT := 64.0

## Set before the node enters the tree (tests), else CONFIG when the game has it; use_config() changes it later.
@export var config: CampusAudioConfig

## Whether sound waits for the first press (the Web build; tests clear it).
var web_gate: bool = OS.has_feature("web")
var unlocked: bool = false
## Where the player is and what the player does (read from the bound shell each frame, or set by set_state).
var zone: CampusAudioZone
var situation: Situation = Situation.EXPLORE
var resting: bool = false
## Seconds the music stays ducked for a jingle.
var jingle_left: float = 0.0
## Footsteps and enter sounds played so far (tests).
var steps: int = 0
var enter_sounds: int = 0
## () -> bool: whether the player's own piano is open.
var piano_open: Callable = func() -> bool: return false
## () -> Situation for games other than piano, supplied by the shell.
var match_situation: Callable = func() -> Situation: return Situation.MINIGAME
var _dwell: float = 0.0
var _previous_step: int = -1
var _pianists: Dictionary[int, bool] = {}
## Whether someone else played the piano at the last set_state.
var _heard_piano: bool = false
var _level_host: LevelHost
var _modes: ModeController
var _facade: LevelFacade
var _anchors: Dictionary[StringName, Vector2] = {}
var _music_player: AudioStreamPlayer
var _music_stream: AudioStreamInteractive
## The synchronized clip of each zone with a layer (its second stream is the layer).
var _syncs: Dictionary[CampusAudioZone, AudioStreamSynchronized] = {}
var _ambience: Array[AudioStreamPlayer] = []
var _ambience_faders: Array[Fader] = []
var _ambience_on: int = 0
var _sfx: AudioStreamPlayer
var _music := Fader.new()
var _layer := Fader.new()
## The clip the music plays (a zone with music), and how long it has been heard since it started or rested.
var _clip: CampusAudioZone
var _clip_seconds: float = 0.0
var _loops_wanted: int = 1
var _rest_left: float = 0.0
## True while hold_music() keeps the music out.
var _music_held: bool = false
var _last_step: Vector2 = Vector2.INF
var _walked: float = 0.0
var _had_zone: bool = false
var _rng := RandomNumberGenerator.new()


## A level that reaches its target `seconds` after set().
class Fader:
	extends RefCounted
	var now: float = SILENT_DB
	var target: float = SILENT_DB
	var _speed: float = 0.0
	var _start: float
	var _progress: float = 1.0

	## A new target only: the fade under way keeps its pace when the target stays.
	func set_target(db: float, seconds: float) -> void:
		if is_equal_approx(db, target):
			return
		target = db
		_start = now
		_progress = 0.0
		_speed = 1.0 / maxf(seconds, 0.001)

	## Ambience pairs interpolate power in opposite directions so their sum stays flat.
	func step(delta: float, power: bool = false) -> void:
		_progress = minf(1.0, _progress + _speed * delta)
		if _progress >= 0.99999:
			now = target
		elif power:
			var energy := lerpf(db_to_linear(2.0 * _start), db_to_linear(2.0 * target), _progress)
			now = linear_to_db(energy) * 0.5
		else:
			now = lerpf(_start, target, _progress)

	func silent() -> bool:
		return now <= SILENT_DB and target <= SILENT_DB


func _ready() -> void:
	unlocked = not web_gate
	if config == null:
		config = load(CONFIG) as CampusAudioConfig if is_complete() else CampusAudioConfig.new()
	_rng.randomize()
	_music_player = _player(MUSIC_BUS)
	_music_stream = _build_music()
	_music_player.stream = _music_stream
	for index in 2:
		_ambience.append(_player(MUSIC_BUS))
		_ambience_faders.append(Fader.new())
	_sfx = _player(SFX_BUS)
	_loops_wanted = _pick_loops()


## Whether the game has its campus sounds already.
static func is_complete() -> bool:
	return ResourceLoader.exists(CONFIG)


## Plays by `value` from now on, as if the player had just arrived where they stand.
func use_config(value: CampusAudioConfig) -> void:
	config = value
	_music_player.stop()
	_syncs.clear()
	_music_stream = _build_music()
	_music_player.stream = _music_stream
	_loops_wanted = _pick_loops()
	zone = null
	_clip = null
	_had_zone = false


## The shell's sources: where the player is (LevelHost), what the player does (ModeController), who plays the piano
## nearby (NetClient), the jingles (UiAudio) and whether the player's own piano is open.
func bind(level_host: LevelHost, modes: ModeController, net: NetClient, ui_audio: UiAudio, own_piano: Callable, match_state: Callable = Callable()) -> void:
	if match_state.is_valid():
		match_situation = match_state
	_level_host = level_host
	_modes = modes
	piano_open = own_piano
	level_host.level_loaded.connect(_on_level_loaded)
	if level_host.facade() != null:
		_on_level_loaded(level_host.facade())
	net.piano_session_received.connect(func(peer: int, playing: bool, _at_ms: int, _song: String) -> void:
		if playing:
			_pianists[peer] = true
		else:
			_pianists.erase(peer))
	net.piano_finished_received.connect(func(peer: int) -> void: _pianists.erase(peer))
	net.level_changed.connect(func(_level: StringName) -> void: _pianists.clear())
	net.disconnected.connect(func() -> void: _pianists.clear())
	ui_audio.cue_played.connect(func(cue: StringName) -> void:
		if config.duck_cues.has(cue):
			duck_for(UiAudio.CUES[cue].get_length()))


## Ducks the music by jingle_duck_db for `seconds` (a jingle); it comes back within restore_seconds after.
func duck_for(seconds: float) -> void:
	var was_ducked := jingle_left > 0.0
	jingle_left = maxf(jingle_left, seconds)
	if not was_ducked:
		_retarget(config.duck_seconds, config.restore_seconds)


## Keeps the music out while `on`, the ambience alone playing; let in again it starts from its beginning, a rest under
## way or not (the first pass through gate A, PX-44).
func hold_music(on: bool) -> void:
	if on == _music_held:
		return
	_music_held = on
	if not on:
		resting = false
	_retarget(config.duck_seconds, config.duck_seconds)


## Whether someone else plays the piano in the player's level.
func piano_heard() -> bool:
	return not _pianists.is_empty()


func music_db() -> float:
	return _music.now


func layer_db() -> float:
	return _layer.now


## The level of the ambience player that sounds now.
func ambience_db() -> float:
	return _ambience_faders[_ambience_on].now


## The clip the music plays (its zone), or null.
func clip() -> CampusAudioZone:
	return _clip


## The target levels (decibels) of the music, the ambience and the layer in zone `at` (null: silence).
static func levels(cfg: CampusAudioConfig, at: CampusAudioZone, doing: Situation, piano_nearby: bool, rest: bool,
		jingle: bool) -> Dictionary:
	var result := {"music": SILENT_DB, "ambience": SILENT_DB, "layer": SILENT_DB}
	if at == null:
		return result
	var duck := 0.0
	if doing in [Situation.MINIGAME, Situation.PIANO, Situation.SHOOTOUT, Situation.SCORED_MATCH]:
		duck = cfg.minigame_duck_db
	if doing == Situation.DIALOGUE or jingle:
		duck = minf(duck, cfg.jingle_duck_db)
	var quiet := doing in [Situation.PIANO, Situation.SCORED_MATCH] or (piano_nearby and at.quiet_for_piano)
	if at.music != null and not rest and not quiet:
		result.music = maxf(at.music_db + duck, SILENT_DB)
		if at.layer != null and doing == Situation.SHOOTOUT:
			result.layer = 0.0  # Relative to the already ducked music player.
	if at.ambience != null:
		var ambience_duck := cfg.minigame_duck_db if doing in [Situation.MINIGAME, Situation.PIANO, Situation.SHOOTOUT, Situation.SCORED_MATCH] else 0.0
		result.ambience = maxf(at.ambience_db + cfg.ambience_offset_db + ambience_duck, SILENT_DB)
	return result


## Sets where the player is and what the player does, and moves the faders to the new levels over the time the change
## asks for: a zone cross-fades, a minigame or the piano (one's own, or someone else's starting or stopping) fades, a
## jingle or a dialogue ducks quickly and comes back within restore_seconds.
func set_state(at: CampusAudioZone, doing: Situation) -> void:
	var zone_changed := at != zone or not _had_zone
	var before := situation
	var was_ducked := before == Situation.DIALOGUE or jingle_left > 0.0
	var piano_changed := piano_heard() != _heard_piano
	_heard_piano = piano_heard()
	zone = at
	situation = doing
	if zone_changed:
		if _had_zone and at != null and at.enter_sound != null:
			_play_sfx(at.enter_sound, 0.0, 1.0)
			enter_sounds += 1
		_dwell = config.music_dwell_seconds if _had_zone and at != _clip and at != null and at.music != null else 0.0
		_had_zone = true
		if _dwell == 0.0:
			_switch_music(at)
		_change_ambience(at)
		var fade := config.minigame_fade_seconds if doing == Situation.SCORED_MATCH else config.crossfade_seconds
		_retarget(fade, config.crossfade_seconds)
	elif doing != before:
		var ducked := doing == Situation.DIALOGUE or jingle_left > 0.0
		if doing == Situation.PIANO or before == Situation.PIANO:
			_retarget(config.piano_fade_seconds, config.piano_fade_seconds)
		elif ducked != was_ducked and doing != Situation.MINIGAME:
			_retarget(config.duck_seconds, config.restore_seconds)
		else:
			_retarget(config.minigame_fade_seconds, config.minigame_fade_seconds)
	elif piano_changed:
		_retarget(config.piano_fade_seconds, config.piano_fade_seconds)


func _process(delta: float) -> void:
	if not unlocked:
		return
	if _level_host != null:
		_read_world()
	advance(delta)


## One step of time: the jingle, the rest and the faders move, players start and stop with their faders.
func advance(delta: float) -> void:
	if _dwell > 0.0:
		_dwell = maxf(0.0, _dwell - delta)
		if _dwell < 0.00001:
			_dwell = 0.0
			_switch_music(zone)
			_retarget(config.crossfade_seconds, config.crossfade_seconds)
	if jingle_left > 0.0:
		jingle_left = maxf(jingle_left - delta, 0.0)
		if jingle_left <= 0.0:
			_retarget(config.duck_seconds, config.restore_seconds)
	_count_loops(delta)
	_music.step(delta)
	_layer.step(delta)
	if _music.silent():
		if _music_player.playing:
			_music_player.stop()
			_clip_seconds = 0.0
	elif not _music_player.playing and _clip != null and _music_stream != null:
		_music_stream.initial_clip = _clip_index(_clip)
		_music_player.play()
	_music_player.volume_db = _music.now
	for entry in _syncs:
		_syncs[entry].set_sync_stream_volume(1, _layer.now if entry == _clip else SILENT_DB)
	for index in _ambience.size():
		var fader := _ambience_faders[index]
		fader.step(delta, true)
		_ambience[index].volume_db = fader.now
		if fader.silent() and _ambience[index].playing:
			_ambience[index].stop()


func _input(event: InputEvent) -> void:
	if unlocked:
		return
	if (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed():
		unlocked = true


func _on_level_loaded(facade: LevelFacade) -> void:
	_facade = facade
	_anchors.clear()
	_walked = 0.0
	_last_step = Vector2.INF
	if facade.locations != null:
		for id in facade.locations.get_location_ids():
			var anchor := facade.locations.get_location_anchor(id)
			if anchor != null:
				_anchors[id] = anchor.global_position


## Reads the zone from the player's level and position and the situation from the mode, and counts footsteps.
func _read_world() -> void:
	if _facade == null or not is_instance_valid(_facade) or _facade.player == null:
		return
	var at := _facade.player.global_position
	set_state(config.zone_for(_facade.level_id, at, _anchors, zone), _situation_now())
	if _last_step != Vector2.INF and situation == Situation.EXPLORE and not _facade.player.is_sitting():
		var moved := at.distance_to(_last_step)
		if moved < TELEPORT:
			walk(moved)
		else:
			_walked = 0.0
	else:
		_walked = 0.0
	_last_step = at


## The player walked `pixels`: a footstep every footstep_stride, from a random variant at a random pitch.
func walk(pixels: float) -> void:
	_walked += pixels
	if _walked < config.footstep_stride:
		return
	_walked = fmod(_walked, config.footstep_stride)
	if config.footsteps.is_empty():
		return
	var count := config.footsteps.size()
	var index := _rng.randi_range(0, count - 1)
	if count > 1 and index == _previous_step:
		index = (index + _rng.randi_range(1, count - 1)) % count
	_previous_step = index
	var stream := config.footsteps[index]
	if stream != null:
		var jitter := config.footstep_pitch_jitter
		_play_sfx(stream, config.footstep_db + _rng.randf_range(-1.2, 1.2), 1.0 + _rng.randf_range(-jitter, jitter))
		steps += 1


func _situation_now() -> Situation:
	match _modes.current():
		ModeController.Mode.DIALOGUE:
			return Situation.DIALOGUE
		ModeController.Mode.MINIGAME:
			return Situation.PIANO if piano_open.call() else match_situation.call()
	return Situation.EXPLORE


func _switch_music(at: CampusAudioZone) -> void:
	if at != null and at.music != null and at != _clip:
		resting = false
		_clip = at
		_clip_seconds = 0.0
		var playback: AudioStreamPlaybackInteractive = null
		if _music_player.playing and _music_player.has_stream_playback():
			playback = _music_player.get_stream_playback() as AudioStreamPlaybackInteractive
		if playback != null:
			playback.switch_to_clip(_clip_index(at))


func _change_ambience(at: CampusAudioZone) -> void:
	var wanted: AudioStream = at.ambience if at != null else null
	if wanted == null:
		return
	for index in 2:
		if _ambience[index].stream == wanted and _ambience[index].playing:
			_ambience_on = index
			return
	# On a third rapid change replace the quieter voice.
	_ambience_on = 0 if _ambience_faders[0].now < _ambience_faders[1].now else 1
	var kept := _ambience_faders[1 - _ambience_on]
	var replaced := _ambience_faders[_ambience_on]
	if not replaced.silent() and not kept.silent():
		kept.now = linear_to_db(db_to_linear(2.0 * kept.now) + db_to_linear(2.0 * replaced.now)) * 0.5
		kept.target = kept.now
	_ambience[_ambience_on].stream = wanted
	_ambience_faders[_ambience_on] = Fader.new()
	_ambience[_ambience_on].volume_db = SILENT_DB
	if unlocked:
		_ambience[_ambience_on].play()


## Sets every fader's target from levels(): `down` seconds for a level that drops, `up` for one that rises.
func _retarget(down: float, up: float) -> void:
	var wanted := levels(config, zone, situation, piano_heard(), resting, jingle_left > 0.0)
	if _dwell > 0.0:
		wanted.layer = SILENT_DB
		if _clip == null or _music.silent():
			wanted.music = SILENT_DB
	if _music_held:
		wanted.music = SILENT_DB
	_music.set_target(wanted.music, down if wanted.music < _music.now else up)
	_layer.set_target(wanted.layer, down if wanted.layer < _layer.now else up)
	for index in _ambience.size():
		var fader := _ambience_faders[index]
		var target: float = wanted.ambience if index == _ambience_on else SILENT_DB
		if not is_equal_approx(fader.target, target):
			fader.set_target(target, config.crossfade_seconds)
	if _ambience_faders[_ambience_on].target > SILENT_DB and not _ambience[_ambience_on].playing and unlocked:
		_ambience[_ambience_on].play()


## Counts the seconds the music is heard; after the loops wanted it rests for a random while, then plays again.
func _count_loops(delta: float) -> void:
	if resting:
		_rest_left -= delta
		if _rest_left <= 0.0:
			resting = false
			_clip_seconds = 0.0
			_loops_wanted = _pick_loops()
			_retarget(config.rest_fade_seconds, config.rest_fade_seconds)
		return
	if _clip == null or _clip != zone or _music.target <= SILENT_DB or _music.now <= SILENT_DB:
		return
	# NEXT_BAR may still be waiting on the outgoing clip.
	if _music_player.has_stream_playback():
		var playback := _music_player.get_stream_playback() as AudioStreamPlaybackInteractive
		if playback != null and playback.get_current_clip_index() != _clip_index(_clip):
			return
	_clip_seconds += delta
	var length := _clip.music.get_length()
	if length > 0.0 and _clip_seconds >= length * _loops_wanted:
		resting = true
		_rest_left = _rng.randf_range(config.rest_seconds_min, config.rest_seconds_max)
		_retarget(config.rest_fade_seconds, config.rest_fade_seconds)


func _pick_loops() -> int:
	return _rng.randi_range(config.loops_before_rest_min, maxi(config.loops_before_rest_min, config.loops_before_rest_max))


## The zones with music, in the order of their clips.
func _music_zones() -> Array[CampusAudioZone]:
	var found: Array[CampusAudioZone] = []
	for entry in config.zones:
		if entry.music != null:
			found.append(entry)
	return found


func _clip_index(at: CampusAudioZone) -> int:
	return _music_zones().find(at)


## The music stream: a clip per zone with music (null without any), and a cross-fade between every two, on the next
## bar when both share a tempo. The fade is counted in the source clip's beats, or in seconds without a tempo.
func _build_music() -> AudioStreamInteractive:
	var clips := _music_zones()
	if clips.is_empty():
		return null
	var stream := AudioStreamInteractive.new()
	stream.clip_count = clips.size()
	for index in clips.size():
		var entry := clips[index]
		var source: AudioStream = entry.music
		if entry.layer != null:
			var sync := AudioStreamSynchronized.new()
			sync.stream_count = 2
			sync.set_sync_stream(0, entry.music)
			sync.set_sync_stream(1, entry.layer)
			sync.set_sync_stream_volume(1, SILENT_DB)
			_syncs[entry] = sync
			source = sync
		stream.set_clip_name(index, entry.zone_id)
		stream.set_clip_stream(index, source)
		stream.set_clip_auto_advance(index, AudioStreamInteractive.AUTO_ADVANCE_DISABLED)
	# The tempo the engine reads is the clip stream's (the synchronized one for a zone with a layer).
	for from in clips.size():
		var from_bpm := tempo(stream.get_clip_stream(from))
		var beats: float = config.crossfade_seconds * from_bpm / 60.0 if from_bpm > 0.0 else config.crossfade_seconds
		for to in clips.size():
			if to == from:
				continue
			var same_tempo: bool = from_bpm > 0.0 and is_equal_approx(from_bpm, tempo(stream.get_clip_stream(to)))
			stream.add_transition(from, to,
					AudioStreamInteractive.TRANSITION_FROM_TIME_NEXT_BAR if same_tempo else AudioStreamInteractive.TRANSITION_FROM_TIME_IMMEDIATE,
					AudioStreamInteractive.TRANSITION_TO_TIME_START, AudioStreamInteractive.FADE_CROSS, beats)
	return stream


## The tempo the engine reads from `stream` (beats per minute, 0 without one): the `bpm` of an Ogg Vorbis or MP3
## stream (WAV has none), and for a synchronized stream its first sub-stream with a tempo.
static func tempo(stream: AudioStream) -> float:
	if stream is AudioStreamSynchronized:
		var sync := stream as AudioStreamSynchronized
		for index in sync.stream_count:
			var bpm := tempo(sync.get_sync_stream(index)) if sync.get_sync_stream(index) != null else 0.0
			if bpm != 0.0:
				return bpm
		return 0.0
	return float(stream.get(&"bpm")) if &"bpm" in stream else 0.0


func _play_sfx(stream: AudioStream, db: float, pitch: float) -> void:
	_sfx.stream = stream
	_sfx.volume_db = db
	_sfx.pitch_scale = pitch
	_sfx.play()


func _player(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	if AudioServer.get_bus_index(bus) >= 0:
		player.bus = bus
	player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	player.volume_db = SILENT_DB
	add_child(player)
	return player
