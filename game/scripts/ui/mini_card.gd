class_name MiniCard
extends PanelContainer
## The mini student card over another player (G12c; Figma 27 "Thẻ thu nhỏ" 208:4223, half scale): the shared
## StudentCard with that player's name, major and Khoá (never the MSSV, PD-100), under it what the two share (the server's
## `common`: Cùng ngành, Cùng khóa; and "Đã gặp hôm nay" once both greeted, PX-27), then the game's line (year badge, title,
## ĐRL). It stands beside the player, inside the screen's safe margin; Esc, or a click outside, closes it.
## The buttons are for getting to know each other (PX-14): Chào (show_greeting), Rủ chơi, which shows the places to meet that
## this level has (PD-085, set_meet_spots), and Kết bạn while the two are not friends ("Đã là bạn", "Đã gửi lời mời"
## otherwise), or a friend's Nhắn riêng (PD-097). "···" opens the row that keeps the player safe (PD-084): Ẩn tin hides
## that player's chat for this player only (Hiện tin brings it back), Chặn asks once more and then blocks, Báo cáo shows
## the three reasons; two lines under the row say how far the first two reach.
## Only a view: the signals ask the shell to send the request, hide the chat or report.

## Chào, or Chào lại.
signal greet_requested(peer_id: int)
## Esc closed the card.
signal dismissed
signal friend_requested(display_name: String)
signal hide_toggled(peer_id: int, hidden: bool)
signal block_requested(peer_id: int, display_name: String)
signal report_requested(peer_id: int, display_name: String, reason: int)
## A friend's card: write to that friend (PD-097).
signal whisper_requested(peer_id: int, display_name: String)
signal meet_requested(peer_id: int, display_name: String, spot: String)
## Chép beside a friend's Discord name: it is on the clipboard (PD-105).
signal discord_copied(discord_name: String)

const FRIEND := "Đã là bạn"
const PENDING := "Đã gửi lời mời"
const ADD := "Kết bạn"
const CLOSE_HINT := "Esc hoặc nhấn ra ngoài để đóng"
const CLOSE_HINT_TOUCH := "Nhấn ra ngoài để đóng"
const GREET := "Chào"
const GREET_BACK := "Chào lại"
const GREETED := "Đã chào"
const MET := "Đã gặp hôm nay"
## Three middle dots: the font has no "⋯".
const MORE := "···"
const MORE_TIP := "Ẩn tin, chặn, báo cáo"
const HIDE := "Ẩn tin"
const UNHIDE := "Hiện tin"
const BLOCK := "Chặn"
const BLOCK_CONFIRM := "Bấm lần nữa để chặn"
## What Ẩn tin and Chặn each do, under their buttons.
const SAFETY_NOTE := "Ẩn tin: ẩn chat phòng trên máy bạn, tới khi rời phòng\nChặn: hủy kết bạn, hai bên không nhắn hay rủ được nhau"
const REPORT := "Báo cáo"
const REPORT_CANCEL := "Hủy"
const MEET := "Rủ chơi"
const WHISPER := "Nhắn riêng"
const MEET_COLUMNS := 3
const LINE_FORMAT := "%s · %d ĐRL"
const SAFE := Rect2(8, 8, 624, 344)
const GAP := 14.0
const CARD_SCENE := preload("res://scenes/ui/student_card.tscn")
const BOLD := preload("res://assets/ui/font/be_vietnam_pro_bold.ttf")
const MAJORS: MajorList = preload("res://data/avatar/majors.tres")
const DISCORD_MARK := preload("res://assets/ui/brand/ui_brand_discord_small_v01.png")
const COPY := "Chép"

## What shows under the main buttons: how to close the card, the safety row, the report's reasons or the places to meet.
enum Page { MAIN, MORE, REASONS, MEET }

