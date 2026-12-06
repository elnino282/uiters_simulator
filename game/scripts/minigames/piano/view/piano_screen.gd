class_name PianoScreen
extends Control
## 05 · Minigame piano (G7, Figma 16:29, half scale): one play of a song. Notes fall down seven lanes; the keys
## A S D F J K L (actions pn_lane_0…6, PD-051) hit them on the red line. A hit sounds its note; the notes the
## difficulty left out play by themselves. Song time comes from PianoClock (steered by the audio clock), never from
## frame deltas; the saved latency offset moves both the judging and the falling notes. Esc opens the piano's own
## pause (Tiếp tục counts back in), which also opens the calibration; the play pauses by itself when the window or tab
## loses focus or the app goes to the background, and lets go of the held keys, whose release would be lost. The
## screen owns the judge and reports through signals; PianoWiring listens.

## The song ended: PianoJudge.summary() plus song, difficulty and letter.
signal round_finished(summary: Dictionary)
signal replay_requested
signal leave_requested
## The offset was changed in the calibration (the wiring saves it).
signal offset_changed(offset_ms: int)
## The player sounded a note at song time `at_ms` (relayed to the people nearby).
signal note_played(at_ms: int, midi: int)
## The play started, paused, continued or ended (relayed to the people nearby).
signal session_changed(playing: bool, at_ms: int)

const PARAMS: PianoParams = preload("res://data/minigames/piano/piano.tres")
const DIFFICULTY_NAMES := {&"easy": "Dễ", &"normal": "Thường", &"hard": "Khó"}
const META_FORMAT := "%s · %d:%02d"
const OFFSET_FORMAT := "Độ trễ %+d ms"
const COMBO_FORMAT := "Combo x%d"
const ACCURACY_FORMAT := "Chính xác %.1f%%"
const WATCH_FORMAT := "Đang xem (%d)"
const WATCH_LINE := "· %s"
const GRADE_TEXT := {PianoJudge.Grade.PERFECT: "PERFECT", PianoJudge.Grade.GOOD: "GOOD", PianoJudge.Grade.MISS: "MISS"}
## Shown for a press that found no note.
const STRAY_TEXT := "TRƯỢT"
const GRADE_COLOR := {PianoJudge.Grade.PERFECT: Color("e5ac69"), PianoJudge.Grade.GOOD: Color("eee5cf"),
		PianoJudge.Grade.MISS: Color("c46c56")}
## How long a grade stays on the lanes (milliseconds of real time).
const POPUP_MS := 450
## Song time after the last note before the result shows.
const TAIL_MS := 1200
const ACTIONS: Array[StringName] = [&"pn_lane_0", &"pn_lane_1", &"pn_lane_2", &"pn_lane_3", &"pn_lane_4",
		&"pn_lane_5", &"pn_lane_6"]
## Backing notes are quieter than the player's own.
const BACKING_DB := -7.0

## The monotonic clock (microseconds); tests give their own.
var now_usec: Callable = Time.get_ticks_usec
## Off in tests: the clock then runs on `now_usec` alone.
var use_audio_clock: bool = true
var chart: PianoChart
var difficulty: StringName = &"normal"
var offset_ms: int = 0
var judge: PianoJudge
var clock := PianoClock.new()
var finished: bool = false
var settings: LocalSettings
var _notes: Array[Vector3i] = []
var _backing: Array[Vector3i] = []
var _backing_cursor: int = 0
var _popup_until: int = 0
## Song time the play continues from after a pause's count-in.
var _resume_at: int = 0
var _counting_in: bool = false

@onready var _voices: PianoVoices = %Voices
@onready var _lanes: PianoLanes = %Lanes
@onready var _pause: PianoPause = %Pause
@onready var _calibration: PianoCalibration = %Calibration
@onready var _touch_hud: PianoTouchHud = %TouchHud


func _ready() -> void:
	_pause.resume_requested.connect(resume)
	_pause.replay_requested.connect(replay_requested.emit)
	_pause.leave_requested.connect(leave_requested.emit)
	_pause.calibrate_requested.connect(_open_calibration)
	(%Calibrate as Button).pressed.connect(func() -> void:
		pause()
		_open_calibration())
	_calibration.saved.connect(_on_calibrated)
	_calibration.cancelled.connect(_close_calibration)


