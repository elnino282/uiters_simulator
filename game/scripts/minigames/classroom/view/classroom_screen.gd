class_name ClassroomScreen
extends Control
## The classroom HUD while the player is seated (PD-067, C3), in the shell's MinigameHost, after the Figma sketches
## at half scale: the lobby (screen 25, left panel), a round 1 question with its four coloured answers (26), the
## reveal and the board (29), round 2 (C4, screens 27 and 32: raise a hand with Space, answer on the player's own
## turn, guess Right or Wrong with 1 and 2 on someone else's), the events of C6 (the golden question's chip, screen
## 30; the roll call's "Có!" on Space; the lecturer's line in a bar at the bottom; the podium, screen 31), and the
## lesson's result with what the server saved and the subject's leaderboard (C7;
## the lobby has the Sổ điểm column). Built in code from the UI theme's type variations; no blue
## (UI v2): the answers are brick red, orange, green and navy, each with a shape. Its ClassroomAudio child plays the
## projector at the first question, a tick at each of the last 3 seconds to answer, raise a hand or guess (on the
## countdown, which follows the server's clock) and ting or bụp at the reveal by the player's own answer (audit
## AUD-01). Keys 1–4 (cl_answer_1…4) or a click pick an answer once; Esc (pause) gets up, after a small card that
## asks again while a lesson runs. ClassroomWiring feeds it the server's messages; it shows, never decides: after a
## press it says Đang gửi, then Đã nhận or Hết giờ as the server heard it ("heard").
## Game feel (GameFeel; the frames' layer is what shakes): picking an answer is SMALL (a tap, no sparks over the
## answers), the player's right answer at the reveal MEDIUM without hit-stop or shake ("+N" beside the verdict; the
## ting climbs a semitone a right answer in a row and a wrong one starts it again), finishing in the top three BIG on
## the podium, also without hit-stop or shake (confetti, banner and jingle only).

signal answer_chosen(choice: int)
signal leave_requested
## Vào học ngay was pressed in the lobby.
signal start_requested
## Round 2 (C4): the player raised a hand; the player guessed Right (true) or Wrong on the one answering.
signal hand_raised
signal guess_chosen(right: bool)
## The roll call (C6): the player answered "Có!".
signal present_pressed
## The game ran again after a pause of the browser (a hidden tab): the countdown on screen may be wrong.
signal resumed
## Someone who came during a lesson goes back to the lobby of the building (Ra sảnh).
signal exit_requested
## The player wants to read the questions it missed again (the result): it leaves the seat for it.
signal review_requested

const ACTIONS: Array[StringName] = [&"cl_answer_1", &"cl_answer_2", &"cl_answer_3", &"cl_answer_4"]
const LETTERS := ["A", "B", "C", "D"]
const TILE_FACE := [Color("c46c56"), Color("e5ac69"), Color("527a49"), Color("3f3f55")]
const TILE_INK := [Color("eee5cf"), Color("222034"), Color("eee5cf"), Color("eee5cf")]
const PANEL := Color("eee5cf")
const INK := Color("222034")
const META := Color("987051")
const GOOD := Color("527a49")
const HIGHLIGHT := Color("e5ac69")
const BRICK := Color("c46c56")
const PAPERDOLL := preload("res://scenes/characters/paperdoll.tscn")
const CATALOG: AvatarCatalog = preload("res://data/avatar/avatar_catalog.tres")
## The podium stage: its height, the paperdolls' scale and the room above a step for one standing (its 32 px cell).
const PODIUM_HEIGHT := 196.0
const PODIUM_SCALE := 2.0
const PODIUM_DOLL := 32.0 * PODIUM_SCALE
## An answer the player did not pick: the locked-button colours of UI_STYLE §2, opaque so it stays readable over
## the room.
const UNPICKED_FACE := Color("c7c7b3")
const UNPICKED_INK := Color("696a6a")
const UNPICKED_EDGE := Color("9b9c91")
const PRESENT_ACTION := &"cl_present"
const PRESENT := "Có! · Space"
const PRESENT_TOUCH := "Có!"
const PRESENT_DONE := "Đã điểm danh"
## What the server made of the player's last press (the chip beside the countdown).
const SENDING := "Đang gửi…"
const HEARD := "Đã nhận"
const TIME_UP := "Hết giờ"
const TOO_EARLY := "Giơ sớm quá, bấm lại"
## A gap between two frames that means the tab was hidden.
const RESUME_GAP_MS := 1000
const GOLDEN_CHIP := "Câu vàng ×3 · sai -500"
const PODIUM_TITLE := "Bục vinh danh"
const TOP_TITLE := "TOP 3!"
const TOP_LINE := "Bạn đứng hạng %d của lớp"
## Where a right answer's "+N" rises from: the right end of the reveal's verdict line (the frame at 13, 6, 330 x 236).
const POINTS_AT := Vector2(303.0, 212.0)
## How long a line of the lecturer stays in the HUD.
const TEACHER_SECONDS := 4.5
const RAISE_ACTION := &"cl_raise_hand"
const ROUND_NAMES := {1: "Bấm đáp án", 2: "Giơ tay giành quyền"}
const RAISE := "Giơ tay · Space"
const RAISE_TOUCH := "Giơ tay"
const RAISED_FORMAT := "Đã giơ tay · thứ %d"
const RAISED_TOUCH_FORMAT := "Hạng %d"
const RAISED_LATE := "Đã có hai bạn giơ tay"
const RAISED_LATE_TOUCH := "Đã đủ"
const GUESS_RIGHT := "1 · Đúng"
const GUESS_RIGHT_TOUCH := "Đúng"
const GUESS_WRONG := "2 · Sai"
const GUESS_WRONG_TOUCH := "Sai"
const START_NOW := "Vào học ngay"
const WATCH := "Xem lớp"
const EXIT := "Ra sảnh"
const REVIEW_DONE := "Xong"
## The guess buttons' faces: Đúng and Sai (paper on them, UI_STYLE §8).
const GUESS_FACE := [Color("527a49"), Color("914b4b")]
## The question panel's text width (the panel is 588 wide with 11 px insets).
const QUESTION_WIDTH := 566.0
const START_WAITING := "Đã sẵn sàng"
const BOARD := preload("res://scenes/minigames/piano/piano_board.tscn")
const GRADES_TITLE := "Sổ điểm"
const GRADES_LOADING := "Đang tải…"
const WEEKDAYS := ["Chủ nhật", "Thứ 2", "Thứ 3", "Thứ 4", "Thứ 5", "Thứ 6", "Thứ 7"]
## The card that asks again before the player leaves a running lesson (its score is saved only at the result).
const LEAVE_TITLE := "Rời lớp?"
const LEAVE_NOTE := "Điểm buổi này sẽ không được lưu"
const STAY := "Ở lại"
const LEAVE := "Rời lớp"
## The modes whose countdown ticks in its last seconds: a time to answer, to raise a hand or to guess.
const TICKING: Array[StringName] = [&"tap", &"hand", &"answer", &"guess"]

## The question on screen (1-based) and whether the player already picked an answer.
var number: int = 0
var picked: int = -1
## Server state of the room (ClassSession.state()).
var state: Dictionary = {}
var _seated: bool = false
## The player pressed Vào học ngay in this lobby.
var _asked_start: bool = false
## The player came during a lesson and pressed Xem lớp: the lobby panel folds into a bar until the next lobby.
var _watching: bool = false
## The questions to read again after the lesson (the result's "missed").
var _missed: Array = []
var _subject_name: String = ""
var _total: int = 0
var _question_text: String = ""
var _choices: Array = []
## The countdown on screen ends at this monotonic time (usec); 0 shows none.
var _deadline_usec: int = 0
var _countdown_ms: int = 0
## Formats the countdown's milliseconds left.
var _countdown_text: Callable = _short_text
var _countdown_label: Label
var _timer_bar: ProgressBar
var _tiles: Array[Button] = []
var _layer: Control
var settings: LocalSettings
## Test helper override (-1 uses TouchSettings.is_enabled(settings), 0 = force PC, 1 = force touch).
var touch_override: int = -1
var _progress_label: Label
var _score_label: Label
## The player's score, rank and streak after the last reveal and board.
var _score: int = 0
var _rank_text: String = ""
var _streak: int = 0
## The round of the question on screen, and what the player may do in it now: &"tap" (round 1), &"hand" (hands may
## go up), &"answer" (the player's own turn), &"guess" (someone else's turn), &"wait" (nothing: reading, the pass).
var _round: int = 1
var _mode: StringName = &"wait"
## The player's seat (ClassroomWiring sets it), to find the player among the raised hands.
var seat: int = -1
var _hand_seats: Array = []
var _hand_names: Array = []
var _hand_button: Button
var _guess_buttons: Array[Button] = []
var _tally_label: Label
## Round 2: the turn on screen (1 or 2; 0 before the first).
var turn_order: int = 0
## What the player sent for the frame on screen (&"answer", &"hand", &"guess", &"present") and waits to hear about.
var _sent: StringName = &""
var _status_label: Label
## The frame's countdown reached 0: the server closed it already, so nothing more can be pressed.
var _time_up: bool = false
var _last_frame_ms: int = 0
## The question on screen is the lesson's golden question (C6).
var _golden: bool = false
## The roll call's "Có!" button while the player's name is called.
var _present_button: Button
## The lecturer's line: a bar at the bottom that outlives the frames above it, and when it hides.
var _teacher_bar: PanelContainer
var _teacher_label: Label
var _teacher_left: float = 0.0
## The projector question's clip (C8; {} for an ordinary question), when its beat on screen began, and the reveal that
## shows again as text beside the board.
var _clip: Dictionary = {}
var _clip_ms: int = 0
var _clip_reveal: Dictionary = {}
## The subject's grade book and leaderboard (ServerScores.board with ClassroomScoreGame.board_extra); {} before it
## arrives. The lobby's Sổ điểm rows and the result's leaderboard show it when they are on screen.
var _grades: Dictionary = {}
var _grade_rows: VBoxContainer
var _result_board: PianoBoard
var _safe_insets: Dictionary = {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
var _layouts: Array[Callable] = []
var _fit_top_cb: Callable = Callable()
## A lesson runs on screen (from its first question to the result): leaving asks again first.
var _lesson_running: bool = false
## The leave card while it is open (null otherwise); it sits above the frames, so the lesson goes on behind it.
var _leave_card: PanelContainer = null
## The sounds of the lesson.
var audio: ClassroomAudio
var feel: GameFeel
## This lesson's top three was cheered already (a podium shown again after a reconnect is not cheered twice).
var _podium_cheered: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer = Control.new()
	_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layer)
	feel = GameFeel.new()
	feel.name = "Feel"
	add_child(feel)
	feel.bind(_layer)
	_teacher_bar = PanelContainer.new()
	_teacher_bar.add_theme_stylebox_override(&"panel", _flat(PANEL, INK, 3))
	_teacher_bar.position = Vector2(96, 337)
	_teacher_bar.custom_minimum_size = Vector2(536, 20)
	_teacher_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_teacher_label = _label("", &"UiInkLabel")
	_teacher_label.clip_text = true
	_teacher_bar.add_child(_teacher_label)
	_teacher_bar.hide()
	add_child(_teacher_bar)
	audio = ClassroomAudio.new()
	audio.name = "Audio"
	add_child(audio)
	MobilePlatform.bind_viewport_safe_area(self, _apply_viewport_safe_area)
	_apply_viewport_safe_area()
	show_waiting()


