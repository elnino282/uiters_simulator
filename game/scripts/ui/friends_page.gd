class_name FriendsPage
extends PanelContainer
## The menu's Bạn bè tab (G10, Figma 100:140, half scale). Left: "Bạn bè (n/50)" and the friends, each with a dot and
## where it is (its room, Trực tuyến, Ngoại tuyến); picking one opens its buttons, the useful one first (PD-098): Rủ chơi
## for a friend in the player's room, Nhắn riêng for one online elsewhere, and for one offline a line saying nothing can
## be sent; then Xóa bạn and Báo cáo. Right: "Lời mời đang chờ (n)", the invitations to meet or play (show_invites; hidden while
## there are none), "Lời mời (n/10)" with Chấp nhận and Từ chối, "Đã gửi" with Hủy, and Thêm
## bạn: the name of a player in the room and Gửi lời mời (the name stays until request_answered); "Đã chặn" lists the players the player blocked, with Bỏ chặn
## and Báo cáo (PD-084; the section hides while nobody is blocked). Xóa bạn asks once more (forgotten when another friend is
## picked). Báo cáo (SEC-L7) reports that player's private messages: it shows the three reasons and Hủy in place of the
## row's buttons, and a reason sends the report. A view only: it shows the server's list and reports
## through signals; the server decides everything (PD-058).

signal request_submitted(display_name: String)
signal answered(account_id: int, accept: bool)
signal removed(account_id: int)
## Rủ chơi: that friend's peer in this room.
signal meet_requested(peer_id: int, display_name: String)
## An answer to one of show_invites' rows.
signal invite_answered(id: int, accept: bool)
signal unblocked(account_id: int)
signal whisper_requested(account_id: int, display_name: String)
## Báo cáo then a reason: the private messages of a friend or a blocked player (ModerationRules.Reason, SEC-L7).
signal report_requested(account_id: int, display_name: String, reason: int)
## Mở Discord: the community's server, to invite friends from outside the game (PD-105).
signal community_requested
signal match_code_requested

## The meta of a row that names its friend's account or its invitation, for keeping the focus.
const ROW_ID := &"row_id"
const FRIENDS_FORMAT := "Bạn bè (%d/%d)"
const INVITES_FORMAT := "Lời mời đang chờ (%d)"
const INCOMING_FORMAT := "Lời mời (%d/%d)"
const EMPTY := "Chưa có bạn nào. Gửi lời mời cho người cùng phòng nhé."
const OFFLINE_NOTE := "Vào phòng online để dùng danh sách bạn bè."
const ONLINE := "Trực tuyến"
const OFFLINE := "Ngoại tuyến"
const MEET := MiniCard.MEET
const INVITE_ACCEPT := "Đồng ý"
const INVITE_DECLINE := "Bỏ qua"
const REMOVE := "Xóa bạn"
const ACCEPT := "Chấp nhận"
const DECLINE := "Từ chối"
const CANCEL := "Hủy"
const UNBLOCK := "Bỏ chặn"
const WHISPER := "Nhắn riêng"
const REMOVE_CONFIRM := "Bấm lần nữa để xóa"
const REPORT := "Báo cáo"
const REPORT_CANCEL := "Hủy"
## Instead of the buttons of a friend who is offline.
const UNREACHABLE := "Đang ngoại tuyến, chưa gửi được"
const NOBODY := "—"
const INK := Color("222034")
const PANEL := Color("eee5cf")
const ROW := Color("dfbf8a")
const ROW_EDGE := Color("987051")
const HIGHLIGHT := Color("e5ac69")
const DOT_ONLINE := Color("527a49")
const DOT_OFFLINE := Color("9b9c91")

## The friend whose buttons show (account id; 0: none).
var selected: int = 0
## The friend whose Xóa bạn was pressed once (0: none).
var _remove_armed: int = 0
## The friend or blocked player whose Báo cáo shows its reasons (account id; 0: none).
var _report_armed: int = 0
var _data: Dictionary = {}
var _invite_rows: Array[Dictionary] = []
var _online: bool = false
## The name sent and not answered yet ("": none).
var _sent_name: String = ""
var _touch_enabled: bool = false
var _compose_bar: TouchComposeBar

@onready var _count: Label = %FriendsCount
@onready var _list: VBoxContainer = %FriendList
@onready var _empty: Label = %FriendsEmpty
@onready var _invites_title: Label = %InvitesTitle
@onready var _invites: VBoxContainer = %Invites
@onready var _incoming_count: Label = %IncomingCount
@onready var _incoming: VBoxContainer = %Incoming
@onready var _outgoing: VBoxContainer = %Outgoing
@onready var _blocked_title: Label = %BlockedTitle
@onready var _blocked: VBoxContainer = %Blocked
@onready var _name: LineEdit = %FriendName
@onready var _send: Button = %SendRequest


