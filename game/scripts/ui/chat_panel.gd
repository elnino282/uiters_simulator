class_name ChatPanel
extends PanelContainer
## The chat box in the bottom-left corner (G2c, Figma 57:145): the lines of one conversation over an input field, the
## sender's name in the secondary colour and system lines in green. `chat_open` (T or Enter) opens the room's
## conversation while `enabled`; Enter sends and keeps the field open, Enter on an empty field or Esc closes it. Only a
## view: it emits what the player asks and shows what it is given. The shell holds MENU while it is open (PD-033), so
## typing never moves the player, and Esc closes the field before the pause menu sees it.
## Conversations (PD-097, ChatConversations): the room and each friend written with share one log, and the field writes
## to one of them. The prefix before the field names it ("Phòng UIT:", "Tới Lan:"); Tab, or a press on the prefix,
## changes it (owner, 2026-12-08: no row of buttons), and the draft stays with the conversation left. Private lines
## read "(Riêng) Tới Lan: …" or "(Riêng) Lan: …" in the palette's accent (UI_STYLE.md: no blue outside the student
## card); the friend's name in one makes the field write to that friend. They never show on the closed box, which may
## be on a projector: it only says "1 tin riêng", a button to that conversation.
## Sending (PD-097, ChatOutbox): a line waits as "Đang gửi" under the log until the server has it; one that did not go
## through stays as "Chưa gửi" with Gửi lại and Bỏ. A friend who is offline cannot be written to: the box says so.
## Two buttons beside the field open a drawer over it: 😀 puts an emoji where the caret is; Nói nhanh sends one of
## QUICK_LINES at once where the field writes ("Gửi ngay cho…") and leaves the draft alone.
## A line is at most ChatRules.MAX_LENGTH characters: what is typed or pasted beyond it is cut off at a whole emoji.
## Closed, the box folds to a thin line (owner, 2026-11-28: the HUD leaves the screen to the campus): the key that opens
## it with the number of unread room messages, and above it the room's last lines for RECENT_SECONDS after one arrives.
## On touch it folds to those lines only: the touch HUD's Chat button opens it and carries the count. Open, the log
## scrolls with the wheel, or on touch with a finger drag; scrolled up, new lines are counted on "Xem N tin mới", which
## scrolls back down. A speaker in another place than the player carries that place after the name ("Lan · Tòa A"), and a speaker's name opens that
## player's card. The text can be larger (chat settings). From COUNT_FROM characters a "N/120" count shows beside the
## field, in the accent from COUNT_WARN (UX audit 2026-12-02).
## Keyboard: while open, the arrows and Shift+Tab go round the box's own buttons; closed, none of them takes focus, so
## that Enter and Space keep their use in the world.
## Finding a friend (owner, 2026-12-08, after the whisper of a team shooter): Tab in the room's field, or a press on
## the prefix, turns the field into "Tới" and a friend's name. Typing narrows the list over the field (no marks or capitals
## needed, friends online first), Up and Down move the mark, and Tab again (or Enter, or a tap) completes the name: the
## field then writes to that friend. Tab in a friend's field goes back to the room's, and the next search starts on the
## friend last written to, selected, so that Tab alone returns there. Esc, or Tab on a name nobody carries, leaves the
## search. A friend is chosen by account id: two friends may carry the same name.

enum Drawer { NONE, EMOJI, QUICK }

signal opened
signal closed
signal message_submitted(text: String)
signal whisper_submitted(account_id: int, text: String)
## The player chose a speaker's name in the room's log; `near` is where on the screen.
signal name_pressed(peer_id: int, display_name: String, near: Vector2)
signal retry_requested(message_id: int)
signal drop_requested(message_id: int)
## The room messages from others that arrived while the player was not reading the room, and the private ones unread.
signal unread_changed(count: int)
signal private_unread_changed(count: int)

