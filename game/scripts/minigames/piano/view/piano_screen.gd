class_name PianoScreen
extends Control
## 05 · Minigame piano (G7, Figma 16:29, half scale): one play of a song. Notes fall down four lanes; the keys
## D F J K (actions pn_lane_2…5, PD-051) hit them on the red line. The tune never stops: a note sounds softly at its
## time, a hit sounds it in full (a soft one swells, an early one waits for the beat); the notes the
## difficulty left out play by themselves. Song time comes from PianoClock (steered by the audio clock), never from
## frame deltas; the saved latency offset moves both the judging and the falling notes. What is played is a PianoRun:
## the whole song (scored), which counts 3-2-1 over COUNT_IN_MS before its first note starts to fall (MG-piano-03,
## PX-41) and holds its final chord for TAIL_MS (any key, click or tap skips that and the rest of the ending, which the
## result plays), or a practice run on one phrase that counts in with ticks and ends with the phrase:
## Tập câu, or Nghe mẫu (the game presses the keys itself; the player's keys do nothing). Esc opens the piano's own
## pause (Tiếp tục counts back in), which also opens the calibration; the play pauses by itself when the window or tab
## loses focus or the app goes to the background, and lets go of the held keys, whose release would be lost. The
## Song tấu (PD-095): only every other phrase is the player's; the partner's notes fall dim and sound a little late as
## the network brings them (or are played by the game once the partner left), a line over the lanes says whose turn it
## is and the beats before the player's are counted. A duet never stops: Esc and a lost focus leave the song running. The
## screen owns the judge and reports through signals; PianoWiring listens.

## The song ended: PianoJudge.summary() plus song, difficulty, letter and ending (whether PianoResult plays the rest of
## it: not when the player skipped it or wants less motion).
signal round_finished(summary: Dictionary)
## A practice run ended: PianoJudge.summary() plus kind (PianoRun.Kind) and phrase. Nothing is scored.
signal practice_finished(result: Dictionary)
signal replay_requested
signal leave_requested
## The offset was changed in the calibration (the wiring saves it).
signal offset_changed(offset_ms: int)
## The player sounded a note at song time `at_ms` (relayed to the people nearby).
signal note_played(at_ms: int, midi: int)
## The play started, paused, continued or ended (relayed to the people nearby).
signal session_changed(playing: bool, at_ms: int)

const PARAMS: PianoParams = preload("res://data/minigames/piano/piano.tres")
## Dễ: wider windows and slower notes.
const EASY_PARAMS: PianoParams = preload("res://data/minigames/piano/piano_easy.tres")
const DIFFICULTY_NAMES := {&"easy": "Dễ", &"normal": "Thường", &"hard": "Khó"}
const META_FORMAT := "%s · %d:%02d"
const PHRASE_META := "Tập câu %d · %s"
const DEMO_META := "Nghe mẫu · Câu %d"
const STATUS := {PianoRun.Kind.FULL: "Đang chơi", PianoRun.Kind.PHRASE: "Đang tập", PianoRun.Kind.DEMO: "Đang nghe mẫu",
		PianoRun.Kind.DUET: "Đang chơi cùng"}
