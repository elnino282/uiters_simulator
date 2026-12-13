class_name MatchLobby
extends Control
## PD-115. A local entry page or the server's current two seats. No campus room changes.
signal requested(action: NetMatchLobby.Action, value: String, target: int)
signal back_requested
signal friends_requested

const A = NetMatchLobby.Action

const FRAGMENT := "#match="
const LEGACY := "#pingpong="
var game := NetMatchLobby.PP
var _board := false
const STATUS := {
	"pending": "đang chờ phản hồi", "cancelled": "đã hủy lời mời",
	"declined": "đã từ chối", "expired": "lời mời hết hạn",
	"busy": "đang bận", "offline": "đã rời phòng",
}

var suggested := ""
var share_base := ""
var court: StringName
var state: Dictionary = {}
var _center: CenterContainer
var _rows: VBoxContainer
var _note: Label
var _field: LineEdit
var _compose: TouchComposeBar
var _touch := false
var _picking := false
var _expiry: Label
var _until := 0
var _pending: Dictionary[int, String] = {}
var _friends: Dictionary = {}
var _sharing := false
var _status := ""


static func code_from_fragment(fragment: String) -> String:
	var prefix := LEGACY if fragment.begins_with(LEGACY) else FRAGMENT
	if not fragment.begins_with(prefix):
		return ""
	var code := RoomRules.normalize_code(fragment.trim_prefix(prefix))
	return code if RoomRules.is_private_code(code) else ""


static func match_link(base: String, code: String) -> String:
	if not RoomRules.is_private_code(code) or not (base.begins_with("https://") or base.begins_with("http://")):
		return ""
	return base.get_slice("?", 0).get_slice("#", 0) + FRAGMENT + code


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var backdrop: Control
	if game == NetMatchLobby.PP and not court.is_empty():
		backdrop = PingpongBackdrop.new()
	else:
		var shade := ColorRect.new()
		shade.color = Color("222034")
		backdrop = shade
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_center = CenterContainer.new()
	add_child(_center)
	_center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	MobilePlatform.bind_viewport_safe_area(self, _apply_viewport_safe_area)
	_apply_viewport_safe_area()
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OnlinePanel"
	panel.custom_minimum_size.x = 416
	_center.add_child(panel)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	panel.add_child(_rows)
	_compose = TouchUi.ensure_compose_bar(self)
	_compose.enabled = _touch
	_entry()


func _apply_viewport_safe_area() -> void:
	MobilePlatform.apply_full_rect_safe_area(_center, MobilePlatform.viewport_safe_insets(self))


func set_touch_enabled(on: bool) -> void:
	_touch = on
	if _compose != null:
		_compose.enabled = on


func _clear() -> void:
	_expiry = null
	_board = false
	_sharing = false
	_picking = false
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()


func _entry() -> void:
	_clear()
	if court.is_empty():
		_label("Vào trận giao hữu 1v1", &"OnlineTitle")
	else:
		_label("%s  ·  Online 1v1" % NetMatchLobby.NAMES[game], &"OnlineTitle")
		var choices := _row()
		_button(choices, "Tạo trận riêng", _open.bind(A.CREATE), true)
		if game in [NetMatchLobby.PP, NetMatchLobby.BASKETBALL]:
			var local_text := "Giao hữu tại bàn" if game == NetMatchLobby.PP else "Giao hữu tại sân"
			_button(choices, local_text, _open.bind(A.LOCAL))
		if game != NetMatchLobby.BASKETBALL:
			_button(choices, "Xếp hạng", _open.bind(A.RANKED))
		_button(choices, "BXH Elo", _ask.bind(A.BOARD))
	_label("Nhập mã trận do bạn gửi", &"OnlineMeta")
	var row := _row()
	_field = LineEdit.new()
	_field.name = "Code"
	_field.text = suggested
	_field.placeholder_text = "Mã 6 ký tự"
	_field.max_length = 24
	_field.custom_minimum_size.y = 44
	_field.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(_field)
	_field.text_submitted.connect(_join)
	_compose.bind_field(_field, {"action_text": "Vào", "on_submit": _join})
	_button(row, "Vào trận", func() -> void: _join(_field.text), true)
	_footer()
	if not suggested.is_empty():
		message("Đã điền mã từ liên kết. Bấm Vào trận để xác nhận.")
	elif not _touch:
		_field.grab_focus()


