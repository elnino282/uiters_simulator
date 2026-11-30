class_name MiniCard
extends PanelContainer
## The mini student card over another player (G12c; Figma 27 "Thẻ thu nhỏ" 208:4223, half scale): the shared
## StudentCard with that player's name, major, MSSV and Khoá, then the game's line (year badge, title, ĐRL) and
## "Kết bạn" when the two are not friends yet ("Đã là bạn", "Đã gửi lời mời" otherwise). It stands beside the player,
## inside the screen's safe margin. Only a view: `friend_requested` asks the shell to send the request.

signal friend_requested(display_name: String)

const FRIEND := "Đã là bạn"
const PENDING := "Đã gửi lời mời"
const ADD := "Kết bạn"
const CLOSE_HINT := "Nhấn ra ngoài để đóng"
const LINE_FORMAT := "%s · %d ĐRL"
const SAFE := Rect2(8, 8, 624, 344)
const GAP := 14.0
const CARD_SCENE := preload("res://scenes/ui/student_card.tscn")
const BOLD := preload("res://assets/ui/font/be_vietnam_pro_bold.ttf")
const MAJORS: MajorList = preload("res://data/avatar/majors.tres")

var profile: Dictionary = {}
var _card: StudentCard
var _badge: TextureRect
var _line: Label
var _title: Label
var _add: Button
var _state: Label


func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme_type_variation = &"OnlinePanel"
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 4)
	add_child(rows)
	_card = CARD_SCENE.instantiate() as StudentCard
	_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rows.add_child(_card)
	var info := HBoxContainer.new()
	info.name = "Info"
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override(&"separation", 4)
	rows.add_child(info)
	_badge = TextureRect.new()
	_badge.custom_minimum_size = Vector2(14, 14)
	_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	info.add_child(_badge)
	_line = _label(11)
	info.add_child(_line)
	_title = _label(11)
	info.add_child(_title)
	var actions := HBoxContainer.new()
	actions.name = "Actions"
	actions.add_theme_constant_override(&"separation", 8)
	rows.add_child(actions)
	_add = Button.new()
	_add.name = "AddFriend"
	_add.text = ADD
	_add.theme_type_variation = &"OnlinePrimary"
	_add.pressed.connect(func() -> void:
		friend_requested.emit(str(profile.get("name", "")))
		_show_friend("pending"))
	actions.add_child(_add)
	_state = _label(10)
	actions.add_child(_state)
	var hint := Label.new()
	hint.text = CLOSE_HINT
	hint.theme_type_variation = &"OnlineMeta"
	actions.add_child(hint)


## Shows another player's card beside `near` (its head on the screen): {peer, name, major, mssv, cohort, badge,
## title, drl, avatar_json, friend ("none" | "pending" | "friend")}.
func show_profile(data: Dictionary, near: Vector2) -> void:
	profile = data
	_card.show_card({"name": str(data.get("name", "")), "major": MAJORS.name_of(StringName(str(data.get("major", "")))),
			"mssv": str(data.get("mssv", "")), "cohort": int(data.get("cohort", 0))})
	_card.show_look(AvatarLook.from_json(str(data.get("avatar_json", "")), load("res://data/avatar/avatar_catalog.tres")))
	var badge := clampi(int(data.get("badge", 1)), 1, 5)
	_badge.texture = OverheadLabels.BADGES[badge]
	var year := "Tốt nghiệp" if badge > DrlRules.MAX_YEAR else "Năm %d" % badge
	_line.text = LINE_FORMAT % [year, int(data.get("drl", 0))]
	_title.text = ("· " + str(data.get("title", ""))) if not str(data.get("title", "")).is_empty() else ""
	_show_friend(str(data.get("friend", "none")))
	show()
	reset_size()
	# Beside the player: to its right if there is room, else to its left; always inside the safe margin.
	var at := near + Vector2(GAP, -size.y / 2.0)
	if at.x + size.x > SAFE.end.x:
		at.x = near.x - GAP - size.x
	position = Vector2(clampf(at.x, SAFE.position.x, SAFE.end.x - size.x), clampf(at.y, SAFE.position.y, SAFE.end.y - size.y)).round()


func peer() -> int:
	return int(profile.get("peer", 0))


func card() -> StudentCard:
	return _card


func _show_friend(state: String) -> void:
	_add.visible = state == "none"
	_state.visible = state != "none"
	_state.text = FRIEND if state == "friend" else PENDING


func _label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_font_override(&"font", BOLD)
	label.add_theme_color_override(&"font_color", Color("222034"))
	return label
