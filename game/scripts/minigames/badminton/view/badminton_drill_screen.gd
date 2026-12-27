class_name BadmintonDrillScreen
extends BadmintonVersusScreen
## Offline practice lessons before or between matches:
## - Lesson 0 (RETURN): Bài 1 · Di chuyển và trả cầu (kept identical: ring on shuttle 1, move on shuttle 2).
## - Lesson 1 (PLACE): Bài 2 · Bỏ nhỏ và phông cầu (directional drop into near zone, clear into deep zone).
## - Lesson 2 (SAVE): Bài 3 · Trượt cứu cầu (low repeatable feed beyond standing swing reach; must be saved by slide).
## Nothing is counted: no round is opened on the server, no ĐRL is awarded and no star or record is kept.

signal match_requested

enum Lesson { RETURN = 0, PLACE = 1, SAVE = 2 }

const FEEDER := 1
const SHUTTLES := 2
## Ticks the feeder waits before each shuttle.
const READY_TICKS := 50
## Lesson 1 feed offsets: in front of the player for shuttle 1, aside for shuttle 2; kept inside these margins.
const FRONT := 30.0
const ASIDE := 76.0
const NET_ROOM := 70.0
const BACK_ROOM := 30.0
## Lesson 2 step 2 lands slightly closer than FRONT so both Good and Perfect back-held clears land inside CLEAR_ZONE.
const CLEAR_FRONT := 20.0
const DROP_ZONE := Vector2(320.0, 460.0)
const CLEAR_ZONE := Vector2(465.0, 576.0)
## Lesson 3 low feed: clears the tape at y ~237, lands near x = 260 (90 px ahead of HOME = 170).
## Verified unreachable by standing swings and cleanly saveable over a wide slide window.
const SAVE_FEED_AT := Vector2(360.0, 220.0)
const SAVE_FEED_SPEED := Vector2(-340.0, 80.0)

const TITLE := "Bài 1 · Di chuyển và trả cầu"
const PLACE_TITLE := "Bài 2 · Bỏ nhỏ và phông cầu"
const SAVE_TITLE := "Bài 3 · Trượt cứu cầu"
const COUNT_FORMAT := "Quả %d / %d"
const HINT_FORMAT := "Khi vòng vàng hiện quanh quả cầu: %s"
const MOVE_HINT_FORMAT := "Chạy %s tới cầu rồi tự căn %s"
const DROP_HINT_FORMAT := "Giữ %s rồi %s để bỏ nhỏ vào vùng gần lưới"
const CLEAR_HINT_FORMAT := "Giữ %s rồi %s để phông cầu về cuối sân"
const SAVE_HINT_FORMAT := "Giữ %s rồi %s để trượt cứu cầu thấp"
const DONE := "Trả được cầu rồi!"
const DONE_LINE := "Vung một lần khi cầu tới tầm, đừng bấm liên tục.\nLúc đánh: giữ về phía lưới là bỏ nhỏ, giữ ra sau là phông cầu cao."
const DONE_LINE_TOUCH := "Vung một lần khi cầu tới tầm, đừng bấm liên tục.\nLúc đánh: giữ nút Phải là bỏ nhỏ, giữ nút Trái là phông cầu cao."
const PLACE_DONE := "Bỏ nhỏ và phông cầu tốt!"
const PLACE_DONE_LINE := "Giữ về lưới khi đánh là bỏ nhỏ.\nGiữ ra sau khi đánh là phông cầu cao về cuối sân."
const PLACE_DONE_LINE_TOUCH := "Giữ Phải khi đánh là bỏ nhỏ.\nGiữ Trái khi đánh là phông cầu cao về cuối sân."
const SAVE_DONE := "Cứu cầu thành công!"
const SAVE_DONE_LINE := "Khi cầu thấp và xa tầm vợt, giữ hướng rồi bấm Shift để trượt cứu.\nMỗi cú trượt tốn thể lực nên chỉ dùng khi cần."
const SAVE_DONE_LINE_TOUCH := "Khi cầu thấp và xa tầm vợt, giữ hướng rồi bấm Trượt để cứu.\nMỗi cú trượt tốn thể lực nên chỉ dùng khi cần."