const DUET_META := "Chơi cùng · %s"
const MY_TURN := "Lượt của bạn"
const THEIR_TURN := "Lượt của %s"
const AUTO_TURN := "%s đã rời, đàn tự đỡ"
const OFFSET_FORMAT := "Độ trễ %+d ms"
const COMBO_FORMAT := "Chuỗi x%d"
const ACCURACY_FORMAT := "Chính xác %.1f%%"
const WATCH_FORMAT := "Đang xem (%d)"
const WATCH_LINE := "· %s"
const GRADE_TEXT := {PianoJudge.Grade.PERFECT: "HOÀN HẢO", PianoJudge.Grade.GOOD: "TỐT"}
const GRADE_COLOR := {PianoJudge.Grade.PERFECT: Color("e5ac69"), PianoJudge.Grade.GOOD: Color("eee5cf")}
## A missed note, or a press that found none: what to change when that is known, small and in no alarming colour (PX-03).
const MISS_TEXT := {PianoJudge.Timing.UNKNOWN: "Trượt", PianoJudge.Timing.EARLY: "Sớm", PianoJudge.Timing.LATE: "Muộn"}
const MISS_COLOR := Color("dfbf8a")
const POPUP_BIG := &"MinigamePopupBig"
const POPUP_SMALL := &"MinigamePopup"
## How long a grade stays on the lanes (milliseconds of real time).
const POPUP_MS := 450
## How long the final chord of the whole song is held, and how long it then fades before the result (song time).
const TAIL_MS := 1200
const RELEASE_MS := 250
## A press this soon after the last note is still playing along, not a wish to skip the ending.
const SKIP_AFTER_MS := 300
## Song time after a practised phrase before its end shows.
const PRACTICE_TAIL_MS := 600
## D F J K, lane by lane: two fingers of each hand.
const ACTIONS: Array[StringName] = [&"pn_lane_2", &"pn_lane_3", &"pn_lane_4", &"pn_lane_5"]
## Backing notes are quieter than the player's own.
const BACKING_DB := -7.0
const PARTNER_DB := -4.0
## One of the player's notes nobody has hit yet.
const SOFT_DB := -16.0
## A hit sounds at most this long before its note's time.
const EARLY_MS := 40
## A note this late (the tab was in the background) is skipped, not sounded.
const LATE_MS := 500
## The whole song: at least this long from the start to its first note in sight, counted 3-2-1.
const COUNT_IN_MS := 2000

## The monotonic clock (microseconds); tests give their own.
var now_usec: Callable = Time.get_ticks_usec
## Off in tests: the clock then runs on `now_usec` alone.
var use_audio_clock: bool = true
var run: PianoRun
var chart: PianoChart
var difficulty: StringName = &"normal"
var offset_ms: int = 0
var judge: PianoJudge
var params: PianoParams = PARAMS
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
## The last count-in beat ticked before a practised phrase (-1: none yet).
var _ticked: int = -1
## The player's notes that have sounded: note index → PianoVoices' number of it; and the first that may still have to.
var _sounded: Dictionary[int, int] = {}
var _tune_cursor: int = 0
## Nghe mẫu: the next note the game presses itself.
var _demo_cursor: int = 0
## The song time at the start of the silent track (its position 0).
var _track_origin_ms: int = 0
## The song time the play started at.
var _start_ms: int = 0
## The song time of the last sound, and whether the final chord fades, and whether the ending was skipped.
var _last_ms: int = 0
var _released: bool = false
var _skipped: bool = false
## Song tấu: the partner, whether the game plays its phrases now, its notes waiting to sound (t_ms, midi), the next of
## its chart's notes, and the count shown before the player's turn.
var partner_name: String = ""
var partner_auto: bool = false
var _partner_notes: Array[Vector2i] = []
var _other_cursor: int = 0
var _turn_count: int = 0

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
	_calibration.saved.connect(_on_calibrated)
	_calibration.cancelled.connect(_close_calibration)
	var pause_button := _touch_hud.get_node("%PauseBtn") as Control
	pause_button.item_rect_changed.connect(_position_score.bind(pause_button))
	_position_score(pause_button)


func _position_score(button: Control) -> void:
	var top := button.get_rect().end.y + 8.0
	$ScorePanel.position.y = top
	%WatchPanel.position.y = top + 154.0


## The first row of the info panel: the player's portrait (LookPortrait, their campus look) and name (character sync S8a).
func show_player(look: AvatarLook, display_name: String) -> void:
	(%Portrait as LookPortrait).show_look(look)
	(%PlayerName as Label).text = display_name
	(%Player as Control).show()


