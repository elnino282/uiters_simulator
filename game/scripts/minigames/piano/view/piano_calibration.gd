class_name PianoCalibration
extends Control
## 21 · Hiệu chỉnh độ trễ (G7, Figma 98:123, half scale): measures how late this device and this player are. A click
## sounds every half second; the player taps J on each one; after twelve taps the offset is the median lateness of
## the taps (PianoRules.calibration_offset). Lưu gives it to the caller (who keeps it in LocalSettings), Làm lại
## starts over, Hủy or Esc leaves it as it was. The clock is the same PianoClock as the game, on its own silent track.

signal saved(offset_ms: int)
signal cancelled

const PARAMS: PianoParams = preload("res://data/minigames/piano/piano.tres")
const TAP_ACTION := &"pn_lane_4"
const HINT_PC := "Gõ phím J đúng lúc nghe tiếng gõ nhịp."
const HINT_TOUCH := "Chạm vào ô bên dưới đúng lúc nghe tiếng gõ nhịp."
const COUNT_FORMAT := "%d/%d"
const RESULT_FORMAT := "Độ trễ đo được: %+d ms"
const CURRENT_FORMAT := "Đang dùng: %+d ms"
## Time before the first click (milliseconds).
const LEAD_MS := 1000
const TRACK_SECONDS := 120.0
const INK := Color("222034")
const FACE := Color("c46c56")
const FACE_LIT := Color("e5ac69")
const SHADOW := Color("914b4b")
const PANEL := Color("eee5cf")
const PIP_DONE := Color("a4bb72")
const PIP_EMPTY := Color("dfbf8a")
const PIP_EDGE := Color("987051")
const PIP_SIZE := 14.0
const PIP_STEP := 19.0
## How long the big key stays lit after a click (milliseconds).
const LIT_MS := 90

var now_usec: Callable = Time.get_ticks_usec
var use_audio_clock: bool = true
var clock := PianoClock.new()
## How late each tap was (milliseconds).
var errors: PackedInt32Array = PackedInt32Array()
## The measured offset once every tap is in; the offset in use before that.
var offset_ms: int = 0
var _ticks_played: int = 0
var _last_tick_ms: int = -99999
var _touch_enabled: bool = false

@onready var _voices: PianoVoices = %Voices


func _ready() -> void:
	(%Save as Button).pressed.connect(func() -> void: saved.emit(offset_ms))
	(%Redo as Button).pressed.connect(restart)
	(%Cancel as Button).pressed.connect(cancelled.emit)
	(%BigKey as Control).draw.connect(_draw_key)
	(%BigKey as Control).gui_input.connect(_on_big_key_input)
	(%Pips as Control).draw.connect(_draw_pips)
	hide()


## Swaps "Gõ phím J" for a wide "CHẠM" touch zone on mobile screens (Figma A25).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	var hint := get_node_or_null("Card/Rows/Hint") as Label
	if hint != null:
		hint.text = HINT_TOUCH if on else HINT_PC
	var key := get_node_or_null("%BigKey") as Control
	if key != null:
		key.custom_minimum_size = Vector2(140, 58) if on else Vector2(56, 58)
		key.queue_redraw()


func _on_big_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or is_done():
		return
	var tapped := event is InputEventScreenTouch and event.is_pressed()
	var clicked := event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT \
			and event.is_pressed() and event.device != InputEvent.DEVICE_ID_EMULATION
	if tapped or clicked:
		(%BigKey as Control).accept_event()
		tap(clock.song_ms(now_usec.call()))


## Opens with the offset in use now.
func open(current_offset: int) -> void:
	offset_ms = current_offset
	show()
	restart()
	(%Result as Label).text = CURRENT_FORMAT % current_offset


func close() -> void:
	_voices.stop_track()
	hide()


func is_done() -> bool:
	return errors.size() >= PARAMS.calibration_taps


func restart() -> void:
	errors.clear()
	_ticks_played = 0
	(%Save as Button).disabled = true
	(%Result as Label).text = RESULT_FORMAT % 0
	clock.start(now_usec.call(), -LEAD_MS)
	if use_audio_clock:
		_voices.start_track(TRACK_SECONDS)
	_refresh()


## A tap at song time `at_ms` (the J key; tests call it).
func tap(at_ms: int) -> void:
	if is_done() or at_ms < -PARAMS.calibration_interval_ms / 2:
		return
	errors.append(PianoRules.tap_error(at_ms, PARAMS.calibration_interval_ms))
	if is_done():
		offset_ms = PianoRules.calibration_offset(errors, PARAMS.calibration_warmup, PARAMS.max_offset_ms)
		(%Result as Label).text = RESULT_FORMAT % offset_ms
		(%Save as Button).disabled = false
		(%Save as Button).grab_focus()
		_voices.stop_track()
	_refresh()


func _process(_delta: float) -> void:
	if not visible or is_done():
		return
	var now: int = now_usec.call()
	if use_audio_clock:
		var heard := _voices.track_ms()
		clock.sync(now, heard - LEAD_MS if heard >= 0.0 else -1.0)
	var at := clock.song_ms(now)
	while at >= _ticks_played * PARAMS.calibration_interval_ms:
		_last_tick_ms = _ticks_played * PARAMS.calibration_interval_ms
		_ticks_played += 1
		_voices.play_tick()
	(%BigKey as Control).queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event.is_echo():
		return
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		cancelled.emit()
	elif event.is_action_pressed(TAP_ACTION):
		get_viewport().set_input_as_handled()
		tap(clock.song_ms(now_usec.call()))
	elif GameMenu.tab_key(event, get_viewport()) >= 0:
		# Over the menu's Cài đặt: keys 1–6 must not change the tab under the calibration (MENU-01).
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	(%Counter as Label).text = COUNT_FORMAT % [errors.size(), PARAMS.calibration_taps]
	(%Pips as Control).queue_redraw()
	(%BigKey as Control).queue_redraw()


func _draw_key() -> void:
	var key := %BigKey as Control
	var lit := not is_done() and clock.song_ms(now_usec.call()) - _last_tick_ms <= LIT_MS
	var w := key.size.x
	key.draw_rect(Rect2(0, 0, w, 56), FACE_LIT if lit else FACE)
	key.draw_rect(Rect2(0, 56, w, 2), SHADOW)
	if _touch_enabled:
		key.draw_rect(Rect2(1, 1, w - 2, 55), INK, false, 1.0)
		var font := key.get_theme_font(&"font", &"OnlineHeading")
		var fsize := key.get_theme_font_size(&"font_size", &"OnlineHeading")
		var label := "CHẠM"
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		key.draw_string(font, Vector2(floorf((w - tw) * 0.5), 38.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, INK)
		return
	# The letter J, drawn as blocks: no font in the project has this size.
	for block: Rect2 in [Rect2(18, 12, 20, 5), Rect2(31, 12, 7, 28), Rect2(21, 38, 15, 6), Rect2(18, 32, 6, 9)]:
		key.draw_rect(block, PANEL)


func _draw_pips() -> void:
	var pips := %Pips as Control
	for index in PARAMS.calibration_taps:
		var at := Vector2(index * PIP_STEP, 0)
		var done := index < errors.size()
		pips.draw_rect(Rect2(at, Vector2(PIP_SIZE, PIP_SIZE)), INK if done else PIP_EDGE)
		pips.draw_rect(Rect2(at + Vector2.ONE, Vector2(PIP_SIZE - 2, PIP_SIZE - 2)), PIP_DONE if done else PIP_EMPTY)