func _open(action: A) -> void:
	requested.emit(action, String(court), 0)


func show_board(data: Dictionary) -> void:
	if data.game != game or not state.is_empty():
		return
	_compose.dismiss()
	_clear()
	_board = true
	_label("%s  ·  Top 5 Elo" % NetMatchLobby.NAMES[game], &"OnlineTitle")
	var rank := "Chưa xếp hạng" if data.rank == 0 else "Hạng %d" % data.rank
	_label("Bạn  ·  %d Elo  ·  %s  ·  %d thắng, %d thua" % [data.rating, rank, data.wins, data.losses])
	if data.board.top.is_empty():
		_label("Chưa có trận xếp hạng nào", &"OnlineMeta")
	for entry: Dictionary in data.board.top:
		var row := _row()
		_label("#%d" % entry.rank, &"OnlineMeta", row)
		var who := _label(entry.name + (" (bạn)" if entry.mine else ""), &"Label", row)
		who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		who.size_flags_horizontal = SIZE_EXPAND_FILL
		_label(str(entry.score), &"Label", row)
	_footer()


func _join(raw: String) -> void:
	var code := RoomRules.normalize_code(raw)
	if not RoomRules.is_private_code(code):
		message("Mã trận gồm 6 chữ hoặc số, trừ I, O, 0, 1")
		return
	requested.emit(A.JOIN, code, 0)


func show_lobby(data: Dictionary) -> void:
	_compose.dismiss()
	_clear()
	if state.get("code", "") != data.code or data.names.size() == 2:
		_pending.clear()
		_status = ""
	state = data
	var host := int(data.seat) == 0
	var full: bool = data.names.size() == 2
	game = data.game
	var title := "Xếp hạng · Tính Elo" if data.rated else "Giao hữu · Không Elo"
	if not data.local:
		title = "Mã %s · Không Elo" % data.code
	var heading := _label("%s  ·  %s" % [NetMatchLobby.NAMES[game], title], &"OnlineTitle")
	heading.add_theme_font_size_override("font_size", 16)
	_expiry = _label("", &"OnlineMeta")
	_until = Time.get_ticks_msec() + int(data.seconds) * 1000
	_process(0.0)
	var seats := _row()
	for i in 2:
		var status := "Sẵn sàng" if data.ready[i] else "Chưa sẵn sàng"
		var taken := i == 0 or full
		var seat := VBoxContainer.new()
		seats.add_child(seat)
		seat.size_flags_horizontal = SIZE_EXPAND_FILL
		var who := str(data.names[i]) if taken else "Đang chờ bạn…"
		var role := "Chủ trận" if i == 0 else "Khách"
		_label(role + ("  ·  Bạn" if i == data.seat else ""), &"OnlineMeta", seat)
		var name_label := _label(who, &"OnlineTitle", seat)
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_label(status if taken else "Ghế trống", &"Label", seat)
	if host and not data.local:
		var controls := _row()
		_button(controls, "Chép mã", _copy)
		if not full and not match_link(share_base, state.code).is_empty():
			_button(controls, "Chia sẻ link", _share)
		_button(controls, "Đổi mã", _ask.bind(A.ROTATE))
		if full:
			_button(controls, "Mời ra", _ask.bind(A.KICK))
		else:
			_button(controls, "Mời bạn", _pick, true)
	var actions := _row()
	var ready := bool(data.ready[data.seat])
	_button(actions, "Hủy sẵn sàng" if ready else "Sẵn sàng", func() -> void: requested.emit(A.READY, "", int(not ready)), not ready)
	if host:
		_button(actions, "Bắt đầu", _ask.bind(A.START), true).disabled = not (full and data.ready[0] and data.ready[1])
	_footer()
	if full:
		message("Chủ trận có thể bắt đầu" if data.ready[0] and data.ready[1] else "Cả hai cần sẵn sàng để bắt đầu")
	elif data.local:
		message("Chờ đối thủ chọn cùng chế độ tại đây")
	elif not _status.is_empty():
		message(_status)
	else:
		message("Gửi mã cho bạn bè hoặc mời trực tiếp")