## Starts `what` (a PianoRun) with the saved latency `offset` (milliseconds).
func start(what: PianoRun, offset: int) -> void:
	run = what
	chart = run.chart
	difficulty = run.difficulty
	offset_ms = offset
	_notes = run.notes
	_backing = run.backing
	_backing_cursor = 0
	_sounded.clear()
	_tune_cursor = 0
	_demo_cursor = 0
	_ticked = -1
	finished = false
	_released = false
	_skipped = false
	_counting_in = false
	params = EASY_PARAMS if difficulty == &"easy" else PARAMS
	judge = PianoJudge.new(_notes, params)
	judge.judged.connect(_on_judged)
	_last_ms = maxi(_notes[-1].x if not _notes.is_empty() else 0, _backing[-1].x if not _backing.is_empty() else 0)
	_lanes.reset(_notes, judge, params.fall_ms)
	_lanes.reduced_motion = _is_reduced()
	(%SongTitle as Label).text = chart.title
	var meta := META_FORMAT % [DIFFICULTY_NAMES[difficulty], chart.duration_ms / 60000, chart.duration_ms / 1000 % 60]
	match run.kind:
		PianoRun.Kind.PHRASE:
			meta = PHRASE_META % [run.phrase + 1, DIFFICULTY_NAMES[difficulty]]
		PianoRun.Kind.DEMO:
			meta = DEMO_META % (run.phrase + 1)
		PianoRun.Kind.DUET:
			meta = DUET_META % DIFFICULTY_NAMES[difficulty]
	(%SongMeta as Label).text = meta
	(get_node("InfoPanel/Rows/Player/Names/PlayerStatus") as Label).text = STATUS[run.kind]
	if is_duet():
		_lanes.others = run.others
		_pause.set_duet()
	(%Turn as Control).visible = is_duet()
	_show_offset()
	_refresh_hud()
	_load_sounds()
	_start_ms = run.start_ms()
	if run.kind == PianoRun.Kind.FULL:
		_start_ms = mini(_start_ms, _count_end() - COUNT_IN_MS)
	_track_origin_ms = mini(-chart.lead_in_ms, _start_ms)
	clock.start(now_usec.call(), _start_ms)
	_start_track(_start_ms)
	session_changed.emit(true, _start_ms)
	_refresh_touch_hud()


func is_duet() -> bool:
	return run != null and run.kind == PianoRun.Kind.DUET


## Song tấu: the partner sounded notes: [t_ms, midi, …].
func partner_played(batch: PackedInt32Array) -> void:
	for index in range(0, batch.size() - 1, 2):
		_partner_notes.append(Vector2i(batch[index], batch[index + 1]))


## Song tấu: the partner left; the game plays its phrases from here on.
func partner_left() -> void:
	partner_auto = true


func is_paused() -> bool:
	return _pause.visible or _calibration.visible


## Song time now (milliseconds; negative in the lead-in).
func song_ms() -> int:
	return clock.song_ms(now_usec.call())


func pause() -> void:
	if finished or is_paused():
		return
	if is_duet():
		_lanes.held.fill(0)
		_pause.open()
		_refresh_touch_hud()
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
	if is_duet():
		_refresh_touch_hud()
		return
	_resume_at = song_ms()
	var from := _resume_at - params.resume_ms
	clock.resume(now_usec.call(), from)
	_counting_in = true
	_start_track(from)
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
	if chart == null or finished or (is_paused() and not is_duet()):
		return
	var now: int = now_usec.call()
	if use_audio_clock:
		var heard := _voices.track_ms()
		clock.sync(now, heard + _track_origin_ms if heard >= 0.0 else -1.0)
	var at := clock.song_ms(now)
	if run.is_practice() and at < run.from_ms and not _counting_in:
		# The count-in before a phrase: a tick and the beats left on every beat.
		var beat := floori(float(at - run.start_ms()) / chart.beat_ms)
		if beat > _ticked and beat >= 0:
			_ticked = beat
			_voices.play_tick()
			if run.count_in_beats - beat <= PianoRun.COUNT_IN_BEATS:
				_show_popup(str(run.count_in_beats - beat), GRADE_COLOR[PianoJudge.Grade.GOOD], now)
	if _counting_in:
		# Until the song is back where it stopped nothing is judged or played again; the count shows the beats left.
		if at < _resume_at:
			_show_popup(str(ceili(float(_resume_at - at) / params.resume_ms * 3.0)), GRADE_COLOR[PianoJudge.Grade.GOOD], now)
		else:
			_counting_in = false
	else:
		if run.kind == PianoRun.Kind.FULL:
			_count_in(at, now)
		while _backing_cursor < _backing.size() and _due(_backing[_backing_cursor].x) <= at:
			var note := _backing[_backing_cursor]
			if not is_duet() or at - _due(note.x) < LATE_MS:
				_voices.play(note.y, BACKING_DB + linear_to_db(clampf(note.z / 96.0, 0.3, 1.0)), _length_ms(note.x, note.y))
			_backing_cursor += 1
		if is_duet():
			_play_partner(at)
			_show_turn(at, now)
		if run.kind == PianoRun.Kind.DEMO:
			# With the backing, not shifted by the player's latency: it is the game that presses.
			while _demo_cursor < _notes.size() and _notes[_demo_cursor].x <= at:
				judge.press(_notes[_demo_cursor].y, _notes[_demo_cursor].x)
				_demo_cursor += 1
		_play_tune(at)
		judge.advance(at - offset_ms)
	_lanes.song_ms = clock.exact_ms(now) - offset_ms
	(%Progress as UiProgressBar).percent = clampi((at - run.from_ms) * 100 / maxi(run.to_ms - run.from_ms, 1), 0, 100)
	if (%Popup as Label).visible and now / 1000 > _popup_until:
		(%Popup as Label).hide()
	if run.is_practice():
		if at >= run.to_ms + PRACTICE_TAIL_MS and judge.is_done():
			_finish()
	elif _is_ending(at):
		if _skipped or at >= _last_ms + TAIL_MS + RELEASE_MS:
			_finish()
		elif at >= _last_ms + TAIL_MS and not _released:
			_released = true
			_voices.silence(RELEASE_MS / 1000.0)