## The first row of the info panel: the player's portrait (LookPortrait, their campus look) and name (character sync S8a).
func show_player(look: AvatarLook, display_name: String) -> void:
	(%Portrait as LookPortrait).show_look(look)
	(%PlayerName as Label).text = display_name
	(%Player as Control).show()


## Starts `song` at `level` with the saved latency `offset` (milliseconds).
func start(song: PianoChart, level: StringName, offset: int) -> void:
	chart = song
	difficulty = level
	offset_ms = offset
	_notes = chart.notes(level)
	_backing = chart.backing(level)
	_backing_cursor = 0
	finished = false
	_counting_in = false
	judge = PianoJudge.new(_notes, PARAMS)
	judge.judged.connect(_on_judged)
	_lanes.reset(_notes, judge, PARAMS.fall_ms)
	(%SongTitle as Label).text = chart.title
	(%SongMeta as Label).text = META_FORMAT % [DIFFICULTY_NAMES[level], chart.duration_ms / 60000, chart.duration_ms / 1000 % 60]
	_show_offset()
	_refresh_hud()
	clock.start(now_usec.call(), -chart.lead_in_ms)
	if use_audio_clock:
		_voices.start_track((chart.lead_in_ms + chart.duration_ms + TAIL_MS) / 1000.0 + 1.0)
	session_changed.emit(true, -chart.lead_in_ms)
	_refresh_touch_hud()


func is_paused() -> bool:
	return _pause.visible or _calibration.visible


## Song time now (milliseconds; negative in the lead-in).
func song_ms() -> int:
	return clock.song_ms(now_usec.call())


func pause() -> void:
	if finished or is_paused():
		return
	clock.pause(now_usec.call())
	_voices.stop_track()
	_counting_in = false
	_lanes.held.fill(0)
	_pause.open()
	session_changed.emit(false, song_ms())
	_refresh_touch_hud()


## Continues after a count-in: the song goes back `resume_ms` so the next notes fall in again.
func resume() -> void:
	if not _pause.visible:
		return
	_pause.close()
	_resume_at = song_ms()
	var from := _resume_at - PARAMS.resume_ms
	clock.resume(now_usec.call(), from)
	_counting_in = true
	if use_audio_clock:
		_voices.start_track((chart.lead_in_ms + chart.duration_ms + TAIL_MS) / 1000.0 + 1.0, (from + chart.lead_in_ms) / 1000.0)
	session_changed.emit(true, from)
	_refresh_touch_hud()


## The people near the piano (the server's list).
func show_watching(names: PackedStringArray) -> void:
	(%WatchTitle as Label).text = WATCH_FORMAT % names.size()
	var lines := PackedStringArray()
	for watcher in names:
		lines.append(WATCH_LINE % watcher)
	(%WatchNames as Label).text = "\n".join(lines)
	(%WatchNames as Label).visible = not names.is_empty()


func _process(_delta: float) -> void:
	if chart == null or finished or is_paused():
		return
	var now: int = now_usec.call()
	if use_audio_clock:
		var heard := _voices.track_ms()
		clock.sync(now, heard - chart.lead_in_ms if heard >= 0.0 else -1.0)
	var at := clock.song_ms(now)
	if _counting_in:
		# Until the song is back where it stopped nothing is judged or played again; the count shows the beats left.
		if at < _resume_at:
			_show_popup(str(ceili(float(_resume_at - at) / PARAMS.resume_ms * 3.0)), GRADE_COLOR[PianoJudge.Grade.GOOD], now)
		else:
			_counting_in = false
	else:
		while _backing_cursor < _backing.size() and _backing[_backing_cursor].x <= at:
			var note := _backing[_backing_cursor]
			_voices.play(note.y, BACKING_DB + linear_to_db(clampf(note.z / 96.0, 0.3, 1.0)))
			_backing_cursor += 1
		judge.advance(at - offset_ms)
	_lanes.song_ms = at - offset_ms
	(%Progress as UiProgressBar).percent = clampi(at * 100 / chart.duration_ms, 0, 100)
	if (%Popup as Label).visible and now / 1000 > _popup_until:
		(%Popup as Label).hide()
	if at >= chart.duration_ms + TAIL_MS or (judge.is_done() and _backing_cursor >= _backing.size() and at >= _last_time() + TAIL_MS):
		_finish()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		for action in ACTIONS:
			Input.action_release(action)
		if chart != null:
			pause()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		TouchSettings.note_touch_event(event)
		_refresh_touch_hud()
	if not is_visible_in_tree() or chart == null or event.is_echo():
		return
	if _calibration.visible:
		return  # the calibration takes its own keys
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if _pause.visible:
			resume()
		else:
			pause()
		return
	if finished or is_paused():
		return
	for lane in ACTIONS.size():
		if event.is_action(ACTIONS[lane]):
			get_viewport().set_input_as_handled()
			_lanes.set_held(lane, event.is_pressed())
			# A held key repeats (echo): only the press itself plays, or holding a key would count as stray presses.
			if event.is_pressed() and not event.is_echo() and not _counting_in:
				if judge.press(lane, song_ms() - offset_ms) == PianoJudge.Grade.NONE:
					_show_popup(STRAY_TEXT, GRADE_COLOR[PianoJudge.Grade.MISS], now_usec.call())
					_refresh_hud()
			return