## Applies display-cutout safe-area insets non-cumulatively across every classroom phase and button.
func apply_safe_area(insets: Dictionary) -> void:
	_safe_insets = insets
	_layout_teacher_bar()
	if feel != null:
		feel.hud_bottom = _inset("top")
	for fn: Callable in _layouts:
		if fn.is_valid():
			fn.call()


func _apply_viewport_safe_area() -> void:
	apply_safe_area(MobilePlatform.viewport_safe_insets(self))


func _inset(side: String) -> float:
	return float(_safe_insets.get(side, 0.0))


func _register_layout(fn: Callable) -> void:
	_layouts.append(fn)
	fn.call()


func _layout_teacher_bar() -> void:
	if _teacher_bar == null:
		return
	var left := _inset("left")
	var right := _inset("right")
	var bottom := _inset("bottom")
	var w := maxf(160.0, 536.0 - left - right)
	_teacher_bar.position = Vector2(96.0 + left, 337.0 - bottom)
	_teacher_bar.custom_minimum_size = Vector2(w, 20.0)
	_teacher_bar.size.x = w


func _process(delta: float) -> void:
	var now_ms := Time.get_ticks_msec()
	if _last_frame_ms > 0 and now_ms - _last_frame_ms > RESUME_GAP_MS:
		resumed.emit()
	_last_frame_ms = now_ms
	if _teacher_bar.visible:
		_teacher_left -= delta
		if _teacher_left <= 0.0:
			_teacher_bar.hide()
	if _countdown_label == null or _deadline_usec == 0:
		return
	var left := maxi(int((_deadline_usec - Time.get_ticks_usec()) / 1000), 0)
	_countdown_label.text = _countdown_text.call(left)
	if _timer_bar != null:
		_timer_bar.value = float(left) / maxf(_countdown_ms, 1.0) * 100.0
	if TICKING.has(_mode) and not _time_up:
		audio.follow_countdown(left)
	if left == 0 and not _time_up and _mode != &"wait":
		_close_frame()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		request_leave()
		return
	if event.is_action_pressed(PRESENT_ACTION) and _present_button != null and not _present_button.disabled:
		get_viewport().set_input_as_handled()
		answer_roll_call()
		return
	if event.is_action_pressed(RAISE_ACTION) and _mode == &"hand":
		get_viewport().set_input_as_handled()
		raise_hand()
		return
	for index in ACTIONS.size():
		if event.is_action_pressed(ACTIONS[index]):
			get_viewport().set_input_as_handled()
			if _mode == &"guess":
				if index < 2:
					guess(index == 0)
			else:
				pick(index)
			return


## Esc or Rời lớp: out of a lesson the player leaves at once; in one the leave card opens, or closes if it is open.
func request_leave() -> void:
	if not _lesson_running:
		leave_requested.emit()
	elif _leave_card != null:
		_close_leave_card()
	else:
		_open_leave_card()


func is_leave_card_open() -> bool:
	return _leave_card != null


func _open_leave_card() -> void:
	_leave_card = PanelContainer.new()
	_leave_card.name = "LeaveCard"
	_leave_card.theme_type_variation = &"OnlinePanel"
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 3)
	_leave_card.add_child(rows)
	rows.add_child(_label(LEAVE_TITLE, &"OnlineTitle"))
	rows.add_child(_label(LEAVE_NOTE, &"OnlineMeta"))
	var buttons := HBoxContainer.new()
	var stay := _button(STAY, _close_leave_card)
	var leave := _button(LEAVE, _confirm_leave, &"OnlineButton")
	buttons.add_child(stay)
	buttons.add_child(leave)
	rows.add_child(buttons)
	add_child(_leave_card)
	_leave_card.set_anchors_preset(Control.PRESET_CENTER)
	_leave_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_leave_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	stay.grab_focus()


func _close_leave_card() -> void:
	if _leave_card == null:
		return
	remove_child(_leave_card)
	_leave_card.queue_free()
	_leave_card = null


func _confirm_leave() -> void:
	_close_leave_card()
	leave_requested.emit()


## The lesson on screen ended (a lobby, the result, the review): leaving is free again.
func _end_lesson() -> void:
	_lesson_running = false
	_close_leave_card()


## Taps answer `index` of the question on screen (once).
func pick(index: int) -> void:
	if not _mode in [&"tap", &"answer"] or _time_up or picked >= 0 or _tiles.size() != ClassQuestion.CHOICES or index < 0 or index >= _tiles.size():
		return
	picked = index
	for i in _tiles.size():
		_tiles[i].disabled = true
		if i != index:
			_fade_tile(_tiles[i])
	_send(&"answer")
	feel.reduced_motion = reduced_motion(settings)
	feel.play(GameFeel.Tier.SMALL, feel.get_global_transform().affine_inverse() * _tiles[index].get_global_rect().get_center(),
			0, {"burst": false})
	answer_chosen.emit(index)


## Round 2: raises a hand (once) while hands may go up.
func raise_hand() -> void:
	if _mode != &"hand" or _hand_button == null or _hand_button.disabled:
		return
	_hand_button.disabled = true
	_send(&"hand")
	hand_raised.emit()


## The roll call: answers "Có!" (once) while the player's name is called.
func answer_roll_call() -> void:
	if _present_button == null or _present_button.disabled:
		return
	_present_button.disabled = true
	_present_button.text = SENDING
	_sent = &"present"
	present_pressed.emit()


## Round 2: guesses Right or Wrong on the one answering (once a turn).
func guess(right: bool) -> void:
	if _mode != &"guess" or _guess_buttons.size() != 2 or _guess_buttons[0].disabled:
		return
	for button in _guess_buttons:
		button.disabled = true
	_fade_tile(_guess_buttons[1 if right else 0])
	_send(&"guess")
	guess_chosen.emit(right)


func _send(what: StringName) -> void:
	_sent = what
	_show_status(SENDING, HIGHLIGHT, INK)


## The countdown ran out on screen. It starts when the server's message arrives, so it never ends before the server's:
## what was not pressed yet is too late, and what was sent keeps waiting to hear about itself.
func _close_frame() -> void:
	_time_up = true
	for button: Button in _tiles + _guess_buttons:
		button.disabled = true
	if _hand_button != null:
		_hand_button.disabled = true
	if _sent.is_empty():
		_show_status(TIME_UP, INK, HIGHLIGHT)


func _show_status(text: String, face: Color, ink: Color) -> void:
	if _status_label == null:
		return
	_status_label.text = text
	_status_label.add_theme_color_override(&"font_color", ink)
	var chip := _status_label.get_parent() as PanelContainer
	chip.add_theme_stylebox_override(&"panel", _flat(face, INK, 3))
	chip.show()
	if _fit_top_cb.is_valid():
		_fit_top_cb.call()


## An answer that was not picked keeps its letter and text, in the opaque locked colours (no alpha, UI_STYLE §1).
func _fade_tile(tile: Button) -> void:
	for style in [&"normal", &"hover", &"pressed", &"disabled"]:
		tile.add_theme_stylebox_override(style, _flat(UNPICKED_FACE, UNPICKED_EDGE))
	tile.add_theme_color_override(&"font_disabled_color", UNPICKED_INK)
	for child in tile.get_children():
		if child is Label:
			(child as Label).add_theme_color_override(&"font_color", UNPICKED_INK)
		else:
			(child as CanvasItem).modulate = UNPICKED_INK