## Nói nhanh: the four lines sent at once from the box's drawer (owner, 2026-12-07). The HUD has no bar of its own for
## them (owner, 2026-12-08).
const QUICK_LINES: Array[String] = ["Chào!", "Tới ngay", "Chờ chút", "Hay quá!"]
const ROOM := ChatConversations.ROOM
## Messages kept in each conversation; older ones are dropped.
const MAX_MESSAGES := ChatConversations.MAX_LINES
const ROOM_NAME := "Phòng"
## The prefix before the field, and the longest it gets (a longer name is cut).
const ROOM_PREFIX_FORMAT := "%s:"
const PRIVATE_PREFIX_FORMAT := "Tới %s:"
const PREFIX_MAX := 80.0
## The empty field says what Tab does; on touch, where no key does it, only that a line is written here.
const ROOM_PLACEHOLDER := "Tab: nhắn riêng"
const PRIVATE_PLACEHOLDER := "Tab: về phòng"
const TOUCH_PLACEHOLDER := "Nhắn…"
## A private line in the log: the player's own, and a friend's.
const PRIVATE_OUT_FORMAT := "(Riêng) Tới %s"
const PRIVATE_IN_FORMAT := "(Riêng) %s"
const PRIVATE_UNREAD_FORMAT := "%d tin riêng"
const SENDING_FORMAT := "Đang gửi: %s"
const FAILED_FORMAT := "Chưa gửi: %s"
const FAILED_REASON_FORMAT := "Chưa gửi · %s"
const FAILED_TEXT := "Chưa gửi"
const OFFLINE_FORMAT := "%s đang ngoại tuyến, chưa gửi được"
const NOT_FRIENDS := "Chỉ nhắn riêng được với bạn bè"
## How long the last lines stay on the folded box after a message.
const RECENT_SECONDS := 8.0
const LEFT := 8.0
const OPEN_WIDTH := 264.0
## On touch the open box hangs from the top edge, so the phone's keyboard never reaches the field.
const TOUCH_TOP := 8.0
const TOUCH_LEFT := 10.0
const TOUCH_WIDTH := 380.0
## Folded messages end above the thumbstick (90 game px from the lower edge).
const TOUCH_RECENT_BOTTOM := 98.0
## The log's height open (six lines; three on touch), at the least on touch over a tall keyboard, and folded (two lines).
const LOG_HEIGHT := 88.0
const TOUCH_LOG_HEIGHT := 52.0
const TOUCH_LOG_MIN := 16.0
const RECENT_HEIGHT := 32.0
## The folded log is as wide as the open one's.
const RECENT_WIDTH := 198.0
const TOUCH_BUTTON := 44.0
const TOUCH_TARGET := 33.0
## An emoji of the drawer, and how many show on touch (two rows: the phone's keyboard has the rest).
const EMOJI_SLOT := Vector2(28.0, 22.0)
const EMOJI_COLUMNS := 8
const TOUCH_EMOJI_ROWS := 2
const QUICK_FORMAT := "Gửi ngay cho %s"
## Finding a friend to write to: the field, the line over the list, a row, and how many rows show.
const FIND_PREFIX := "Tới"
const FIND_PLACEHOLDER := "Tên bạn"
const FIND_TITLE := "Gõ tên bạn · Tab để chọn"
const FIND_TOOLTIP := "Đổi nơi gửi: phòng hoặc một người bạn (Tab)"
const FIND_TITLE_TOUCH := "Chọn bạn để nhắn riêng"
const FIND_NONE := "Không có bạn nào tên như vậy"
const FIND_NO_FRIENDS := "Chưa có bạn bè để nhắn riêng"
const FIND_MARK := "> %s"
const FIND_OFFLINE_FORMAT := "%s · ngoại tuyến"
const FIND_ROWS := 5
const HINT_TEXT := "Chat"
const UNREAD_FORMAT := "Chat · %d"
const NEW_BELOW_FORMAT := "Xem %d tin mới"
## The log's font size, normal and large (chat settings), and how much the folded lines grow with it.
const TEXT_NORMAL := 10
const TEXT_LARGE := 13
const PLACE_FORMAT := "%s · %s"
const COUNT_FORMAT := "%d/%d"
const COUNT_FROM := 90
const COUNT_WARN := 110
## The log's scroll grabber while open: a thin bar in the secondary colour.
const GRABBER_COLOR := Color("987051")

