class_name ChatPanel
extends PanelContainer
## The chat box in the bottom-left corner (G2c, Figma 57:145): the latest room messages, the sender's name in the
## secondary colour and system lines in green, over an input field. `chat_open` (T or Enter) opens the field while
## `enabled`; Enter sends and keeps it open, Enter on an empty field or Esc closes it. Only a view: it emits
## `message_submitted` and shows what it is given. The shell holds MENU while it is open (PD-033), so typing never
## moves the player, and Esc closes the field before the pause menu sees it.
## Closed, with a keyboard, the box folds to a thin line (owner, 2026-11-28: the HUD leaves the screen to the campus):
## the key that opens it, and above it the last lines for RECENT_SECONDS after one arrives. On touch the box keeps
## its field, which is what a finger taps to open it.

signal opened
signal closed
signal message_submitted(text: String)

## Messages kept in the log; older ones are dropped.
const MAX_MESSAGES := 50
const PLACEHOLDER_PC := "Nhấn Enter để chat…"
const PLACEHOLDER_TOUCH := "Chạm để chat…"
## How long the last lines stay on the folded box after a message.
const RECENT_SECONDS := 8.0
const LEFT := 8.0
const OPEN_WIDTH := 220.0
## The log's height open, and folded (two lines).
const LOG_HEIGHT := 52.0
const RECENT_HEIGHT := 32.0
## The folded log is as wide as the open one's.
const RECENT_WIDTH := 198.0

## The shell turns it on while the player is in a room and exploring.
var enabled: bool = false
var _open: bool = false
var _messages: int = 0
var _touch_enabled: bool = false
var _recent_left: float = 0.0

@onready var _log: RichTextLabel = %Log
@onready var _field: LineEdit = %Input
@onready var _send: Button = %Send
@onready var _hint: Control = %Hint
@onready var _input_row: Control = %InputRow


func _ready() -> void:
	_field.max_length = ChatRules.MAX_LENGTH
	_field.text_submitted.connect(_on_text_submitted)
	_send.pressed.connect(func() -> void:
		_on_text_submitted(_field.text))
	# A click on the field opens the chat like the key does, so the shell takes the controls.
	_field.focus_entered.connect(func() -> void:
		if not _open:
			open())
	_log.get_v_scroll_bar().modulate.a = 0.0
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


## Folded to its thin line: closed, and not on a touch screen.
func is_folded() -> bool:
	return not _open and not _touch_enabled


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
	_field.grab_focus()
	_refresh_touch_layout()
	opened.emit()


## Closes the field and gives the keyboard back (an IME keeps keys away from the game while a field has focus).
func close() -> void:
	if not _open:
		return
	_open = false
	_field.clear()
	_field.release_focus()
	_recent_left = RECENT_SECONDS if _messages > 0 else 0.0
	_refresh_touch_layout()
	closed.emit()


func _refresh_touch_layout() -> void:
	_field.placeholder_text = PLACEHOLDER_TOUCH if _touch_enabled else PLACEHOLDER_PC
	_send.visible = _touch_enabled and _open
	var folded := is_folded()
	theme_type_variation = &"HudChip" if folded else &"OnlinePanel"
	_hint.visible = folded
	_input_row.visible = not folded
	_log.visible = not folded or _recent_left > 0.0
	_log.custom_minimum_size = Vector2(RECENT_WIDTH, RECENT_HEIGHT) if folded else Vector2(0.0, LOG_HEIGHT)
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


func add_message(display_name: String, text: String) -> void:
	_new_line()
	_log.push_color(get_theme_color(&"name_color", &"ChatLog"))
	_log.add_text(display_name + ": ")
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


## The log as plain text, one message per line (tests, previews).
func log_text() -> String:
	return _log.get_parsed_text()


func _new_line() -> void:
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
	message_submitted.emit(text)
	_field.clear()