func _ready() -> void:
	_send.pressed.connect(_submit)
	(%JoinMatch as Button).pressed.connect(match_code_requested.emit)
	(%InviteDiscord as Button).pressed.connect(community_requested.emit)
	_name.text_submitted.connect(func(_text: String) -> void: _submit())
	_name.text_changed.connect(func(_text: String) -> void: _refresh_send())
	_compose_bar = TouchUi.ensure_compose_bar(self)
	_compose_bar.bind_field(_name, {"action_text": "Gửi", "bar_top": 8.0, "on_submit": func(_text: String) -> void: _submit()})
	show_list({}, false)


## Enables >= 44 px action buttons and top compose bar on touch screens (Figma A15).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	if _compose_bar != null:
		_compose_bar.enabled = on
	TouchUi.apply_min_height(%JoinMatch, on, TouchUi.DEFAULT_TOUCH_MIN_HEIGHT)
	TouchUi.apply_min_height(_send, on, TouchUi.DEFAULT_TOUCH_MIN_HEIGHT)
	TouchUi.apply_min_height(get_node_or_null("%InviteDiscord") as Control, on, TouchUi.DEFAULT_TOUCH_MIN_HEIGHT)
	if is_node_ready():
		show_list(_data, _online)
		show_invites(_invite_rows)


## A button, never the name field: there the digits would be typed instead of changing tabs (GameMenu.tab_key).
func focus_default() -> void:
	if _touch_enabled:
		return
	var first := %JoinMatch as Button
	if _list.get_child_count() > 0:
		first = _list.get_child(0).find_child("Head", true, false) as Button
	if not first.disabled:
		first.grab_focus()


## Shows the server's list: {friends: [{id, name, online, room, here}], incoming: [{id, name}], outgoing: [{id,
## name}]}. `online` is false while the player is in no room: nothing can be sent then.
func show_list(data: Dictionary, online: bool) -> void:
	_data = data
	_online = online
	(%JoinMatch as Button).disabled = not online
	var friends: Array = data.get("friends", [])
	var incoming: Array = data.get("incoming", [])
	if not friends.any(func(row: Dictionary) -> bool: return int(row.id) == selected):
		selected = 0
	if _report_armed != selected and not (data.get("blocked", []) as Array).any(
			func(row: Dictionary) -> bool: return int(row.id) == _report_armed):
		_report_armed = 0
	_count.text = FRIENDS_FORMAT % [friends.size(), FriendRules.MAX_FRIENDS]
	_incoming_count.text = INCOMING_FORMAT % [incoming.size(), FriendRules.MAX_PENDING]
	var focus := _focus_in(_list)
	_clear(_list)
	for row: Dictionary in friends:
		_list.add_child(_friend_row(row))
	_restore_focus(_list, focus)
	_empty.text = EMPTY if online else OFFLINE_NOTE
	_empty.visible = friends.is_empty()
	_clear(_incoming)
	for row: Dictionary in incoming:
		var id := int(row.id)
		_incoming.add_child(_request_row(str(row.name), [
			[ACCEPT, &"OnlinePrimary", func() -> void: answered.emit(id, true)],
			[DECLINE, &"OnlineButton", func() -> void: answered.emit(id, false)]]))
	if incoming.is_empty():
		_incoming.add_child(_note(NOBODY))
	_clear(_outgoing)
	for row: Dictionary in data.get("outgoing", []):
		var id := int(row.id)
		_outgoing.add_child(_request_row(str(row.name), [[CANCEL, &"OnlineButton", func() -> void: removed.emit(id)]]))
	if (data.get("outgoing", []) as Array).is_empty():
		_outgoing.add_child(_note(NOBODY))
	_clear(_blocked)
	for row: Dictionary in data.get("blocked", []):
		var id := int(row.id)
		var blocked_name := str(row.name)
		_blocked.add_child(_request_row(blocked_name, _report_buttons(id, blocked_name) if _report_armed == id else [
			[REPORT, &"OnlineButton", func() -> void: _arm_report(id)],
			[UNBLOCK, &"OnlineButton", func() -> void: unblocked.emit(id)]]))
	_blocked_title.visible = _blocked.get_child_count() > 0
	_blocked.visible = _blocked_title.visible
	_refresh_send()


