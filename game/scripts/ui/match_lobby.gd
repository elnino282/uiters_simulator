class_name MatchLobby
extends Control
## PD-115. A local entry page (make a room, or enter a friend's code) or the server's current two seats. No campus room
## changes. A host waiting alone has the code, the link and the friends to invite on the same page. In a private game the
## guest sits down ready, so the host only presses Bắt đầu; at the court (friendly or ranked) both press Sẵn sàng.
signal requested(action: NetMatchLobby.Action, value: String, target: int)
signal back_requested
signal friends_requested
## The other player is away (PX-26) or nobody has come yet (PX-28): play the computer until they are here.
signal wait_game_requested

const A = NetMatchLobby.Action
const LOCAL_LOBBIES := {
	NetMatchLobby.PP: preload("res://scenes/minigames/pingpong/pingpong_lobby.tscn"),
	NetMatchLobby.FOOTBALL: preload("res://scenes/minigames/head_football/football_lobby.tscn"),
}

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
var opening_local := false
var team := false
var offline := false
var member_look: Callable
var _local_lobby: VersusLobby
var _center: CenterContainer
var _rows: VBoxContainer
var _note: Label
var _field: LineEdit
var _compose: TouchComposeBar
var _touch := false
var _expiry: Label
var _until := 0
var _pending: Dictionary[int, String] = {}
var _friends: Dictionary = {}
var _status := ""
## The friends to invite, while the host waits alone (else null).
var _friend_list: VBoxContainer
var _invite_title: Label


static func code_from_fragment(fragment: String) -> String:
	return WebShare.code_from(fragment, WebShare.MATCH)


static func match_link(base: String, code: String) -> String:
	return WebShare.link(base, WebShare.MATCH, code)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.color = Color("222034")
	backdrop.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_center = CenterContainer.new()
	add_child(_center)
	_center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	MobilePlatform.bind_viewport_safe_area(self, _apply_viewport_safe_area)
	_apply_viewport_safe_area()
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OnlinePanel"
	panel.custom_minimum_size.x = 560
	_center.add_child(panel)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	panel.add_child(_rows)
	_compose = TouchUi.ensure_compose_bar(self)
	_compose.enabled = _touch
	if opening_local:
		_label("Bạn bè 1v1 · Phòng chờ", &"OnlineTitle")
		_footer()
		message("Đang vào phòng chờ…")
	else:
		_entry()


func _apply_viewport_safe_area() -> void:
	MobilePlatform.apply_full_rect_safe_area(_center, MobilePlatform.viewport_safe_insets(self))


func set_touch_enabled(on: bool) -> void:
	_touch = on
	if _compose != null:
		_compose.enabled = on
	if is_instance_valid(_local_lobby):
		_local_lobby.set_touch_enabled(on)


func _clear() -> void:
	_expiry = null
	_board = false
	_friend_list = null
	_invite_title = null
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()


func _entry() -> void:
	_clear()
	if court.is_empty():
		_label("Nhập mã trận của bạn bè", &"OnlineTitle")
		_code_entry(_rows)
	else:
		_label("%s  ·  Chơi với bạn bè" % ("Sân 5" if team else NetMatchLobby.NAMES[game]), &"OnlineTitle")
		var columns := _row()
		var create := _card(columns)
		_label("Tạo phòng mới", &"OnlineTitle", create)
		var about := _label("Mời bạn bè hoặc gửi link, bạn ở phòng nào cũng vào được.", &"OnlineMeta", create)
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		about.size_flags_vertical = SIZE_EXPAND_FILL
		_button(create, "Tạo phòng", _open.bind(A.CREATE), true)
		var enter := _card(columns)
		_label("Có mã của bạn bè?", &"OnlineTitle", enter)
		_code_entry(enter)
	_footer(_entry_actions if not court.is_empty() and not team else Callable())
	if team:
		message("Cần kết nối máy chủ để tạo hoặc vào phòng" if offline else "Giao hữu 2v2 · 4 người · Không Elo")
	if offline:
		return
	if suggested.is_empty() and not _touch:
		_field.grab_focus()


