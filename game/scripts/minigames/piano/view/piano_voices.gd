class_name PianoVoices
extends Node
## The sound of the piano minigame (G7, PD-051): a pool of players for the synthesised samples (one WAV per pitch,
## tools/audio/make_piano_samples.py) on the Piano bus, the calibration tick, and the song's track: a silent stream
## whose playback position is the audio clock PianoClock is steered by. Up to VOICES notes sound at once; one more fades
## the note closest to its end out quickly. No rules here.
## The samples are shared by every PianoVoices and kept for the session (PERF-03): each is loaded, and on the Web
## registered as a sample, once. A PianoVoices with `warms` set (the song list's) loads the ones not loaded yet in the
## background, one a frame, so that a play rarely has one left to load.

const SAMPLE_PATH := "res://assets/audio/piano/piano_%03d.wav"
const TICK: AudioStream = preload("res://assets/audio/piano/tick.wav")
const BUS := &"Piano"
const VOICES := 32
## Players beyond VOICES, for the notes being faded out to make room.
const SPARE := 8
## How a note that ends fades (the damper falling on the string).
const RELEASE_S := 0.25
## How a note that makes room fades.
const CUT_S := 0.04
## How fast a soft note swells, and how long it then sounds at least.
const SWELL_S := 0.02
const SWOLLEN_S := 0.15
const SILENT_DB := 60.0
## The silent track is low quality on purpose: only its position matters.
const TRACK_RATE := 8000
## The pitches a sample may exist for (MIDI numbers).
const LOWEST := 0
const HIGHEST := 127

## Pitch → its sample, or null when there is none: shared, kept for the session.
static var _samples: Dictionary[int, AudioStream] = {}
## How many samples were loaded (and on the Web registered) this session (tests).
static var prepared: int = 0
## The next pitch the background loading looks at.
static var _warm_next: int = LOWEST

## Loads the samples not loaded yet, one a frame, while in the tree.
var warms: bool = false

var _pool: Array[Voice] = []
## The number of the last note played.
var _last_note: int = 0
var _track: AudioStreamPlayer
var _tick: AudioStreamPlayer


## One player of the pool and the note it sounds.
class Voice:
	extends RefCounted
	var player: AudioStreamPlayer
	var note: int = -1
	## Whether the note has a length; one without rings out.
	var ends: bool = false
	## When the note is over (Time.get_ticks_msec).
	var over_at: int = 0
	## Being faded out to make room.
	var cut: bool = false
	var fade: Tween

	func is_idle() -> bool:
		return not player.playing or Time.get_ticks_msec() >= over_at


func _ready() -> void:
	for index in VOICES + SPARE:
		var voice := Voice.new()
		voice.player = _player()
		_pool.append(voice)
	_track = _player()
	_tick = _player()
	_tick.stream = TICK
	set_process(warms and not is_warm())


func _process(_delta: float) -> void:
	if not warms or not warm_one():
		set_process(false)


## Plays the sample of `midi` for `length_ms` or, at 0, until it rings out. Returns the note's number (for swell()), or
## -1 when the song set has no such pitch.
func play(midi: int, volume_db: float = 0.0, length_ms: int = 0) -> int:
	load_sample(midi)
	var stream := _samples[midi]
	if stream == null:
		return -1
	var voice := _take_voice()
	_last_note += 1
	voice.note = _last_note
	voice.cut = false
	voice.ends = length_ms > 0
	voice.over_at = Time.get_ticks_msec() + ceili(stream.get_length() * 1000.0)
	if voice.fade != null:
		voice.fade.kill()
	voice.player.stream = stream
	voice.player.volume_db = volume_db
	voice.player.play()
	if voice.ends:
		_release(voice, create_tween(), volume_db, length_ms / 1000.0, RELEASE_S)
	return voice.note


## Every note fades out at once, over `seconds`.
func silence(seconds: float = CUT_S) -> void:
	for voice in _pool:
		if voice.is_idle() or voice.cut:
			continue
		voice.cut = true
		if voice.fade != null:
			voice.fade.kill()
		_release(voice, create_tween(), voice.player.volume_db, 0.0, seconds)


## Brings the note `note` (from play()) to `volume_db` without striking it again; false when it no longer sounds.
func swell(note: int, volume_db: float) -> bool:
	for voice in _pool:
		if voice.note != note or voice.cut or voice.is_idle():
			continue
		var left := (voice.over_at - Time.get_ticks_msec()) / 1000.0 - RELEASE_S
		if voice.fade != null:
			voice.fade.kill()
		var fade := create_tween()
		fade.tween_property(voice.player, ^"volume_db", volume_db, SWELL_S)
		voice.fade = fade
		if voice.ends:
			_release(voice, fade, volume_db, maxf(left, SWOLLEN_S), RELEASE_S)
		return true
	return false


## Loads the sample of `midi` ahead of its first play(), which on the Web would otherwise be late. Once a session.
static func load_sample(midi: int) -> void:
	if _samples.has(midi):
		return
	var path := SAMPLE_PATH % midi
	var stream := load(path) as AudioStream if ResourceLoader.exists(path) else null
	_samples[midi] = stream
	if stream == null:
		return
	prepared += 1
	if OS.has_feature("web") and not AudioServer.is_stream_registered_as_sample(stream):
		AudioServer.register_stream_as_sample(stream)


static func has_sample(midi: int) -> bool:
	return _samples.get(midi) != null


## Whether every sample has been loaded.
static func is_warm() -> bool:
	return _warm_next > HIGHEST


## Loads the next sample not loaded yet; false when there was none left.
static func warm_one() -> bool:
	while _warm_next <= HIGHEST:
		var midi := _warm_next
		_warm_next += 1
		if not _samples.has(midi) and ResourceLoader.exists(SAMPLE_PATH % midi):
			load_sample(midi)
			return true
	return false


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


## A player for one more note; with VOICES notes sounding, the one closest to its end makes room.
func _take_voice() -> Voice:
	var idle: Voice = null
	var fading: Voice = null
	var next: Voice = null
	var sounding := 0
	for voice in _pool:
		if voice.is_idle():
			idle = voice if idle == null else idle
		elif voice.cut:
			fading = voice if fading == null else fading
		else:
			sounding += 1
			if next == null or voice.over_at < next.over_at:
				next = voice
	if sounding >= VOICES:
		next.cut = true
		if next.fade != null:
			next.fade.kill()
		_release(next, create_tween(), next.player.volume_db, 0.0, CUT_S)
	return idle if idle != null else fading


## Ends the note of `voice` (now at `volume_db`) `after` seconds later, fading for `seconds`: the rest of `fade`.
func _release(voice: Voice, fade: Tween, volume_db: float, after: float, seconds: float) -> void:
	voice.fade = fade
	voice.over_at = Time.get_ticks_msec() + ceili((after + seconds) * 1000.0)
	if after > 0.0:
		fade.tween_interval(after)
	fade.tween_property(voice.player, ^"volume_db", volume_db - SILENT_DB, seconds)
	fade.tween_callback(voice.player.stop)
