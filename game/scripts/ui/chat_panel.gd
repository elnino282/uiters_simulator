class_name ChatPanel
extends PanelContainer
## The chat box in the bottom-left corner (G2c, Figma 57:145): the latest room messages, the sender's name in the
## secondary colour and system lines in green, over an input field. `chat_open` (T or Enter) opens the field while
## `enabled`; Enter sends and keeps it open, Enter on an empty field or Esc closes it. Only a view: it emits
## `message_submitted` and shows what it is given. The shell holds MENU while it is open (PD-033), so typing never
## moves the player, and Esc closes the field before the pause menu sees it.
## Closed, the box folds to a thin line (owner, 2026-11-28: the HUD leaves the screen to the campus): the key that
## opens it (a click on it opens it too) with the number of unread messages, and above it the last lines for
## RECENT_SECONDS after one arrives. On touch it folds too, to those lines only: the touch HUD's Chat button opens it
## and carries the unread count (owner, 2026-12-01). Open, the log scrolls with the wheel; scrolled up, new lines
## below are counted on a "Xem N tin mới" line that scrolls back down. A speaker who is in another place than the
## player carries that place after the name ("Lan · Tòa A"). The text can be larger (chat settings).
## Private messages (P1-4): start_whisper() opens the box writing to one friend (a tag over the field says whom; a
## click on the tag goes back to the room's chat and keeps the box open; Esc or closing ends it too); private lines show in the palette's accent (UI_STYLE.md: no blue outside the student card),
## "Tới Lan: …" sent and "Lan (riêng): …" received (words, not arrows: the body font has no arrow glyphs).
## From COUNT_FROM characters a "N/120" count shows beside the field, in the accent from COUNT_WARN (UX audit
## 2026-12-02).

signal opened
signal closed
signal message_submitted(text: String)
signal whisper_submitted(account_id: int, text: String)
## The messages from other players that arrived while the box was not open (0 once it opens).
signal unread_changed(count: int)

## Messages kept in the log; older ones are dropped.
const MAX_MESSAGES := 50
const PLACEHOLDER_PC := "Nhấn Enter để chat…"
const PLACEHOLDER_TOUCH := "Chạm để chat…"
## How long the last lines stay on the folded box after a message.
const RECENT_SECONDS := 8.0
const LEFT := 8.0
const OPEN_WIDTH := 220.0
## The log's height open (six lines; three on touch, where the box sits above the keyboard), and folded (two lines).
const LOG_HEIGHT := 88.0
const TOUCH_LOG_HEIGHT := 52.0
const RECENT_HEIGHT := 32.0
## The folded log is as wide as the open one's.
const RECENT_WIDTH := 198.0
const HINT_TEXT := "Chat"
const UNREAD_FORMAT := "Chat · %d"
const NEW_BELOW_FORMAT := "Xem %d tin mới"
## The log's font size, normal and large (chat settings), and how much the folded lines grow with it.
const TEXT_NORMAL := 10
const TEXT_LARGE := 13
const PLACE_FORMAT := "%s · %s"
const WHISPER_TAG_FORMAT := "Nhắn riêng cho %s · bấm để về chat phòng"
const WHISPER_OUT_FORMAT := "Tới %s: "
const WHISPER_IN_FORMAT := "%s (riêng): "
const COUNT_FORMAT := "%d/%d"
const COUNT_FROM := 90
const COUNT_WARN := 110
## The log's scroll grabber while open: a thin bar in the secondary colour.
const GRABBER_COLOR := Color("987051")

## The shell turns it on while the player is in a room and exploring.
var enabled: bool = false
var _open: bool = false
var _messages: int = 0
var _touch_enabled: bool = false
var _recent_left: float = 0.0
var _unread: int = 0
var _text_large: bool = false
## The friend the field writes to (0: the room).
var _whisper_to: int = 0
## Lines added below the view while the player reads further up.
var _below: int = 0

@onready var _log: RichTextLabel = %Log
@onready var _field: LineEdit = %Input
@onready var _send: Button = %Send
@onready var _hint: Control = %Hint
@onready var _input_row: Control = %InputRow
@onready var _hint_label: Label = %HintLabel
@onready var _new_below: Label = %NewBelow
@onready var _whisper_tag: Label = %WhisperTag
@onready var _counter: Label = %Counter


func _ready() -> void:
	_field.max_length = ChatRules.MAX_LENGTH
	_field.text_submitted.connect(_on_text_submitted)
	_field.text_changed.connect(func(_text: String) -> void: _refresh_counter())
	_whisper_tag.gui_input.connect(_on_whisper_tag_input)
	_send.pressed.connect(func() -> void:
		_on_text_submitted(_field.text))
	# A click on the field opens the chat like the key does, so the shell takes the controls.
	_field.focus_entered.connect(func() -> void:
		if not _open:
			open())
	_hint.gui_input.connect(_on_hint_input)
	_new_below.gui_input.connect(_on_new_below_input)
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
	_refresh_touch_layout()


