class_name MillionaireAudioController
extends Node
## The music of UITERS BILLIONAIRE (PD-112, CLASSROOM.md §9): which bed plays under the turn and which sting marks what
## just happened, decided from the snapshots ClassroomScreen receives, the same way offline and online. A view only.
## - Beds: two players on the Music bus that cross-fade. One looping bed per part of the ladder (questions 1-5, 6-10,
##   11-14, 15); from question 6 every question plays its bed a half step higher and faster. A lifeline that waits has
##   its own bed. Stream playback, as CampusAudio: the browser's Sample playback cannot fade a loop.
## - Stings: one player on the SFX bus, so a new sting stops the one before and two never overlap.
## - A snapshot that repeats the last one (a resend, a reconnect) changes nothing; the first snapshot of a screen
##   starts the bed of a turn already running but plays no sting.
## The campus music is not touched here: while in_turn() the shell reports a scored match and CampusAudio fades it out.
## The files are synthesised by tools/audio/make_cl_music.py: the beds are Ogg Vorbis, which is smaller to download, and
## the stings are WAV, which answers at once.

const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"
const BEDS: Dictionary[StringName, AudioStream] = {
	&"bed_1": preload("res://assets/audio/classroom/hotseat/bed_1.ogg"),
	&"bed_2": preload("res://assets/audio/classroom/hotseat/bed_2.ogg"),
	&"bed_3": preload("res://assets/audio/classroom/hotseat/bed_3.ogg"),
	&"bed_4": preload("res://assets/audio/classroom/hotseat/bed_4.ogg"),
	&"bed_help": preload("res://assets/audio/classroom/hotseat/bed_help.ogg"),
}
const STINGS: Dictionary[StringName, AudioStream] = {
	&"intro": preload("res://assets/audio/classroom/hotseat/intro.wav"),
	&"fifty": preload("res://assets/audio/classroom/hotseat/fifty.wav"),
	&"final": preload("res://assets/audio/classroom/hotseat/final.wav"),
	&"correct": preload("res://assets/audio/classroom/hotseat/correct.wav"),
	&"safe": preload("res://assets/audio/classroom/hotseat/safe.wav"),
	&"wrong": preload("res://assets/audio/classroom/hotseat/wrong.wav"),
	&"win": preload("res://assets/audio/classroom/hotseat/win.wav"),
	&"end_points": preload("res://assets/audio/classroom/hotseat/end_points.wav"),
	&"end_zero": preload("res://assets/audio/classroom/hotseat/end_zero.wav"),
}
## The first question of each bed, lowest first.
const TIERS: Dictionary[int, StringName] = {1: &"bed_1", 6: &"bed_2", 11: &"bed_3", 15: &"bed_4"}
const SAFE_STEPS := [5, 10, 15]
const BED_DB := -4.0
## How far the bed drops while an answer is locked and shown.
const DUCK_DB := -6.0
const STING_DB := -6.0
## A fader at this level is silent and its player stops; a bed that starts fades in from START_DB.
const SILENT_DB := -60.0
const START_DB := -30.0
## Seconds: bed to bed, into and out of a duck, and out after a wrong answer.
const CROSSFADE := 0.6
const DUCK := 0.2
const DROP := 0.3
## How many stings `played` keeps for tests.
const HISTORY := 64

## The stings played so far, newest last (at most HISTORY).
var played: Array[StringName] = []
## The bed that plays or fades in (&"": none) and its pitch.
var bed: StringName = &""
var bed_pitch: float = 1.0
var _beds: Array[AudioStreamPlayer] = []
## Each bed player's level now, where it goes and how fast (decibels a second).
var _now: Array[float] = [SILENT_DB, SILENT_DB]
var _goal: Array[float] = [SILENT_DB, SILENT_DB]
var _speed: Array[float] = [0.0, 0.0]
var _on: int = 0
var _sting: AudioStreamPlayer
## The last snapshot's phase ("" before the first), run, question and whether 50:50 was used.
var _phase: String = ""
var _run: int = -1
var _number: int = -1
var _halved: bool = false


func _ready() -> void:
	for index in 2:
		var player := _player(MUSIC_BUS)
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		player.volume_db = SILENT_DB
		_beds.append(player)
	_sting = _player(SFX_BUS)
	_sting.volume_db = STING_DB
	if OS.has_feature("web"):
		for stream: AudioStream in STINGS.values():
			if not AudioServer.is_stream_registered_as_sample(stream):
				AudioServer.register_stream_as_sample(stream)