## Shows the invitations of MeetWiring.rows(): [{id, text, status}]; one without a status waits for an answer.
func show_invites(rows: Array[Dictionary]) -> void:
	_invite_rows = rows.duplicate()
	var focus := _focus_in(_invites)
	_clear(_invites)
	for row in rows:
		var id := int(row.id)
		var status := str(row.status)
		var text := Label.new()
		text.text = str(row.text) if status.is_empty() else "%s\n%s" % [row.text, status]
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		var line := HBoxContainer.new()
		line.add_theme_constant_override(&"separation", 5)
		line.add_child(text)
		if status.is_empty():
			for entry: Array in [[INVITE_ACCEPT, &"OnlinePrimary", true], [INVITE_DECLINE, &"OnlineButton", false]]:
				var button := _button(entry[0], entry[1], func() -> void: invite_answered.emit(id, entry[2]))
				button.size_flags_vertical = SIZE_SHRINK_CENTER
				button.name = "Accept" if entry[2] else "Decline"
				line.add_child(button)
		line.set_meta(ROW_ID, id)
		_invites.add_child(line)
	_restore_focus(_invites, focus)
	_invites_title.text = INVITES_FORMAT % rows.size()
	_invites_title.visible = not rows.is_empty()
	_invites.visible = not rows.is_empty()


## The text of a friend's status: its room, or that it is online or offline.
static func status_text(row: Dictionary) -> String:
	if not bool(row.get("online", false)):
		return OFFLINE
	var room := str(row.get("room", ""))
	return room if not room.is_empty() else ONLINE


func _submit() -> void:
	var wanted := _name.text.strip_edges()
	if not _online or wanted.is_empty() or not _sent_name.is_empty():
		return
	_sent_name = wanted
	_refresh_send()
	request_submitted.emit(wanted)


## The request submitted last was saved (the field empties) or refused (the name stays, to correct or send again).
func request_answered(saved: bool) -> void:
	if saved and _name.text.strip_edges() == _sent_name:
		_name.clear()
		_name.text_changed.emit("")
	_sent_name = ""
	_refresh_send()


func _refresh_send() -> void:
	_name.editable = _online
	_send.disabled = not _online or not _sent_name.is_empty() or _name.text.strip_edges().is_empty()


func _friend_row(row: Dictionary) -> Control:
	var id := int(row.id)
	var open := id == selected
	var card := PanelContainer.new()
	card.set_meta(ROW_ID, id)
	card.add_theme_stylebox_override(&"panel", _box(PANEL if open else ROW, INK if open else ROW_EDGE, 1.0))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 0)
	card.add_child(rows)
	var head := Button.new()
	head.name = "Head"
	head.custom_minimum_size = Vector2(0, 44 if _touch_enabled else 20)
	head.focus_mode = FOCUS_ALL
	var fill := HIGHLIGHT if open else ROW
	for state: StringName in [&"normal", &"pressed", &"disabled"]:
		head.add_theme_stylebox_override(state, _box(fill, fill, 0.0))
	for state: StringName in [&"hover", &"focus"]:
		head.add_theme_stylebox_override(state, _box(HIGHLIGHT, HIGHLIGHT, 0.0))
	head.pressed.connect(func() -> void:
		selected = 0 if open else id
		_remove_armed = 0
		show_list(_data, _online)
		_focus_head(id))
	rows.add_child(head)
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	line.offset_left = 5.0
	line.offset_right = -6.0
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override(&"separation", 6)
	head.add_child(line)
	var slot := Label.new()
	slot.text = str(row.name).left(1).to_upper()
	slot.custom_minimum_size = Vector2(14, 14)
	slot.size_flags_vertical = SIZE_SHRINK_CENTER
	slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slot.theme_type_variation = &"OnlineMeta"
	slot.add_theme_stylebox_override(&"normal", _box(PANEL, ROW_EDGE, 0.0))
	line.add_child(slot)
	var name_label := Label.new()
	name_label.text = str(row.name)
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.add_theme_color_override(&"font_color", INK)
	line.add_child(name_label)
	var dot := ColorRect.new()
	dot.color = DOT_ONLINE if bool(row.get("online", false)) else DOT_OFFLINE
	dot.custom_minimum_size = Vector2(7, 7)
	dot.size_flags_vertical = SIZE_SHRINK_CENTER
	dot.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_child(dot)
	var status := Label.new()
	status.text = status_text(row)
	status.add_theme_color_override(&"font_color", INK)
	line.add_child(status)
	if open:
		var buttons := HBoxContainer.new()
		buttons.name = "Buttons"
		buttons.add_theme_constant_override(&"separation", 6)
		var margin := MarginContainer.new()
		for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
			margin.add_theme_constant_override(side, 5)
		margin.add_child(buttons)
		rows.add_child(margin)
		if _report_armed == id:
			for entry: Array in _report_buttons(id, str(row.name)):
				var choice := _button(entry[0], entry[1], entry[2])
				choice.size_flags_horizontal = SIZE_EXPAND_FILL
				buttons.add_child(choice)
			return card
		var here := _online and bool(row.get("here", false))
		if here:
			var meet := _button(MEET, &"OnlinePrimary", func() -> void: meet_requested.emit(int(row.get("peer", 0)), str(row.name)))
			meet.name = "Meet"
			meet.size_flags_horizontal = SIZE_EXPAND_FILL
			buttons.add_child(meet)
		if _online and bool(row.get("online", false)):
			var whisper := _button(WHISPER, &"OnlineButton" if here else &"OnlinePrimary",
					func() -> void: whisper_requested.emit(id, str(row.name)))
			whisper.name = "Whisper"
			if not here:
				whisper.size_flags_horizontal = SIZE_EXPAND_FILL
			buttons.add_child(whisper)
		else:
			var note := _note(UNREACHABLE)
			note.name = "Unreachable"
			note.size_flags_horizontal = SIZE_EXPAND_FILL
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			buttons.add_child(note)
		var remove := _button(REMOVE_CONFIRM if _remove_armed == id else REMOVE, &"OnlineButton", func() -> void:
			if _remove_armed != id:
				_remove_armed = id
				show_list(_data, _online)
				return
			_remove_armed = 0
			removed.emit(id))
		remove.name = "Remove"
		buttons.add_child(remove)
		var report := _button(REPORT, &"OnlineButton", func() -> void: _arm_report(id))
		report.name = "Report"
		buttons.add_child(report)
	return card