var profile: Dictionary = {}
var _card: StudentCard
var _badge: TextureRect
var _line: Label
var _title: Label
var _greet: TouchHitButton
var _add: TouchHitButton
var _state: Label
var _whisper: TouchHitButton
var _meet: TouchHitButton
var _close_hint: Label
var _safety: HBoxContainer
var _safety_note: Label
var _reasons: HBoxContainer
var _hide: TouchHitButton
var _block: TouchHitButton
var _small_buttons: Array[TouchHitButton] = []
## A friend's Discord name, when the friend shows it (the server sends it to friends only).
var _discord: PanelContainer
var _discord_name: Label
var _card_row: HBoxContainer
var _scroll: ScrollContainer
var _rows: VBoxContainer
var _touch_enabled: bool = false
var _safe_insets: Dictionary = {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
var _hidden: bool = false
## The places in rows of MEET_COLUMNS, so the card keeps its width.
var _meet_row: GridContainer
var _common: Label
## [[spot id, label]] the Rủ gặp row offers.
var _spots: Array = [[MeetRules.HERE, MeetRules.label(MeetRules.HERE)]]
var _block_armed: bool = false
var _greeting := ChatRules.Greeting.CLOSED


func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme_type_variation = &"OnlinePanel"
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 8
	add_child(_scroll)
	_scroll.get_v_scroll_bar().theme_type_variation = &"SongScrollBar"
	var rows := VBoxContainer.new()
	_rows = rows
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override(&"separation", 4)
	_scroll.add_child(rows)
	rows.minimum_size_changed.connect(func() -> void:
		if _touch_enabled and visible:
			_fit_on_screen.call_deferred())
	_card_row = HBoxContainer.new()
	_card_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_card_row.add_theme_constant_override(&"separation", 8)
	rows.add_child(_card_row)
	_card = CARD_SCENE.instantiate() as StudentCard
	_card_row.add_child(_card)
	_common = Label.new()
	_common.name = "Common"
	_common.theme_type_variation = &"OnlineTitle"
	_common.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_common)
	var info := HBoxContainer.new()
	info.name = "Info"
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override(&"separation", 4)
	rows.add_child(info)
	_badge = TextureRect.new()
	_badge.custom_minimum_size = Vector2(18, 18)
	_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	info.add_child(_badge)
	_line = _label(11)
	info.add_child(_line)
	_title = _label(11)
	info.add_child(_title)
	# The friendship as a tag on the identity line (Đã là bạn, Đã gửi lời mời), not in the row of buttons.
	var tag := PanelContainer.new()
	tag.name = "FriendTag"
	var tag_style := StyleBoxFlat.new()
	tag_style.bg_color = Color("dfbf8a")
	tag_style.content_margin_left = 4.0
	tag_style.content_margin_right = 4.0
	tag.add_theme_stylebox_override(&"panel", tag_style)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_child(tag)
	_state = _label()
	tag.add_child(_state)
	# A friend's Discord: one strip, the mark and the word-sized @name, then Chép.
	var strip := PanelContainer.new()
	strip.name = "Discord"
	strip.theme_type_variation = &"UiTile"
	strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	strip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	strip.hide()
	rows.add_child(strip)
	_discord = strip
	var discord_row := HBoxContainer.new()
	discord_row.add_theme_constant_override(&"separation", 4)
	strip.add_child(discord_row)
	var logo := TextureRect.new()
	logo.texture = DISCORD_MARK
	logo.custom_minimum_size = Vector2(16, 16)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	discord_row.add_child(logo)
	_discord_name = _label(10)
	_discord_name.name = "DiscordName"
	_discord_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	discord_row.add_child(_discord_name)
	var copy := _small_button("DiscordCopy", COPY, func() -> void:
		WebShare.copy(_discord_name.text)
		discord_copied.emit(_discord_name.text), discord_row)
	copy.tooltip_text = "Chép tên Discord để kết bạn trên Discord"
	var actions := HBoxContainer.new()
	actions.name = "Actions"
	actions.add_theme_constant_override(&"separation", 4)
	rows.add_child(actions)
	_greet = _main_button("Greet", GREET, func() -> void: greet_requested.emit(peer()), actions)
	_meet = _main_button("Meet", MEET, open_meet, actions)
	_add = _main_button("AddFriend", ADD, func() -> void:
		show_friend("pending")
		friend_requested.emit(str(profile.get("name", ""))), actions)
	_whisper = _main_button("Whisper", WHISPER, func() -> void:
		hide()
		whisper_requested.emit(peer(), str(profile.get("name", ""))), actions)
	var more := _small_button("More", MORE, func() -> void:
		_show_page(Page.MAIN if _safety.visible else Page.MORE), actions)
	more.tooltip_text = MORE_TIP
	_safety = HBoxContainer.new()
	_safety.name = "Safety"
	_safety.add_theme_constant_override(&"separation", 4)
	rows.add_child(_safety)
	_hide = _small_button("Hide", HIDE, func() -> void:
		_hidden = not _hidden
		_hide.text = UNHIDE if _hidden else HIDE
		show_greeting(_greeting)
		hide_toggled.emit(peer(), _hidden))
	_block = _small_button("Block", BLOCK, func() -> void:
		if not _block_armed:
			_block_armed = true
			_block.text = BLOCK_CONFIRM
			return
		block_requested.emit(peer(), str(profile.get("name", "")))
		hide())
	_small_button("Report", REPORT, _show_page.bind(Page.REASONS))
	for button: Button in _safety.get_children():
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_safety_note = Label.new()
	_safety_note.name = "SafetyNote"
	_safety_note.text = SAFETY_NOTE
	rows.add_child(_safety_note)
	_close_hint = Label.new()
	_close_hint.name = "CloseHint"
	_close_hint.text = CLOSE_HINT
	_close_hint.theme_type_variation = &"OnlineMeta"
	_close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reasons = HBoxContainer.new()
	_reasons.name = "Reasons"
	_reasons.add_theme_constant_override(&"separation", 4)
	rows.add_child(_reasons)
	for reason: int in ModerationRules.REASON_TEXT:
		_small_button("Reason%d" % reason, ModerationRules.reason_text(reason), func() -> void:
			report_requested.emit(peer(), str(profile.get("name", "")), reason)
			hide(), _reasons)
	_small_button("Cancel", REPORT_CANCEL, _show_page.bind(Page.MORE), _reasons)
	_meet_row = GridContainer.new()
	_meet_row.name = "MeetRow"
	_meet_row.columns = MEET_COLUMNS
	_meet_row.add_theme_constant_override(&"h_separation", 4)
	_meet_row.add_theme_constant_override(&"v_separation", 4)
	rows.add_child(_meet_row)
	rows.add_child(_close_hint)
	_show_page(Page.MAIN)


