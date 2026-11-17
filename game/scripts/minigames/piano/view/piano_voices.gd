class_name PianoVoices
extends Node
## The sound of the piano minigame (G7, PD-051): a pool of players for the synthesised samples (one WAV per pitch,
## tools/audio/make_piano_samples.py) on the Piano bus, the calibration tick, and the song's track: a silent stream
## whose playback position is the audio clock PianoClock is steered by. No rules here.

const SAMPLE_PATH := "res://assets/audio/piano/piano_%03d.wav"
const TICK: AudioStream = preload("res://assets/audio/piano/tick.wav")
const BUS := &"Piano"
const VOICES := 16
## The silent track is low quality on purpose: only its position matters.
const TRACK_RATE := 8000

var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _track: AudioStreamPlayer
var _tick: AudioStreamPlayer
var _streams: Dictionary[int, AudioStream] = {}


func _ready() -> void:
	for index in VOICES:
		_players.append(_player())
	_track = _player()
	_tick = _player()
	_tick.stream = TICK


## Plays the sample of `midi` (false when the song set has no such pitch).
func play(midi: int, volume_db: float = 0.0) -> bool:
	var stream := _stream(midi)
	if stream == null:
		return false
	var player := _players[_next]
	_next = (_next + 1) % VOICES
	player.stream = stream
	player.volume_db = volume_db
	player.play()
	return true


func play_tick() -> void:
	_tick.play()


## Starts the silent track of `seconds` at `from` seconds; its position is the audio clock.
func start_track(seconds: float, from: float = 0.0) -> void:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = TRACK_RATE
	var data := PackedByteArray()
	data.resize(ceili(seconds * TRACK_RATE))
	stream.data = data
	_track.stream = stream
	_track.play(maxf(from, 0.0))


func stop_track() -> void:
	_track.stop()


## Milliseconds of the track that have been heard, or -1 while it is not playing (or has not started to sound).
func track_ms() -> float:
	if not _track.playing:
		return -1.0
	var position := _track.get_playback_position()
	if position <= 0.0:
		return -1.0
	return (position + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()) * 1000.0


func _player() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	if AudioServer.get_bus_index(BUS) >= 0:
		player.bus = BUS
	add_child(player)
	return player


func _stream(midi: int) -> AudioStream:
	if not _streams.has(midi):
		var path := SAMPLE_PATH % midi
		_streams[midi] = load(path) as AudioStream if ResourceLoader.exists(path) else null
	return _streams[midi]
