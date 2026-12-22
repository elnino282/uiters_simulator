class_name VersusLobby
extends Control
## 14 · Phòng chờ trận (G9, Figma 62:58, half scale): the people of an online match before it starts. Left, Đội Đỏ
## and Đội Xanh lá: each seat with its name ("Bạn" for the player, "(chủ trận)" for the host), its Elo and Sẵn sàng or
## Đang chờ, after the head its athlete will wear (AthleteFace, character sync S3); a free seat is a dotted outline and
## "Ô trống · NPC sẽ lấp chỗ". Đổi đội, the rules line (it says whether the match counts
## for Elo), Sẵn sàng, and Bắt đầu for the host once everyone is ready. Right, the room members who are not in the
## lobby, each with Mời. When someone left and the host starts all the same, a card asks first: Đấu máy · Không tính
## Elo, or Chờ bạn (the host is then not ready any more). Esc leaves the lobby. A view only: it shows the server's lobby state and reports through
## signals.

signal team_requested(team: int)
signal ready_toggled(on: bool)
signal start_requested
signal invite_requested(peer_id: int)
signal back_requested

const TITLES := {&"friend_1v1": "Bạn bè 1v1 · Phòng chờ"}
const TEAM_NAMES: PackedStringArray = ["Đội Đỏ", "Đội Xanh lá"]
## Under the teams' names and "Sẵn sàng": paper text reads on them at 4.5:1 or better (PX-13).
const TEAM_COLOURS: Array[Color] = [Color("914b4b"), Color("365b3d")]
const YOU := "Bạn"
const HOST_FORMAT := "%s (chủ trận)"
const ELO_FORMAT := "Elo %d"
const READY := "Sẵn sàng"
const WAITING := "Đang chờ"
const EMPTY := "Ô trống"
const EMPTY_NOTE := "NPC sẽ lấp chỗ"
const START_FORMAT := "Bắt đầu · %d/%d sẵn sàng"
const RULES_RATED := "Luật: nhìn ngang · 60 giây + hiệp phụ · 2/3 điểm · tính Elo"
const RULES_UNRATED := "Luật: nhìn ngang · 60 giây + hiệp phụ · 2/3 điểm · có NPC nên không tính Elo"
const INVITE := "Mời"
const FREE := "Đang rảnh"
const FRIEND_FREE := "Bạn bè · đang rảnh"
const INVITED := "Đã mời · chờ trả lời"
const INK := Color("222034")
const PANEL := Color("eee5cf")
const ROW := Color("dfbf8a")
const ROW_EDGE := Color("987051")
const NOTE := Color("674c3b")
## Between a seat's face and its name.
const FACE_GAP := 6

## The words another game's lobby says instead (badminton, PD-101): the two sides, the rules line of an unrated match
## and the note under a free seat. Without `shows_elo` a seat has no Elo line.
@export var team_names: PackedStringArray = TEAM_NAMES
@export var rules_unrated: String = RULES_UNRATED
@export var empty_note: String = EMPTY_NOTE
@export var shows_elo: bool = true

## This client's peer id (to mark "Bạn").
var my_peer: int = 0
## The peers of the player's friends in the room (G10): they come first among the people to invite.
var friend_peers: Array[int] = []
var state: Dictionary = {}
var _invited: Dictionary[int, bool] = {}
var _touch_enabled: bool = false


func _ready() -> void:
	(%Back as Button).pressed.connect(back_requested.emit)
	(%Switch as Button).pressed.connect(func() -> void: team_requested.emit(1 - my_team()))
	(%Ready as Button).toggled.connect(func(on: bool) -> void: ready_toggled.emit(on))
	(%Start as Button).pressed.connect(start_requested.emit)
	(%ConfirmYes as Button).pressed.connect(start_requested.emit)
	(%ConfirmNo as Button).pressed.connect(decline_npc)


