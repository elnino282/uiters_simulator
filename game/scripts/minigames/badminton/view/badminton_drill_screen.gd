class_name BadmintonDrillScreen
extends BadmintonVersusScreen
## Tập trả cầu: two shuttles to send back over the net before a first match. The computer feeds a high one to where the
## player stands, with a ring around it while a swing would meet it and a line saying so, then one a few steps aside
## with no help. A shuttle that does not come back in is fed again at once. After the second a card offers a match against
## the Dễ computer, the drill again, or the way back. Esc and the pause are the match's (leaving skips the drill).
## Nothing is counted: no round is opened on the server and no star or record is kept.

signal match_requested

const FEEDER := 1
const SHUTTLES := 2
## Ticks the feeder waits before each shuttle.
const READY_TICKS := 50
## Where a shuttle comes down: this far in front of the player for the first (so that even a late swing meets it), and this far
## aside for the second; never nearer to the net or to the back line than these.
const FRONT := 30.0
const ASIDE := 76.0
const NET_ROOM := 70.0
const BACK_ROOM := 30.0
const TITLE := "Bài 1 · Di chuyển và trả cầu"
const COUNT_FORMAT := "Quả %d / %d"
const HINT_FORMAT := "Khi vòng vàng hiện quanh quả cầu: %s"
const MOVE_HINT_FORMAT := "Chạy %s tới cầu rồi tự căn %s"
const DONE := "Trả được cầu rồi!"
const DONE_LINE := "Vung một lần khi cầu tới tầm, đừng bấm liên tục.\nLúc đánh: giữ về phía lưới là bỏ nhỏ, giữ ra sau là phông cầu cao."
const DONE_LINE_TOUCH := "Vung một lần khi cầu tới tầm, đừng bấm liên tục.\nLúc đánh: giữ nút Phải là bỏ nhỏ, giữ nút Trái là phông cầu cao."

## Which shuttle it is (0: with help).
var shuttle_index: int = 0
var _wait: int = 0


func _ready() -> void:
	super()
	(%Continue as Button).pressed.disconnect(_resume)
	(%Continue as Button).pressed.connect(match_requested.emit)
	(%SetupButton as Button).pressed.disconnect(show_setup)
	(%SetupButton as Button).pressed.connect(leave_requested.emit)


func begin_drill() -> void:
	_prepare()
	court.set_look(FEEDER, VersusArt.look_for("badminton:%s" % TITLE))
	start()


## From the first shuttle (the card's Tập lại too).
func start() -> void:
	shuttle_index = 0
	_set_up()
	_resume()


## A fresh court with the feeder about to send this shuttle.
func _set_up() -> void:
	sim = BadmintonMatch.new(BadmintonMatch.PARAMS, FEEDER)
	# The card and the keys still held must not swing at it.
	sim.players[0].previous = _buttons()
	court.practice = true
	court.show_reach = shuttle_index == 0
	court.bind(sim, true, reduced.button_pressed)
	_wait = READY_TICKS


func _physics_process(_delta: float) -> void:
	if page != Page.LIVE:
		return
	_tick()
	if sim.phase == BadmintonMatch.Phase.SERVE:
		_wait -= 1
		if _wait <= 0:
			sim.feed(_target(sim.players[0].feet.x))
	elif sim.phase == BadmintonMatch.Phase.POINT and sim.point_left <= 1:
		_judge()


## Where this shuttle comes down for a player at `x`.
func _target(x: float) -> float:
	var near := BadmintonMatch.NET_X - NET_ROOM
	var aside := x + ASIDE if x + ASIDE <= near else x - ASIDE
	return clampf(x + FRONT if shuttle_index == 0 else aside, BadmintonMatch.LINE_LEFT + BACK_ROOM, near)


## A return is over the net and in; the feeder only stands there, so one that meets it on the way counts too.
func _judge() -> void:
	if sim.point_winner == 0 and sim.point_reason in [&"in", &"body"]:
		shuttle_index += 1
		if shuttle_index >= SHUTTLES:
			_finish()
			return
	_set_up()


func _finish() -> void:
	page = Page.RESULT
	_refresh_touch_hud()
	court.set_paused(true)
	%Setup.hide()
	%Break.show()
	%Shade.show()
	%BreakHeading.text = DONE
	%FinalScore.hide()
	%Stars.hide()
	%Stats.text = DONE_LINE_TOUCH if touch_enabled else DONE_LINE
	%Continue.text = "Vào trận máy Dễ"
	%Replay.text = "Tập lại"
	%SetupButton.text = "Quay lại"
	%Continue.grab_focus()


func _update_hud() -> void:
	%Level.text = TITLE
	%Score.text = COUNT_FORMAT % [mini(shuttle_index, SHUTTLES - 1) + 1, SHUTTLES]
	%Rally.hide()
	%Banner.hide()
	%Status.text = ""
	if sim.phase in [BadmintonMatch.Phase.SERVE, BadmintonMatch.Phase.RALLY]:
		if shuttle_index == 0:
			%Status.text = HINT_FORMAT % ("bấm Đánh" if touch_enabled else "bấm %s" % _key_name(&"bd_swing"))
		elif shuttle_index == 1:
			%Status.text = MOVE_HINT_FORMAT % ([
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
