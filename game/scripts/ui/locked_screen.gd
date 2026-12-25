class_name LockedScreen
extends Control
## Shown to a player whose account is locked (OPS-02), after a refused login or when the lock ends a running game: until
## when, how long that still is, why, and whom to write to. A view only: AccountLock is what the server
## said, and the server alone decides who may log in. The screen counts down in minutes, not seconds, and once the end
## has passed it offers only to log in again. The shell closes the connection before it opens and leaves the scene after it.

## Về màn hình chính, or Đăng nhập lại once the lock is over.
signal title_requested
signal login_requested

const TITLE := "Tài khoản đang tạm khóa"
const TITLE_OVER := "Đã hết thời gian khóa"
const UNTIL := "Mở lại lúc %s"
const LEFT := "Còn %s"
const UNTIL_UNKNOWN := "Chưa rõ thời điểm mở lại"
const LEFT_UNKNOWN := "Bạn có thể hỏi đội hỗ trợ về thời hạn."
const LEFT_OVER := "Bạn có thể đăng nhập lại ngay bây giờ."
const REASON := "Lý do: %s"
const REASON_UNKNOWN := "Lý do: chưa được ghi rõ"
const KEPT := "Tiến độ và vật phẩm của bạn vẫn được giữ nguyên."
const SUPPORT_EMAIL := "uiters.simulator.support@gmail.com"
const SUPPORT := "Nếu bạn cho rằng có nhầm lẫn, hãy viết cho đội hỗ trợ:\n%s"
const SUPPORT_ACCOUNT := "Mã tài khoản của bạn: %d"
const EXIT := "Về màn hình chính"
const LOGIN := "Đăng nhập lại"
const COPY := "Chép thông tin"
const COPIED := "Đã chép"
const MAIL_SUBJECT := "Tài khoản bị khóa"
const MAIL_ACCOUNT := "Mã tài khoản: %d"
const MAIL_UNTIL := "Khóa đến: %s"

## Opens the mail link (tests count the calls instead).
var open_mail: Callable = _open_mail
## Copies a text (tests read it instead).
var copy_text: Callable = WebShare.copy
var _lock: AccountLock

@onready var _title: Label = %Title
@onready var _until: Label = %Until
@onready var _left: Label = %Left
@onready var _reason: Label = %Reason
@onready var _help: Control = $Panel/Rows/Help
@onready var _buttons: Control = $Panel/Rows/Buttons
@onready var _account: Label = %Account
@onready var _email: Button = %Email
@onready var _copy: Button = %Copy
@onready var _exit: Button = %Exit
@onready var _tick: Timer = $Tick


func _ready() -> void:
	(%Kept as Label).text = KEPT
	(%Support as Label).text = SUPPORT % SUPPORT_EMAIL
	_email.pressed.connect(func() -> void: open_mail.call(mail_url()))
	_copy.pressed.connect(func() -> void:
		copy_text.call(details())
		_copy.text = COPIED)
	_exit.pressed.connect(func() -> void:
		if _lock != null and _lock.is_over():
			login_requested.emit()
		else:
			title_requested.emit())
	_tick.timeout.connect(_show_time)
	hide()


## Nothing under this screen hears a key while it shows: the menu and the game are out of reach.
func _unhandled_input(event: InputEvent) -> void:
	if visible and (event is InputEventKey or event.is_action_type()):
		get_viewport().set_input_as_handled()


func set_touch_enabled(on: bool) -> void:
	for button: Button in [_email, _copy, _exit]:
		TouchUi.apply_min_height(button, on)


## Shows `lock`; `focus` puts the keyboard on the way out (off in previews).
func open(lock: AccountLock, focus: bool = true) -> void:
	_lock = lock
	_copy.text = COPY
	_account.text = SUPPORT_ACCOUNT % lock.account
	_account.visible = lock.account > 0
	var reason := lock.reason_text()
	_reason.text = REASON % reason if not reason.is_empty() else REASON_UNKNOWN
	_show_time()
	_tick.start()
	show()
	if focus and _exit.is_inside_tree():
		_exit.grab_focus()


func _show_time() -> void:
	var over := _lock.is_over()
	_title.text = TITLE_OVER if over else TITLE
	var end := _lock.end_text()
	_until.text = UNTIL % end if not end.is_empty() else UNTIL_UNKNOWN
	_until.visible = not over
	# Nothing left to ask the support for.
	_help.visible = not over
	_buttons.visible = not over
	if over and _exit.text != LOGIN and visible:
		_exit.grab_focus()
	if over:
		_left.text = LEFT_OVER
	else:
		_left.text = LEFT % _lock.left_text() if not end.is_empty() else LEFT_UNKNOWN
	_exit.text = LOGIN if over else EXIT


## What the player passes on to the support, in one piece.
func details() -> String:
	var lines := PackedStringArray([SUPPORT_EMAIL])
	lines.append_array(_facts())
	return "\n".join(lines)


func mail_url() -> String:
	return "mailto:%s?subject=%s&body=%s" % [SUPPORT_EMAIL, MAIL_SUBJECT.uri_encode(),
			("\r\n".join(_facts()) + "\r\n\r\n").uri_encode()]


func _facts() -> PackedStringArray:
	var out := PackedStringArray()
	if _lock.account > 0:
		out.append(MAIL_ACCOUNT % _lock.account)
	if not _lock.end_text().is_empty():
		out.append(MAIL_UNTIL % _lock.end_text())
	return out


## On the Web the page itself follows the link: a mail link in a new tab leaves an empty tab behind.
static func _open_mail(url: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.location.href = %s" % JSON.stringify(url), true)
	else:
		OS.shell_open(url)
