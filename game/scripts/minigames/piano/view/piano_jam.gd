class_name PianoJam
extends Control
## Đàn tự do (docs/PIANO.md §1): free play at the piano. A short loop (PianoJamLoop: C – Am – F – G) plays by itself
## and the player sounds five keys of a pentatonic scale over it: S D F J K (actions pn_lane_1…5) or five large touch
## pads (several fingers at once). Nothing is judged or scored, and only the player hears it. The
## loop runs on a PianoClock; a step the clock left far behind (the tab slept) is skipped, not played late. Esc or Về
## chọn bài goes back to the song list; leaving frees the screen and with it every sound.
## Ghi records a melody (PianoLetter, PD-096): the loop starts again and up to 8 seconds of keys are kept; Nghe lại plays
## it over the loop, Gửi sends it to a friend, Hộp thư opens the melodies friends sent. Opened from the mailbox (show_letter) it plays a friend's melody, and Đáp
## records the answer. A view only: PianoWiring listens.

signal back_requested
## Gửi: send the melody recorded (PianoLetter's notes).
signal send_requested(notes: PackedInt32Array)
## Hộp thư: the melodies friends sent.
signal mail_requested
## The player sounded key `index` (0..4), pitch `midi`.
signal key_played(index: int, midi: int)

enum Take { NONE, RECORDING, PLAYING }

const LOOP: PianoJamLoop = preload("res://data/minigames/piano/jam_loop.tres")
const ACTIONS: Array[StringName] = [&"pn_lane_1", &"pn_lane_2", &"pn_lane_3", &"pn_lane_4", &"pn_lane_5"]
const KEY_CAPS: PackedStringArray = ["S", "D", "F", "J", "K"]
const NOTE_NAMES: PackedStringArray = ["Đô", "Rê", "Mi", "Sol", "La"]
const FREE_NOTE := "Vòng đệm tự chạy. Bấm phím nào cũng hợp, không tính điểm."
const FREE_NOTE_TOUCH := "Vòng đệm tự chạy. Chạm các ô Đô, Rê, Mi, Sol, La để đàn tự do."
const RECORDING_FORMAT := "Đang ghi: còn %d giây"
const PLAYING_NOTE := "Đang phát giai điệu…"
const EMPTY_NOTE := "Chưa có nốt nào. Bấm Ghi rồi đàn vài nốt."
const TAKE_FORMAT := "Đã ghi %d nốt. Nghe lại hoặc gửi cho một người bạn."
const LETTER_TITLE := "Giai điệu của %s"
const LETTER_NOTE := "Nghe lại, hoặc bấm Đáp để ghi một giai điệu gửi lại."
const REPLY_TITLE := "Đáp %s"
const MAIL := "Hộp thư"
const MAIL_FORMAT := "Hộp thư (%d)"
const RECORD := "Ghi"
const REPLY := "Đáp"
const STOP := "Dừng"
const LISTEN := "Nghe lại"
const SEND_REPLY := "Gửi"
const BACK_TO_MAIL := "Về hộp thư"
## A key the melody sounds stays lit this long, and the last note rings before the playing ends.
const FLASH_MS := 200
const RING_MS := 1000
## A note the clock left further behind than this is not played late.
const LATE_MS := 400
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
## The melody recorded or received (PianoLetter's notes).
var take: PackedInt32Array = []
var take_state: Take = Take.NONE
## The calibrated latency: a key pressed in time with what one hears is recorded in time with the loop.
var offset_ms: int = 0
## Whether a melody can be sent (online).
var can_send: bool = false
var settings: LocalSettings
## The friend whose melody this is or who is answered ("" in free play), and whether `take` is still theirs.
var friend_name: String = ""
var is_letter: bool = false
## The next note of the take to sound.
var _take_index: int = 0
## Song time each key the melody sounded stays lit until.
var _lit: Array[int] = [0, 0, 0, 0, 0]
var _seconds_left: int = 0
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
	(%Record as Button).pressed.connect(_on_record)
	(%Listen as Button).pressed.connect(_on_listen)
	(%Send as Button).pressed.connect(func() -> void: send_requested.emit(take))
	(%Mail as Button).pressed.connect(mail_requested.emit)
	_refresh()


## `unheard` melodies wait in the mailbox.
func show_mail(unheard: int) -> void:
	var button := %Mail as Button
	button.text = MAIL if unheard == 0 else MAIL_FORMAT % unheard
	button.theme_type_variation = &"OnlineButton" if unheard == 0 else &"OnlinePrimary"
	button.disabled = not can_send


## Starts the loop from its first step.
func start() -> void:
	_clock.start(now_usec.call(), 0)
	_step = 0
	_beat = -1


func is_running() -> bool:
	return _clock.running


## Shows instructions and actions sized for the active controls.
func set_touch_enabled(on: bool) -> void:
	if _touch_enabled == on:
		return
	_touch_enabled = on
	(%Hints as Control).visible = not on
	for button: Button in [%Record, %Listen, %Send, %Mail, %Back]:
		TouchUi.apply_min_height(button, on, 50.0)
	if take_state == Take.NONE and not is_letter and take.is_empty():
		var note := %Note as Label
		if note.text in [FREE_NOTE, FREE_NOTE_TOUCH]:
			show_note(FREE_NOTE_TOUCH if on else FREE_NOTE)
	_pads.queue_redraw()


## A melody recorded before (the player came back from choosing a friend).
func show_take(notes: PackedInt32Array) -> void:
	take = notes
	_refresh()


