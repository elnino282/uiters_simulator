class_name PianoJam
extends Control
## Đàn dạo (docs/PIANO.md §1): free play at the piano. A short loop (PianoJamLoop: C – Am – F – G) plays by itself
## and the player sounds five keys of a pentatonic scale over it: S D F J K (actions pn_lane_1…5) or five large touch
## pads (several fingers at once). Nothing is judged, scored or sent to the server, and only the player hears it. The
## loop runs on a PianoClock; a step the clock left far behind (the tab slept) is skipped, not played late. Esc or Về
## chọn bài goes back to the song list; leaving frees the screen and with it every sound. A view only: PianoWiring
## listens to back_requested.

signal back_requested
## The player sounded key `index` (0..4), pitch `midi`.
signal key_played(index: int, midi: int)

const LOOP: PianoJamLoop = preload("res://data/minigames/piano/jam_loop.tres")
const ACTIONS: Array[StringName] = [&"pn_lane_1", &"pn_lane_2", &"pn_lane_3", &"pn_lane_4", &"pn_lane_5"]
const KEY_CAPS: PackedStringArray = ["S", "D", "F", "J", "K"]
const NOTE_NAMES: PackedStringArray = ["Đô", "Rê", "Mi", "Sol", "La"]
## The loop is quieter than the player's keys.
const LOOP_DB := -9.0
const PAD_GAP := 6.0
const BEATS_PER_BAR := 4
const DOT := 6.0
const HIGHLIGHT := Color("e5ac69")
const KEY_FACE := Color("dfbf8a")
const WOOD := Color("674c3b")
const INK := Color("222034")
const DOT_OFF := Color("4b3d44")

## The monotonic clock (microseconds); tests give their own.
var now_usec: Callable = Time.get_ticks_usec
var loop: PianoJamLoop = LOOP
## Loop notes sounded so far (tests).
var loop_notes_played: int = 0
var _clock := PianoClock.new()
## The next step of the loop to sound, counted from the start (not wrapped).
var _step: int = 0
var _beat: int = -1
var _held: Array[int] = [0, 0, 0, 0, 0]
## finger id (-2: the mouse) → pad index.
var _fingers: Dictionary[int, int] = {}
var _touch_enabled: bool = false

@onready var _voices: PianoVoices = %Voices
@onready var _pads: Control = %Pads


func _ready() -> void:
	_pads.draw.connect(_draw_pads)
	(%Back as Button).pressed.connect(back_requested.emit)


## Starts the loop from its first step.
func start() -> void:
	_clock.start(now_usec.call(), 0)
	_step = 0
	_beat = -1


func is_running() -> bool:
	return _clock.running


## Hides the key caps and the Esc hint on touch screens.
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	(%Hints as Control).visible = not on
	_pads.queue_redraw()


## Sounds key `index` (0..4).
func press(index: int) -> void:
	var midi := loop.keys[index]
	_voices.play(midi)
	key_played.emit(index, midi)


func _process(_delta: float) -> void:
	if not _clock.running:
		return
	var at := _clock.song_ms(now_usec.call())
	var step_ms := loop.step_ms()
	while _step * step_ms <= at:
		# A step far behind the clock is dropped: after a sleeping tab the loop goes on from now, not in a burst.
		if at - _step * step_ms < step_ms:
			for note in loop.notes_at(_step % loop.steps):
				_voices.play(note.x, LOOP_DB + linear_to_db(clampf(note.y / 96.0, 0.3, 1.0)))
				loop_notes_played += 1
		_step += 1
	var beat := (at / (step_ms * 2)) % BEATS_PER_BAR
	if beat != _beat:
		_beat = beat
		_pads.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_release_all()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event.is_echo():
		return
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
		return
	for index in ACTIONS.size():
		if event.is_action(ACTIONS[index]):
			get_viewport().set_input_as_handled()
			_set_held(index, 1 if event.is_pressed() else 0)
			if event.is_pressed():
				press(index)
			return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		_finger(touch.index, _pad_at(touch.position) if touch.pressed else -1, touch.pressed)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _fingers.has(drag.index):
			_finger(drag.index, _pad_at(drag.position), true)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION:  # a touch also arrives as a mouse click: sound it once
		var click := event as InputEventMouseButton
		_finger(-2, _pad_at(click.position) if click.pressed else -1, click.pressed)


## A finger went down on, slid onto or left pad `pad` (-1: no pad). A finger sliding onto another pad sounds it.
func _finger(finger: int, pad: int, down: bool) -> void:
	var old: int = _fingers.get(finger, -1)
	if old == pad:
		return
	if old >= 0:
		_set_held(old, _held[old] - 1)
		_fingers.erase(finger)
	if pad >= 0 and down:
		_fingers[finger] = pad
		_set_held(pad, _held[pad] + 1)
		press(pad)
		get_viewport().set_input_as_handled()


func _set_held(index: int, count: int) -> void:
	_held[index] = maxi(count, 0)
	_pads.queue_redraw()


func _release_all() -> void:
	_fingers.clear()
	_held.fill(0)
	for action in ACTIONS:
		Input.action_release(action)
	_pads.queue_redraw()


func _pad_rect(index: int) -> Rect2:
	var width := (_pads.size.x - PAD_GAP * (ACTIONS.size() - 1)) / ACTIONS.size()
	var top := DOT * 3.0
	return Rect2(index * (width + PAD_GAP), top, width, _pads.size.y - top)


func _pad_at(global_point: Vector2) -> int:
	var local := _pads.get_global_transform_with_canvas().affine_inverse() * global_point
	for index in ACTIONS.size():
		if _pad_rect(index).has_point(local):
			return index
	return -1


func _draw_pads() -> void:
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	var dots_width := BEATS_PER_BAR * DOT * 2.0 - DOT
	for beat in BEATS_PER_BAR:
		var x := floorf((_pads.size.x - dots_width) * 0.5) + beat * DOT * 2.0
		_pads.draw_rect(Rect2(x, 0, DOT, DOT), HIGHLIGHT if beat == _beat else DOT_OFF)
	for index in ACTIONS.size():
		var rect := _pad_rect(index)
		_pads.draw_rect(rect, INK)
		_pads.draw_rect(rect.grow(-1.0), WOOD)
		_pads.draw_rect(rect.grow(-3.0), HIGHLIGHT if _held[index] > 0 else KEY_FACE)
		var lines: PackedStringArray = [NOTE_NAMES[index]]
		if not _touch_enabled:
			lines.append(KEY_CAPS[index])
		for line in lines.size():
			var width := font.get_string_size(lines[line], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var at := Vector2(floorf(rect.position.x + (rect.size.x - width) * 0.5), floorf(rect.end.y - 10.0 - (lines.size() - 1 - line) * 14.0))
			_pads.draw_string(font, at, lines[line], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)