## What else the court offers, beside Quay lại.
func _entry_actions(row: Control) -> void:
	if game == NetMatchLobby.BASKETBALL:
		_button(row, "Giao hữu tại sân", _open.bind(A.LOCAL))
	if game != NetMatchLobby.BASKETBALL:
		_button(row, "Xếp hạng", _open.bind(A.RANKED))
	_button(row, "BXH Elo", _ask.bind(A.BOARD))


func _code_entry(parent: Control) -> void:
	_field = LineEdit.new()
	_field.name = "Code"
	_field.text = suggested
	_field.placeholder_text = "Mã 6 ký tự"
	_field.max_length = 1024 if team else 24
	_field.editable = not offline
	_field.custom_minimum_size.y = 44
	parent.add_child(_field)
	_field.text_submitted.connect(_join)
	_compose.bind_field(_field, {"action_text": "Vào", "on_submit": _join})
	_button(parent, "Vào phòng", func() -> void: _join(_field.text), court.is_empty())


func _open(action: A) -> void:
	requested.emit(action, String(court), FivesRules.SEATS if team else 0)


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
	if team and raw.contains("#"):
		code = code_from_fragment(raw.substr(raw.find("#")).strip_edges())
	if not RoomRules.is_private_code(code):
		message("Mã trận gồm 6 chữ hoặc số, trừ I, O, 0, 1")
		return
	requested.emit(A.JOIN, code, 0)


func show_lobby(data: Dictionary) -> void:
	_compose.dismiss()
	opening_local = false
	if data.local and not data.rated and LOCAL_LOBBIES.has(data.game):
		_show_local(data, LOCAL_LOBBIES[data.game])
		return
	if game == NetMatchLobby.PP and not court.is_empty() and state.is_empty():
		var backdrop := PingpongBackdrop.new()
		add_child(backdrop)
		move_child(backdrop, _center.get_index())
		backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var was_waiting := _friend_list != null
	_clear()
	team = data.ready.size() == FivesRules.SEATS
	if state.get("code", "") != data.code or data.names.size() == data.ready.size():
		_pending.clear()
		_status = ""
	state = data
	if team:
		for id: int in _pending.keys():
			if _pending[id] in state.names:
				_pending.erase(id)
				_status = ""
	var host := int(data.seat) == 0
	var full: bool = data.names.size() == data.ready.size()
	game = data.game
	var title := "Phòng riêng · Không Elo"
	if team:
		title += "  ·  2v2  ·  %d/4" % data.names.size()
	if data.local:
		title = "Xếp hạng · Tính Elo" if data.rated else "Giao hữu · Không Elo"
	var head := _row()
	var heading := _label("%s  ·  %s" % [NetMatchLobby.NAMES[game], title], &"OnlineTitle", head)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	_expiry = _label("", &"OnlineMeta", head)
	_until = Time.get_ticks_msec() + int(data.seconds) * 1000
	_process(0.0)
	var columns := _row()
	var waiting: bool = host and not full and not data.local
	if waiting:
		_share_card(columns)
		_invite_card(columns)
	elif team:
		for side in 2:
			var card := _card(columns)
			_label("Đội Đỏ" if side == 0 else "Đội Trắng", &"OnlineTitle", card)
			for i in range(side * 2, side * 2 + 2):
				var taken: bool = i < data.names.size()
				var role := "Chủ phòng" if i == 0 else "Khách"
				if i == data.seat:
					role += " · Bạn"
				var name_line := _label(role + "  ·  " + str(data.names[i]) if taken else "Đang chờ…", &"OnlineTitle", card)
				name_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				_label("Ghế trống" if not taken else "Đang vắng" if data.away[i] else "Sẵn sàng" if data.ready[i] else "Chưa sẵn sàng", &"OnlineMeta", card)
	else:
		for i in 2:
			_seat_card(columns, i)
	_footer(_lobby_action)
	if waiting:
		message(_status if not _status.is_empty() else "Gửi link rồi sang tab khác cũng được, phòng giữ 10 phút")
		if not was_waiting:
			friends_requested.emit()
	elif team:
		if not full:
			message("Đang chờ thêm %d người" % (4 - data.names.size()))
		elif true in data.away or false in data.ready:
			message("Chờ cả hai đội sẵn sàng")
		else:
			message("Đủ người rồi, bắt đầu thôi!" if host else "Chờ chủ phòng bắt đầu")
	elif not full:
		message("Chờ đối thủ chọn cùng chế độ tại đây")
	elif _other_away():
		message("Đang chờ %s quay lại. Phòng vẫn giữ chỗ." % str(data.names[1 - int(data.seat)]))
	elif not data.local:
		if not data.ready[1]:
			message("Khách cần thêm chút thời gian" if host else "Bấm Sẵn sàng khi bạn muốn chơi")
		else:
			message("Đủ người rồi, bắt đầu thôi!" if host else "Chờ chủ phòng bắt đầu")
	else:
		message("Chủ phòng có thể bắt đầu" if data.ready[0] and data.ready[1] else "Cả hai cần sẵn sàng để bắt đầu")