## Báo cáo pressed: its row shows the reasons instead of its buttons.
func _arm_report(id: int) -> void:
	_report_armed = id
	_remove_armed = 0
	show_list(_data, _online)


## [text, variation, action] of the three reasons and Hủy for the player `id`; a reason sends the report.
func _report_buttons(id: int, display_name: String) -> Array:
	var out: Array = []
	for reason: int in ModerationRules.REASON_TEXT:
		out.append([ModerationRules.reason_text(reason), &"OnlineButton", func() -> void:
			_report_armed = 0
			report_requested.emit(id, display_name, reason)
			show_list(_data, _online)])
	out.append([REPORT_CANCEL, &"OnlineButton", func() -> void:
		_report_armed = 0
		show_list(_data, _online)])
	return out


## The focused button of `box`'s rows as [row id, button name], or [] when the focus is elsewhere. The rows are built
## again whenever the server sends the list: _restore_focus puts the focus back on the same button of the same row.
func _focus_in(box: Control) -> Array:
	var owner_now := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if owner_now == null:
		return []
	for row in box.get_children():
		if row.has_meta(ROW_ID) and row.is_ancestor_of(owner_now):
			return [int(row.get_meta(ROW_ID)), String(owner_now.name)]
	return []


## Focuses the button `focus` names (from _focus_in) in the rows built since; when the row lost that button (the
## friend left the room: no Rủ chơi), the row's first button. A row that is gone gets nothing.
func _restore_focus(box: Control, focus: Array) -> void:
	if focus.is_empty():
		return
	for row in box.get_children():
		if not row.has_meta(ROW_ID) or int(row.get_meta(ROW_ID)) != int(focus[0]):
			continue
		var button := row.find_child(str(focus[1]), true, false) as Button
		if button == null:
			button = row.find_children("*", "Button", true, false).front() as Button
		if button != null:
			button.grab_focus()
		return


func _focus_head(id: int) -> void:
	var friends: Array = _data.get("friends", [])
	for index in friends.size():
		if int(friends[index].id) == id and index < _list.get_child_count():
			(_list.get_child(index).get_child(0).get_child(0) as Button).grab_focus()


func _request_row(display_name: String, buttons: Array) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 5)
	var name_label := Label.new()
	name_label.text = display_name
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	name_label.clip_text = true
	line.add_child(name_label)
	for entry: Array in buttons:
		line.add_child(_button(entry[0], entry[1], entry[2]))
	return line


func _button(text: String, variation: StringName, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = variation
	if _touch_enabled:
		button.custom_minimum_size = Vector2(TouchUi.DEFAULT_TOUCH_MIN_HEIGHT, TouchUi.DEFAULT_TOUCH_MIN_HEIGHT)
	button.pressed.connect(action)
	return button


func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"OnlineMeta"
	return label


static func _clear(box: Control) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


static func _box(fill: Color, edge: Color, margin: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_content_margin_all(margin)
	box.anti_aliasing = false
	return box
