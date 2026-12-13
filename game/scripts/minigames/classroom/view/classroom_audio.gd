class_name ClassroomAudio
extends Node
## The sounds of the classroom HUD (CLASSROOM.md §9, audit AUD-01): the projector switching on when a lesson starts, a
## tick at 3, 2 and 1 seconds left of a time to answer, "ting" when the player's own answer was right
## and "bụp" when it was wrong. A small pool of players on the SFX bus (the Hiệu ứng slider of Cài đặt), after
## PoolAudio; the streams are synthesised by tools/audio/make_cl_sfx.py. On the Web the browser plays every sound itself
## (Sample playback, PD-051): the sounds are handed to it when the screen opens, since a sound first handed over when
## it plays comes late. A view only: ClassroomScreen tells it what happened, it never decides anything.

const SFX_BUS := &"SFX"
const VOICES := 3
## How many played cues `played` keeps for tests.
const HISTORY := 64
const CUES: Dictionary[StringName, AudioStream] = {
	&"pulse": preload("res://assets/audio/classroom/pulse.wav"),
	&"lock": preload("res://assets/audio/classroom/lock.wav"),
	&"safe": preload("res://assets/audio/classroom/safe.wav"),
	&"applause": preload("res://assets/audio/classroom/applause.wav"),
	&"projector": preload("res://assets/audio/classroom/projector.wav"),
	&"tick": preload("res://assets/audio/classroom/tick.wav"),
	&"ting": preload("res://assets/audio/classroom/ting.wav"),
	&"bup": preload("res://assets/audio/classroom/bup.wav"),
}
const LEVEL_DB: Dictionary[StringName, float] = {
	&"pulse": -18.0, &"lock": -10.0, &"safe": -12.0, &"applause": -13.0,
	&"projector": -12.0, &"tick": -10.0, &"ting": -14.0, &"bup": -12.0,
}
## The last this many seconds of a countdown tick, one tick each.
const TICK_SECONDS := 3

## The cues played so far, newest last (at most HISTORY).
var played: Array[StringName] = []
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
## The second left at which the countdown on screen ticks next (0: no more ticks).
var _next_tick: int = 0


func _ready() -> void:
	for index in VOICES:
		var player := AudioStreamPlayer.new()
		if AudioServer.get_bus_index(SFX_BUS) >= 0:
			player.bus = SFX_BUS
		add_child(player)
		_players.append(player)
	if OS.has_feature("web"):
		for stream: AudioStream in CUES.values():
			if not AudioServer.is_stream_registered_as_sample(stream):
				AudioServer.register_stream_as_sample(stream)


## Plays `cue` at `pitch` (GameFeel's streak raises a right answer's ting); false when there is no such cue.
func play(cue: StringName, pitch: float = 1.0) -> bool:
	if not CUES.has(cue):
		return false
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = CUES[cue]
	player.volume_db = LEVEL_DB.get(cue, 0.0)
	player.pitch_scale = pitch
	player.play()
	played.append(cue)
	if played.size() > HISTORY:
		played.remove_at(0)
	return true


## A countdown of `total_ms` starts: it will tick at each of the last TICK_SECONDS whole seconds it passes (a
## countdown of 3 s or less does not tick at its start).
func start_countdown(total_ms: int) -> void:
	_next_tick = clampi((total_ms - 1) / 1000, 0, TICK_SECONDS)


## The countdown on screen has `left_ms` left (it follows the server's clock): a tick when it reaches the next of
## its last seconds. A countdown that jumped past several (a hidden tab) ticks once.
func follow_countdown(left_ms: int) -> void:
	if _next_tick < 1 or left_ms <= 0 or left_ms > _next_tick * 1000:
		return
	play(&"tick")
	_next_tick = mini(_next_tick - 1, (left_ms - 1) / 1000)


## The countdown on screen stops ticking (its frame closed).
func stop_countdown() -> void:
	_next_tick = 0
