class_name GateOpening
extends Control
## The first pass through gate A (PX-44): the gate opens slowly, the camera glides up to Sân cờ while the school's name
## shows and the campus music comes in, then returns to the player. It plays when a quest step done here unlocks the map
## as the guard lets the player in. The server keeps that step, so an account sees it once and loaded progress never
## starts it. Every other pass has only the barrier's own quick opening.
## It holds MENU meanwhile: the player stands still, the HUD makes room and the notices wait. Any key, click or tap
## skips it from SKIP_AFTER on. Another level, or MENU released by someone else (the shell does it when the connection
## is lost), ends it at once. With Giảm chuyển động the camera stays where it is. Nothing is sent to the server: the
## others in the room see the player stand at the gate.

signal finished

enum Phase { IDLE, GATE, GLIDE, STAY, BACK }

const GATE_SECONDS := 0.8
const GLIDE_SECONDS := 3.0
const STAY_SECONDS := 0.7
const BACK_SECONDS := 1.5
const SKIP_AFTER := 0.3
const MAP_UNLOCKED := &"map_unlocked"

## Where the camera glides to, in campus coordinates: the flags and the UIT letters of Sân cờ, clear of the name.
@export var flag_yard := Vector2(-15, -990)

var _gameplay: GameplayRoot
var _audio: CampusAudio
var _settings_path: String
var _facade: LevelFacade
## The gate just let the player in for the first time; the quest step that says so follows.
var _first_pass: bool = false
var _phase: Phase = Phase.IDLE
## Seconds into the phase, and into the whole scene.
var _elapsed: float = 0.0
var _played: float = 0.0
var _skip: bool = false
## The camera to move (null with Giảm chuyển động), and what it follows meanwhile.
var _camera: PrototypeCamera
var _eye: Node2D

@onready var _name_plate: Control = %NamePlate


func _ready() -> void:
	hide()
	set_physics_process(false)
	_eye = Node2D.new()
	add_child(_eye)


func bind(gameplay: GameplayRoot, level_host: LevelHost, audio: CampusAudio, settings_path: String) -> void:
	_gameplay = gameplay
	_audio = audio
	_settings_path = settings_path
	level_host.level_loaded.connect(_on_level_loaded)
	gameplay.quest_tracker.quest_updated.connect(_on_quest_updated)
	gameplay.modes.mode_changed.connect(_on_mode_changed)


func is_playing() -> bool:
	return _phase != Phase.IDLE


## Ends the scene now and gives the controls and the camera back.
func stop() -> void:
	if is_playing():
		_end()
		_gameplay.modes.release(ModeController.Mode.MENU)


func _on_level_loaded(facade: LevelFacade) -> void:
	stop()
	_facade = facade
	_first_pass = false
	if facade.gate != null and not facade.gate.passage_granted.is_connected(_on_passage_granted):
		facade.gate.passage_granted.connect(_on_passage_granted)


func _on_passage_granted() -> void:
	_first_pass = not _gameplay.state.has_flag(MAP_UNLOCKED)


## Only a step done here emits this; progress loaded from the server does not.
func _on_quest_updated(_quest: QuestDefinition, _step: int) -> void:
	if _first_pass and _gameplay.state.has_flag(MAP_UNLOCKED):
		_first_pass = false
		# The guard's dialogue is still closing.
		_start.call_deferred()


func _start() -> void:
	if is_playing() or not _gameplay.modes.is_exploring() or not _gameplay.modes.request(ModeController.Mode.MENU):
		return
	_gameplay.toast.hold(true)
	_facade.gate.barrier.slide(GATE_SECONDS)
	if _audio != null:
		_audio.hold_music(true)
	var reduced := bool(LocalSettings.new(_settings_path).value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, false))
	_camera = null if reduced else _facade.camera as PrototypeCamera
	if _camera != null:
		_look(0.0)
		_camera.target = _eye
	_played = 0.0
	_skip = false
	_enter(Phase.GATE)
	set_physics_process(true)
	show()


func _enter(phase: Phase) -> void:
	_phase = phase
	_elapsed = 0.0
	_name_plate.visible = phase in [Phase.GLIDE, Phase.STAY]


func _physics_process(delta: float) -> void:
	if _skip:
		stop()
		return
	_played += delta
	_elapsed += delta
	match _phase:
		Phase.GATE:
			if _elapsed >= GATE_SECONDS:
				_enter(Phase.GLIDE)
				if _audio != null:
					_audio.hold_music(false)
		Phase.GLIDE:
			_look(_elapsed / GLIDE_SECONDS)
			if _elapsed >= GLIDE_SECONDS:
				if _camera != null:
					_enter(Phase.STAY)
				else:
					stop()
		Phase.STAY:
			if _elapsed >= STAY_SECONDS:
				_enter(Phase.BACK)
		Phase.BACK:
			_look(1.0 - _elapsed / BACK_SECONDS)
			if _elapsed >= BACK_SECONDS:
				stop()


## Puts the eye on the way from the player (0) to the flag yard (1), on whole pixels as the camera follows its target.
func _look(weight: float) -> void:
	_eye.global_position = _facade.player.global_position.lerp(flag_yard, smoothstep(0.0, 1.0, weight)).round()


## Presses stay here while the scene plays, so the one that skips it does nothing else. The end waits for the next tick:
## a tap also arrives as a click. Releases go on to whoever saw the press.
func _input(event: InputEvent) -> void:
	if not is_playing() or not event.is_pressed():
		return
	get_viewport().set_input_as_handled()
	if _played >= SKIP_AFTER and not event.is_echo():
		_skip = true


func _on_mode_changed(mode: ModeController.Mode) -> void:
	if is_playing() and mode != ModeController.Mode.MENU:
		_end()


func _end() -> void:
	_phase = Phase.IDLE
	set_physics_process(false)
	_name_plate.hide()
	hide()
	if is_instance_valid(_camera):
		_camera.target = _facade.player
		_camera.snap_to_target()
	_camera = null
	if _audio != null:
		_audio.hold_music(false)
	# The step's card opened under the scene: it shows again, for its full time.
	_gameplay.quest_hud.show_current()
	finished.emit()
