class_name ConnectionScreen
extends Control
## Shown when the game server cannot be reached or the connection drops (audit 2026-11-24): what happened, Thử lại, and
## Xem thử trường (không lưu) to walk the campus without a server. A view only: it emits what the player chose; the
## shell's ConnectionWiring connects again or lets the player go.

signal retry_requested
signal offline_requested

const BODY := "Tiến độ, điểm và bạn bè cần máy chủ. Bạn có thể thử lại, hoặc xem thử trường mà không lưu gì."
const WAITING := "Đang kết nối…"

@onready var _title: Label = %Title
@onready var _retry: Button = %Retry
@onready var _offline: Button = %Offline
@onready var _status: Label = %Status


func _ready() -> void:
	(%Body as Label).text = BODY
	_retry.pressed.connect(func() -> void:
		set_busy(true)
		retry_requested.emit())
	_offline.pressed.connect(offline_requested.emit)
	hide()


## Shows the screen under `title` (what went wrong); `focus` puts the keyboard on Thử lại (off in previews).
func open(title: String, focus: bool = true) -> void:
	_title.text = title
	set_busy(false)
	show()
	if focus:
		_retry.grab_focus()


func close() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and is_ancestor_of(focused):
		focused.release_focus()
	hide()


## While a new attempt runs the buttons wait and the status row says so.
func set_busy(busy: bool) -> void:
	_retry.disabled = busy
	_offline.disabled = busy
	_status.text = WAITING if busy else ""


func title_text() -> String:
	return _title.text


func status_text() -> String:
	return _status.text