## Read before the game menu, which Esc opens while the player explores: with the card open Esc only closes the card.
func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"pause") and not event.is_echo():
		get_viewport().set_input_as_handled()
		hide()
		dismissed.emit()


## Shows another player's card beside `near` (its head on the screen): {peer, name, major, cohort, badge,
## title, drl, avatar_json, friend ("none" | "pending" | "friend"), hidden (its chat is hidden here), discord (a
## friend's "@name" when shown, PD-105), greeting (ChatRules.Greeting)}.
func show_profile(data: Dictionary, near: Vector2) -> void:
	profile = data
	_hidden = bool(data.get("hidden", false))
	_hide.text = UNHIDE if _hidden else HIDE
	_block_armed = false
	_block.text = BLOCK
	_show_page(Page.MAIN)
	show_greeting(int(data.get("greeting", ChatRules.Greeting.CLOSED)) as ChatRules.Greeting)
	_discord_name.text = str(data.get("discord", ""))
	_discord.visible = not _discord_name.text.is_empty()
	_card.show_card({"name": str(data.get("name", "")), "major": MAJORS.name_of(StringName(str(data.get("major", "")))),
			"cohort": int(data.get("cohort", 0))})
	_card.show_look(AvatarLook.from_json(str(data.get("avatar_json", "")), load("res://data/avatar/avatar_catalog.tres")))
	var badge := clampi(int(data.get("badge", 1)), 1, 5)
	_badge.texture = OverheadLabels.BADGES[badge]
	var year := "Tốt nghiệp" if badge > DrlRules.MAX_YEAR else "Năm %d" % badge
	_line.text = LINE_FORMAT % [year, int(data.get("drl", 0))]
	_title.text = ("· " + str(data.get("title", ""))) if not str(data.get("title", "")).is_empty() else ""
	show_friend(str(data.get("friend", "none")))
	show()
	var safe := _effective_safe_rect()
	_resize_card(safe)
	_scroll.scroll_vertical = 0
	# Beside the player: to its right if there is room, else to its left; always inside the safe margin.
	var at := near + Vector2(GAP, -size.y / 2.0)
	if at.x + size.x > safe.end.x:
		at.x = near.x - GAP - size.x
	position = Vector2(clampf(at.x, safe.position.x, maxf(safe.position.x, safe.end.x - size.x)),
			clampf(at.y, safe.position.y, maxf(safe.position.y, safe.end.y - size.y))).round()


