class_name FivesRoomPanel
extends PanelContainer
## A private campus room places both teams at the same court. Only the server issues its code.
signal create_requested
signal join_requested(code: String)

var _online := false
var _code := ""
var _link := ""
var _touch := false
var _compose: TouchComposeBar
@onready var _timer: Timer = $ResponseTimer
@onready var _input: LineEdit = %RoomInput


func _ready() -> void:
	%CreateRoom.pressed.connect(_create)
	%CopyCode.pressed.connect(_copy.bind(false))
	%CopyLink.pressed.connect(_copy.bind(true))
	%JoinRoom.pressed.connect(_join)
	_input.text_submitted.connect(_join.unbind(1))
	_timer.timeout.connect(show_status.bind("Máy chủ chưa trả lời. Kiểm tra phòng rồi thử lại."))
	configure(false)


func bind_compose(bar: TouchComposeBar) -> void:
	_compose = bar
	_compose.bind_field(_input, {"action_text": "Vào", "bar_top": 8.0})
	_compose.enabled = _touch and _online


func set_touch_enabled(on: bool) -> void:
	_touch = on
	if _compose != null:
		_compose.enabled = on and _online


func configure(online: bool, code: String = "", base: String = "") -> void:
	_online = online
	_code = code if online and RoomRules.is_private_code(code) else ""
	_link = WebShare.link(base, WebShare.ROOM, _code)
	%RoomTitle.text = "Phòng riêng" if _code.is_empty() else "Mã  " + _code
	%CreateRoom.text = "Tạo phòng" if _code.is_empty() else "Tạo phòng mới"
	_input.clear()
	if not online:
		show_status("Đăng nhập và kết nối máy chủ để tạo hoặc vào phòng.")
	elif _code.is_empty():
		show_status("Tạo hoặc vào phòng riêng sẽ đưa bạn rời phòng hiện tại.")
	elif _link.is_empty():
		show_status("Bạn đang ở phòng này. Chia sẻ mã với bạn bè. Link cần bản Web.")
	else:
		show_status("Bạn đang ở phòng này. Gửi mã hoặc link cho bạn bè cùng vào.")


func show_status(message: String) -> void:
	_timer.stop()
	%Status.text = message
	_refresh()


func _refresh() -> void:
	var locked := not _online or not _timer.is_stopped()
	%CreateRoom.disabled = locked
	%CopyCode.disabled = locked or _code.is_empty()
	%CopyLink.disabled = locked or _link.is_empty()
	%JoinRoom.disabled = locked
	_input.editable = not locked
	if _compose != null:
		_compose.enabled = _touch and not locked
	%GotIt.disabled = not _timer.is_stopped()


func can_leave() -> bool:
	if _compose != null and _compose.visible:
		_compose.dismiss()
		return false
	_input.release_focus()
	return _timer.is_stopped()


func focus_default() -> void:
	if not _online:
		%GotIt.grab_focus()
	elif _code.is_empty():
		%CreateRoom.grab_focus()
	else:
		%CopyCode.grab_focus()


func _copy(as_link: bool) -> void:
	var value := _link if as_link else _code
	if value.is_empty():
		return
	WebShare.copy(value)
	%Status.text = "Đã chép link phòng" if as_link else "Đã chép mã phòng"


func _wait(message: String) -> void:
	_input.release_focus()
	_timer.start()
	%Status.text = message
	_refresh()


func _create() -> void:
	if _online and _timer.is_stopped():
		_wait("Đang tạo phòng riêng…")
		create_requested.emit()


func _join() -> void:
	if not _online or not _timer.is_stopped():
		return
	var raw := _input.text.strip_edges()
	var code := RoomRules.normalize_code(raw)
	if raw.contains("#"):
		code = WebShare.code_from(raw.substr(raw.find("#")), WebShare.ROOM)
	if not RoomRules.is_private_code(code):
		%Status.text = "Nhập mã phòng 6 ký tự hoặc dán link phòng hợp lệ."
		return
	if code == _code:
		%Status.text = "Bạn đã ở trong phòng này. Chọn Về Sân 5 để tiếp tục."
		return
	_wait("Đang vào phòng…")
	join_requested.emit(code)