## Plays the melody `notes` of the friend `sender`.
func show_letter(sender: String, notes: PackedInt32Array) -> void:
	friend_name = sender
	(%Mail as Control).hide()  # Về hộp thư goes there
	is_letter = true
	take = notes
	(%Back as Button).text = BACK_TO_MAIL
	(%Hints/EscLabel as Label).text = BACK_TO_MAIL
	(%Send as Button).text = SEND_REPLY
	listen()


## Records a new melody over the loop, from its first step.
func record() -> void:
	is_letter = false
	take = []
	_begin(Take.RECORDING)


## Plays the melody over the loop, from its first step.
func listen() -> void:
	if not take.is_empty():
		_take_index = 0
		_lit.fill(0)
		_begin(Take.PLAYING)


## Ends the recording or the playing; the loop goes on.
func stop_take() -> void:
	var was_recording := take_state == Take.RECORDING
	take_state = Take.NONE
	_lit.fill(0)
	_refresh()
	if was_recording and take.is_empty():
		show_note(EMPTY_NOTE)


## A line over the keys: the answer to a melody sent.
func show_note(text: String) -> void:
	(%Note as Label).text = text


func _begin(state: Take) -> void:
	take_state = state
	_seconds_left = 0
	start()
	_refresh()


func _on_record() -> void:
	if take_state == Take.RECORDING:
		stop_take()
	else:
		record()


func _on_listen() -> void:
	if take_state == Take.PLAYING:
		stop_take()
	else:
		listen()


func _refresh() -> void:
	var record_button := %Record as Button
	var listen_button := %Listen as Button
	record_button.text = STOP if take_state == Take.RECORDING else (REPLY if is_letter else RECORD)
	listen_button.text = STOP if take_state == Take.PLAYING else LISTEN
	listen_button.disabled = take.is_empty() or take_state == Take.RECORDING
	(%Send as Button).visible = not is_letter
	(%Send as Button).disabled = take.is_empty() or take_state != Take.NONE or not can_send
	if not friend_name.is_empty():
		(%Heading as Label).text = (LETTER_TITLE if is_letter else REPLY_TITLE) % friend_name
	if take_state == Take.PLAYING:
		show_note(PLAYING_NOTE)
	elif is_letter:
		show_note(LETTER_NOTE)
	elif take_state == Take.NONE:
		var free_note := FREE_NOTE_TOUCH if _touch_enabled else FREE_NOTE
		show_note(free_note if take.is_empty() else TAKE_FORMAT % (take.size() / 2))
	_pads.queue_redraw()


## Keeps a key pressed while recording.
func _keep(index: int) -> void:
	var at := maxi(_clock.song_ms(now_usec.call()) - offset_ms, 0)
	if not take.is_empty():
		at = maxi(at, take[take.size() - 2])
	if at > PianoLetter.MAX_MS:
		return
	take.append(at)
	take.append(index)
	if take.size() / 2 >= PianoLetter.MAX_NOTES:
		stop_take()


func _run_take(at: int) -> void:
	if take_state == Take.RECORDING:
		var left := ceili((PianoLetter.MAX_MS - at) / 1000.0)
		if at - offset_ms >= PianoLetter.MAX_MS:
			stop_take()
		elif left != _seconds_left:
			_seconds_left = left
			show_note(RECORDING_FORMAT % maxi(left, 0))
	elif take_state == Take.PLAYING:
		while _take_index < take.size() and take[_take_index] <= at:
			if at - take[_take_index] < LATE_MS:
				_voices.play(loop.keys[take[_take_index + 1]])
				_lit[take[_take_index + 1]] = at + FLASH_MS
			_take_index += 2
		_pads.queue_redraw()
		if _take_index >= take.size() and at >= take[take.size() - 2] + RING_MS:
			stop_take()


## Sounds key `index` (0..4).
func press(index: int) -> void:
	var midi := loop.keys[index]
	_voices.play(midi)
	if take_state == Take.RECORDING:
		_keep(index)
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
	_run_take(at)
	var beat := (at / (step_ms * 2)) % BEATS_PER_BAR
	if beat != _beat:
		_beat = beat
		_pads.queue_redraw()


func _notification(what: int) -> void:
	# The Web build only sends the window's notification when the tab or window loses the focus.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_release_all()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		TouchSettings.note_touch_event(event)
		if settings != null:
			set_touch_enabled(TouchSettings.is_enabled(settings))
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
	var now := _clock.song_ms(now_usec.call()) if _clock.running else 0
	var dots_width := BEATS_PER_BAR * DOT * 2.0 - DOT
	for beat in BEATS_PER_BAR:
		var x := floorf((_pads.size.x - dots_width) * 0.5) + beat * DOT * 2.0
		_pads.draw_rect(Rect2(x, 0, DOT, DOT), HIGHLIGHT if beat == _beat else DOT_OFF)
	for index in ACTIONS.size():
		var rect := _pad_rect(index)
		_pads.draw_rect(rect, INK)
		_pads.draw_rect(rect.grow(-1.0), WOOD)
		_pads.draw_rect(rect.grow(-3.0), HIGHLIGHT if _held[index] > 0 or (take_state == Take.PLAYING and _lit[index] > now) else KEY_FACE)
		var lines: PackedStringArray = [NOTE_NAMES[index]]
		if not _touch_enabled:
			lines.append(KEY_CAPS[index])
		for line in lines.size():
			var width := font.get_string_size(lines[line], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var at := Vector2(floorf(rect.position.x + (rect.size.x - width) * 0.5), floorf(rect.end.y - 10.0 - (lines.size() - 1 - line) * 14.0))
			_pads.draw_string(font, at, lines[line], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)