## The whole song is played: only its final chord still sounds.
func _is_ending(at: int) -> bool:
	return run.kind == PianoRun.Kind.FULL and at >= _last_ms and judge.is_done() and _backing_cursor >= _backing.size()


## The whole song: 3, 2, 1 over the COUNT_IN_MS before the first note comes into sight.
func _count_in(at: int, now: int) -> void:
	var left := _count_end() - at
	if left > 0 and left <= COUNT_IN_MS:
		_show_popup(str(ceili(float(left) / COUNT_IN_MS * 3.0)), GRADE_COLOR[PianoJudge.Grade.GOOD], now)


## The song time the count ends and the first note starts to fall (the latency offset moves the falling notes).
func _count_end() -> int:
	return (_notes[0].x if not _notes.is_empty() else 0) + offset_ms - _lanes.lead_ms()


## Sounds the player's notes that are due: softly at their time, or in full when already hit, just ahead of it.
func _play_tune(at: int) -> void:
	for index in range(_tune_cursor, _notes.size()):
		var due := _notes[index].x
		if due - EARLY_MS > at:
			break
		if due <= at:
			_tune_cursor = index + 1
		var grade := judge.grade_of(index)
		var hit := grade == PianoJudge.Grade.PERFECT or grade == PianoJudge.Grade.GOOD
		if not _sounded.has(index) and (hit or due <= at) and at - due < LATE_MS:
			_sound(index, 0.0 if hit else SOFT_DB)


func _sound(index: int, volume_db: float) -> void:
	var note := _notes[index]
	_sounded[index] = _voices.play(note.z, volume_db, _length_ms(note.x, note.z))


## How long a note of the player's or the game's own sounds: as the song says, but the final chord of the whole song
## rings until the ending lets it go.
func _length_ms(at_ms: int, midi: int) -> int:
	return 0 if run.kind == PianoRun.Kind.FULL and at_ms >= _last_ms else chart.length_ms(at_ms, midi)


## Song tấu: when a note of song time `at_ms` sounds: the partner's phrases wait for the network.
func _due(at_ms: int) -> int:
	return at_ms + PianoDuet.PARTNER_DELAY_MS if is_duet() and not partner_auto and not run.is_mine(at_ms) else at_ms