## An answer to read only (the player guesses): paper with ink letters, its colour left on the shape and no key number.
func _paper_tile(tile: Button, index: int) -> void:
	for style in [&"normal", &"hover", &"pressed", &"disabled"]:
		tile.add_theme_stylebox_override(style, _flat(PANEL, INK))
	for child in tile.get_children():
		if child is Label:
			(child as Label).add_theme_color_override(&"font_color", INK)
			child.visible = (child as Label).text != str(index + 1)
		elif TILE_INK[index] == PANEL:
			(child as CanvasItem).self_modulate = TILE_FACE[index]


# --- what the server says ---

## Whether the press on its way counts. Nothing else on screen changes: the reveal tells the points.
func show_heard(payload: Dictionary) -> void:
	if _sent.is_empty() or str(payload.get("what", "")) != String(_sent) or int(payload.get("number", 0)) != number:
		return
	var what := _sent
	_sent = &""
	var ok := bool(payload.get("ok", false))
	if what == &"present":
		if _present_button != null:
			_present_button.text = PRESENT_DONE if ok else TIME_UP
	elif ok:
		_sent = &"done"
		_show_status(HEARD, GOOD, PANEL)
	elif str(payload.get("reason", "")) == ClassSession.EARLY and _hand_button != null and not _time_up:
		_hand_button.disabled = false
		_show_status(TOO_EARLY, INK, HIGHLIGHT)
	else:
		_close_frame()
		_show_status(TIME_UP, INK, HIGHLIGHT)


## The server's own time left for what is on screen (its state, which follows every message before it).
func sync_clock(new_state: Dictionary) -> void:
	var left := int(new_state.get("ends_in_ms", -1))
	if _deadline_usec != 0 and left >= 0:
		_deadline_usec = Time.get_ticks_usec() + left * 1000


## Before the server confirmed the seat.
func show_waiting() -> void:
	_end_lesson()
	_clear()
	var panel := _panel(Rect2(8, 12, 150, 70))
	var frame := panel.get_parent() as Control
	_register_layout(func() -> void:
		frame.position = Vector2(8.0 + _inset("left"), 12.0 + _inset("top")))
	panel.add_child(_label("Lớp học", &"OnlineTitle"))
	panel.add_child(_label("Đang vào chỗ…", &"OnlineMeta"))
	_leave_hint()


## The room's state: in a lobby (or while watching a lesson) the lobby panel shows it.
func show_state(new_state: Dictionary, seated: bool, in_lesson: bool) -> void:
	state = new_state
	_seated = seated
	_subject_name = str(state.get("subject_name", ""))
	if not seated or str(state.get("phase", "lobby")) != "lobby" or int(state.get("ready", 0)) == 0:
		_asked_start = false
	if not seated or str(state.get("phase", "lobby")) == "lobby":
		_watching = false
	if not in_lesson:
		_end_lesson()
		_show_lobby()


func show_question(payload: Dictionary) -> void:
	number = int(payload.get("number", 0))
	_total = int(payload.get("total", 0))
	_question_text = str(payload.get("text", ""))
	_round = int(payload.get("round", 1))
	_golden = bool(payload.get("golden", false))
	_clip = payload.get("clip", {})
	_clip_ms = Time.get_ticks_msec()
	_clip_reveal = {}
	_lesson_running = true
	_choices = []
	_hand_seats = []
	_hand_names = []
	picked = -1
	turn_order = 0
	_mode = &"wait"
	if number == 1:
		# A new lesson: the last one's score, rank and streak are over.
		_score = 0
		_rank_text = ""
		_streak = 0
		_podium_cheered = false
		feel.miss()
		audio.play(&"projector")
	_show_question_frame(int(payload.get("read_ms", 0)), "Đọc câu hỏi…" if _round == 1 else "Đọc câu hỏi… Giơ tay sớm sẽ bị khóa 1 giây.")


## Round 1: the answers, to tap. Round 2 (the payload has `hand_ms`): the answers, and hands may go up.
func show_choices(payload: Dictionary) -> void:
	if int(payload.get("number", 0)) != number:
		return
	_choices = payload.get("choices", [])
	if payload.has("hand_ms"):
		_mode = &"hand"
		_show_question_frame(int(payload.get("hand_ms", 0)), "Biết thì giơ tay để trả lời. Chưa biết thì lát nữa đoán bạn mình Đúng hay Sai.")
	else:
		_mode = &"tap"
		_show_question_frame(int(payload.get("answer_ms", 0)),
				"Chạm đáp án bên dưới" if _touch_enabled() else "Chọn đáp án: phím 1–4 hoặc bấm chuột")


## Round 2: whose hands are up, in order (sent to the whole room).
func show_hands(payload: Dictionary) -> void:
	if int(payload.get("number", 0)) != number:
		return
	_hand_seats = payload.get("seats", [])
	_hand_names = payload.get("names", [])
	_show_hand_list()


## Round 2: a turn starts: the player's own (answer with 1–4) or someone else's (guess Right or Wrong).
func show_turn(payload: Dictionary) -> void:
	if int(payload.get("number", 0)) != number:
		return
	picked = -1
	turn_order = int(payload.get("order", 1))
	if bool(payload.get("me", false)):
		_mode = &"answer"
		_show_question_frame(int(payload.get("answer_ms", 0)), turn_text(true, "", turn_order, _touch_enabled()), true)
	else:
		_mode = &"guess"
		_show_question_frame(int(payload.get("answer_ms", 0)), turn_text(false, str(payload.get("name", "")), turn_order, _touch_enabled()), true)


## What the player does on this turn of round 2, in one big line.
static func turn_text(mine: bool, who: String, order: int, touch: bool) -> String:
	if mine:
		return "Lượt của bạn · %s" % ("chạm đáp án" if touch else "chọn 1–4")
	return "%s đang trả lời%s · %s" % [who, " (lượt 2)" if order == 2 else "", "chạm Đúng hoặc Sai" if touch else "bạn đoán 1 Đúng / 2 Sai"]


## "Bạn đoán đúng · +100" for a guess the server scored ({order, right, correct, points}).
static func guess_text(guessed: Dictionary) -> String:
	return "Bạn đoán đúng · %+d" % int(guessed.get("points", 0)) if bool(guessed.get("correct", false)) else "Bạn đoán sai"


## Round 2: the first answer was wrong (or never came) and the second hand is next.
func show_pass(payload: Dictionary) -> void:
	if int(payload.get("number", 0)) != number:
		return
	_mode = &"wait"
	var what := "trả lời sai" if bool(payload.get("answered", false)) else "hết giờ"
	var next := "bạn" if bool(payload.get("me_next", false)) else str(payload.get("next", ""))
	var line := "%s %s! Đến lượt %s." % [str(payload.get("name", "")), what, next]
	for guessed: Dictionary in payload.get("my_guesses", []):
		line += " %s." % guess_text(guessed)
	_show_question_frame(int(payload.get("ms", 0)), line, true)


## The lecturer says a line (C6): it stays in a bar at the bottom for a few seconds, whatever shows above.
func show_teacher(speaker: String, text: String) -> void:
	_teacher_label.text = "%s: %s" % [speaker, text]
	_teacher_left = TEACHER_SECONDS
	_teacher_bar.show()


## The surprise roll call (C6), on a board: who is called, and a "Có!" button when the player is. The outcome is told
## by ClassroomWiring (a notice), since the next question replaces this panel at once.
func show_roll_call(payload: Dictionary) -> void:
	if payload.has("done"):
		return
	var panel := _panel(Rect2(170, 248, 300, 80))
	var frame := panel.get_parent() as Control
	_register_layout(func() -> void:
		frame.position = Vector2(clampf(170.0, 8.0 + _inset("left"), 632.0 - _inset("right") - 300.0), 248.0 - _inset("bottom")))
	panel.add_child(_chip("Điểm danh bất chợt!", BRICK, PANEL))
	var names: Array = payload.get("names", [])
	var called := _label("Thầy gọi: %s" % ", ".join(PackedStringArray(names)), &"UiInkLabel")
	called.clip_text = true
	panel.add_child(called)
	if bool(payload.get("me", false)):
		var touch := _touch_enabled()
		_present_button = Button.new()
		_present_button.theme_type_variation = &"OnlinePrimary"
		_present_button.custom_minimum_size = Vector2(0, 40 if touch else 30)
		_present_button.text = PRESENT_TOUCH if touch else PRESENT
		_present_button.focus_mode = Control.FOCUS_NONE
		_present_button.pressed.connect(answer_roll_call)
		panel.add_child(_present_button)
	else:
		panel.add_child(_label("Thầy không gọi tên bạn.", &"OnlineMeta"))


