class_name ConnectionScreen
extends Control
## Shown when the game server cannot be reached or the connection drops (audit 2026-11-24): what happened, Thử lại, and
## Xem thử trường (không lưu) to walk the campus without a server. A view only: it emits what the player chose; the
## shell's ConnectionWiring connects again or lets the player go.

signal retry_requested
signal offline_requested

const BODY := "Tiến độ, điểm và bạn bè cần máy chủ. Bạn có thể thử lại, hoặc xem thử trường mà không lưu gì."
const WAITING := "Đang kết nối…"
## While the game connects again by itself after a lost connection (ConnectionWiring): the seconds until the next
## attempt, then the attempt itself.
const RECONNECT_IN := "Kết nối lại sau %d giây… (lần %d/%d)"
const RECONNECTING := "Đang kết nối lại… (lần %d/%d)"
## The server still lists the session's old connection (ConnectionWiring tries the login again).
const PREVIOUS_SESSION := "Phiên trước của bạn chưa đóng, đang thử lại…"
const REJOINING := "Đang vào lại phòng…"
const RETRY := "Thử lại"
## For a build older than the server (PD-082).
const RELOAD := "Tải lại trang"
const RELOAD_BODY := "Trang đang mở là bản cũ nên không vào được máy chủ. Tải lại trang để chơi tiếp."
## The same in an installed app (Android), which cannot load itself again: the button opens the newest APK's download.
const UPDATE := "Tải bản mới"
const UPDATE_BODY := "App đang cài là bản cũ nên không vào được máy chủ. Tải bản mới rồi cài đè lên để chơi tiếp."
## The account logged in somewhere else (NET-07): nothing connects again until the player says so.
const TAKEN_OVER_BODY := "Tài khoản của bạn vừa vào game ở tab hoặc máy khác. Bấm Thử lại để chơi tiếp ở đây, nơi kia sẽ thoát."

## True in an installed app (ConnectionWiring.update_url): an old build is told to download the new one (UPDATE).
var app_update: bool = false

@onready var _title: Label = %Title
@onready var _retry: Button = %Retry
@onready var _offline: Button = %Offline
@onready var _status: Label = %Status
@onready var _card: PanelContainer = $Card
@onready var _overlay: ColorRect = $Overlay
@onready var _overlay_alpha: float = _overlay.color.a
@onready var _startup: Label = $Startup


func _ready() -> void:
	(%Body as Label).text = BODY
	_startup.text = WAITING
	_retry.pressed.connect(func() -> void:
		set_busy(true)
		retry_requested.emit())
	_offline.pressed.connect(offline_requested.emit)
	hide()


## Adapts card width and action buttons for touch screens (Figma A05: 44 px tall buttons) while keeping desktop 300 px.
func set_touch_enabled(on: bool) -> void:
	if _card != null:
		_card.custom_minimum_size.x = 340.0 if on else 0.0
		_card.offset_left = -170.0 if on else -150.0
		_card.offset_right = 170.0 if on else 150.0
	TouchUi.apply_min_height(_retry, on)
	TouchUi.apply_min_height(_offline, on)


## Covers the campus until the first connection reaches the login screen.
func show_startup() -> void:
	_overlay.color.a = 1.0
	_card.hide()
	_startup.show()
	show()


## Shows the screen under `title` (what went wrong); `focus` puts the keyboard on Thử lại (off in previews). With
## `reload` the build is older than the server: the body says so and the button offers to load the page again, or in
## an installed app (`app_update`) to download the new one. `body` replaces the usual text.
func open(title: String, focus: bool = true, reload: bool = false, body: String = "") -> void:
	_overlay.color.a = _overlay_alpha
	_startup.hide()
	_card.show()
	_title.text = title
	if reload:
		(%Body as Label).text = UPDATE_BODY if app_update else RELOAD_BODY
		_retry.text = UPDATE if app_update else RELOAD
	else:
		(%Body as Label).text = body if not body.is_empty() else BODY
		_retry.text = RETRY
	set_busy(false)
	show()
	if focus and _retry.is_inside_tree():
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


## The game is connecting again by itself: Thử lại waits, Xem thử trường stays open, the status row says `text`.
func set_reconnecting(text: String) -> void:
	_retry.disabled = true
	_offline.disabled = false
	_status.text = text


## A login that waited here got no answer in time (UI-02): the buttons come back and the status row says `text`.
func show_no_answer(text: String) -> void:
	set_busy(false)
	_status.text = text


func title_text() -> String:
	return _title.text


func status_text() -> String:
	return _status.text