## Song tấu: sounds the partner's notes that are due; once it left, the ones of the chart (passed on to the people
## nearby as the player's own).
func _play_partner(at: int) -> void:
	while not _partner_notes.is_empty() and _partner_notes[0].x + PianoDuet.PARTNER_DELAY_MS <= at:
		var heard: Vector2i = _partner_notes.pop_front()
		if at - heard.x < LATE_MS + PianoDuet.PARTNER_DELAY_MS:
			_voices.play(heard.y, PARTNER_DB)
	while _other_cursor < run.others.size() and run.others[_other_cursor].x <= at:
		var note := run.others[_other_cursor]
		_other_cursor += 1
		if partner_auto and at - note.x < LATE_MS:
			_voices.play(note.z, PARTNER_DB, chart.length_ms(note.x, note.z))
			note_played.emit(note.x, note.z)


## Song tấu: whose turn it is, and the beats left before the player's.
func _show_turn(at: int, now: int) -> void:
	var mine := run.is_mine(maxi(at, 0))
	var turn := %Turn as Label
	turn.text = MY_TURN if mine else (AUTO_TURN if partner_auto else THEIR_TURN) % partner_name
	turn.add_theme_color_override(&"font_color", GRADE_COLOR[PianoJudge.Grade.PERFECT if mine else PianoJudge.Grade.GOOD])
	var ahead := PianoRun.COUNT_IN_BEATS * chart.beat_ms
	var count := 0
	if at >= 0 and not mine and run.is_mine(at + ahead):
		var next := chart.phrases[chart.phrase_of(at + ahead)].x
		count = ceili(float(next - at) / chart.beat_ms)
	if count != _turn_count and count > 0:
		_show_popup(str(count), GRADE_COLOR[PianoJudge.Grade.GOOD], now)
	_turn_count = count


func _notification(what: int) -> void:
	# The Web build only sends the window's notification when the tab or window loses the focus.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		for action in ACTIONS:
			Input.action_release(action)
		if is_duet():
			_lanes.held.fill(0)
		elif chart != null:
			pause()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		TouchSettings.note_touch_event(event)
		_refresh_touch_hud()
	if not is_visible_in_tree() or chart == null or event.is_echo():
		return
	if _calibration.visible:
		return  # the calibration takes its own keys
	if not finished and not is_paused() and is_press(event) and _is_ending(song_ms()):
		# The song ends in _process: what else this press sends (a tap is also a click) must not reach the result.
		get_viewport().set_input_as_handled()
		_skipped = _skipped or song_ms() >= _last_ms + SKIP_AFTER_MS
		return
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if _pause.visible:
			resume()
		else:
			pause()
		return
	if finished or is_paused():
		return
	if run.kind == PianoRun.Kind.DEMO:
		return  # Nghe mẫu: the game plays, the keys rest
	for lane in ACTIONS.size():
		if event.is_action(ACTIONS[lane]):
			get_viewport().set_input_as_handled()
			_lanes.set_held(lane, event.is_pressed())
			# A held key repeats (echo): only the press itself plays, or holding a key would count as stray presses.
			# A tap along with the count-in before a phrase is not a stray.
			var early := run.is_practice() and song_ms() - offset_ms < run.from_ms - params.good_ms
			# In a Song tấu the keys rest during the partner's phrases.
			early = early or (is_duet() and not run.is_mine(song_ms() - offset_ms, params.good_ms))
			# Nothing falls yet while 3-2-1 is counted: trying the keys costs nothing.
			early = early or (run.kind == PianoRun.Kind.FULL and song_ms() < _count_end())
			if event.is_pressed() and not event.is_echo() and not _counting_in and not early:
				if judge.press(lane, song_ms() - offset_ms) == PianoJudge.Grade.NONE:
					_show_miss(judge.stray_timing)
					_refresh_hud()
			return


## Whether `event` is a key, a button, a click or a tap going down (not the wheel): any of them skips the ending.
static func is_press(event: InputEvent) -> bool:
	return event.is_pressed() and not event.is_echo() \
			and not (event is InputEventMouseButton and (event as InputEventMouseButton).button_index > MOUSE_BUTTON_MIDDLE)


func _is_reduced() -> bool:
	return settings != null and bool(settings.value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, false))