## The shell turns it on while the player is in a room and exploring.
var enabled: bool = false
var _open: bool = false
var _talks := ChatConversations.new()
## The conversation the field writes to.
var _current: int = ROOM
var _outbox: ChatOutbox
## The waiting lines drawn under the conversation's own.
var _waiting_drawn: int = 0
## Account id → whether that friend is online; null until the server's list is known.
var _friends: Variant = null
## Account id → the friend's name, for finding one to write to.
var _friend_names: Dictionary[int, String] = {}
## The field searches the friends' names instead of writing a line; the friends found and the one marked.
var _finding: bool = false
var _found: Array[int] = []
## The marked row of `_found` (-1: none), kept on the friend `_find_id` however the list is sorted. `_find_fresh`: the
## search just changed, so the first row found is the one marked.
var _find_at: int = 0
var _find_id: int = 0
var _find_fresh: bool = true
## The friend last written to (0: none yet): the search starts on that name.
var _last_friend: int = 0
var _touch_enabled: bool = false
## A finger moved over the log since it touched down: lifting it on a speaker's name is not a tap on the name.
var _log_dragged: bool = false
var _safe_insets: Dictionary = {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
var keyboard_height_override_px: int = -1
var _last_kb_px: int = -1
var _last_view_size: Vector2 = Vector2.ZERO
var _recent_left: float = 0.0
var _text_large: bool = false
var _unread_told: int = 0
var _private_told: int = 0
## Lines added below the view while the player reads further up.
var _below: int = 0
var _drawer: Drawer = Drawer.NONE
## The field's text before the last change, to find what was typed or pasted.
var _typed: String = ""

@onready var _log: RichTextLabel = %Log
@onready var _field: LineEdit = %Input
@onready var _send: Button = %Send
@onready var _hint: Button = %Hint
@onready var _hint_row: Control = %HintRow
@onready var _input_row: Control = %InputRow
@onready var _hint_label: Label = %HintLabel
@onready var _new_below: Button = %NewBelow
@onready var _private_unread: Button = %PrivateUnread
@onready var _status: Label = %Status
@onready var _failed: Control = %Failed
@onready var _failed_label: Label = %FailedLabel
@onready var _retry: Button = %Retry
@onready var _drop: Button = %Drop
@onready var _counter: Label = %Counter
@onready var _emoji: Button = %Emoji
@onready var _quick: Button = %Quick
@onready var _emoji_drawer: GridContainer = %EmojiDrawer
@onready var _quick_drawer: Control = %QuickDrawer
@onready var _quick_title: Label = %QuickTitle
@onready var _quick_row: Control = %QuickRow
@onready var _finder: Control = %Finder
@onready var _finder_title: Label = %FinderTitle
@onready var _finder_scroll: ScrollContainer = get_node_or_null("%FinderScroll") as ScrollContainer
@onready var _finder_list: Control = %FinderList
@onready var _prefix: Button = %Prefix


func _ready() -> void:
	_talks.start(ROOM, ROOM_NAME)
	_field.text_submitted.connect(_on_text_submitted)
	_field.text_changed.connect(_on_text_changed)
	_send.pressed.connect(func() -> void:
		_on_text_submitted(_field.text))
	# A click on the field opens the chat like the key does, so the shell takes the controls.
	_field.focus_entered.connect(func() -> void:
		if not _open:
			open()
		elif _touch_enabled and _drawer != Drawer.NONE:
			_drawer = Drawer.NONE
			_refresh_layout())
	_hint.pressed.connect(func() -> void:
		if enabled and visible:
			open())
	_hint_row.minimum_size_changed.connect(_fit_hint)
	_fit_hint()
	_private_unread.pressed.connect(func() -> void:
		if enabled and visible:
			open(_talks.latest_unread()))
	_new_below.pressed.connect(func() -> void:
		scroll_to_end()
		_focus_field())
	_retry.pressed.connect(func() -> void:
		_answer_failed(retry_requested))
	_drop.pressed.connect(func() -> void:
		_answer_failed(drop_requested))
	_emoji.pressed.connect(_toggle_drawer.bind(Drawer.EMOJI))
	_quick.pressed.connect(_toggle_drawer.bind(Drawer.QUICK))
	_prefix.pressed.connect(_next_target)
	for emoji in ChatEmoji.PICKER:
		var slot := Button.new()
		slot.theme_type_variation = &"EmoteSlot"
		slot.text = emoji
		slot.pressed.connect(insert_emoji.bind(emoji))
		_emoji_drawer.add_child(slot)
	for line in QUICK_LINES:
		var button := Button.new()
		button.theme_type_variation = &"OnlineButton"
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.text = line
		button.pressed.connect(send_quick.bind(line))
		_quick_row.add_child(button)
	_log.meta_clicked.connect(_on_name_clicked)
	_log.gui_input.connect(_on_log_gui_input)
	var bar := _log.get_v_scroll_bar()
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = GRABBER_COLOR
	grabber.content_margin_left = 1.0
	grabber.content_margin_right = 1.0
	grabber.anti_aliasing = false
	for state in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		bar.add_theme_stylebox_override(state, grabber)
	bar.add_theme_stylebox_override(&"scroll", StyleBoxEmpty.new())
	bar.value_changed.connect(func(_value: float) -> void:
		if _at_bottom():
			_set_below(0))
	MobilePlatform.bind_viewport_safe_area(self, _on_viewport_resized)
	_refresh_layout()


## Adapts the Send button, action hit targets, and safe-area positioning to touch (Figma A08/A12).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	if is_node_ready():
		_refresh_layout()


## Applies display-cutout safe-area insets non-cumulatively across all 4 edges (open and folded).
func apply_safe_area(insets: Dictionary) -> void:
	_safe_insets = insets
	if is_node_ready():
		_refresh_layout()


func _on_viewport_resized() -> void:
	var vp_insets := MobilePlatform.viewport_safe_insets(self)
	if float(vp_insets.get("left", 0.0)) > 0.0 or float(vp_insets.get("top", 0.0)) > 0.0 \
			or float(vp_insets.get("right", 0.0)) > 0.0 or float(vp_insets.get("bottom", 0.0)) > 0.0:
		_safe_insets = vp_insets
	if is_node_ready():
		_refresh_layout()


func _inset(side: String) -> float:
	return float(_safe_insets.get(side, 0.0))


func _kb_height_px() -> int:
	if keyboard_height_override_px >= 0:
		return keyboard_height_override_px
	return MobilePlatform.virtual_keyboard_height_px()


## The messages the server has not confirmed (ChatWiring's).
func bind_outbox(outbox: ChatOutbox) -> void:
	_outbox = outbox
	outbox.changed.connect(_on_outbox_changed)


## The room's name before the field ("Phòng UIT").
func set_room_name(display_name: String) -> void:
	_talks.start(ROOM, display_name)
	_refresh_layout()


## The player's friends: account id → online. Writing to anyone else, or to a friend who is offline, is not offered.
## `names` (account id → name) are the ones a friend is found by.
func set_friends(online: Dictionary, names: Dictionary = {}) -> void:
	_friends = online
	_friend_names.clear()
	for id: int in names:
		_friend_names[id] = str(names[id])
	_refresh_layout()


## Whether the field searches the friends' names.
func is_finding() -> bool:
	return _finding


## Turns the field into the search of a friend to write to, or back into the line being written.
func set_finding(on: bool) -> void:
	if on == _finding or (on and not _open):
		return
	if on:
		_talks.set_draft(_current, _field.text)
		_drawer = Drawer.NONE
	_finding = on
	_find_fresh = true
	_write("" if on else _talks.draft(_current))
	_refresh_layout()
	_focus_field()
	# On touch the list is what is tapped: it stays whole.
	if on and not _touch_enabled and _friend_names.has(_last_friend):
		_write(_friend_names[_last_friend])
		_field.select_all()
		_find_fresh = true
		_refresh_finder()


## The friends whose name holds what the field says, those online first, then by name: at most FIND_ROWS.
func found_friends() -> Array[int]:
	var asked := PianoLibrary.fold(_field.text.strip_edges())
	var ids: Array[int] = []
	for id in _friend_names:
		if asked.is_empty() or PianoLibrary.fold(_friend_names[id]).contains(asked):
			ids.append(id)
	ids.sort_custom(func(a: int, b: int) -> bool:
		var a_on := _friend_online(a)
		if a_on != _friend_online(b):
			return a_on
		var order := PianoLibrary.fold(_friend_names[a]).naturalnocasecmp_to(PianoLibrary.fold(_friend_names[b]))
		return order < 0 if order != 0 else a < b)
	return ids.slice(0, FIND_ROWS)


func _friend_online(id: int) -> bool:
	return _friends != null and bool((_friends as Dictionary).get(id, false))


## Opens the conversation with the friend marked in the list, if there is one.
func _pick_found(index: int) -> void:
	if index < 0 or index >= _found.size():
		return
	var id := _found[index]
	_last_friend = id
	set_finding(false)
	start_whisper(id, _friend_names[id])


func _refresh_finder() -> void:
	_finder.visible = _open and _finding
	if not _finder.visible:
		return
	_found = found_friends()
	if _find_fresh and not _found.is_empty():
		_find_id = _found[0]
		_find_fresh = false
	# The mark stays on the friend, not on the row: a friend who left the list leaves no mark, never another friend's.
	_find_at = -1 if _find_fresh else _found.find(_find_id)
	_finder_title.text = FIND_TITLE_TOUCH if _touch_enabled else FIND_TITLE
	if _found.is_empty():
		_finder_title.text = FIND_NO_FRIENDS if _friend_names.is_empty() else FIND_NONE
	while _finder_list.get_child_count() < _found.size():
		var row := Button.new()
		row.theme_type_variation = &"OnlineToggle"
		row.toggle_mode = true
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.focus_mode = Control.FOCUS_NONE
		row.clip_text = true
		row.pressed.connect(func() -> void:
			_pick_found(row.get_index()))
		_finder_list.add_child(row)
	for i in _finder_list.get_child_count():
		var row := _finder_list.get_child(i) as Button
		row.visible = i < _found.size()
		if not row.visible:
			continue
		var id := _found[i]
		var label := _friend_names[id] if _friend_online(id) else FIND_OFFLINE_FORMAT % _friend_names[id]
		row.text = FIND_MARK % label if i == _find_at else label
		row.set_pressed_no_signal(i == _find_at)
		row.modulate.a = 1.0 if _friend_online(id) else 0.6
		row.custom_minimum_size.y = TOUCH_TARGET if _touch_enabled else 0.0
	if _finder_scroll != null:
		_finder_scroll.visible = not _found.is_empty()
		_finder_scroll.custom_minimum_size.y = _finder_list.get_combined_minimum_size().y if _finder_scroll.visible else 0.0


func _process(delta: float) -> void:
	if _touch_enabled and _open:
		var view_size := get_viewport().get_visible_rect().size
		var kb_px := _kb_height_px()
		if view_size != _last_view_size or kb_px != _last_kb_px:
			_last_view_size = view_size
			_last_kb_px = kb_px
			_refresh_layout()
		else:
			_place_above_keyboard()
	if _recent_left > 0.0:
		_recent_left -= delta
		if _recent_left <= 0.0:
			_refresh_layout()


## Folded to its thin line: closed (on touch too).
func is_folded() -> bool:
	return not _open


## Opens the box on the conversation with the friend `account_id` (P1-4).
func start_whisper(account_id: int, display_name: String) -> void:
	_talks.start(account_id, display_name)
	_last_friend = account_id
	open(account_id)


## The friend the field writes to (ROOM: the room).
func whisper_target() -> int:
	return _current


## Makes the field write to conversation `key`; what was being written stays with the one left.
func select(key: int) -> void:
	_select(key)
	_focus_field()


## A private line of the conversation with `account_id`: the player's own (`outgoing`), or the friend's.
func add_whisper(account_id: int, display_name: String, text: String, outgoing: bool) -> void:
	_talks.start(account_id, display_name)
	_add(account_id, {"kind": &"private", "name": _talks.name_of(account_id), "outgoing": outgoing, "text": text}, not outgoing)


## Larger chat text (chat settings).
func set_text_large(on: bool) -> void:
	_text_large = on
	if is_node_ready():
		# A player setting picked at run time, not a step of the type scale: the override stays (UI_STYLE §5).
		_log.add_theme_font_size_override(&"normal_font_size", TEXT_LARGE if on else TEXT_NORMAL)
		_refresh_layout()


func is_text_large() -> bool:
	return _text_large


## The unread room messages.
func unread() -> int:
	return _talks.unread(ROOM)


func private_unread() -> int:
	return _talks.private_unread()


## Lines added below what the open log shows (the player scrolled up).
func new_below() -> int:
	return _below


## _unhandled_input, not _unhandled_key_input: the action may come from any event (tests send InputEventAction).
func _unhandled_input(event: InputEvent) -> void:
	if enabled and not _open and visible and event.is_action_pressed(&"chat_open") and not event.is_echo():
		get_viewport().set_input_as_handled()
		open()


## Esc is read before the GUI and the pause menu: it only closes the field.
## Clicking/tapping outside the panel also closes it (for touch devices without Esc).
func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if _finding:
			set_finding(false)
		else:
			close()
		return
	# Tab alone (ui_focus_next, not Shift+Tab) while writing: the room's field asks for a friend, the name asked for
	# is completed, and a friend's field goes back to the room's.
	if event.is_action_pressed(&"ui_focus_next", false, true) and (_finding or _field.has_focus()):
		get_viewport().set_input_as_handled()
		_next_target()
		return
	if _finding and (event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"ui_down", true)):
		get_viewport().set_input_as_handled()
		if not _found.is_empty():
			var down := event.is_action_pressed(&"ui_down", true)
			var from := _find_at if _find_at >= 0 else (-1 if down else 0)
			_find_id = _found[posmod(from + (1 if down else -1), _found.size())]
			_find_fresh = false
		_refresh_finder()
		if _finder_scroll != null and _find_at >= 0 and _find_at < _finder_list.get_child_count():
			_finder_scroll.ensure_control_visible(_finder_list.get_child(_find_at) as Control)
		return
	var tapped := event is InputEventScreenTouch and event.is_pressed()
	var clicked := event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and event.is_pressed()
	if tapped or clicked:
		var pos: Vector2 = (event as InputEventScreenTouch).position if tapped else (event as InputEventMouseButton).position
		var local := get_global_transform_with_canvas().affine_inverse() * pos
		if not Rect2(Vector2.ZERO, size).has_point(local):
			close()


