class_name ClockPanel
extends PanelContainer
## The top-right HUD of the campus (G10, GDD #13, Figma 57:76): the real date and time in Việt Nam, the period of
## the day and how much of the campus the player has explored. It refreshes once a second from `clock` (Unix
## seconds; tests give their own). Display only (WallClock).

const STATUS_FORMAT := "%s · Khám phá %d%%"

## The period of the day shown changed (also sent by the first refresh): Sáng, Trưa, Chiều, Tối or Đêm.
signal period_changed(period: String)

var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
var _percent: int = 0
var _since: float = 1.0
var _period: String = ""

@onready var _date: Label = %Date
@onready var _status: Label = %Status


func _ready() -> void:
	refresh()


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
	if period != _period:
		_period = period
		period_changed.emit(period)


func _process(delta: float) -> void:
	_since += delta
	if _since >= 1.0:
		_since = 0.0
		refresh()
