class_name PingpongLobby
extends Control
## PD-114. A local entry page or the server's current two seats. No campus room changes.
signal requested(action: NetPingpong.Action, value: String, target: int)
signal back_requested
signal friends_requested

const A = NetPingpong.Action

var court: StringName
var state: Dictionary = {}
var _rows: VBoxContainer
var _note: Label
var _field: LineEdit
var _compose: TouchComposeBar
var _touch := false
var _picking := false
var _expiry: Label
var _until := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var backdrop := PingpongBackdrop.new()
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OnlinePanel"
	panel.custom_minimum_size.x = 388
	center.add_child(panel)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	panel.add_child(_rows)
	_compose = TouchUi.ensure_compose_bar(self)
	_compose.enabled = _touch
	_entry()


func set_touch_enabled(on: bool) -> void:
	_touch = on
	if _compose != null:
		_compose.enabled = on


func _clear() -> void:
	_expiry = null
	_picking = false
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()


func _entry() -> void:
	_clear()
	_label("Bóng bàn  ·  Bạn bè 1v1", &"OnlineTitle")
	if not court.is_empty():
		_button(_rows, "Tạo trận riêng", func() -> void: requested.emit(A.CREATE, String(court), 0), true)
	_label("Nhập mã trận do bạn gửi", &"OnlineMeta")
	var row := _row()
	_field = LineEdit.new()
	_field.name = "Code"
	_field.placeholder_text = "Mã 6 ký tự"
	_field.max_length = 24
	_field.custom_minimum_size.y = 44
	_field.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(_field)
	_field.text_submitted.connect(_join)
	_compose.bind_field(_field, {"action_text": "Vào", "on_submit": _join})
	_button(row, "Vào trận", func() -> void: _join(_field.text), true)
	_footer()
	if not _touch:
		_field.grab_focus()


func _join(raw: String) -> void:
	var code := RoomRules.normalize_code(raw)
	if not RoomRules.is_private_code(code):
		message("Mã trận gồm 6 chữ hoặc số, trừ I, O, 0, 1")
		return
	requested.emit(A.JOIN, code, 0)


func show_lobby(data: Dictionary) -> void:
	_compose.dismiss()
	_clear()
	state = data
	var host := int(data.seat) == 0
	var full: bool = data.names.size() == 2
	_label("Bóng bàn   ·   Mã trận  %s" % data.code, &"OnlineTitle")
	_expiry = _label("", &"OnlineMeta")
	_until = Time.get_ticks_msec() + int(data.seconds) * 1000
	_process(0.0)
	for i in 2:
		var status := "Sẵn sàng" if data.ready[i] else "Chưa sẵn sàng"
		var who := "Đang chờ bạn…" if i == 1 and not full else "%s  ·  %s" % [data.names[i], status]
		_label(("Chủ bàn   " if i == 0 else "Khách   ") + who)
	if host:
		var controls := _row()
		_button(controls, "Chép mã", _copy)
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
	_clear()
	_picking = true
	_label("Mời bạn chơi bóng bàn", &"OnlineTitle")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 148
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rows.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	for friend: Dictionary in data.get("friends", []):
		if friend.online:
			_button(list, "Mời   ·   %s" % friend.name, _invite.bind(int(friend.id)))
	_footer()
	if list.get_child_count() == 0:
		message("Chưa có bạn online. Bạn có thể chép mã để gửi.")


func _invite(account: int) -> void:
	_back()
	requested.emit(A.INVITE, "", account)


func _ask(action: A) -> void:
	requested.emit(action, "", 0)


func message(text: String) -> void:
	_note.text = text


func _process(_delta: float) -> void:
	if _expiry != null:
		var seconds := maxi(0, ceili((_until - Time.get_ticks_msec()) / 1000.0))
		_expiry.text = "Mã còn hiệu lực %d:%02d" % [floori(seconds / 60.0), seconds % 60]


func _footer() -> void:
	_note = _label("", &"OnlineMeta")
	_button(_rows, "Quay lại" if state.is_empty() or _picking else "Rời phòng chờ", _back)


func _back() -> void:
	if _picking:
		state.seconds = maxi(0, ceili((_until - Time.get_ticks_msec()) / 1000.0))
		show_lobby(state)
	else:
		back_requested.emit()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") and is_visible_in_tree():
		get_viewport().set_input_as_handled()
		_back()


func _label(text: String, variation: StringName = &"Label") -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = text
	_rows.add_child(label)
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
	button.pressed.connect(action)
	parent.add_child(button)
	return button