## Adapts top-left Back button and lobby action buttons (>= 44 px tall, Figma A34) for touch screens.
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	TouchUi.apply_back_panel(get_node_or_null("BackPanel") as Control, get_node_or_null("BackPanel/Row/EscKey") as Control,
			get_node_or_null("BackPanel/Row/BackLabel") as Label, on)
	for path: String in ["%Switch", "%Ready", "%Start", "%ConfirmYes", "%ConfirmNo"]:
		TouchUi.apply_min_height(get_node_or_null(path) as Control, on)
	if not state.is_empty() and is_node_ready():
		show_state(state)


func focus_default() -> void:
	(%Ready as Button).grab_focus()


## Not against the computer: wait for someone to come.
func decline_npc() -> void:
	_show_confirm(false)
	focus_default()
	ready_toggled.emit(false)


## Shows or hides the question. While it shows, the keyboard stays in it: the lobby's own buttons take no focus, and
## Tab goes from one answer to the other (the card already covers them from the mouse).
func _show_confirm(on: bool) -> void:
	(%Confirm as Control).visible = on
	for button: Button in [%Switch, %Ready, %Start]:
		button.focus_mode = Control.FOCUS_NONE if on else Control.FOCUS_ALL
	var no := %ConfirmNo as Button
	var yes := %ConfirmYes as Button
	for pair: Array in [[no, yes], [yes, no]]:
		var path := (pair[0] as Button).get_path_to(pair[1])
		(pair[0] as Button).focus_next = path
		(pair[0] as Button).focus_previous = path


## The player's team in the lobby (0 red, 1 green; 0 before the first state).
func my_team() -> int:
	for seat: Dictionary in state.get("seats", []):
		if int(seat.peer_id) == my_peer and my_peer != 0:
			return int(seat.team)
	return 0


## Shows the server's lobby state: {mode, seats: [{seat, team, npc, name, ready, peer_id, elo, look}], host, can_start, rated,
## candidates: [{peer_id, name}], confirm_npc}.
func show_state(lobby: Dictionary) -> void:
	state = lobby
	(%Heading as Label).text = TITLES.get(StringName(str(lobby.get("mode", ""))), TITLES[&"friend_1v1"])
	var people := 0
	var ready := 0
	var mine_ready := false
	for team in 2:
		var column := (%Red if team == 0 else %Green) as VBoxContainer
		for child in column.get_children():
			column.remove_child(child)
			child.queue_free()
		column.add_child(_team_header(team))
		for seat: Dictionary in lobby.get("seats", []):
			if int(seat.team) != team:
				continue
			column.add_child(_seat_row(seat, int(lobby.get("host", 0))))
			if not bool(seat.npc):
				people += 1
				ready += 1 if bool(seat.ready) else 0
				if int(seat.peer_id) == my_peer:
					mine_ready = bool(seat.ready)
	(%Rules as Label).text = RULES_RATED if bool(lobby.get("rated", false)) else rules_unrated
	(%Ready as Button).set_pressed_no_signal(mine_ready)
	var start := %Start as Button
	start.text = START_FORMAT % [ready, people]
	start.disabled = not bool(lobby.get("can_start", false)) or int(lobby.get("host", 0)) != my_peer
	var asked := bool(lobby.get("confirm_npc", false)) and int(lobby.get("host", 0)) == my_peer
	if asked and not (%Confirm as Control).visible:
		(%ConfirmNo as Button).grab_focus.call_deferred()
	_show_confirm(asked)
	var list := %People as VBoxContainer
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	var candidates: Array = lobby.get("candidates", [])
	for friends_first: bool in [true, false]:
		for person: Dictionary in candidates:
			if friend_peers.has(int(person.peer_id)) == friends_first:
				list.add_child(_person_row(int(person.peer_id), str(person.name)))
	(%Nobody as Control).visible = candidates.is_empty()


func _team_header(team: int) -> Control:
	var label := Label.new()
	label.text = team_names[team]
	label.theme_type_variation = &"OnlineTitle"
	label.add_theme_color_override(&"font_color", PANEL)
	label.add_theme_stylebox_override(&"normal", _box(TEAM_COLOURS[team], TEAM_COLOURS[team], false))
	return label