## Adapts placeholder, inline Send button, and upper-half keyboard-safe placement on touch (Figma A08/A12).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	if is_node_ready():
		_refresh_touch_layout()


func _process(delta: float) -> void:
	if _touch_enabled and _open:
		_place_above_keyboard()
	if _recent_left > 0.0:
		_recent_left -= delta
		if _recent_left <= 0.0:
			_refresh_touch_layout()


## Folded to its thin line: closed (on touch too).
func is_folded() -> bool:
	return not _open


## Opens the box writing to the friend `account_id` (P1-4) until it closes.
func start_whisper(account_id: int, display_name: String) -> void:
	_whisper_to = account_id
	_whisper_tag.text = WHISPER_TAG_FORMAT % display_name
	if _open:
		_refresh_touch_layout()
	else:
		open()


func whisper_target() -> int:
	return _whisper_to


## Back to the room's chat; the box stays open.
func end_whisper() -> void:
	_whisper_to = 0
	_refresh_touch_layout()
	if _open:
		_field.grab_focus()


## A private line: the player's own to `display_name` (`outgoing`), or one from `display_name`.
func add_whisper(display_name: String, text: String, outgoing: bool) -> void:
	if not outgoing and not _open:
		_set_unread(_unread + 1)
	_new_line()
	_log.push_color(get_theme_color(&"whisper_color", &"ChatLog"))
	_log.add_text((WHISPER_OUT_FORMAT if outgoing else WHISPER_IN_FORMAT) % display_name + text)
	_log.pop()


## Larger chat text (chat settings).
func set_text_large(on: bool) -> void:
	_text_large = on
	if is_node_ready():
		_log.add_theme_font_size_override(&"normal_font_size", TEXT_LARGE if on else TEXT_NORMAL)
		_refresh_touch_layout()


func is_text_large() -> bool:
	return _text_large


func unread() -> int:
	return _unread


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
		close()
		return
	var tapped := event is InputEventScreenTouch and event.is_pressed()
	var clicked := event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and event.is_pressed()
	if tapped or clicked:
		var pos: Vector2 = (event as InputEventScreenTouch).position if tapped else (event as InputEventMouseButton).position
		var local := get_global_transform_with_canvas().affine_inverse() * pos
		if not Rect2(Vector2.ZERO, size).has_point(local):
			close()


func is_open() -> bool:
	return _open


func open() -> void:
	if _open:
		return
	_open = true
	_set_unread(0)
	_field.grab_focus()
	# Opened by a key (T, Enter), the field has focus but the Web build's text input (IME) only starts when the field
	# starts editing after that key's event: edit() on the next frame starts it (a click starts it by itself).
	_field.edit.call_deferred()
	_refresh_touch_layout()
	opened.emit()


## Closes the field and gives the keyboard back (an IME keeps keys away from the game while a field has focus).
func close() -> void:
	if not _open:
		return
	_open = false
	_whisper_to = 0
	_set_below(0)
	_field.clear()
	_refresh_counter()
	_field.release_focus()
	_recent_left = RECENT_SECONDS if _messages > 0 else 0.0
	_refresh_touch_layout()
	closed.emit()


func _refresh_touch_layout() -> void:
	_field.placeholder_text = PLACEHOLDER_TOUCH if _touch_enabled else PLACEHOLDER_PC
	_send.visible = _touch_enabled and _open
	var folded := is_folded()
	theme_type_variation = &"HudChip" if folded else &"OnlinePanel"
	# On touch the Chat button opens the box, so the folded box has no key to show.
	_hint.visible = folded and not _touch_enabled
	_input_row.visible = not folded
	_log.visible = not folded or _recent_left > 0.0
	var grow := float(TEXT_LARGE) / TEXT_NORMAL if _text_large else 1.0
	_log.custom_minimum_size = Vector2(RECENT_WIDTH, roundf(RECENT_HEIGHT * grow)) if folded \
			else Vector2(0.0, TOUCH_LOG_HEIGHT if _touch_enabled else LOG_HEIGHT)
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE if folded else Control.MOUSE_FILTER_STOP
	_log.get_v_scroll_bar().modulate.a = 0.0 if folded else 1.0
	_new_below.visible = not folded and _below > 0
	_whisper_tag.visible = not folded and _whisper_to != 0
	# Nothing to show folded on touch: no empty chip either.
	self_modulate.a = 0.0 if folded and not _hint.visible and not _log.visible else 1.0
	if _touch_enabled and _open:
		anchor_top = 0.0
		anchor_bottom = 0.0
		grow_vertical = Control.GROW_DIRECTION_END
		offset_left = 10.0
		offset_right = 310.0
		_place_above_keyboard()
	else:
		anchor_top = 1.0
		anchor_bottom = 1.0
		grow_vertical = Control.GROW_DIRECTION_BEGIN
		offset_left = LEFT
		offset_top = -8.0
		# Folded, the box is as wide as what it shows.
		offset_right = LEFT if folded else LEFT + OPEN_WIDTH
		offset_bottom = -8.0