func _on_judged(index: int, grade: PianoJudge.Grade) -> void:
	var note := _notes[index]
	if grade != PianoJudge.Grade.MISS:
		if _sounded.has(index):
			if not _voices.swell(_sounded[index], 0.0):
				_sound(index, 0.0)
		elif song_ms() >= note.x - EARLY_MS:
			_sound(index, 0.0)  # an earlier hit waits for _play_tune
		_lanes.flash(note.y, grade == PianoJudge.Grade.PERFECT and run.kind != PianoRun.Kind.DEMO)
		note_played.emit(song_ms(), note.z)
	if run.kind != PianoRun.Kind.DEMO:
		if grade == PianoJudge.Grade.MISS:
			_show_miss(PianoJudge.Timing.EARLY if judge.was_early(index) else PianoJudge.Timing.UNKNOWN)
		else:
			_show_popup(GRADE_TEXT[grade], GRADE_COLOR[grade], now_usec.call())
	_refresh_hud()


func _show_miss(timing: PianoJudge.Timing) -> void:
	_show_popup(MISS_TEXT[timing], MISS_COLOR, now_usec.call(), POPUP_SMALL)


func _show_popup(text: String, colour: Color, now: int, variation: StringName = POPUP_BIG) -> void:
	var popup := %Popup as Label
	popup.text = text
	popup.theme_type_variation = variation
	popup.add_theme_color_override(&"font_color", colour)
	popup.show()
	_popup_until = now / 1000 + POPUP_MS


func _refresh_hud() -> void:
	_lanes.combo = judge.combo if run.kind != PianoRun.Kind.DEMO else 0
	(%Score as Label).text = _spaced(judge.score)
	(%Combo as Label).text = COMBO_FORMAT % judge.combo
	var judged := judge.perfect + judge.good + judge.miss
	(%Accuracy as Label).text = ACCURACY_FORMAT % (PianoRules.accuracy(judge.perfect, judge.good, judged, judge.stray, params) * 100.0)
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
	session_changed.emit(false, song_ms())
	_refresh_touch_hud()
	if run.is_practice():
		summary["kind"] = run.kind
		summary["phrase"] = run.phrase
		practice_finished.emit(summary)
		return
	summary["song"] = String(chart.song_id)
	summary["difficulty"] = String(difficulty)
	summary["letter"] = PianoRules.letter(judge.accuracy(), params)
	summary["ending"] = not _skipped and not _is_reduced()
	round_finished.emit(summary)


## Misses per phrase of the play (empty when the chart has no phrases); kept on this device for Tập câu.
func phrase_misses() -> PackedInt32Array:
	var misses := PackedInt32Array()
	misses.resize(chart.phrases.size())
	for index in _notes.size():
		var phrase := chart.phrase_of(_notes[index].x)
		if phrase >= 0 and judge.grade_of(index) == PianoJudge.Grade.MISS:
			misses[phrase] += 1
	return misses


## The phrase with the most misses (the earliest on a tie), or -1 when none was missed or the song has no phrases.
func worst_phrase() -> int:
	var misses := phrase_misses()
	var worst := -1
	for index in misses.size():
		if misses[index] > (misses[worst] if worst >= 0 else 0):
			worst = index
	return worst


## Loads every sample of the run, so that none is loaded while it plays.
func _load_sounds() -> void:
	for note in _notes + run.others:
		PianoVoices.load_sample(note.z)
	for note in _backing:
		PianoVoices.load_sample(note.y)


## Starts the silent track (the audio clock) at song time `from`.
func _start_track(from: int) -> void:
	if use_audio_clock:
		_voices.start_track((run.to_ms - _track_origin_ms + TAIL_MS) / 1000.0 + 1.0, (from - _track_origin_ms) / 1000.0)


func _refresh_touch_hud() -> void:
	if _touch_hud == null:
		return
	var touch := TouchSettings.is_enabled(settings)
	var kind := run.kind if run != null else PianoRun.Kind.FULL
	_touch_hud.set_active(touch and chart != null and not finished and not is_paused())
	_touch_hud.set_pad_visible(kind != PianoRun.Kind.DEMO)
	if _pause != null and _pause.has_method(&"set_touch_enabled"):
		_pause.set_touch_enabled(touch)
	if _calibration != null and _calibration.has_method(&"set_touch_enabled"):
		_calibration.set_touch_enabled(touch)
	_lanes.show_letters = not touch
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