## Adapt the two seat indexes in NetMatchLobby to the IDs expected by the shared lobby view.
func _show_local(data: Dictionary, scene: PackedScene) -> void:
	state = data
	game = data.game
	if _local_lobby == null:
		_center.hide()
		_local_lobby = scene.instantiate() as VersusLobby
		add_child(_local_lobby)
		_local_lobby.set_touch_enabled(_touch)
		_local_lobby.ready_toggled.connect(func(on: bool) -> void: requested.emit(A.READY, "", int(on)))
		_local_lobby.start_requested.connect(_ask.bind(A.START))
		_local_lobby.back_requested.connect(_back)
		_local_lobby.focus_default()
		_expiry = _local_lobby.get_node_or_null("%LocalExpiry") as Label
	var warmup := _local_lobby.get_node_or_null("%Warmup") as Button
	if warmup != null:
		if not warmup.pressed.is_connected(wait_game_requested.emit):
			warmup.pressed.connect(wait_game_requested.emit)
		warmup.visible = data.names.size() < 2 or _other_away()
	if _expiry != null:
		_until = Time.get_ticks_msec() + int(data.seconds) * 1000
		_process(0.0)
	_local_lobby.my_peer = int(data.seat) + 1
	var seats: Array[Dictionary] = []
	for i in 2:
		var occupied: bool = i < data.names.size()
		var display := str(data.names[i]) if occupied else ""
		seats.append({"team": i, "seat": i, "npc": not occupied, "peer_id": i + 1, "name": display,
				"look": member_look.call(display) if occupied and member_look.is_valid() else "",
				"ready": occupied and data.ready[i]})
	var can_start: bool = data.names.size() == 2 and data.ready[0] and data.ready[1] and not data.away[1]
	_local_lobby.show_state({"mode": &"friend_1v1", "seats": seats, "host": 1, "can_start": can_start})


## The buttons beside Rời phòng: the one thing this seat does next.
func _lobby_action(row: Control) -> void:
	var host := int(state.seat) == 0
	var full: bool = state.names.size() == state.ready.size()
	var ready := bool(state.ready[state.seat])
	if _other_away() or not full:
		_button(row, "Chơi với máy trong lúc chờ", wait_game_requested.emit, true)
		return
	if state.local or not host:
		var rest := "Hủy sẵn sàng" if state.local else "Chờ mình chút"
		_button(row, rest if ready else "Sẵn sàng",
				func() -> void: requested.emit(A.READY, "", int(not ready)), not ready)
	if host:
		var can_start: bool = not false in state.ready if team else full and state.ready[1] and (state.ready[0] or not state.local)
		_button(row, "Bắt đầu" if full else "Đang chờ bạn…", _ask.bind(A.START), true).disabled = not can_start