## Which lesson is active (RETURN, PLACE or SAVE) and which step inside it.
var lesson: int = Lesson.RETURN
var shuttle_index: int = 0
var _wait: int = 0
## Simulation outcomes recorded from sim.event during the current attempt.
var _step_shot: StringName = &""
var _step_slid: bool = false
var _retry_note: String = ""


func _ready() -> void:
	super()
	(%Continue as Button).pressed.disconnect(_resume)
	(%Continue as Button).pressed.connect(match_requested.emit)
	(%SetupButton as Button).pressed.disconnect(show_setup)
	(%SetupButton as Button).pressed.connect(leave_requested.emit)


func begin_drill(lesson_id: int = Lesson.RETURN) -> void:
	lesson = clampi(lesson_id, Lesson.RETURN, Lesson.SAVE)
	_prepare()
	court.set_look(FEEDER, VersusArt.look_for("badminton:%s" % _lesson_title()))
	start()


## Restarts the current lesson from step 0 (also used by Tập lại on the completion card).
func start() -> void:
	shuttle_index = 0
	_retry_note = ""
	_set_up()
	_resume()


## A fresh court with full stamina and the feeder about to send the current step's shuttle.
func _set_up() -> void:
	sim = BadmintonMatch.new(BadmintonMatch.PARAMS, FEEDER)
	sim.event.connect(_on_sim_event)
	# The card and the keys still held must not swing or slide at once.
	sim.players[0].previous = _buttons()
	_step_shot = &""
	_step_slid = false
	court.practice = true
	court.show_reach = lesson == Lesson.PLACE or (lesson == Lesson.RETURN and shuttle_index == 0)
	_apply_target_zone()
	court.bind(sim, true, reduced.button_pressed)
	_wait = READY_TICKS


func _on_sim_event(kind: StringName, seat: int) -> void:
	if seat != 0:
		return
	if kind == &"hit":
		_step_shot = sim.last_shot
	elif kind == &"slide":
		_step_slid = true


func _physics_process(_delta: float) -> void:
	if page != Page.LIVE:
		return
	_tick()
	if sim.phase == BadmintonMatch.Phase.SERVE:
		_wait -= 1
		if _wait <= 0:
			_send_shuttle()
	elif sim.phase == BadmintonMatch.Phase.POINT and sim.point_left <= 1:
		_judge()


func _send_shuttle() -> void:
	if lesson == Lesson.SAVE:
		sim.put_in_play(SAVE_FEED_AT, SAVE_FEED_SPEED, FEEDER)
	else:
		sim.feed(_target(sim.players[0].feet.x))


## Where the feeder sends a high shuttle for Lessons 1 and 2.
func _target(x: float) -> float:
	var near := BadmintonMatch.NET_X - NET_ROOM
	if lesson == Lesson.PLACE:
		var ahead := FRONT if shuttle_index == 0 else CLEAR_FRONT
		return clampf(x + ahead, BadmintonMatch.LINE_LEFT + BACK_ROOM, near)
	var aside := x + ASIDE if x + ASIDE <= near else x - ASIDE
	return clampf(x + FRONT if shuttle_index == 0 else aside, BadmintonMatch.LINE_LEFT + BACK_ROOM, near)


func _judge() -> void:
	var passed := false
	var note := ""
	match lesson:
		Lesson.RETURN:
			passed = sim.point_winner == 0 and sim.point_reason in [&"in", &"body"]
		Lesson.PLACE:
			var want_drop := shuttle_index == 0
			var zone := DROP_ZONE if want_drop else CLEAR_ZONE
			var shot_ok := (_step_shot in [&"drop", &"net_shot"]) if want_drop else (_step_shot == &"clear")
			var in_zone := sim.point_winner == 0 and sim.point_reason == &"in" and sim.landed_at.x >= zone.x and sim.landed_at.x <= zone.y
			if _step_shot == &"":
				note = "Chưa trúng cầu, thử lại nhé."
			elif not shot_ok:
				note = "Chưa đúng cú bỏ nhỏ." if want_drop else "Chưa đúng cú phông cầu."
			elif not in_zone:
				note = "Cầu chưa vào vùng mục tiêu."
			passed = shot_ok and in_zone
		Lesson.SAVE:
			var returned := sim.point_winner == 0 and sim.point_reason in [&"in", &"body"]
			if _step_shot == &"save" and returned:
				passed = true
			elif _step_shot == &"save":
				note = "Trượt trúng nhưng cầu chưa qua lưới."
			elif _step_shot != &"":
				note = "Cần cứu bằng cú trượt."
			elif _step_slid:
				note = "Trượt hụt, canh gần cầu hơn."
			else:
				note = "Chưa cứu được cầu."
	if passed:
		_retry_note = ""
		shuttle_index += 1
		if shuttle_index >= _step_count():
			_finish()
			return
	else:
		_retry_note = note
	_set_up()


