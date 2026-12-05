class_name VersusAudio
extends Node
## The sound of the versus match (G8S S1, PD-060): a pool of players for the cues of a VersusSounds on the SFX bus,
## the crowd loop (SFX) whose level follows the match's tension, and the music loop (Music). The volume sliders of
## the settings page move those buses. A view only: it never touches the match; VersusScreen tells it what to play.

const SFX_BUS := &"SFX"
const MUSIC_BUS := &"Music"
## How many played cues `played` keeps for tests.
const HISTORY := 64

var sounds: VersusSounds
## The cues played so far, newest last (at most HISTORY).
var played: Array[StringName] = []
var tense: bool = false
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _crowd: AudioStreamPlayer
var _music: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func setup(sound_set: VersusSounds, rng_seed: int) -> void:
	sounds = sound_set
	_rng.seed = rng_seed
	for index in sounds.voices:
		_players.append(_player(SFX_BUS))
	_crowd = _player(SFX_BUS)
	_crowd.stream = sounds.crowd
	_crowd.volume_db = sounds.crowd_calm_db
	_music = _player(MUSIC_BUS)
	_music.stream = sounds.music
	_music.volume_db = sounds.music_db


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
	for player in [_crowd, _music]:
		if player.stream != null and not player.playing:
			player.play()


func stop_loops() -> void:
	_crowd.stop()
	_music.stop()


func set_paused(paused: bool) -> void:
	for player in [_crowd, _music]:
		player.stream_paused = paused


func loops_playing() -> bool:
	return _crowd.playing and _music.playing


## One frame: the crowd moves towards its calm or tense level.
func advance() -> void:
	var target := sounds.crowd_tense_db if tense else sounds.crowd_calm_db
	_crowd.volume_db = move_toward(_crowd.volume_db, target, sounds.crowd_slew_db)


func crowd_db() -> float:
	return _crowd.volume_db


func _player(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	if AudioServer.get_bus_index(bus) >= 0:
		player.bus = bus
	add_child(player)
	return player