## The other seat is held for a player who hid the tab or lost the connection.
func _other_away() -> bool:
	if team:
		return true in state.away
	return state.names.size() == 2 and bool(state.get("away", [false, false])[1 - int(state.seat)])


func _seat_card(parent: Control, i: int) -> void:
	var seat := _card(parent)
	var taken: bool = i < state.names.size()
	_label(("Chủ phòng" if i == 0 else "Khách") + ("  ·  Bạn" if i == state.seat else ""), &"OnlineMeta", seat)
	var who := _label(str(state.names[i]) if taken else "Đang chờ…", &"OnlineTitle", seat)
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var status := "Ghế trống"
	if taken:
		status = "Sẵn sàng" if state.ready[i] or (i == 0 and not state.local) else "Chưa sẵn sàng"
		if i != int(state.seat) and _other_away():
			status = "Đang vắng"
	_label(status, &"Label", seat)
	if i == 1 and taken and state.seat == 0 and not state.local:
		_button(seat, "Mời ra", _ask.bind(A.KICK))


func _share_card(parent: Control) -> void:
	var card := _card(parent)
	var link := match_link(share_base, state.code)
	_label("Mã trận", &"OnlineMeta", card)
	_label(state.code, &"OnlineHeading", card).name = "RoomCode"
	if not link.is_empty():
		# A browser may refuse the clipboard: the link stays here to copy by hand.
		var field := LineEdit.new()
		field.name = "Link"
		field.editable = false
		field.select_all_on_focus = true
		field.text = link
		if team:
			field.add_theme_font_size_override("font_size", 9)
		# The theme's read-only colour is not meant to be read on this panel.
		field.add_theme_color_override(&"font_uneditable_color", field.get_theme_color(&"font_color", &"LineEdit"))
		card.add_child(field)
		_button(card, "Chép link", func() -> void:
			WebShare.copy(link)
			field.grab_focus()
			field.select_all()
			message("Đã chép link. Nếu chưa dán được, hãy chép dòng đang chọn."), true)
	var row := HBoxContainer.new()
	card.add_child(row)
	_button(row, "Chép mã", _copy, link.is_empty())
	_button(row, "Đổi mã", _ask.bind(A.ROTATE))


func _invite_card(parent: Control) -> void:
	var card := _card(parent)
	var head := HBoxContainer.new()
	card.add_child(head)
	_invite_title = _label("", &"OnlineTitle", head)
	_invite_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_invite_title.size_flags_horizontal = SIZE_EXPAND_FILL
	var refresh := _button(head, "Làm mới", friends_requested.emit)
	refresh.size_flags_horizontal = SIZE_SHRINK_END
	refresh.custom_minimum_size.y = _row_height()
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 132
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	card.add_child(scroll)
	_friend_list = VBoxContainer.new()
	_friend_list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_friend_list)
	_show_friend_rows()


func _row_height() -> float:
	return TouchUi.DEFAULT_TOUCH_MIN_HEIGHT if _touch else 28.0


func _copy() -> void:
	WebShare.copy(state.code)
	message("Đã chép mã  %s" % state.code)


func show_friends(data: Dictionary) -> void:
	_friends = data
	if _friend_list != null:
		_show_friend_rows()