func _place_above_keyboard() -> void:
	var top := 64.0
	var bottom := 172.0
	var vk_px := DisplayServer.virtual_keyboard_get_height() if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) else 0
	if vk_px > 0:
		var win_size := get_viewport().get_visible_rect().size
		var screen_h := float(DisplayServer.window_get_size().y)
		if screen_h > 0.0:
			var vk_game_top := win_size.y - (float(vk_px) * win_size.y / screen_h)
			bottom = minf(bottom, maxf(116.0, vk_game_top - 6.0))
			top = minf(top, maxf(8.0, bottom - 108.0))
	offset_top = roundf(top)
	offset_bottom = roundf(bottom)


## A player's message; `unread` false for the player's own (it never counts as unread); `place` names where the
## speaker is when that is not where the player is.
func add_message(display_name: String, text: String, unread: bool = true, place: String = "") -> void:
	if unread and not _open:
		_set_unread(_unread + 1)
	_new_line()
	_log.push_color(get_theme_color(&"name_color", &"ChatLog"))
	_log.add_text((PLACE_FORMAT % [display_name, place] if not place.is_empty() else display_name) + ": ")
	_log.pop()
	_log.add_text(text)


func add_system(text: String) -> void:
	_new_line()
	_log.push_color(get_theme_color(&"system_color", &"ChatLog"))
	_log.add_text(ChatRules.SYSTEM_NAME + ": " + text)
	_log.pop()


func clear_log() -> void:
	_log.clear()
	_messages = 0
	_set_unread(0)
	_set_below(0)


## The log as plain text, one message per line (tests, previews).
func log_text() -> String:
	return _log.get_parsed_text()


func _new_line() -> void:
	if _open and _messages > 0 and not _at_bottom():
		_set_below(_below + 1)
	_recent_left = RECENT_SECONDS
	if is_node_ready() and not _log.visible:
		_refresh_touch_layout()
	if _messages >= MAX_MESSAGES:
		_log.remove_paragraph(0)
		_messages -= 1
	if _messages > 0:
		_log.newline()
	_messages += 1


func _on_text_submitted(text: String) -> void:
	if text.strip_edges().is_empty():
		close()
		return
	if _whisper_to != 0:
		whisper_submitted.emit(_whisper_to, text)
	else:
		message_submitted.emit(text)
	_field.clear()
	_refresh_counter()


func _at_bottom() -> bool:
	var bar := _log.get_v_scroll_bar()
	return bar.value >= bar.max_value - bar.page - 1.0


## Scrolls the open log to its last line.
func scroll_to_end() -> void:
	var bar := _log.get_v_scroll_bar()
	bar.value = bar.max_value
	_set_below(0)


func _set_unread(count: int) -> void:
	if count == _unread:
		return
	_unread = count
	if is_node_ready():
		_hint_label.text = UNREAD_FORMAT % count if count > 0 else HINT_TEXT
	unread_changed.emit(count)


func _set_below(count: int) -> void:
	_below = count
	if is_node_ready():
		_new_below.text = NEW_BELOW_FORMAT % count
		_new_below.visible = _open and count > 0


func _on_hint_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and enabled and visible:
		_hint.accept_event()
		open()


func _on_whisper_tag_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	var tap := event as InputEventScreenTouch
	if (click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT) or (tap != null and tap.pressed):
		_whisper_tag.accept_event()
		end_whisper()


## The "N/120" count once the line is long, in the accent near the end.
func _refresh_counter() -> void:
	var length := _field.text.length()
	_counter.visible = length >= COUNT_FROM
	_counter.text = COUNT_FORMAT % [length, ChatRules.MAX_LENGTH]
	if length >= COUNT_WARN:
		_counter.add_theme_color_override(&"font_color", get_theme_color(&"whisper_color", &"ChatLog"))
	else:
		_counter.remove_theme_color_override(&"font_color")


func _on_new_below_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_new_below.accept_event()
		scroll_to_end()