## What Tab does: the room's field asks for a friend, the name asked for is completed (none: back to the line), and
## a friend's field goes back to the room's.
func _next_target() -> void:
	if not _open:
		return
	if not _finding:
		if _current == ROOM:
			set_finding(true)
		else:
			_last_friend = _current
			select(ROOM)
	elif _found.is_empty():
		set_finding(false)
	else:
		_pick_found(_find_at)


func is_open() -> bool:
	return _open


## Opens the box on conversation `key`: the room, unless the player asked for a friend.
func open(key: int = ROOM) -> void:
	if _open:
		if key != _current:
			select(key)
		return
	_open = true
	_select(key)
	_talks.mark_all_read()
	_tell_unread()
	_redraw_log(true)
	_field.grab_focus()
	# Opened by a key (T, Enter), the field has focus but the Web build's text input (IME) only starts when the field
	# starts editing after that key's event: edit() on the next frame starts it (a click starts it by itself).
	_edit_field.call_deferred()
	opened.emit()


## Closes the field and gives the keyboard back (an IME keeps keys away from the game while a field has focus). The focus
## goes first: whatever an IME was still composing lands in the draft it belongs to.
func close() -> void:
	if not _open:
		return
	_field.release_focus()
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused != null and is_ancestor_of(focused):
		focused.release_focus()
	_open = false
	_drawer = Drawer.NONE
	if _finding:
		_finding = false
		_write(_talks.draft(_current))
	_select(ROOM)
	_set_below(0)
	_redraw_log(true)
	_recent_left = RECENT_SECONDS if not _talks.lines(ROOM).is_empty() else 0.0
	_refresh_layout()
	closed.emit()