## Gives each button its own touch area. The card scrolls if its rows exceed the safe height.
func set_touch_enabled(on: bool) -> void:
	if _touch_enabled == on:
		return
	_touch_enabled = on
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if on else ScrollContainer.SCROLL_MODE_DISABLED
	if _discord != null:
		var rows := _card_row.get_parent()
		var parent: Node = _card_row if on else rows
		if _discord.get_parent() != parent:
			_discord.reparent(parent, false)
			if not on:
				rows.move_child(_discord, _common.get_index() + 1)
	_close_hint.text = CLOSE_HINT_TOUCH if on else CLOSE_HINT
	for btn: TouchHitButton in [_greet, _meet, _add, _whisper]:
		btn.custom_minimum_size = Vector2(44, 44) if on else Vector2.ZERO
		btn.mouse_filter = Control.MOUSE_FILTER_PASS if on else Control.MOUSE_FILTER_STOP
	if _safety != null:
		_safety.add_theme_constant_override(&"separation", 6 if on else 4)
	if _reasons != null:
		_reasons.add_theme_constant_override(&"separation", 6 if on else 4)
	for sb: TouchHitButton in _small_buttons:
		if is_instance_valid(sb):
			sb.custom_minimum_size = Vector2(44, 44) if on else Vector2.ZERO
			sb.mouse_filter = Control.MOUSE_FILTER_PASS if on else Control.MOUSE_FILTER_STOP
	if visible:
		_fit_on_screen.call_deferred()


## Applies display-cutout safe-area insets non-cumulatively when MiniCard stands over the world.
func apply_safe_area(insets: Dictionary) -> void:
	_safe_insets = insets
	if visible:
		_fit_on_screen()


func _effective_safe_rect() -> Rect2:
	var left := float(_safe_insets.get("left", 0.0))
	var top := float(_safe_insets.get("top", 0.0))
	var right := float(_safe_insets.get("right", 0.0))
	var bottom := float(_safe_insets.get("bottom", 0.0))
	# SAFE is the 640x360 view less its margin; a wider or taller view (PD-069) keeps the same margin.
	var area := SAFE
	if is_inside_tree():
		area = get_viewport_rect().grow(-SAFE.position.x)
	return Rect2(area.position.x + left, area.position.y + top,
			maxf(120.0, area.size.x - left - right), maxf(120.0, area.size.y - top - bottom))


func peer() -> int:
	return int(profile.get("peer", 0))


func card() -> StudentCard:
	return _card


## The friendship with this player: "none" (offers Kết bạn), "pending" or "friend".
func show_friend(state: String) -> void:
	_add.visible = state == "none"
	(_state.get_parent() as Control).visible = state != "none"
	_state.text = FRIEND if state == "friend" else PENDING
	_whisper.visible = state == "friend"


