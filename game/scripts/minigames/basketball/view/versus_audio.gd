class_name VersusAudio
extends Node
## The sound of the versus match (G8S S1, PD-060): a pool of players for the cues of a VersusSounds on the SFX bus,
## the crowd loop (SFX) whose level follows the match's tension, and the music loop (Music). The volume sliders of
## the settings page move those buses. A view only: it never touches the match; VersusScreen tells it what to play.
## On the Web the browser plays every sound itself (Sample playback, PD-051): setup() hands it every sound at once, as
## PoolAudio does, since a sound first handed over when it plays comes late (AUD-04). The browser also restarts a loop
## with a gap, so the crowd is two players taking turns: the next one starts before the file ends and they
## cross-fade, and the one that ends stops before the browser reaches the end of the file.

const SFX_BUS := &"SFX"
const MUSIC_BUS := &"Music"
## How many played cues `played` keeps for tests.
const HISTORY := 64
## How long the two crowd players overlap (seconds), ending CROWD_MARGIN before the end of the file.
const CROWD_FADE := 0.5
const CROWD_MARGIN := 0.1

var sounds: VersusSounds
## The cues played so far, newest last (at most HISTORY).
var played: Array[StringName] = []
var tense: bool = false
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
## The crowd player that sounds, and the one that takes over from it.
var _crowd: AudioStreamPlayer
var _crowd_next: AudioStreamPlayer
## The crowd's level (decibels), which the tension moves; the two players fade around it.
var _crowd_level: float = 0.0
## Seconds since `_crowd` started: counted here in real time and not asked of the player, which has no position
## without a sound device (and on the Web the browser plays it). It stands still while the loops are stopped or paused.
var _crowd_age: float = 0.0
## Whether `_crowd_next` has started and the two cross-fade.
var _overlapping: bool = false
var _loops_on: bool = false
var _paused: bool = false
## How many times a crowd player started, for tests.
var crowd_starts: int = 0
var _music: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()
## Whether this is the Web build, and how a sound is handed to the browser (tests replace both).
var web: bool = OS.has_feature("web")
var register_sample: Callable = Callable(AudioServer, &"register_stream_as_sample")


func setup(sound_set: VersusSounds, rng_seed: int) -> void:
	sounds = sound_set
	_rng.seed = rng_seed
	for index in sounds.voices:
		_players.append(_player(SFX_BUS))
	_crowd_level = sounds.crowd_calm_db
	_crowd = _player(SFX_BUS)
	_crowd_next = _player(SFX_BUS)
	for player in [_crowd, _crowd_next]:
		player.stream = sounds.crowd
		player.volume_db = _crowd_level
	_music = _player(MUSIC_BUS)
	_music.stream = sounds.music
	_music.volume_db = sounds.music_db
	if web:
		var streams: Array[AudioStream] = []
		for stream: AudioStream in sounds.cues.values():
			if not streams.has(stream):
				streams.append(stream)
		streams.append_array([sounds.crowd, sounds.music])
		for stream in streams:
			if stream != null and not AudioServer.is_stream_registered_as_sample(stream):
				register_sample.call(stream)


## Plays cue `cue` `extra_db` louder with optional `pitch_mult` scaling (false when there is no such cue).
func play(cue: StringName, extra_db: float = 0.0, pitch_mult: float = 1.0) -> bool:
	var stream: AudioStream = sounds.cues.get(cue)
	if stream == null:
		return false
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream
	player.volume_db = float(sounds.cue_db.get(cue, 0.0)) + extra_db
	player.pitch_scale = (1.0 + _rng.randf_range(-sounds.pitch_jitter, sounds.pitch_jitter)) * pitch_mult
	player.play()
	played.append(cue)
	if played.size() > HISTORY:
		played.remove_at(0)
	return true


## Plays the cue a match event plays by itself, if it has one.
func on_event(kind: StringName) -> bool:
	return sounds.event_cues.has(kind) and play(sounds.event_cues[kind])


func start_loops() -> void:
	if _crowd.stream != null and not _loops_on:
		_crowd.volume_db = _crowd_level
		_crowd.play()
		_crowd_age = 0.0
		crowd_starts += 1
	_loops_on = true
	if _music.stream != null and not _music.playing:
		_music.play()


func stop_loops() -> void:
	_loops_on = false
	_overlapping = false
	_crowd.stop()
	_crowd_next.stop()
	_music.stop()


func set_paused(paused: bool) -> void:
	_paused = paused
	for player in [_crowd, _crowd_next, _music]:
		player.stream_paused = paused


func loops_playing() -> bool:
	return _crowd.playing and _music.playing


## One frame of the match: the crowd moves towards its calm or tense level.
func advance() -> void:
	var target := sounds.crowd_tense_db if tense else sounds.crowd_calm_db
	_crowd_level = move_toward(_crowd_level, target, sounds.crowd_slew_db)
	_mix_crowd()


## The crowd's clock runs in real time, whatever the screen does with the match (slow motion, a held drawing).
func _process(delta: float) -> void:
	if not _loops_on or _paused or sounds == null or _crowd.stream == null:
		return
	var fade_end := _crowd.stream.get_length() - CROWD_MARGIN
	var fade_start := fade_end - CROWD_FADE
	if fade_start <= 0.0:
		return
	_crowd_age += delta
	if not _overlapping and _crowd_age >= fade_start:
		_overlapping = true
		_crowd_next.volume_db = -80.0
		_crowd_next.play()
		crowd_starts += 1
	if _overlapping and _crowd_age >= fade_end:
		_overlapping = false
		_crowd.stop()
		var ended := _crowd
		_crowd = _crowd_next
		_crowd_next = ended
		# The new one started at fade_start; after a long frame (a hidden tab) it takes over at once.
		_crowd_age = minf(_crowd_age - fade_start, fade_start)
	_mix_crowd()


## The crowd players' levels: the crowd's level, shared between the two while they overlap. Equal power: the two
## murmurs are unlike each other, so their powers add.
func _mix_crowd() -> void:
	if not _overlapping:
		_crowd.volume_db = _crowd_level
		return
	var fade_start := _crowd.stream.get_length() - CROWD_MARGIN - CROWD_FADE
	var share := clampf((_crowd_age - fade_start) / CROWD_FADE, 0.0, 1.0) * PI * 0.5
	_crowd.volume_db = _crowd_level + maxf(linear_to_db(cos(share)), -80.0)
	_crowd_next.volume_db = _crowd_level + maxf(linear_to_db(sin(share)), -80.0)


func crowd_db() -> float:
	return _crowd_level


func _player(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	if AudioServer.get_bus_index(bus) >= 0:
		player.bus = bus
	add_child(player)
	return player
