class_name DailyShotResult
extends Control
## The result of Cú ném hôm nay (PX-37): the day and its twist, the makes with a mark for each throw, the best try of
## that day on this device, a text to pass on, another try, and the other day's set (yesterday's, or back to today's).
## A view only: BasketballWiring listens to its signals.

signal replay_requested
signal other_day_requested
signal copy_requested
signal leave_requested

const DAY_FORMAT := "Đề ngày %s · %s"
const MAKES_FORMAT := "%d/%d vào rổ"
const BEST_FORMAT := "Tốt nhất của bạn với đề này: %d/%d"
const YESTERDAY := "Đề hôm qua"
const TODAY := "Đề hôm nay"
const COPIED := "Đã chép. Dán gửi bạn bè nhé!"
const INK := Color("222034")
const MADE := Color("c46c56")
const MISSED := Color("dfbf8a")
const MARK_RADIUS := 8.0
const MARK_STEP := 24.0

var shots: Array[bool] = []


func _ready() -> void:
	(%Replay as Button).pressed.connect(replay_requested.emit)
	(%Copy as Button).pressed.connect(copy_requested.emit)
	(%OtherDay as Button).pressed.connect(other_day_requested.emit)
	(%Leave as Button).pressed.connect(leave_requested.emit)
	var marks := %Marks as Control
	marks.draw.connect(_draw_marks.bind(marks))


func focus_default() -> void:
	(%Replay as Button).grab_focus()


func set_touch_enabled(on: bool) -> void:
	for path: String in ["%Replay", "%Copy", "%OtherDay", "%Leave"]:
		TouchUi.apply_min_height(get_node(path) as Control, on)


## `best` is the most makes of that day's set so far, this try included.
func show_result(day: int, is_today: bool, thrown: Array[bool], best: int) -> void:
	shots = thrown
	(%DayLabel as Label).text = DAY_FORMAT % [DailyShot.date_text(day), DailyShot.twist_name(day)]
	(%Makes as Label).text = MAKES_FORMAT % [DailyShot.makes_of(shots), shots.size()]
	(%Best as Label).text = BEST_FORMAT % [best, shots.size()]
	(%OtherDay as Button).text = YESTERDAY if is_today else TODAY
	(%Marks as Control).queue_redraw()


func show_copied() -> void:
	(%Note as Label).text = COPIED


## A ball for a make, an empty ring for a miss: told apart by shape as well as colour.
func _draw_marks(marks: Control) -> void:
	var left := roundf((marks.size.x - MARK_STEP * (shots.size() - 1)) / 2.0)
	for index in shots.size():
		var centre := Vector2(left + MARK_STEP * index, roundf(marks.size.y / 2.0))
		marks.draw_circle(centre, MARK_RADIUS, INK)
		if shots[index]:
			marks.draw_circle(centre, MARK_RADIUS - 1.0, MADE)
			marks.draw_line(centre - Vector2(0, MARK_RADIUS - 1.0), centre + Vector2(0, MARK_RADIUS - 1.0), INK, 1.0)
			marks.draw_line(centre - Vector2(MARK_RADIUS - 1.0, 0), centre + Vector2(MARK_RADIUS - 1.0, 0), INK, 1.0)
		else:
			marks.draw_circle(centre, MARK_RADIUS - 2.0, MISSED)


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		leave_requested.emit()