## Where today's greeting between the two stands (PX-27). No Chào to someone whose chat the player hid, nor where the
## server says none can be sent.
func show_greeting(greeting: ChatRules.Greeting) -> void:
	_greeting = greeting
	_greet.visible = greeting != ChatRules.Greeting.CLOSED and not _hidden
	_greet.disabled = greeting in [ChatRules.Greeting.SAID, ChatRules.Greeting.MET]
	_greet.text = GREETED if _greet.disabled else (GREET_BACK if greeting == ChatRules.Greeting.HEARD else GREET)
	var shared := PackedStringArray(profile.get("common", []) as Array)
	if greeting == ChatRules.Greeting.MET:
		shared.append(MET)
	_common.text = " · ".join(shared)
	_common.visible = not shared.is_empty()


func _show_page(page: Page) -> void:
	_safety.visible = page == Page.MORE
	_safety_note.visible = page == Page.MORE
	_reasons.visible = page == Page.REASONS
	_meet_row.visible = page == Page.MEET
	_close_hint.visible = page == Page.MAIN
	if visible:
		_fit_on_screen.call_deferred()


## Rủ chơi: shows the places to meet (Rủ gặp).
func open_meet() -> void:
	_fill_meet_row()
	_show_page(Page.MEET)


## The places Rủ gặp offers: [[spot id, label]], the player's own spot first (MeetWiring, from the level).
func set_meet_spots(spots: Array) -> void:
	_spots = spots


func _fill_meet_row() -> void:
	for child in _meet_row.get_children():
		_small_buttons.erase(child)
		_meet_row.remove_child(child)
		child.queue_free()
	for entry: Array in _spots:
		var spot := str(entry[0])
		_small_button("Spot_" + spot, str(entry[1]), func() -> void:
			meet_requested.emit(peer(), str(profile.get("name", "")), spot)
			hide(), _meet_row)
	_small_button("MeetCancel", REPORT_CANCEL, _show_page.bind(Page.MAIN), _meet_row)


## Shrinks to what shows and stays inside the safe margin (the rows change height).
func _fit_on_screen() -> void:
	var safe := _effective_safe_rect()
	_resize_card(safe)
	position = Vector2(clampf(position.x, safe.position.x, maxf(safe.position.x, safe.end.x - size.x)),
			clampf(position.y, safe.position.y, maxf(safe.position.y, safe.end.y - size.y))).round()


func _resize_card(safe: Rect2) -> void:
	var frame_height := get_theme_stylebox(&"panel").get_minimum_size().y
	var max_height := safe.size.y - frame_height
	var view_height := minf(_rows.get_combined_minimum_size().y, max_height)
	_scroll.custom_minimum_size.y = view_height if _touch_enabled else 0.0
	reset_size()


## A button of the main row, `actions`: they share its width in equal columns.
func _main_button(node_name: String, text: String, action: Callable, actions: Control) -> TouchHitButton:
	var button := TouchHitButton.new()
	button.name = node_name
	button.text = text
	button.theme_type_variation = &"OnlinePrimary"
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	actions.add_child(button)
	return button


## A button in the safety row (or `parent`), named `node_name`.
func _small_button(node_name: String, text: String, action: Callable, parent: Control = null) -> TouchHitButton:
	var button := TouchHitButton.new()
	button.name = node_name
	button.text = text
	button.theme_type_variation = &"OnlineButton"
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(44, 44) if _touch_enabled else Vector2.ZERO
	button.mouse_filter = Control.MOUSE_FILTER_PASS if _touch_enabled else Control.MOUSE_FILTER_STOP
	button.pressed.connect(action)
	_small_buttons.append(button)
	(parent if parent != null else _safety).add_child(button)
	return button


## Bold ink at the theme's 10 px, or at `font_size`: the name and title line is 11 px, a size between body (10) and
## UiSection (13) that the type scale has no variation for, so it keeps the override.
func _label(font_size: int = 0) -> Label:
	var label := Label.new()
	if font_size > 0:
		label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_font_override(&"font", BOLD)
	label.add_theme_color_override(&"font_color", Color("222034"))
	return label