func _share() -> void:
	var link := match_link(share_base, state.code)
	_clear()
	_sharing = true
	_label("Chia sẻ trận %s" % str(NetMatchLobby.NAMES[game]).to_lower(), &"OnlineTitle")
	_label("Ai có link đều có thể vào ghế trống nếu không bị chặn.", &"OnlineMeta")
	var field := LineEdit.new()
	field.editable = false
	field.text = link
	field.custom_minimum_size.y = 44
	_rows.add_child(field)
	_button(_rows, "Chép liên kết", func() -> void:
		DisplayServer.clipboard_set(link)
		field.grab_focus()
		field.select_all()
		message("Nếu chưa chép được, hãy sao chép dòng đã chọn."), true)
	_footer()
	message("Đổi mã sẽ vô hiệu hóa liên kết này.")


func _copy() -> void:
	DisplayServer.clipboard_set(state.code)
	message("Mã trận  %s" % state.code)


func _pick() -> void:
	_picking = true
	message("Đang tìm bạn online…")
	friends_requested.emit()


func show_friends(data: Dictionary) -> void:
	if not _picking:
		return
	_friends = data
	_clear()
	_picking = true
	_label("Mời chơi %s · Chờ phản hồi %d" % [str(NetMatchLobby.NAMES[game]).to_lower(), _pending.size()], &"OnlineTitle")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 148
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rows.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	for friend: Dictionary in data.get("friends", []):
		if friend.online:
			var id := int(friend.id)
			if _pending.has(id):
				_button(list, "Hủy mời   ·   %s" % friend.name, _cancel.bind(id))
			elif friend.get("busy", false):
				_button(list, "Đang bận   ·   %s" % friend.name, Callable()).disabled = true
			else:
				_button(list, "Mời   ·   %s" % friend.name, _invite.bind(id), true)
	_button(_rows, "Làm mới", friends_requested.emit)
	_footer()
	message(_status if not _status.is_empty() else "Chỉ người đang rảnh mới nhận được lời mời")
	if list.get_child_count() == 0:
		message("Chưa có bạn online. Bạn có thể chép mã để gửi.")


func show_invite_status(data: Dictionary) -> void:
	if data.code != state.get("code", "") or state.names.size() != 1:
		return
	if data.status == "pending":
		_pending[data.id] = data.name
	else:
		_pending.erase(data.id)
	_status = "%s · %s" % [data.name, STATUS.get(data.status, "")]
	if _picking:
		for friend: Dictionary in _friends.get("friends", []):
			if friend.id == data.id and data.status == "busy":
				friend.busy = true
		show_friends(_friends)
	elif not _sharing:
		message(_status)


func _cancel(account: int) -> void:
	requested.emit(A.CANCEL, state.code, account)


func _invite(account: int) -> void:
	requested.emit(A.INVITE, "", account)


func _ask(action: A) -> void:
	requested.emit(action, "", 0)


func message(text: String) -> void:
	_note.text = text


func _process(_delta: float) -> void:
	if _expiry != null:
		var seconds := maxi(0, ceili((_until - Time.get_ticks_msec()) / 1000.0))
		_expiry.text = "Thời gian chờ %d:%02d" % [floori(seconds / 60.0), seconds % 60]


func _footer() -> void:
	_note = _label("", &"OnlineMeta")
	_button(_rows, "Quay lại" if state.is_empty() or _picking or _sharing else "Rời phòng chờ", _back)


func _back() -> void:
	if _board:
		_entry()
	elif _picking or _sharing:
		state.seconds = maxi(0, ceili((_until - Time.get_ticks_msec()) / 1000.0))
		show_lobby(state)
	else:
		back_requested.emit()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") and is_visible_in_tree():
		get_viewport().set_input_as_handled()
		_back()


func _label(text: String, variation: StringName = &"Label", parent: Control = _rows) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = text
	parent.add_child(label)
	return label


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	_rows.add_child(row)
	return row


func _button(parent: Control, text: String, action: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = &"OnlinePrimary" if primary else &"OnlineButton"
	button.custom_minimum_size.y = 44
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	if action.is_valid():
		button.pressed.connect(action)
	parent.add_child(button)
	return button