## The podium (C6, screen 31): the top three on three steps, each standing on its step as they look in the room (a
## person's avatar_json, an NPC's look_seed; character sync S6), first place with a hand up; then the result follows.
func show_podium(payload: Dictionary) -> void:
	_clear()
	_mode = &"wait"
	var panel := _panel(Rect2(140, 30, 360, 250))
	var frame := panel.get_parent() as Control
	_register_layout(func() -> void:
		var top_inset := _inset("top")
		var bottom_inset := _inset("bottom")
		frame.position = Vector2(clampf(140.0, 8.0 + _inset("left"), 632.0 - _inset("right") - 360.0),
				clampf(30.0 + top_inset, 8.0 + top_inset, 360.0 - 8.0 - bottom_inset - 250.0)))
	panel.add_child(_label(PODIUM_TITLE, &"OnlineHeading"))
	panel.add_child(_label(_subject_name, &"OnlineMeta"))
	var top: Array = payload.get("top", [])
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(338, PODIUM_HEIGHT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Second on the left, first in the middle and highest, third on the right.
	for slot: Array in [[1, 8.0, 56.0], [0, 118.0, 84.0], [2, 228.0, 36.0]]:
		var place: int = slot[0]
		if place >= top.size():
			continue
		var row: Dictionary = top[place]
		var me := bool(row.get("me", false))
		var step := ColorRect.new()
		step.color = HIGHLIGHT if me else (BRICK if place == 0 else META)
		var step_top := PODIUM_HEIGHT - float(slot[2])
		step.position = Vector2(slot[1], step_top)
		step.size = Vector2(102, slot[2])
		step.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(step)
		var rank := _label(str(place + 1), &"OnlineHeading")
		rank.add_theme_color_override(&"font_color", INK if me else PANEL)
		rank.position = Vector2(slot[1] + 42, step_top + 2)
		stage.add_child(rank)
		var doll := PAPERDOLL.instantiate() as Paperdoll
		doll.name = "Podium%d" % (place + 1)
		doll.look = podium_look(row)
		doll.raising_hand = place == 0
		doll.scale = Vector2.ONE * PODIUM_SCALE
		# The cell's bottom row (the feet) on the step.
		doll.position = Vector2(float(slot[1]) + 51.0, step_top - (Paperdoll.CELL_OFFSET.y + Paperdoll.CELL_SIZE.y) * PODIUM_SCALE)
		stage.add_child(doll)
		doll.set_process(false)
		var who := _label("Bạn" if me else str(row.get("name", "")), &"OnlineTitle")
		who.position = Vector2(slot[1], step_top - PODIUM_DOLL - 38)
		who.size = Vector2(102, 16)
		who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		who.clip_text = true
		stage.add_child(who)
		var points := _label(_points(int(row.get("score", 0))), &"UiInkLabel")
		points.position = Vector2(slot[1], step_top - PODIUM_DOLL - 20)
		points.size = Vector2(102, 16)
		points.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stage.add_child(points)
	panel.add_child(stage)
	panel.add_child(_chip("Hạng của bạn: %d/%d" % [int(payload.get("rank", 0)), int(payload.get("count", 0))], PANEL, INK))
	var next := HBoxContainer.new()
	next.add_child(_label("Kết quả sau", &"OnlineMeta"))
	_countdown_label = _label("", &"OnlineMeta")
	next.add_child(_countdown_label)
	panel.add_child(next)
	_start_countdown(int(payload.get("ms", 0)), func(ms: int) -> String: return "%d giây" % ceili(ms / 1000.0))
	_leave_hint()
	var rank := int(payload.get("rank", 0))
	if rank >= 1 and rank <= 3 and not _podium_cheered:
		_podium_cheered = true
		feel.reduced_motion = reduced_motion(settings)
		feel.play(GameFeel.Tier.BIG, Vector2(320.0, 150.0), 0, {"title": TOP_TITLE, "line": TOP_LINE % rank,
				"shake": false, "hit_stop": false})


## A podium row's look: a person's avatar_json ("look"; the defaults when an older server sends none), an NPC's from its
## look_seed as ClassroomCrowd dresses it in its seat.
static func podium_look(row: Dictionary) -> AvatarLook:
	if bool(row.get("bot", false)):
		var rng := RandomNumberGenerator.new()
		rng.seed = int(row.get("look_seed", 0))
		return AvatarLook.random(CATALOG, rng)
	return AvatarLook.from_json(str(row.get("look", "")), CATALOG)


## Round 2, the player's own turn: how the class guesses.
func show_guesses(payload: Dictionary) -> void:
	if _tally_label != null and int(payload.get("number", 0)) == number:
		_tally_label.text = "Cả lớp đoán: Đúng %d · Sai %d" % [int(payload.get("right", 0)), int(payload.get("wrong", 0))]


func show_progress(payload: Dictionary) -> void:
	if _progress_label != null and int(payload.get("number", 0)) == number:
		(_progress_label.get_parent() as Control).show()
		_progress_label.text = "%d/%d đã trả lời" % [int(payload.get("answered", 0)), int(payload.get("total", 0))]


func show_reveal(payload: Dictionary) -> void:
	if int(payload.get("number", 0)) != number:
		return
	_score = int(payload.get("score", _score))
	_streak = int(payload.get("streak", 0))
	_mode = &"wait"
	var cue := reveal_cue(payload)
	if cue == &"ting":
		feel.reduced_motion = reduced_motion(settings)
		var right := feel.play(GameFeel.Tier.MEDIUM, POINTS_AT + Vector2(_inset("left"), _inset("top")),
				int(payload.get("points", 0)), {"shake": false, "hit_stop": false, "sound": false})
		audio.play(cue, float(right.pitch))
	elif not cue.is_empty():
		feel.miss()
		audio.play(cue)
	if int(payload.get("round", 1)) == 2:
		_show_reveal_round2(payload)
	elif not _clip.is_empty():
		_clip_reveal = payload
		_show_clip_reveal(payload)
	else:
		_show_reveal_round1(payload)


## The sound of a reveal (ClassSession's payload) for the player's own answer: &"ting" when it was right, &"bup" when
## it was wrong, &"" when the player gave none. In round 2 the player's answer on its own turn, else its last guess.
static func reveal_cue(payload: Dictionary) -> StringName:
	if int(payload.get("round", 1)) != 2:
		if int(payload.get("choice", -1)) < 0:
			return &""
		return &"ting" if bool(payload.get("correct", false)) else &"bup"
	var mine := int(payload.get("my_turn", 0))
	if mine > 0:
		for turn: Dictionary in payload.get("turns", []):
			if int(turn.get("order", 0)) == mine:
				if int(turn.get("choice", -1)) < 0:
					return &""
				return &"ting" if bool(turn.get("correct", false)) else &"bup"
		return &""
	var guesses: Array = payload.get("my_guesses", [])
	if guesses.is_empty():
		return &""
	return &"ting" if bool((guesses[-1] as Dictionary).get("correct", false)) else &"bup"


func _show_reveal_round1(payload: Dictionary) -> void:
	_clear()
	var panel := _panel(Rect2(13, 6, 330, 236))
	var frame := panel.get_parent() as Control
	var chips := HBoxContainer.new()
	chips.add_child(_chip("Hiệp 1 · Câu %d/%d" % [number, _total], HIGHLIGHT, INK))
	chips.add_child(_chip("Đáp án", GOOD, PANEL))
	if _golden:
		chips.add_child(_chip(GOLDEN_CHIP, INK, HIGHLIGHT))
	panel.add_child(chips)
	panel.add_child(_label(_question_text, &"OnlineTitle", true))
	var counts: Array = payload.get("counts", [0, 0, 0, 0])
	var everyone := maxi(counts.reduce(func(a: int, b: int) -> int: return a + b, 0), 1)
	var right := int(payload.get("answer", -1))
	var bars: Array[ProgressBar] = []
	for index in ClassQuestion.CHOICES:
		var share := float(counts[index]) / everyone
		var row := _reveal_row(index, share, index == right)
		for child in row.get_children():
			if child is ProgressBar:
				bars.append(child as ProgressBar)
		panel.add_child(row)
	_bind_reveal_layout(frame, bars)
	panel.add_child(_verdict_line(payload))
	_add_why(panel, str(payload.get("why", "")))
	_leave_hint()


## Round 1: what the player did with the question and what it gave.
func _verdict_line(payload: Dictionary) -> HBoxContainer:
	var line := HBoxContainer.new()
	var verdict := "Bạn: chưa trả lời"
	if int(payload.get("choice", -1)) >= 0:
		verdict = "Bạn: %s sau %s giây" % ["đúng" if bool(payload.get("correct", false)) else "sai", _seconds(int(payload.get("ms", 0)))]
	line.add_child(_chip(verdict, PANEL, INK))
	var points := int(payload.get("points", 0))
	line.add_child(_chip("%+d điểm" % points if points != 0 else "0 điểm", GOOD if points > 0 else META, PANEL))
	return line


## The projector question's second beat: the clip plays the explanation, with the answer and the player's points under it.
func _show_clip_reveal(payload: Dictionary) -> void:
	_clear()
	_clip_ms = Time.get_ticks_msec()
	var panel := _panel(Rect2(26, 12, 588, 150))
	var frame := panel.get_parent() as Control
	_register_layout(func() -> void:
		var q_left := maxf(26.0, 8.0 + _inset("left"))
		var q_right := minf(614.0, 632.0 - _inset("right"))
		var q_w := maxf(240.0, q_right - q_left)
		frame.position = Vector2(q_left, 12.0 + _inset("top"))
		frame.custom_minimum_size = Vector2(q_w, 150.0)
		if frame.size.y > 0.0 and not is_equal_approx(frame.size.x, q_w):
			frame.reset_size())
	var chips := HBoxContainer.new()
	chips.add_child(_chip("Hiệp 1 · Câu %d/%d" % [number, _total], HIGHLIGHT, INK))
	var right := int(payload.get("answer", -1))
	if right >= 0 and right < _choices.size():
		chips.add_child(_chip("Đáp án: %s" % str(_choices[right]), GOOD, PANEL))
	panel.add_child(chips)
	panel.add_child(_projector(2))
	_add_why(panel, str(payload.get("why", "")))
	panel.add_child(_verdict_line(payload))
	_leave_hint()


## The projector in the HUD, at beat `beat` of the question's clip.
func _projector(beat: int) -> ProjectorView:
	var view := ProjectorView.new()
	view.custom_minimum_size = Vector2(0, 70)
	view.reduced = reduced_motion(settings)
	view.ready.connect(func() -> void: view.play(_clip, beat, Time.get_ticks_msec() - _clip_ms))
	return view


## Whether the player asked for less motion.
static func reduced_motion(stored: LocalSettings) -> bool:
	return stored != null and bool(stored.value(SettingsPage.SECTION, SettingsPage.FOOTBALL_REDUCED, false))


## Round 2: the right answer, what each turn came to, and what the question gave the player.
func _show_reveal_round2(payload: Dictionary) -> void:
	_clear()
	var panel := _panel(Rect2(13, 6, 330, 236))
	_bind_reveal_layout(panel.get_parent() as Control, [])
	var chips := HBoxContainer.new()
	chips.add_child(_chip("Hiệp 2 · Câu %d/%d" % [number, _total], HIGHLIGHT, INK))
	chips.add_child(_chip("Đáp án", GOOD, PANEL))
	if _golden:
		chips.add_child(_chip(GOLDEN_CHIP, INK, HIGHLIGHT))
	panel.add_child(chips)
	panel.add_child(_label(_question_text, &"OnlineTitle", true))
	var right := int(payload.get("answer", -1))
	if right >= 0 and right < _choices.size():
		var answer := HBoxContainer.new()
		answer.add_child(_chip(LETTERS[right], TILE_FACE[right], TILE_INK[right]))
		var text := _label(str(_choices[right]), &"UiInkLabel")
		text.clip_text = true
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		answer.add_child(text)
		answer.add_child(_chip("Đúng", GOOD, PANEL))
		panel.add_child(answer)
	_add_why(panel, str(payload.get("why", "")))
	var guesses: Array = payload.get("my_guesses", [])
	var turns: Array = payload.get("turns", [])
	if turns.is_empty():
		panel.add_child(_label("Không ai giơ tay: thầy đọc đáp án, không ai được điểm.", &"UiInkLabel", true))
	for turn: Dictionary in turns:
		var mine := int(payload.get("my_turn", 0)) == int(turn.get("order", 0))
		var choice := int(turn.get("choice", -1))
		var said := "không trả lời" if choice < 0 else "chọn %s, %s" % [LETTERS[choice], "đúng" if bool(turn.get("correct", false)) else "sai"]
		var points := int(turn.get("points", 0))
		panel.add_child(_label("Lượt %d · %s: %s%s" % [int(turn.get("order", 0)), "Bạn" if mine else str(turn.get("name", "")), said,
				" (%+d)" % points if points != 0 else ""], &"UiInkLabel", true))
		# The player's own guess, apart from what the one answering took.
		var guessed_line := HBoxContainer.new()
		panel.add_child(guessed_line)
		guessed_line.add_child(_label("Cả lớp đoán: Đúng %d · Sai %d" % [int(turn.get("guessed_right", 0)), int(turn.get("guessed_wrong", 0))], &"OnlineMeta"))
		for guessed: Dictionary in guesses:
			if int(guessed.get("order", 0)) == int(turn.get("order", 0)):
				var hit := bool(guessed.get("correct", false))
				guessed_line.add_child(_chip(guess_text(guessed), HIGHLIGHT if hit else UNPICKED_FACE, INK))
	var line := HBoxContainer.new()
	var gained := int(payload.get("points", 0))
	line.add_child(_chip("Câu này của bạn", PANEL, INK))
	line.add_child(_chip("%+d điểm" % gained if gained != 0 else "0 điểm", GOOD if gained > 0 else (BRICK if gained < 0 else META), PANEL))
	if bool(payload.get("counted", false)):
		line.add_child(_chip("Tính vào sổ điểm", HIGHLIGHT, INK))
	panel.add_child(line)
	_leave_hint()


## "Vì sao: …" under an answer, when the question has one.
func _add_why(rows: VBoxContainer, why: String) -> void:
	if not why.is_empty():
		rows.add_child(_label("Vì sao: " + why, &"UiInkLabel", true))


func show_board(payload: Dictionary) -> void:
	_score = int(payload.get("score", _score))
	_rank_text = "Hạng %d/%d" % [int(payload.get("rank", 0)), int(payload.get("count", 0))]
	if not _clip_reveal.is_empty():
		_show_reveal_round1(_clip_reveal)
		_clip_reveal = {}
	var panel := _panel(Rect2(353, 6, 274, 236))
	var frame := panel.get_parent() as Control
	_register_layout(func() -> void:
		var b_right := minf(627.0, 632.0 - _inset("right"))
		var b_w := maxf(180.0, b_right - 353.0)
		frame.position = Vector2(353.0, 6.0 + _inset("top"))
		frame.custom_minimum_size = Vector2(b_w, 236.0)
		if frame.size.y > 0.0 and not is_equal_approx(frame.size.x, b_w):
			frame.reset_size())
	panel.add_child(_label("Bảng tạm · sau câu %d/%d" % [int(payload.get("number", 0)), int(payload.get("total", 0))], &"OnlineTitle"))
	_board_rows(panel, payload)


## The subject's grade book and leaderboard arrived (C7).
func show_grades(board: Dictionary) -> void:
	_grades = board
	if _grade_rows != null:
		_fill_grades()
	if _result_board != null:
		_result_board.show_board(board)


## The lesson's ranking on the left; what the server saved (C7) under it; the subject's leaderboard on the right.
func show_result(payload: Dictionary) -> void:
	_end_lesson()
	_clear()
	var panel := _panel(Rect2(88, 14, 286, 250))
	panel.add_child(_label("Hết giờ học!", &"OnlineTitle"))
	panel.add_child(_label("%s · %d câu" % [_subject_name, int(payload.get("total", 0))], &"OnlineMeta"))
	_board_rows(panel, payload, false)
	var passed := bool(payload.get("passed", false))
	panel.add_child(_chip("Đúng %d/%d câu · %s" % [int(payload.get("correct", 0)), int(payload.get("total", 0)),
			"đạt buổi" if passed else "chưa đạt buổi"], GOOD if passed else META, PANEL))
	if bool(payload.get("saved", false)):
		var record := bool(payload.get("new_record", false))
		panel.add_child(_chip("Đã lưu · kỷ lục mới!" if record else "Đã lưu · cao nhất %s" % _points(int(payload.get("best", 0))),
				HIGHLIGHT if record else PANEL, INK))
		panel.add_child(_label("Tuần này: %s điểm · hạng %d" % [_points(int(payload.get("week_total", 0))),
				int(payload.get("week_rank", 0))], &"UiInkLabel"))
		panel.add_child(_label(_grade_text(int(payload.get("passed_lessons", 0)), int(payload.get("lessons_to_pass", 0))), &"UiInkLabel"))
	elif payload.has("saved"):
		panel.add_child(_label("Điểm buổi này không lưu được.", &"OnlineMeta"))
	_result_board = BOARD.instantiate() as PianoBoard
	_result_board.position = Vector2(382, 14)
	_layer.add_child(_result_board)
	_result_board.show_song(_subject_name, "Lớp học", true)
	_missed = payload.get("missed", [])
	var review: Button = null
	if not _missed.is_empty():
		review = _button(review_text(_missed.size()), review_requested.emit)
		review.position = Vector2(382, 262)
		review.size = Vector2(250, 0)
		_layer.add_child(review)
	var result_frame := panel.get_parent() as Control
	var board := _result_board
	var place_result := func() -> void:
		var y := 14.0 + _inset("top")
		var r := _inset("right")
		var l := _inset("left")
		var b := _inset("bottom")
		var b_x := 382.0 - r
		var p_x := clampf(88.0 - r, 8.0 + l, b_x - 286.0 - 8.0)
		result_frame.position = Vector2(p_x, y)
		board.position = Vector2(b_x, y)
		if review != null:
			var rev_h := maxf(review.size.y, 44.0 if _touch_enabled() else 33.0)
			var max_rev_y := 352.0 - b - rev_h
			var rev_y := clampf(board.position.y + board.size.y + 6.0, 262.0, max_rev_y)
			var rev_w := maxf(180.0, minf(250.0, 632.0 - r - b_x))
			review.position = Vector2(b_x, rev_y)
			review.size.x = rev_w
	_register_layout(place_result)
	if review != null:
		board.resized.connect(place_result)
	var next := HBoxContainer.new()
	next.add_child(_label("Buổi mới sau", &"OnlineMeta"))
	_countdown_label = _label("", &"OnlineMeta")
	next.add_child(_countdown_label)
	panel.add_child(next)
	_start_countdown(int(payload.get("next_ms", 0)), func(ms: int) -> String: return "%d giây" % ceili(ms / 1000.0))
	_leave_hint()


## "Xem lại 2 câu hụt".
static func review_text(count: int) -> String:
	return "Xem lại %d câu hụt" % count


## The questions the player missed, with their answers, for as long as it likes (it no longer sits in the class).
func show_review() -> void:
	_end_lesson()
	_clear()
	_mode = &"wait"
	_teacher_bar.hide()
	var panel := _panel(Rect2(100, 14, 440, 200))
	var review_frame := panel.get_parent() as Control
	_register_layout(func() -> void:
		var l := _inset("left")
		var r := _inset("right")
		var w := minf(440.0, maxf(240.0, 624.0 - l - r))
		var x := clampf(100.0 + (l - r) * 0.5, 8.0 + l, 632.0 - r - w)
		review_frame.position = Vector2(x, 14.0 + _inset("top"))
		review_frame.custom_minimum_size = Vector2(w, 200.0)
		if review_frame.size.y > 0.0 and not is_equal_approx(review_frame.size.x, w):
			review_frame.reset_size())
	panel.add_child(_label(review_text(_missed.size()), &"OnlineTitle"))
	panel.add_child(_label("Bạn đã rời ghế nên cứ xem thong thả.", &"OnlineMeta"))
	for missed: Dictionary in _missed:
		panel.add_child(HSeparator.new())
		panel.add_child(_label("Câu %d · %s" % [int(missed.get("number", 0)), str(missed.get("text", ""))], &"OnlineTitle", true))
		var mine := str(missed.get("mine", ""))
		panel.add_child(_label("Bạn chọn: %s" % mine if not mine.is_empty() else "Bạn chưa trả lời câu này.", &"UiInkLabel", true))
		panel.add_child(_chip("Đáp án: %s" % str(missed.get("answer", "")), HIGHLIGHT, INK))
		_add_why(panel, str(missed.get("why", "")))
	var done := _button(REVIEW_DONE, leave_requested.emit)
	panel.add_child(done)
	done.grab_focus.call_deferred()


# --- building ---

func _show_lobby() -> void:
	_clear()
	if _watching:
		_show_watch_bar()
		return
	var panel := _panel(Rect2(8, 12, 150, 190))
	var left_frame := panel.get_parent() as Control
	panel.add_child(_label("Lớp học", &"OnlineTitle"))
	panel.add_child(_label("Phòng CLC · Tòa C", &"OnlineMeta"))
	var day := int(state.get("weekday", -1))
	var today := "%s · %s" % [WEEKDAYS[day], _subject_name] if day >= 0 and day < WEEKDAYS.size() else _subject_name
	panel.add_child(_chip(today, HIGHLIGHT, INK))
	var real := int(state.get("real", 0))
	if str(state.get("phase", "lobby")) == "lobby":
		var ends := int(state.get("ends_in_ms", -1))
		_countdown_label = _label("Chờ bạn học ngồi vào", &"OnlineTitle", true)
		panel.add_child(_countdown_label)
		if ends >= 0:
			_start_countdown(ends, waiting_text.bind(int(state.get("ready", 0)), real))
		panel.add_child(_label(class_text(real, int(state.get("min_class", 12))), &"OnlineMeta", true))
		if _seated and ends >= 0:
			var start := _button(START_WAITING if _asked_start else START_NOW, Callable())
			start.disabled = _asked_start
			start.pressed.connect(func() -> void:
				_asked_start = true
				start.text = START_WAITING
				start.disabled = true
				start_requested.emit())
			panel.add_child(start)
			if not _asked_start:
				start.grab_focus.call_deferred()
	else:
		panel.add_child(_label(late_text(state), &"OnlineTitle", true))
		panel.add_child(_label("%d bạn thật · %d bạn NPC" % [real, int(state.get("bots", 0))], &"OnlineMeta", true))
		if _seated:
			var watch := _button(WATCH, func() -> void:
				_watching = true
				_show_lobby())
			panel.add_child(watch)
			panel.add_child(_button(EXIT, exit_requested.emit, &"OnlineButton"))
			watch.grab_focus.call_deferred()
	# Sổ điểm (C7, the right column of screen 25): the player's grade book of today's subject.
	_grade_rows = _panel(Rect2(456, 12, 176, 110))
	var grade_frame := _grade_rows.get_parent() as Control
	_register_layout(func() -> void:
		var top_inset := _inset("top")
		left_frame.position = Vector2(8.0 + _inset("left"), 12.0 + top_inset)
		grade_frame.position = Vector2(456.0 - _inset("right"), 12.0 + top_inset))
	_fill_grades()
	_leave_hint()


## Xem lớp: one bar at the top, so the room shows.
func _show_watch_bar() -> void:
	var bar := HBoxContainer.new()
	bar.position = Vector2(8, 8)
	_register_layout(func() -> void:
		bar.position = Vector2(8.0 + _inset("left"), 8.0 + _inset("top")))
	var line := _chip(late_text(state), PANEL, INK)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(line)
	bar.add_child(_button(EXIT, exit_requested.emit, &"OnlineButton"))
	_layer.add_child(bar)
	_leave_hint()


## "1/2 bạn sẵn sàng · tự mở sau 18 giây" (the lobby's countdown).
static func waiting_text(ms: int, ready: int, real: int) -> String:
	return "%d/%d bạn sẵn sàng · tự mở sau %d giây" % [ready, real, ceili(ms / 1000.0)]


## Who is real and who will be an NPC: "2 bạn thật · 10 bạn NPC sẽ vào cho đủ 12".
static func class_text(real: int, min_class: int) -> String:
	if real >= min_class:
		return "%d bạn thật · đủ lớp, không cần NPC" % real
	return "%d bạn thật · %d bạn NPC sẽ vào cho đủ %d" % [real, min_class - real, min_class]


## What someone who came late reads: "Đang học câu 6/10 · bạn vào buổi sau".
static func late_text(room: Dictionary) -> String:
	if str(room.get("phase", "")) in ["podium", "result"]:
		return "Buổi này vừa xong · bạn vào buổi sau"
	return "Đang học câu %d/%d · bạn vào buổi sau" % [int(room.get("question", 0)), int(room.get("questions", 0))]


## "Buổi đạt 2/5", or that the subject is passed.
static func _grade_text(passed: int, needed: int) -> String:
	return "Đã qua môn · %d buổi đạt" % passed if needed > 0 and passed >= needed else "Buổi đạt %d/%d" % [passed, needed]


func _fill_grades() -> void:
	for child in _grade_rows.get_children():
		_grade_rows.remove_child(child)
		child.queue_free()
	_grade_rows.add_child(_label(GRADES_TITLE, &"OnlineTitle"))
	var label := _label(_subject_name, &"OnlineMeta")
	label.clip_text = true
	_grade_rows.add_child(label)
	if _grades.is_empty() or str(_grades.get("variant", "")) != str(state.get("subject", "")):
		_grade_rows.add_child(_label(GRADES_LOADING, &"OnlineMeta"))
		return
	var passed := int(_grades.get("passed", 0))
	var needed := int(_grades.get("lessons_to_pass", 0))
	_grade_rows.add_child(_chip(_grade_text(passed, needed), GOOD if needed > 0 and passed >= needed else HIGHLIGHT,
			PANEL if needed > 0 and passed >= needed else INK))
	var best := int(_grades.get("best", -1))
	_grade_rows.add_child(_label("Cao nhất: %s" % (_points(best) if best >= 0 else "chưa có"), &"UiInkLabel"))
	var own: Dictionary = (_grades.get("week", {}) as Dictionary).get("own", {})
	if int(own.get("rank", 0)) > 0:
		_grade_rows.add_child(_label("Tuần này: %s · hạng %d" % [_points(int(own.get("score", 0))), int(own.get("rank", 0))], &"UiInkLabel"))
	else:
		_grade_rows.add_child(_label("Tuần này: chưa học", &"UiInkLabel"))
	var champion := str(_grades.get("champion", ""))
	if not champion.is_empty():
		var held := _label("Thủ khoa: %s" % champion, &"OnlineMeta")
		held.clip_text = true
		_grade_rows.add_child(held)


## The question frame, by `_mode`: reading or waiting (no answers to tap), tapping (round 1), and round 2's hands,
## own turn and guessing. `hint` is the line under the timer; `big` makes it a band of its own (round 2's turns).
func _show_question_frame(duration_ms: int, hint: String, big: bool = false) -> void:
	_clear()
	var panel := _panel(Rect2(26, 12, 588, 138))
	var frame := panel.get_parent() as Control
	var top := HBoxContainer.new()
	top.add_child(_chip("Hiệp %d · %s" % [_round, ROUND_NAMES.get(_round, "")], HIGHLIGHT, INK))
	top.add_child(_chip("Câu %d/%d" % [number, _total], HIGHLIGHT, INK))
	# The golden question (C6, screen 30) wears its own chip instead of the subject's, in ink with gold letters.
	var subject_chip := _chip(GOLDEN_CHIP, INK, HIGHLIGHT) if _golden else _chip(_subject_name, HIGHLIGHT, INK)
	top.add_child(subject_chip)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	_status_label = _chip_label("")
	(_status_label.get_parent() as Control).hide()
	top.add_child(_status_label.get_parent())
	_countdown_label = _label("", &"OnlineHeading")
	_countdown_label.add_theme_color_override(&"font_color", BRICK)
	top.add_child(_countdown_label)
	panel.add_child(top)
	var q_label := _label(_question_text, _question_variation(_question_text) if _clip.is_empty() else &"OnlineTitle", true)
	panel.add_child(q_label)
	if not _clip.is_empty():
		panel.add_child(_projector(1))
	_timer_bar = ProgressBar.new()
	_timer_bar.show_percentage = false
	_timer_bar.custom_minimum_size = Vector2(0, 6)
	_timer_bar.add_theme_stylebox_override(&"background", _flat(PANEL, INK))
	_timer_bar.add_theme_stylebox_override(&"fill", _flat(BRICK, BRICK))
	panel.add_child(_timer_bar)
	if big:
		var band := _chip(hint, HIGHLIGHT, INK)
		band.size_flags_horizontal = Control.SIZE_FILL
		var role := band.get_child(0) as Label
		role.theme_type_variation = &"OnlineSubheading"
		role.clip_text = true
		panel.add_child(band)
	elif _clip.is_empty():
		panel.add_child(_label(hint, &"OnlineMeta"))
	_start_countdown(duration_ms)
	_tiles.clear()
	var tappable := _mode in [&"tap", &"answer"]
	if _choices.size() == ClassQuestion.CHOICES:
		for index in ClassQuestion.CHOICES:
			var tile := _tile(index, str(_choices[index]))
			# Guessing, the answers are only for reading: they move up and the two guesses take the answers' size.
			tile.position = Vector2(30 + (index % 2) * 300, (160 + (index / 2) * 46) if _mode == &"guess" else (194 + (index / 2) * 50))
			# The answers always show once they are known; they can be tapped only when it is the player's to answer.
			tile.disabled = not tappable
			_layer.add_child(tile)
			_tiles.append(tile)
			if _mode == &"guess":
				_paper_tile(tile, index)
	var touch := _touch_enabled()
	var chips := HBoxContainer.new()
	chips.position = Vector2(98, 318) if touch else Vector2(30, 316)
	_score_label = _chip_label("Điểm %d%s" % [_score, (" · " + _rank_text) if not _rank_text.is_empty() else ""])
	chips.add_child(_score_label.get_parent())
	if _streak >= 1 and _round == 1:
		chips.add_child(_chip("Chuỗi đúng ×%d" % _streak, HIGHLIGHT, INK))
	# Empty until the first news of the question.
	_progress_label = _chip_label("")
	(_progress_label.get_parent() as Control).hide()
	chips.add_child(_progress_label.get_parent())
	_layer.add_child(chips)
	if _mode == &"hand":
		_hand_button = Button.new()
		_hand_button.theme_type_variation = &"OnlinePrimary"
		_hand_button.position = Vector2(560, 284) if touch else Vector2(424, 298)
		_hand_button.size = Vector2(64, 64) if touch else Vector2(186, 36)
		_hand_button.text = RAISE_TOUCH if touch else RAISE
		_hand_button.focus_mode = Control.FOCUS_NONE
		_hand_button.pressed.connect(raise_hand)
		_layer.add_child(_hand_button)
	elif _mode == &"guess":
		for index in 2:
			var button := Button.new()
			button.position = Vector2(30 + index * 300, 258)
			button.size = Vector2(290, 46) if touch else Vector2(280, 46)
			button.add_theme_font_size_override(&"font_size", get_theme_font_size(&"font_size", &"OnlineSubheading"))
			if touch:
				button.text = GUESS_RIGHT_TOUCH if index == 0 else GUESS_WRONG_TOUCH
			else:
				button.text = GUESS_RIGHT if index == 0 else GUESS_WRONG
			button.focus_mode = Control.FOCUS_NONE
			for style in [&"normal", &"hover", &"pressed", &"disabled"]:
				button.add_theme_stylebox_override(style, _flat(GUESS_FACE[index], INK))
			for colour in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_disabled_color", &"font_focus_color"]:
				button.add_theme_color_override(colour, PANEL)
			button.pressed.connect(guess.bind(index == 0))
			_layer.add_child(button)
			_guess_buttons.append(button)
	elif _mode == &"answer":
		_tally_label = _chip_label("Cả lớp đoán: Đúng 0 · Sai 0")
		chips.add_child(_tally_label.get_parent())
	var tiles_copy := _tiles.duplicate()
	var guesses_copy := _guess_buttons.duplicate()
	var hand_ref := _hand_button
	_fit_top_cb = func() -> void:
		_fit_question_top(frame, top, subject_chip)
	_register_layout(func() -> void:
		_layout_question_frame(frame, q_label, chips, touch, hand_ref, guesses_copy, tiles_copy, top, subject_chip))
	if _round == 2:
		_show_hand_list()
	_leave_hint()


func _fit_question_top(frame: Control, top: HBoxContainer, subject_chip: PanelContainer) -> void:
	if not is_instance_valid(frame) or not is_instance_valid(top) or not is_instance_valid(subject_chip):
		return
	var q_width := frame.custom_minimum_size.x
	var subject_label := subject_chip.get_child(0) as Label
	subject_label.clip_text = false
	subject_label.custom_minimum_size.x = 0.0
	var top_overflow := top.get_combined_minimum_size().x - (q_width - 20.0)
	if top_overflow > 0.0:
		subject_label.clip_text = true
		subject_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		subject_label.custom_minimum_size.x = maxf(48.0, subject_chip.get_combined_minimum_size().x - top_overflow - 8.0)


func _layout_question_frame(frame: Control, q_label: Label, chips: Control, touch: bool,
		hand: Button, guesses: Array[Button], tiles: Array[Button], top: HBoxContainer, subject_chip: PanelContainer) -> void:
	var left := _inset("left")
	var top_inset := _inset("top")
	var right := _inset("right")
	var bottom := _inset("bottom")
	var q_left := maxf(26.0, 8.0 + left)
	var q_right := minf(614.0, 632.0 - right)
	var q_width := maxf(240.0, q_right - q_left)
	frame.position = Vector2(q_left, 12.0 + top_inset)
	frame.custom_minimum_size = Vector2(q_width, 138.0)
	_fit_question_top(frame, top, subject_chip)
	if frame.size.y > 0.0 and not is_equal_approx(frame.size.x, q_width):
		frame.reset_size()
	if _clip.is_empty():
		q_label.theme_type_variation = _question_variation(_question_text, q_width - 22.0)

	var is_guess := _mode == &"guess"
	var t_left := maxf(30.0, 8.0 + left)
	var t_right := minf(620.0 if (touch or is_guess) else 610.0, 632.0 - right)
	var gap := 10.0 if touch else 20.0
	var tile_w := floorf((t_right - t_left - gap) * 0.5)
	var tile_h := 42.0 if touch else 40.0
	var row_step := 46.0 if is_guess else 50.0
	var tiles_top := 160.0 if is_guess else 194.0
	if top_inset > 0.0 or bottom > 0.0:
		var panel_bottom := 12.0 + top_inset + maxf(138.0, frame.size.y) + 8.0
		var bottom_cap := (258.0 - bottom - 4.0) if is_guess else ((284.0 - bottom - 4.0) if (hand != null and touch) else (314.0 - bottom - 4.0))
		var max_top := bottom_cap - (tile_h + row_step)
		tiles_top = clampf(tiles_top + top_inset - bottom, panel_bottom, max_top) if max_top >= panel_bottom else max_top
	for index in tiles.size():
		var tile := tiles[index]
		tile.position = Vector2(t_left + (index % 2) * (tile_w + gap), tiles_top + floorf(index * 0.5) * row_step)
		tile.size = Vector2(tile_w, tile_h)
		var opt := tile.get_node_or_null("OptionText") as Label
		if opt != null:
			opt.size.x = tile_w - (44.0 if touch else 60.0)
		var kh := tile.get_node_or_null("KeyHint") as Label
		if kh != null:
			kh.position.x = tile_w - 20.0

	chips.position = Vector2((98.0 if touch else 30.0) + left, (318.0 if touch else 316.0) - bottom)
	if hand != null:
		hand.position = Vector2((560.0 if touch else 424.0) - right, (284.0 if touch else 298.0) - bottom)
	for index in guesses.size():
		guesses[index].position = Vector2(t_left + index * (tile_w + gap), 258.0 - bottom)
		guesses[index].size = Vector2(tile_w, 46.0)


func _bind_reveal_layout(frame: Control, bars: Array[ProgressBar]) -> void:
	_register_layout(func() -> void:
		var r_left := maxf(13.0, 8.0 + _inset("left"))
		var r_w := maxf(200.0, 343.0 - r_left)
		var bar_w := clampf(110.0 - (330.0 - r_w), 64.0, 110.0)
		for bar in bars:
			bar.custom_minimum_size.x = bar_w
		frame.position = Vector2(r_left, 6.0 + _inset("top"))
		frame.custom_minimum_size = Vector2(r_w, 236.0)
		if frame.size.y > 0.0 and not is_equal_approx(frame.size.x, r_w):
			frame.reset_size())


## Round 2: the hands up, in order, on the chip beside the score; the player's own button says its place.
func _show_hand_list() -> void:
	if _progress_label == null or _round != 2:
		return
	var mine := _hand_seats.find(float(seat)) if seat >= 0 else -1
	if mine < 0 and seat >= 0:
		mine = _hand_seats.find(seat)
	var parts := PackedStringArray()
	for index in _hand_names.size():
		parts.append("%d. %s" % [index + 1, "Bạn" if index == mine else str(_hand_names[index])])
	(_progress_label.get_parent() as Control).show()
	_progress_label.text = "Giơ tay: %s" % (", ".join(parts) if not parts.is_empty() else "chưa ai")
	if _hand_button != null:
		var touch := _touch_enabled()
		if mine >= 0:
			_hand_button.text = (RAISED_TOUCH_FORMAT if touch else RAISED_FORMAT) % (mine + 1)
			_hand_button.disabled = true
		elif _hand_names.size() >= 2:
			_hand_button.text = RAISED_LATE_TOUCH if touch else RAISED_LATE
			_hand_button.disabled = true


func _tile(index: int, text: String) -> Button:
	var touch := _touch_enabled()
	var tile := Button.new()
	tile.size = Vector2(290, 42) if touch else Vector2(280, 40)
	tile.focus_mode = Control.FOCUS_NONE
	for style in [&"normal", &"hover", &"pressed", &"disabled"]:
		tile.add_theme_stylebox_override(style, _flat(TILE_FACE[index], INK))
	tile.set_meta(&"custom_press_sound", true)  # pick() plays GameFeel for pointer and keyboard alike.
	tile.pressed.connect(pick.bind(index))
	var icon := Control.new()
	icon.position = Vector2(10, 13 if touch else 12)
	icon.size = Vector2(16, 16)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(_draw_shape.bind(icon, index))
	tile.add_child(icon)
	var label := _label("%s  %s" % [LETTERS[index], text], &"OnlineTitle")
	label.name = "OptionText"
	label.add_theme_color_override(&"font_color", TILE_INK[index])
	label.position = Vector2(34, 9 if touch else 8)
	label.size = Vector2(246 if touch else 220, 24)
	label.clip_text = true
	tile.add_child(label)
	if not touch:
		var key := _label(str(index + 1), &"OnlineTitle")
		key.name = "KeyHint"
		key.add_theme_color_override(&"font_color", TILE_INK[index])
		key.position = Vector2(260, 8)
		tile.add_child(key)
	return tile


## A, B, C, D carry a triangle, a diamond, a circle and a square, so the colours are never the only cue.
func _draw_shape(icon: Control, index: int) -> void:
	var colour: Color = TILE_INK[index]
	match index:
		0:
			icon.draw_colored_polygon(PackedVector2Array([Vector2(8, 1), Vector2(15, 14), Vector2(1, 14)]), colour)
		1:
			icon.draw_colored_polygon(PackedVector2Array([Vector2(8, 0), Vector2(16, 8), Vector2(8, 16), Vector2(0, 8)]), colour)
		2:
			icon.draw_circle(Vector2(8, 8), 7, colour)
		3:
			icon.draw_rect(Rect2(1, 1, 14, 14), colour)


func _reveal_row(index: int, share: float, right: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_child(_chip(LETTERS[index], TILE_FACE[index], TILE_INK[index]))
	var text := _label(str(_choices[index]) if index < _choices.size() else "", &"UiInkLabel")
	text.name = "Choice"
	# The answer takes the room the bar leaves; one too long for it ends in "…" instead of being cut mid-letter (UI-07).
	text.custom_minimum_size = Vector2(110, 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(text)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(110, 6)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.value = share * 100.0
	bar.add_theme_stylebox_override(&"background", _flat(PANEL, INK))
	bar.add_theme_stylebox_override(&"fill", _flat(TILE_FACE[index], TILE_FACE[index]))
	row.add_child(bar)
	row.add_child(_label("%d%%" % roundi(share * 100.0), &"OnlineMeta"))
	if right:
		row.add_child(_chip("Đúng", GOOD, PANEL))
	return row


## `note` adds the line that explains the NPCs (the board between questions has room for it; the result does not).
func _board_rows(panel: VBoxContainer, payload: Dictionary, note: bool = true) -> void:
	var top: Array = payload.get("top", [])
	var shown_me := false
	for index in top.size():
		var row: Dictionary = top[index]
		shown_me = shown_me or bool(row.get("me", false))
		panel.add_child(_board_row(index + 1, str(row.get("name", "")), int(row.get("score", 0)), bool(row.get("me", false))))
	if not shown_me:
		panel.add_child(_label("…", &"OnlineMeta"))
		panel.add_child(_board_row(int(payload.get("rank", 0)), "Bạn", int(payload.get("score", 0)), true))
	var gap := int(payload.get("gap", 0))
	if int(payload.get("rank", 1)) > 1:
		panel.add_child(_chip("Cách hạng %d: %d điểm" % [int(payload.get("rank", 1)) - 1, gap], PANEL, BRICK))
	if note:
		panel.add_child(_label("Tên \"Bot\" = NPC bạn học: được xếp hạng nhưng không nhận thưởng.", &"", true))


func _board_row(rank: int, display_name: String, score: int, me: bool) -> Control:
	var row := HBoxContainer.new()
	var name_label := _label("%d. %s" % [rank, "Bạn" if me else display_name], &"UiInkLabel")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	row.add_child(name_label)
	row.add_child(_label(_points(score), &"UiInkLabel"))
	if not me:
		return row
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override(&"panel", _flat(HIGHLIGHT, INK))
	frame.add_child(row)
	return frame


func _leave_hint() -> void:
	if _touch_enabled():
		var leave_btn := Button.new()
		leave_btn.name = "TouchLeaveBtn"
		leave_btn.theme_type_variation = &"OnlineButton"
		leave_btn.text = "Rời lớp"
		leave_btn.focus_mode = Control.FOCUS_NONE
		leave_btn.position = Vector2(8, 308)
		leave_btn.size = Vector2(82, 44)
		leave_btn.pressed.connect(request_leave)
		_layer.add_child(leave_btn)
		_register_layout(func() -> void:
			leave_btn.position = Vector2(8.0 + _inset("left"), 308.0 - _inset("bottom")))
		return
	var hint := HBoxContainer.new()
	hint.position = Vector2(8, 336)
	hint.add_child(_chip("Esc", BRICK, PANEL))
	var text := _label("Rời lớp", &"MinigameHudLabel")
	hint.add_child(text)
	_layer.add_child(hint)
	_register_layout(func() -> void:
		hint.position = Vector2(8.0 + _inset("left"), 336.0 - _inset("bottom")))


## A button of the panels; `pressed` may be empty (connected by the caller).
func _button(text: String, pressed: Callable, variation: StringName = &"OnlinePrimary") -> Button:
	var button := Button.new()
	button.theme_type_variation = variation
	button.custom_minimum_size = Vector2(0, 44 if _touch_enabled() else 33)
	button.text = text
	if pressed.is_valid():
		button.pressed.connect(pressed)
	return button


func _touch_enabled() -> bool:
	if touch_override >= 0:
		return touch_override > 0
	return TouchSettings.is_enabled(settings)


func _clear() -> void:
	_layouts.clear()
	_fit_top_cb = Callable()
	for child in _layer.get_children():
		_layer.remove_child(child)
		child.queue_free()
	_countdown_label = null
	_timer_bar = null
	_progress_label = null
	_score_label = null
	_grade_rows = null
	_result_board = null
	_hand_button = null
	_tally_label = null
	_present_button = null
	_status_label = null
	_sent = &""
	_time_up = false
	_guess_buttons.clear()
	_tiles.clear()
	_deadline_usec = 0
	audio.stop_countdown()


func _start_countdown(ms: int, format: Callable = Callable()) -> void:
	_countdown_ms = maxi(ms, 0)
	_countdown_text = format if format.is_valid() else _short_text
	_deadline_usec = Time.get_ticks_usec() + _countdown_ms * 1000 if ms > 0 else 0
	audio.start_countdown(_countdown_ms)
	if _countdown_label != null:
		_countdown_label.text = _countdown_text.call(_countdown_ms)
	if _timer_bar != null:
		_timer_bar.value = 100.0


func _panel(rect: Rect2) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"OnlinePanel"
	frame.position = rect.position
	frame.custom_minimum_size = rect.size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 3)
	frame.add_child(rows)
	_layer.add_child(frame)
	return rows


func _label(text: String, variation: StringName, wrap: bool = false) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _chip(text: String, face: Color, ink: Color) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override(&"panel", _flat(face, INK, 3))
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var label := _label(text, &"UiInkLabel")
	label.add_theme_color_override(&"font_color", ink)
	chip.add_child(label)
	return chip


## A chip whose label changes later (returns the label; its parent is the chip).
func _chip_label(text: String) -> Label:
	var chip := _chip(text, PANEL, INK)
	return chip.get_child(0) as Label


func _flat(face: Color, border: Color, margin: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = face
	style.border_color = border
	style.set_border_width_all(1)
	style.set_content_margin_all(margin)
	return style


## The question uses the medium high-DPI subheading (16 px Bold) when it fits two rows, else OnlineTitle (12 px Bold).
func _question_variation(text: String, max_width: float = QUESTION_WIDTH) -> StringName:
	var sub := get_theme_font(&"font", &"OnlineSubheading")
	var width := sub.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size(&"font_size", &"OnlineSubheading")).x
	return &"OnlineSubheading" if width <= max_width * 1.9 else &"OnlineTitle"


## "07": the seconds of a question's countdown.
static func _short_text(ms: int) -> String:
	return "%02d" % ceili(ms / 1000.0)


## "3,1" (Vietnamese decimal comma).
static func _seconds(ms: int) -> String:
	return ("%.1f" % (ms / 1000.0)).replace(".", ",")


## "2 340" (a space between thousands, as the Figma sketches).
static func _points(score: int) -> String:
	var text := str(absi(score))
	var grouped := ""
	while text.length() > 3:
		grouped = " " + text.right(3) + grouped
		text = text.left(text.length() - 3)
	return ("-" if score < 0 else "") + text + grouped