func _select(key: int) -> void:
	if key != _current:
		_talks.set_draft(_current, _field.text)
		_current = key
		_write(_talks.draft(key))
	_refresh_counter()
	_tell_unread()
	_refresh_layout()


## A box closed again in the same frame stays closed: edit() would take the focus back.
func _edit_field() -> void:
	if _open:
		_field.edit()


func _focus_field() -> void:
	if _open:
		_field.edit()


## Replaces what the field holds.
func _write(text: String) -> void:
	_field.text = text
	_field.caret_column = text.length()
	_typed = text
	_refresh_counter()


## Cuts what was just typed or pasted to what still fits, at a whole emoji; what was there before stays.
func _on_text_changed(text: String) -> void:
	if _finding:
		_typed = text
		_find_fresh = true
		_refresh_finder()
		return
	var over := text.length() > ChatRules.MAX_LENGTH
	if over:
		var start := 0
		var shortest := mini(text.length(), _typed.length())
		while start < shortest and text[start] == _typed[start]:
			start += 1
		var after := 0
		while after < shortest - start and text[text.length() - 1 - after] == _typed[_typed.length() - 1 - after]:
			after += 1
		var added := text.substr(start, text.length() - start - after)
		var kept := ChatRules.fit(added, ChatRules.MAX_LENGTH - start - after)
		_field.text = text.left(start) + kept + text.right(after)
		_field.caret_column = start + kept.length()
	_typed = _field.text
	_refresh_counter()


## Puts `emoji` where the caret is, in the place of the selected text if there is any (the field keeps its selection
## while an emoji slot has the focus). An emoji that would not fit changes nothing.
func insert_emoji(emoji: String) -> void:
	if not _touch_enabled or _drawer != Drawer.EMOJI:
		_focus_field()
	if _field.has_ime_text():
		_field.apply_ime()
	var from := _field.get_selection_from_column() if _field.has_selection() else 0
	var to := _field.get_selection_to_column() if _field.has_selection() else 0
	if _field.text.length() - (to - from) + emoji.length() > ChatRules.MAX_LENGTH:
		return
	if to > from:
		_field.delete_text(from, to)
		_field.deselect()
		_field.caret_column = from
	_field.insert_text_at_caret(emoji)
	_on_text_changed(_field.text)


## Sends `line` at once where the field writes to; the draft stays.
func send_quick(line: String) -> void:
	if _unreachable(_current).is_empty():
		_submit(line)
	_drawer = Drawer.NONE
	_refresh_layout()
	_focus_field()


func _toggle_drawer(which: Drawer) -> void:
	set_finding(false)
	_drawer = Drawer.NONE if _drawer == which else which
	_refresh_layout()
	if _drawer == Drawer.NONE:
		_focus_field()
	elif _touch_enabled:
		if _field.has_ime_text():
			_field.apply_ime()
		_field.release_focus()