func _seat_row(seat: Dictionary, host: int) -> Control:
	var free := bool(seat.npc)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 36)
	panel.add_theme_stylebox_override(&"panel", _box(PANEL if free else ROW, ROW_EDGE, free))
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", FACE_GAP)
	panel.add_child(line)
	line.add_child(_face_box(seat, free))
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = SIZE_EXPAND_FILL
	rows.size_flags_vertical = SIZE_SHRINK_CENTER
	rows.add_theme_constant_override(&"separation", -2)
	line.add_child(rows)
	var name_label := Label.new()
	name_label.theme_type_variation = &"OnlineTitle"
	var meta := HBoxContainer.new()
	rows.add_child(name_label)
	rows.add_child(meta)
	var note := Label.new()
	note.theme_type_variation = &"OnlineMeta"
	meta.add_child(note)
	if free:
		name_label.text = EMPTY
		name_label.add_theme_color_override(&"font_color", NOTE)
		note.text = empty_note
		return panel
	var shown := YOU if int(seat.peer_id) == my_peer else str(seat.name)
	name_label.text = HOST_FORMAT % shown if int(seat.peer_id) == host else shown
	name_label.clip_text = true
	note.text = ELO_FORMAT % int(seat.get("elo", 0)) if shows_elo else ""
	var chip := Label.new()
	var is_ready := bool(seat.ready)
	chip.text = READY if is_ready else WAITING
	chip.add_theme_color_override(&"font_color", PANEL if is_ready else INK)
	chip.add_theme_stylebox_override(&"normal", _box(TEAM_COLOURS[1] if is_ready else ROW, INK, false))
	meta.add_child(chip)
	return panel


## The seat's athlete head (AthleteFace, the look it will wear on the court; Green faces the middle) in a small frame;
## a free seat shows the dotted outline instead.
func _face_box(seat: Dictionary, free: bool) -> Control:
	var frame := PanelContainer.new()
	frame.name = "FaceBox"
	var box := _box(PANEL, ROW_EDGE, free)
	box.set_content_margin_all(1.0)
	frame.add_theme_stylebox_override(&"panel", box)
	frame.size_flags_vertical = SIZE_SHRINK_CENTER
	var face := AthleteFace.new()
	face.name = "Face"
	frame.add_child(face)
	var look: AvatarLook = null
	if not free:
		look = VersusArt.look_of(str(seat.get("look", "")), "%d:%s" % [int(seat.get("seat", 0)), str(seat.name)])
	face.show_look(look, int(seat.team))
	return frame


func _person_row(peer_id: int, display_name: String) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", _box(ROW, ROW_EDGE, false))
	var line := HBoxContainer.new()
	panel.add_child(line)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = SIZE_EXPAND_FILL
	rows.add_theme_constant_override(&"separation", -2)
	line.add_child(rows)
	var name_label := Label.new()
	name_label.text = display_name
	name_label.theme_type_variation = &"OnlineTitle"
	name_label.clip_text = true
	rows.add_child(name_label)
	var note := Label.new()
	note.theme_type_variation = &"OnlineMeta"
	note.text = INVITED if _invited.has(peer_id) else (FRIEND_FREE if friend_peers.has(peer_id) else FREE)
	rows.add_child(note)
	if not _invited.has(peer_id):
		var button := Button.new()
		button.text = INVITE
		button.theme_type_variation = &"OnlinePrimary"
		button.size_flags_vertical = SIZE_SHRINK_CENTER
		button.focus_mode = FOCUS_NONE
		if _touch_enabled:
			button.custom_minimum_size = Vector2(44.0, 44.0)
		button.pressed.connect(func() -> void:
			_invited[peer_id] = true
			invite_requested.emit(peer_id)
			show_state(state))
		line.add_child(button)
	return panel


static func _box(fill: Color, edge: Color, dashed: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge if not dashed else Color(edge, 0.6)
	box.set_border_width_all(1)
	box.content_margin_left = 6.0
	box.content_margin_right = 6.0
	box.content_margin_top = 1.0
	box.content_margin_bottom = 2.0
	box.anti_aliasing = false
	return box


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if (%Confirm as Control).visible:
			decline_npc()
		else:
			back_requested.emit()