func _step_count() -> int:
	return 1 if lesson == Lesson.SAVE else SHUTTLES


func _apply_target_zone() -> void:
	if lesson == Lesson.PLACE:
		court.target_zone = DROP_ZONE if shuttle_index == 0 else CLEAR_ZONE
		court.target_label = "Bỏ nhỏ" if shuttle_index == 0 else "Phông cầu"
	else:
		court.target_zone = Vector2(-1.0, -1.0)
		court.target_label = ""


func _lesson_title() -> String:
	match lesson:
		Lesson.PLACE:
			return PLACE_TITLE
		Lesson.SAVE:
			return SAVE_TITLE
		_:
			return TITLE


func _finish() -> void:
	page = Page.RESULT
	_refresh_touch_hud()
	court.set_paused(true)
	court.target_zone = Vector2(-1.0, -1.0)
	court.target_label = ""
	%Setup.hide()
	%Break.show()
	%Shade.show()
	match lesson:
		Lesson.PLACE:
			%BreakHeading.text = PLACE_DONE
			%Stats.text = PLACE_DONE_LINE_TOUCH if touch_enabled else PLACE_DONE_LINE
		Lesson.SAVE:
			%BreakHeading.text = SAVE_DONE
			%Stats.text = SAVE_DONE_LINE_TOUCH if touch_enabled else SAVE_DONE_LINE
		_:
			%BreakHeading.text = DONE
			%Stats.text = DONE_LINE_TOUCH if touch_enabled else DONE_LINE
	%FinalScore.hide()
	%Stars.hide()
	%Continue.text = "Vào trận máy Dễ"
	%Replay.text = "Tập lại"
	%SetupButton.text = "Quay lại"
	%Continue.grab_focus()


func _update_hud() -> void:
	%Level.text = _lesson_title()
	var total := _step_count()
	%Score.text = COUNT_FORMAT % [mini(shuttle_index, total - 1) + 1, total]
	%Rally.hide()
	%Banner.hide()
	%Status.text = ""
	if sim.phase in [BadmintonMatch.Phase.SERVE, BadmintonMatch.Phase.RALLY]:
		var hint := _step_hint()
		%Status.text = ("%s %s" % [_retry_note, hint]) if not _retry_note.is_empty() and sim.phase == BadmintonMatch.Phase.SERVE else hint


func _step_hint() -> String:
	match lesson:
		Lesson.PLACE:
			var swing := "bấm Đánh" if touch_enabled else "bấm %s" % _key_name(&"bd_swing")
			if shuttle_index == 0:
				var toward := "Phải" if touch_enabled else _key_name(&"bd_right")
				return DROP_HINT_FORMAT % [toward, swing]
			var back := "Trái" if touch_enabled else _key_name(&"bd_left")
			return CLEAR_HINT_FORMAT % [back, swing]
		Lesson.SAVE:
			var move := "Phải" if touch_enabled else _key_name(&"bd_right")
			var slide := "bấm Trượt" if touch_enabled else "bấm %s" % _key_name(&"bd_dash")
			return SAVE_HINT_FORMAT % [move, slide]
		_:
			if shuttle_index == 0:
				return HINT_FORMAT % ("bấm Đánh" if touch_enabled else "bấm %s" % _key_name(&"bd_swing"))
			return MOVE_HINT_FORMAT % ([
				"Trái / Phải", "bấm Đánh"
			] if touch_enabled else [
				"%s/%s" % [_key_name(&"bd_left"), _key_name(&"bd_right")],
				"bấm %s" % _key_name(&"bd_swing"),
			])


func _input(event: InputEvent) -> void:
	if page == Page.RESULT and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		leave_requested.emit()
		return
	super(event)