func _refresh_layout() -> void:
	if not is_node_ready():
		return
	var folded := is_folded()
	if _finding:
		_field.placeholder_text = FIND_PLACEHOLDER
	elif _touch_enabled:
		_field.placeholder_text = TOUCH_PLACEHOLDER
	else:
		_field.placeholder_text = ROOM_PLACEHOLDER if _current == ROOM else PRIVATE_PLACEHOLDER
	var left_in := _inset("left")
	var right_in := _inset("right")
	var bottom_in := _inset("bottom")
	var view_size := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(640.0, 360.0)
	var box_left := TOUCH_LEFT + left_in
	var max_right := view_size.x - right_in - TOUCH_LEFT
	var max_width := maxf(160.0, max_right - box_left)
	var box_w := minf(TOUCH_WIDTH, max_width)
	_emoji_drawer.columns = EMOJI_COLUMNS
	if _touch_enabled and _drawer == Drawer.EMOJI:
		var gap := float(_emoji_drawer.get_theme_constant(&"h_separation"))
		var padding := get_theme_stylebox(&"panel", &"OnlinePanel").get_minimum_size().x
		var full_width := EMOJI_COLUMNS * (TOUCH_BUTTON + gap) - gap + padding
		box_w = minf(full_width, max_width)
		_emoji_drawer.columns = clampi(floori((box_w - padding + gap) / (TOUCH_BUTTON + gap)), 1, EMOJI_COLUMNS)
	var prefix_cap := minf(PREFIX_MAX, maxf(32.0, box_w - 190.0)) if (_touch_enabled and _open) else PREFIX_MAX
	_refresh_prefix(prefix_cap)
	_send.visible = _touch_enabled and _open
	_send.custom_minimum_size = Vector2(TOUCH_BUTTON, TOUCH_BUTTON) if _touch_enabled else Vector2(56.0, 32.0)
	if _touch_enabled:
		_field.add_theme_constant_override(&"minimum_character_width", 1)
	elif _field.has_theme_constant_override(&"minimum_character_width"):
		_field.remove_theme_constant_override(&"minimum_character_width")
	theme_type_variation = &"HudChip" if folded else &"OnlinePanel"
	# On touch the Chat button opens the box, so the folded box has no key to show.
	_hint.visible = folded and not _touch_enabled
	var private := _talks.private_unread()
	_private_unread.text = PRIVATE_UNREAD_FORMAT % private
	_private_unread.visible = folded and private > 0
	_private_unread.custom_minimum_size = Vector2(TOUCH_BUTTON, TOUCH_BUTTON) if _touch_enabled else Vector2.ZERO
	_new_below.custom_minimum_size.y = TOUCH_BUTTON if _touch_enabled else 0.0
	_input_row.visible = not folded
	_refresh_drawer()
	_refresh_finder()
	# On touch the drawer takes the log's place: the phone's keyboard leaves no more room. The friends found always do,
	# so that five of them fit on the screen.
	_log.visible = _recent_left > 0.0 if folded else not (_finding or (_touch_enabled and _drawer != Drawer.NONE))
	var grow := float(TEXT_LARGE) / TEXT_NORMAL if _text_large else 1.0
	var folded_max_w := maxf(120.0, view_size.x - LEFT - left_in - right_in - LEFT)
	var folded_w := minf(RECENT_WIDTH, folded_max_w) if (_touch_enabled or left_in > 0.0 or right_in > 0.0) else RECENT_WIDTH
	_log.custom_minimum_size = Vector2(folded_w, roundf(RECENT_HEIGHT * grow)) if folded \
			else Vector2(0.0, TOUCH_LOG_HEIGHT if _touch_enabled else LOG_HEIGHT)
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE if folded else Control.MOUSE_FILTER_STOP
	_log.get_v_scroll_bar().modulate.a = 0.0 if folded else 1.0
	_new_below.visible = not folded and _below > 0
	_refresh_failed()
	var problem := _unreachable(_current)
	_status.text = problem
	_status.visible = not folded and not problem.is_empty() and not _finding
	# Nothing to show folded on touch: no empty chip either.
	self_modulate.a = 0.0 if folded and not _hint.visible and not _log.visible and not _private_unread.visible else 1.0
	if _touch_enabled and _open:
		anchor_top = 0.0
		anchor_bottom = 0.0
		grow_vertical = Control.GROW_DIRECTION_END
		custom_minimum_size.x = box_w
		offset_left = box_left
		offset_right = box_left + box_w
		_place_above_keyboard()
	else:
		anchor_top = 1.0
		anchor_bottom = 1.0
		grow_vertical = Control.GROW_DIRECTION_BEGIN
		custom_minimum_size.x = 0.0
		var pad_left := LEFT + left_in
		var pad_bottom := -(TOUCH_RECENT_BOTTOM if folded and _touch_enabled else 8.0) - bottom_in
		var open_w := minf(OPEN_WIDTH, folded_max_w)
		offset_left = pad_left
		offset_top = pad_bottom
		# Folded, the box is as wide as what it shows.
		offset_right = pad_left if folded else pad_left + open_w
		offset_bottom = pad_bottom
	_refresh_focus()


## Hangs the open box from the top edge; a keyboard or bottom safe inset that still reaches it takes its height from the log.
func _place_above_keyboard() -> void:
	var top_offset := TOUCH_TOP + _inset("top")
	offset_top = top_offset
	offset_bottom = top_offset
	var view_h := get_viewport().get_visible_rect().size.y if is_inside_tree() else 360.0
	var usable_bottom := view_h - _inset("bottom") - TOUCH_TOP
	var vk_px := _kb_height_px()
	var screen_h := float(DisplayServer.window_get_size().y)
	if vk_px > 0 and screen_h > 0.0:
		usable_bottom = minf(usable_bottom, view_h - float(vk_px) * view_h / screen_h - 6.0)
	if _log.visible:
		var rest := maxf(0.0, get_combined_minimum_size().y - _log.custom_minimum_size.y)
		_log.custom_minimum_size.y = clampf(floorf(usable_bottom - top_offset - rest), TOUCH_LOG_MIN, TOUCH_LOG_HEIGHT)
	elif _finder.visible and _finder_scroll != null and _finder_scroll.visible:
		var content_h := _finder_list.get_combined_minimum_size().y
		var rest := maxf(0.0, get_combined_minimum_size().y - _finder_scroll.custom_minimum_size.y)
		_finder_scroll.custom_minimum_size.y = clampf(floorf(usable_bottom - top_offset - rest), minf(TOUCH_LOG_MIN, content_h), content_h)
	else:
		return
	size.y = get_combined_minimum_size().y


## A room message; `unread` false for the player's own (it never counts as unread); `place` names where the speaker is
## when that is not where the player is; `peer_id` (0 for none) makes the name open that player's card.
func add_message(display_name: String, text: String, unread: bool = true, place: String = "", peer_id: int = 0) -> void:
	_add(ROOM, {"kind": &"room", "name": display_name, "place": place, "text": text, "peer": peer_id}, unread)


func add_system(text: String) -> void:
	_add(ROOM, {"kind": &"system", "name": ChatRules.SYSTEM_NAME, "text": text}, false)


## Another room: its lines and its draft go. The friends' stay.
func clear_log() -> void:
	_talks.clear_room()
	if _current == ROOM:
		_write("")
	_set_below(0)
	_redraw_log(true)
	_tell_unread()
	_refresh_layout()


## The log shown as plain text, one message per line (tests, previews).
func log_text() -> String:
	return _log.get_parsed_text()


## The lines the log shows: all of them open, the room's only on the closed box.
func _shown() -> Array[Dictionary]:
	return _talks.all_lines() if _open else _talks.lines(ROOM)