func _process(delta: float) -> void:
	advance(delta)


## Whether a turn is on (anything but the lobby): the campus music stays out meanwhile.
func in_turn() -> bool:
	return _phase not in ["", "lobby"]


## The bed and the pitch (half steps above the recording) of question `number`.
static func bed_of(number: int) -> Array:
	var first := 1
	for start: int in TIERS:
		if number >= start:
			first = start
	return [TIERS[first], 0 if first == 1 else number - first]


## A snapshot arrived (ClassroomScreen.show_state): the music follows what changed since the last one.
func apply(data: Dictionary) -> void:
	var phase: String = data.phase
	var run := int(data.run)
	var number := int(data.number)
	var halved: bool = data.get("used", []).has(ClassRules.Action.HALF)
	var first := _phase == ""
	var changed := phase != _phase or run != _run or number != _number
	var cut := halved and not _halved and run == _run and phase == "question"
	_phase = phase
	_run = run
	_number = number
	_halved = halved
	if cut and not first:
		_play(&"fifty")
	if not changed:
		return
	match phase:
		"lobby":
			_set_bed(&"", 1.0, CROSSFADE)
		"intro":
			_set_bed(&"", 1.0, CROSSFADE)
			if not first:
				_play(&"intro")
		"question":
			var choice := bed_of(number)
			_set_bed(choice[0], pow(2.0, choice[1] / 12.0), CROSSFADE)
		"help":
			_set_bed(&"bed_help", 1.0, DROP)
		"locked":
			_duck()
			if not first:
				_play(&"final")
		"reveal":
			if data.get("answer", -1) == data.get("choice", -2):
				_duck()
				if not first:
					_play(&"safe" if number in SAFE_STEPS else &"correct")
			else:
				_set_bed(&"", 1.0, DROP)
				if not first:
					_play(&"wrong")
		"result":
			_set_bed(&"", 1.0, DROP)
			var result: Dictionary = data.get("result", {})
			if not first:
				if int(result.get("step", 0)) == 15:
					_play(&"win")
				else:
					_play(&"end_points" if int(result.get("score", 0)) > 0 else &"end_zero")


## The faders move by `delta` seconds; a bed that reached silence stops.
func advance(delta: float) -> void:
	for index in _beds.size():
		if _now[index] == _goal[index]:
			continue
		_now[index] = move_toward(_now[index], _goal[index], _speed[index] * delta)
		_beds[index].volume_db = _now[index]
		if _now[index] <= SILENT_DB:
			_beds[index].stop()


## The level of the bed that plays (SILENT_DB: none), and whether two beds sound at once (a cross-fade).
func bed_db() -> float:
	return _now[_on]


func crossfading() -> bool:
	return _beds[0].playing and _beds[1].playing


func _play(cue: StringName) -> void:
	_sting.stream = STINGS[cue]
	_sting.play()
	played.append(cue)
	if played.size() > HISTORY:
		played.remove_at(0)


## `wanted` at `pitch` becomes the bed within `seconds`: the same bed at the same pitch goes on playing (and comes
## back up from a duck); another one starts on the other player while this one fades out.
func _set_bed(wanted: StringName, pitch: float, seconds: float) -> void:
	if wanted == bed and is_equal_approx(pitch, bed_pitch):
		if wanted != &"":
			_fade(_on, BED_DB, seconds)
		return
	_fade(_on, SILENT_DB, seconds)
	bed = wanted
	bed_pitch = pitch
	if wanted == &"":
		return
	_on = 1 - _on
	var player := _beds[_on]
	player.stream = BEDS[wanted]
	player.pitch_scale = pitch
	_now[_on] = START_DB
	player.volume_db = START_DB
	player.play()
	_fade(_on, BED_DB, seconds)


func _duck() -> void:
	if bed != &"":
		_fade(_on, BED_DB + DUCK_DB, DUCK)


func _fade(index: int, to: float, seconds: float) -> void:
	_goal[index] = to
	_speed[index] = absf(to - _now[index]) / maxf(seconds, 0.01)


func _player(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	if AudioServer.get_bus_index(bus) >= 0:
		player.bus = bus
	add_child(player)
	return player