## Redraws only the friends, so the scroll position and the keyboard focus stay where they were.
func _show_friend_rows() -> void:
	_invite_title.text = "Mời bạn bè" if _pending.is_empty() else "Mời bạn bè · Đang chờ %d" % _pending.size()
	var focused := get_viewport().gui_get_focus_owner()
	var focus_name := focused.name if focused != null and _friend_list.is_ancestor_of(focused) else &""
	for child in _friend_list.get_children():
		_friend_list.remove_child(child)
		child.queue_free()
	for friend: Dictionary in _friends.get("friends", []):
		if friend.online:
			_friend_row(friend)
	if _friend_list.get_child_count() == 0:
		var empty := _label("Đang tìm bạn online…" if _friends.is_empty() \
				else "Chưa có bạn online.\nGửi link hoặc mã nhé.", &"OnlineMeta", _friend_list)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	elif not focus_name.is_empty():
		var again := _friend_list.find_child(focus_name, true, false) as Button
		if again != null and not again.disabled:
			again.grab_focus()


func _friend_row(friend: Dictionary) -> void:
	var id := int(friend.id)
	var row := HBoxContainer.new()
	_friend_list.add_child(row)
	var who := _label(str(friend.name), &"Label", row)
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	who.size_flags_horizontal = SIZE_EXPAND_FILL
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var button: Button
	if team and friend.name in state.names:
		button = _button(row, "Đã vào", Callable())
		button.disabled = true
	elif _pending.has(id):
		button = _button(row, "Hủy mời", _cancel.bind(id))
	elif friend.get("busy", false):
		button = _button(row, "Đang bận", Callable())
		button.disabled = true
	else:
		button = _button(row, "Mời", _invite.bind(id), true)
	button.name = "Friend%d" % id
	button.size_flags_horizontal = SIZE_SHRINK_END
	button.custom_minimum_size = Vector2(76, _row_height())


func show_invite_status(data: Dictionary) -> void:
	if data.code != state.get("code", "") or state.names.size() >= state.ready.size():
		return
	if data.status == "pending":
		_pending[data.id] = data.name
	else:
		_pending.erase(data.id)
	_status = "%s · %s" % [data.name, STATUS.get(data.status, "")]
	if data.status == "busy":
		for friend: Dictionary in _friends.get("friends", []):
			if int(friend.id) == int(data.id):
				friend.busy = true
	if _friend_list != null:
		_show_friend_rows()
		message(_status)


func _cancel(account: int) -> void:
	requested.emit(A.CANCEL, state.code, account)


func _invite(account: int) -> void:
	requested.emit(A.INVITE, "", account)


func _ask(action: A) -> void:
	requested.emit(action, "", 0)


func message(text: String) -> void:
	if _local_lobby != null:
		(_local_lobby.get_node("%LocalNotice") as Label).text = text
	else:
		_note.text = text


func _process(_delta: float) -> void:
	if _expiry != null:
		var seconds := maxi(0, ceili((_until - Time.get_ticks_msec()) / 1000.0))
		_expiry.text = "Còn %d:%02d" % [floori(seconds / 60.0), seconds % 60]


## The note line, then the way out and `actions` beside it.
func _footer(actions: Callable = Callable()) -> void:
	_note = _label("", &"OnlineMeta")
	var row := _row()
	_button(row, "Quay lại" if state.is_empty() else "Rời phòng", _back)
	if actions.is_valid():
		actions.call(row)


func _back() -> void:
	if _board:
		_entry()
	else:
		back_requested.emit()


func _input(event: InputEvent) -> void:
	if _local_lobby == null and event.is_action_pressed(&"pause") and is_visible_in_tree():
		get_viewport().set_input_as_handled()
		if team and _compose.visible:
			_compose.dismiss()
		else:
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


func _card(parent: Control) -> VBoxContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"UiCard"
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	# Equal columns: a long name or link is cut, it does not push the other side.
	card.custom_minimum_size.x = 1
	parent.add_child(card)
	var rows := VBoxContainer.new()
	card.add_child(rows)
	return rows


func _button(parent: Control, text: String, action: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = offline and text != "Quay lại"
	button.theme_type_variation = &"OnlinePrimary" if primary else &"OnlineButton"
	button.custom_minimum_size.y = 44
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	if action.is_valid():
		button.pressed.connect(action)
	parent.add_child(button)
	return button