func _add(key: int, line: Dictionary, counts: bool) -> void:
	var drawn := _open or key == ROOM
	var had := not _shown().is_empty()
	var up := _open and had and not _at_bottom()
	var dropped := _talks.add(key, line)
	if counts and not _open:
		_talks.count_unread(key)
		_tell_unread()
	if key == ROOM:
		_recent_left = RECENT_SECONDS
	if drawn or dropped:
		if _waiting_drawn > 0 or dropped:
			_redraw_log(false)
		else:
			_draw_line(line, had)
		if up and drawn:
			_set_below(_below + 1)
	_refresh_layout()


## Draws the log again; scrolled up, the view stays where it was unless `to_end`.
func _redraw_log(to_end: bool) -> void:
	if not is_node_ready():
		return
	var bar := _log.get_v_scroll_bar()
	var keep := -1.0 if to_end or not _open or _at_bottom() else bar.value
	_log.clear()
	_log.scroll_following = keep < 0.0
	var first := true
	for line in _shown():
		_draw_line(line, not first)
		first = false
	_waiting_drawn = 0
	for entry in _waiting():
		var failed: bool = entry.state == ChatOutbox.State.FAILED
		if not first:
			_log.newline()
		first = false
		var text := str(entry.text)
		if int(entry.target) != ROOM:
			text = "%s: %s" % [PRIVATE_OUT_FORMAT % _talks.name_of(int(entry.target)), text]
		_log.push_color(get_theme_color(&"whisper_color" if failed else &"name_color", &"ChatLog"))
		_log.add_text((FAILED_FORMAT if failed else SENDING_FORMAT) % text)
		_log.pop()
		_waiting_drawn += 1
	if keep >= 0.0:
		_log.get_line_count()  # lays the text out, so that the bar reaches as far as before
		bar.value = keep
		_log.scroll_following = true


func _draw_line(line: Dictionary, new_line: bool) -> void:
	if new_line:
		_log.newline()
	match line.kind:
		&"room":
			var label: String = line.name if str(line.place).is_empty() else PLACE_FORMAT % [line.name, line.place]
			_log.push_color(get_theme_color(&"name_color", &"ChatLog"))
			if int(line.peer) != 0:
				_log.push_meta([int(line.peer), str(line.name)], RichTextLabel.META_UNDERLINE_ON_HOVER)
				_log.add_text(label)
				_log.pop()
				_log.add_text(": ")
			else:
				_log.add_text(label + ": ")
			_log.pop()
			_log.add_text(line.text)
		&"private":
			_log.push_color(get_theme_color(&"whisper_color", &"ChatLog"))
			_log.push_meta({"account": int(line.key)}, RichTextLabel.META_UNDERLINE_ON_HOVER)
			_log.add_text((PRIVATE_OUT_FORMAT if bool(line.outgoing) else PRIVATE_IN_FORMAT) % line.name)
			_log.pop()
			_log.add_text(": %s" % line.text)
			_log.pop()
		_:
			_log.push_color(get_theme_color(&"system_color", &"ChatLog"))
			_log.add_text("%s: %s" % [line.name, line.text])
			_log.pop()


## The messages still waiting for the server: the room's on the closed box, the friends' too once open.
func _waiting() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _outbox == null:
		return out
	for key in _talks.keys():
		if _open or key == ROOM:
			out.append_array(_outbox.entries(key))
	return out


func _on_outbox_changed() -> void:
	if not _waiting().is_empty() or _waiting_drawn > 0:
		_redraw_log(false)
		# A line that did not go through shows on the closed box for a while too.
		if not _open and _waiting_drawn > 0:
			_recent_left = RECENT_SECONDS
	_refresh_layout()


func _on_text_submitted(text: String) -> void:
	if _field.has_ime_text():
		_field.apply_ime()
		text = _field.text
	if _finding:
		_pick_found(_find_at)
		return
	if text.strip_edges().is_empty():
		close()
		return
	if not _unreachable(_current).is_empty():
		return
	_write("")
	_submit(text)


func _submit(text: String) -> void:
	scroll_to_end()
	if _current != ROOM:
		whisper_submitted.emit(_current, text)
	else:
		message_submitted.emit(text)


## Why nothing can be sent to conversation `key` now; "" when it can.
func _unreachable(key: int) -> String:
	if key == ROOM or _friends == null:
		return ""
	var friends: Dictionary = _friends
	if not friends.has(key):
		return NOT_FRIENDS
	return "" if bool(friends[key]) else OFFLINE_FORMAT % _talks.name_of(key)


## Where the field writes, inside a sentence: "phòng UIT", "riêng Lan".
func _target_phrase(key: int) -> String:
	var target := _talks.name_of(key)
	return target.left(1).to_lower() + target.substr(1) if key == ROOM else "riêng " + target


## The prefix before the field: where a line goes, or "Tới" while a friend is asked for. A press does what Tab does.
func _refresh_prefix(prefix_cap: float = PREFIX_MAX) -> void:
	var private := _current != ROOM and not _finding
	if _finding:
		_prefix.text = FIND_PREFIX
	else:
		_prefix.text = (PRIVATE_PREFIX_FORMAT if private else ROOM_PREFIX_FORMAT) % _talks.name_of(_current)
	_prefix.tooltip_text = FIND_TOOLTIP
	# A plain word under the keys; a button under a finger, which has no Tab.
	_prefix.flat = not _touch_enabled
	if _prefix is TouchHitButton:
		(_prefix as TouchHitButton).touch_hit_enabled = _touch_enabled
	var color := get_theme_color(&"whisper_color" if private or _finding else &"name_color", &"ChatLog")
	for state in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		_prefix.add_theme_color_override(state, color)
	# clip_text leaves the word out of the button's own size: as wide as the word, up to prefix_cap.
	var font := _prefix.get_theme_font(&"font")
	var wide := font.get_string_size(_prefix.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _prefix.get_theme_font_size(&"font_size")).x
	wide += _prefix.get_theme_stylebox(&"normal").get_minimum_size().x
	_prefix.custom_minimum_size = Vector2(minf(ceilf(wide), prefix_cap), TOUCH_TARGET if _touch_enabled else 0.0)