func _last_time() -> int:
	var last := _notes[-1].x if not _notes.is_empty() else 0
	return maxi(last, _backing[-1].x if not _backing.is_empty() else 0)


func _on_judged(index: int, grade: PianoJudge.Grade) -> void:
	var note := _notes[index]
	if grade != PianoJudge.Grade.MISS:
		_voices.play(note.z)
		_lanes.flash(note.y)
		note_played.emit(song_ms(), note.z)
	_show_popup(GRADE_TEXT[grade], GRADE_COLOR[grade], now_usec.call())
	_refresh_hud()


func _show_popup(text: String, colour: Color, now: int) -> void:
	var popup := %Popup as Label
	popup.text = text
	popup.add_theme_color_override(&"font_color", colour)
	popup.show()
	_popup_until = now / 1000 + POPUP_MS


func _refresh_hud() -> void:
	(%Score as Label).text = _spaced(judge.score)
	(%Combo as Label).text = COMBO_FORMAT % judge.combo
	var judged := judge.perfect + judge.good + judge.miss
	(%Accuracy as Label).text = ACCURACY_FORMAT % (PianoRules.accuracy(judge.perfect, judge.good, judged, judge.stray, PARAMS) * 100.0)
	(%PerfectValue as Label).text = str(judge.perfect)
	(%GoodValue as Label).text = str(judge.good)
	(%MissValue as Label).text = str(judge.miss)


## 128450 → "128 450".
static func _spaced(value: int) -> String:
	var text := str(value)
	var out := ""
	for index in text.length():
		if index > 0 and (text.length() - index) % 3 == 0:
			out += " "
		out += text[index]
	return out


func _finish() -> void:
	finished = true
	_voices.stop_track()
	(%Popup as Label).hide()
	var summary := judge.summary()
	summary["song"] = String(chart.song_id)
	summary["difficulty"] = String(difficulty)
	summary["letter"] = PianoRules.letter(judge.accuracy(), PARAMS)
	session_changed.emit(false, song_ms())
	_refresh_touch_hud()
	round_finished.emit(summary)


func _refresh_touch_hud() -> void:
	if _touch_hud == null:
		return
	var touch := TouchSettings.is_enabled(settings)
	_touch_hud.set_active(touch and chart != null and not finished and not is_paused())
	if _calibration != null and _calibration.has_method(&"set_touch_enabled"):
		_calibration.set_touch_enabled(touch)
	var keys_row := get_node_or_null("LanesPanel/Rows/Keys")
	if keys_row != null:
		for lane in PianoChart.LANES:
			var cap := keys_row.get_node_or_null("Key%d/Cap" % lane) as Control
			if cap != null:
				cap.visible = not touch
	var pause_hint := get_node_or_null("%PauseHint") as Control
	if pause_hint != null:
		pause_hint.visible = not touch


func _show_offset() -> void:
	(%OffsetLabel as Label).text = OFFSET_FORMAT % offset_ms


func _open_calibration() -> void:
	_pause.close()
	_calibration.open(offset_ms)
	_refresh_touch_hud()


func _close_calibration() -> void:
	_calibration.close()
	_pause.open()
	_refresh_touch_hud()


func _on_calibrated(value: int) -> void:
	offset_ms = value
	_show_offset()
	offset_changed.emit(value)
	_close_calibration()
