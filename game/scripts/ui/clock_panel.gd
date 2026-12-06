class_name ClockPanel
extends PanelContainer
## The top-right HUD of the campus (G10, GDD #13, Figma 57:76): the real date and time in Việt Nam, the period of
## the day and how much of the campus the player has explored. It refreshes once a second from `clock` (Unix
## seconds; tests give their own). Display only (WallClock).
## The date and time are one thin line that is always there. The period and the explored share take a second line
## only for PEEK_SECONDS after either changes (owner, 2026-11-28: the HUD leaves the screen to the campus), or after
## the pointer comes over the panel or clicks it (UX audit 2026-12-02).
## Indoors a line under the date names the building and floor ("Tòa C tầng 2"), so friends meet on the right floor
## (improvement review item 9, 2026-12-06); the shell gives it the level's display name.

const STATUS_FORMAT := "%s · Khám phá %d%%"
const PEEK_SECONDS := 4.0

## The period of the day shown changed (also sent by the first refresh): Sáng, Trưa, Chiều, Tối or Đêm.
signal period_changed(period: String)

var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
var _percent: int = 0
var _since: float = 1.0
var _period: String = ""
var _shown_status: String = ""
var _peek_left: float = 0.0

@onready var _date: Label = %Date
@onready var _status: Label = %Status
@onready var _place: Label = %Place


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_entered.connect(peek)
	gui_input.connect(func(event: InputEvent) -> void:
		if (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) \
				or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed):
			peek())
	refresh()


## Shows the period and the explored share again for PEEK_SECONDS.
func peek() -> void:
	_peek_left = PEEK_SECONDS
	_status.show()


## The building and floor the player is in; empty hides the line (the campus).
func show_place(place: String) -> void:
	_place.text = place
	_place.visible = not place.is_empty()
	_shrink()


## The share of the campus explored, 0 to 100.
func show_explored(percent: int) -> void:
	_percent = clampi(percent, 0, 100)
	if is_node_ready():
		refresh()


func refresh() -> void:
	var unix: int = clock.call()
	_date.text = WallClock.date_line(unix)
	var period := WallClock.period_of(int(WallClock.vn_now(unix).hour))
	_status.text = STATUS_FORMAT % [period, _percent]
	if _status.text != _shown_status:
		_shown_status = _status.text
		_peek_left = PEEK_SECONDS
		_status.show()
	if period != _period:
		_period = period
		period_changed.emit(period)


func _process(delta: float) -> void:
	if _peek_left > 0.0:
		_peek_left -= delta
		if _peek_left <= 0.0:
			_status.hide()
			_shrink()
	_since += delta
	if _since >= 1.0:
		_since = 0.0
		refresh()


## Back to its lines: a panel grows with its content on its own, but does not shrink.
func _shrink() -> void:
	offset_left = offset_right
	offset_bottom = offset_top