func _refresh_drawer() -> void:
	_emoji.set_pressed_no_signal(_drawer == Drawer.EMOJI)
	_quick.set_pressed_no_signal(_drawer == Drawer.QUICK)
	_emoji_drawer.visible = _drawer == Drawer.EMOJI
	_quick_drawer.visible = _drawer == Drawer.QUICK
	_quick_title.text = QUICK_FORMAT % _target_phrase(_current)
	var reachable := _unreachable(_current).is_empty()
	_emoji.custom_minimum_size = Vector2(TOUCH_BUTTON, TOUCH_BUTTON) if _touch_enabled else Vector2.ZERO
	_quick.custom_minimum_size = Vector2(TOUCH_BUTTON, TOUCH_TARGET) if _touch_enabled else Vector2.ZERO
	if _quick is TouchHitButton:
		(_quick as TouchHitButton).touch_hit_enabled = _touch_enabled
	for button: Button in _quick_row.get_children():
		button.custom_minimum_size = Vector2(TOUCH_BUTTON, TOUCH_BUTTON) if _touch_enabled else Vector2.ZERO
		button.disabled = not reachable
	for slot: Button in _emoji_drawer.get_children():
		slot.custom_minimum_size = Vector2(TOUCH_BUTTON, TOUCH_BUTTON) if _touch_enabled else EMOJI_SLOT
		slot.visible = not _touch_enabled or slot.get_index() < _emoji_drawer.columns * TOUCH_EMOJI_ROWS


func _refresh_failed() -> void:
	var first := _first_failed()
	_failed.visible = _open and not first.is_empty()
	if first.is_empty():
		return
	var reason := str(first.reason)
	_failed_label.text = FAILED_TEXT if reason.is_empty() else FAILED_REASON_FORMAT % reason
	_failed_label.tooltip_text = _failed_label.text
	for button: Button in [_retry, _drop]:
		button.custom_minimum_size = Vector2(TOUCH_BUTTON, TOUCH_BUTTON) if _touch_enabled else Vector2.ZERO


func _first_failed() -> Dictionary:
	for entry in _waiting():
		if entry.state == ChatOutbox.State.FAILED:
			return entry
	return {}


func _answer_failed(ask: Signal) -> void:
	var first := _first_failed()
	if not first.is_empty():
		ask.emit(int(first.id))
	_focus_field()


## Open, Tab and the arrows go round the box's own controls; closed, only the field can be clicked into. On touch the
## buttons never take the focus: the phone's keyboard would close and open again.
func _refresh_focus() -> void:
	var ring: Array[Control] = []
	ring.append_array([_new_below, _retry, _drop])
	ring.append_array(_emoji_drawer.get_children())
	ring.append_array(_quick_row.get_children())
	ring.append_array([_prefix, _field, _emoji, _quick, _send])
	for control in ring:
		if control != _field:
			control.focus_mode = Control.FOCUS_ALL if _open and not _touch_enabled else Control.FOCUS_NONE
	if not _open or not is_inside_tree():
		return
	var shown := ring.filter(func(control: Control) -> bool: return control.is_visible_in_tree())
	for i in shown.size():
		var control: Control = shown[i]
		var before := control.get_path_to(shown[posmod(i - 1, shown.size())])
		var after := control.get_path_to(shown[(i + 1) % shown.size()])
		control.focus_previous = before
		control.focus_next = after
		control.focus_neighbor_left = before
		control.focus_neighbor_top = before
		control.focus_neighbor_right = after
		control.focus_neighbor_bottom = after


## A speaker's name in a room line opens that player's card; a friend's in a private line writes to that friend.
## A finger drag scrolls the open log on touch: RichTextLabel itself scrolls with the wheel and its bar only.
func _on_log_gui_input(event: InputEvent) -> void:
	if not _touch_enabled or not _open:
		return
	if event is InputEventScreenTouch and event.is_pressed():
		_log_dragged = false
	elif event is InputEventScreenDrag:
		_log_dragged = true
		_log.get_v_scroll_bar().value -= (event as InputEventScreenDrag).relative.y
		_log.accept_event()


func _on_name_clicked(meta: Variant) -> void:
	if _touch_enabled and _log_dragged:
		return
	if meta is Dictionary:
		select(int((meta as Dictionary).account))
		return
	var who: Array = meta
	name_pressed.emit(int(who[0]), str(who[1]), get_global_mouse_position())


func _at_bottom() -> bool:
	var bar := _log.get_v_scroll_bar()
	return bar.value >= bar.max_value - bar.page - 1.0


## Scrolls the open log to its last line.
func scroll_to_end() -> void:
	var bar := _log.get_v_scroll_bar()
	bar.value = bar.max_value
	_set_below(0)


func _tell_unread() -> void:
	var room := _talks.unread(ROOM)
	var private := _talks.private_unread()
	if room != _unread_told:
		_unread_told = room
		if is_node_ready():
			_hint_label.text = UNREAD_FORMAT % room if room > 0 else HINT_TEXT
		unread_changed.emit(room)
	if private != _private_told:
		_private_told = private
		private_unread_changed.emit(private)


func _set_below(count: int) -> void:
	_below = count
	if is_node_ready():
		_new_below.text = NEW_BELOW_FORMAT % count
		_new_below.visible = _open and count > 0


## The folded box's button is as large as the key and the word in it.
func _fit_hint() -> void:
	_hint.custom_minimum_size = _hint_row.get_combined_minimum_size()


## The "N/120" count once the line is long, in the accent near the end.
func _refresh_counter() -> void:
	var length := _field.text.length()
	_counter.visible = length >= COUNT_FROM
	_counter.text = COUNT_FORMAT % [length, ChatRules.MAX_LENGTH]
	if length >= COUNT_WARN:
		_counter.add_theme_color_override(&"font_color", get_theme_color(&"whisper_color", &"ChatLog"))
	else:
		_counter.remove_theme_color_override(&"font_color")
