class_name RoomScreen
extends Control
## The room screen (Figma 15:548, G2b): shown after the client connects. Three cards (the shared room UIT, a private
## room by its code, a new private room) and the display name. It checks the name and code with RoomRules before
## asking, and shows the server's refusals. Emits requests only; GameShell passes them to the NetClient.
## Đăng xuất (top right) ends the remembered login (PD-088). Opened from inside a room (Đổi phòng), it also has Quay lại.
## Cài đặt beside them asks for the settings page over this screen (MENU-03).

signal join_requested(display_name: String, code: String)
signal create_requested(display_name: String, listed: bool)
signal logout_requested
## Quay lại: back to the room the player is still in.
signal back_requested
signal settings_requested

const GREETING := "Xin chào, %s"
const GREETING_EMPTY := "Xin chào!"
const ONLINE_FORMAT := "%d/%d người đang chơi"
const NOBODY := "Chưa có ai trong phòng"
const WAITING := "Đang vào phòng…"
const NAME_COUNT := 3

var _busy: bool = false
## The shared room's names (set_room_info), and the names known to be in the room last asked for: those of the shared
## room, none for a private one (the client does not know who is in it). A refused name one of them has is taken.
var _shared_names := PackedStringArray()
var _asked_names := PackedStringArray()

@onready var _greeting: Label = %Greeting
@onready var _count: Label = %OnlineCount
@onready var _names: Label = %OnlineNames
@onready var _bar: ProgressBar = %OnlineBar
@onready var _join_public: Button = %JoinPublic
@onready var _code_input: LineEdit = %CodeInput
@onready var _code_boxes: Array[Label] = [%Code1, %Code2, %Code3, %Code4, %Code5, %Code6]
@onready var _join_code: Button = %JoinCode
@onready var _private: Button = %Private
@onready var _listed: Button = %Listed
@onready var _create: Button = %Create
@onready var _name: LineEdit = %NameInput
@onready var _status: Label = %Status
@onready var _back: Button = %Back
@onready var _logout: Button = %Logout
@onready var _settings: Button = %Settings

var _touch_enabled: bool = false
var _compose_bar: TouchComposeBar


func _ready() -> void:
	hide()
	_name.max_length = RoomRules.NAME_MAX
	_name.text_changed.connect(_on_name_changed)
	_code_input.text_changed.connect(_on_code_changed)
	_join_public.pressed.connect(_on_join_public)
	_join_code.pressed.connect(_on_join_code)
	_create.pressed.connect(_on_create)
	_back.pressed.connect(back_requested.emit)
	_logout.pressed.connect(logout_requested.emit)
	_settings.pressed.connect(settings_requested.emit)
	_compose_bar = TouchUi.ensure_compose_bar(self)
	_compose_bar.bind_field(_code_input, {"action_text": "Vào", "bar_top": 8.0, "on_submit": func(_text: String) -> void: _on_join_code()})
	_compose_bar.bind_field(_name, {"action_text": "Xong", "bar_top": 8.0})
	set_room_info(0, PackedStringArray())
	_on_code_changed("")


## Adapts buttons and binds the top compose bar above the mobile virtual keyboard (Figma A07).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	if _compose_bar != null:
		_compose_bar.enabled = on
	var card_bottom := 248.0 if on else 215.0
	for card_name: String in ["CardPublic", "CardCode", "CardCreate"]:
		var card := get_node_or_null(card_name) as Control
		if card != null:
			card.offset_bottom = card_bottom
	var name_panel := get_node_or_null("NamePanel") as Control
	if name_panel != null:
		name_panel.offset_top = 256.0 if on else 239.0
		name_panel.offset_bottom = 320.0 if on else 291.0
	for target: Control in [_join_public, _join_code, _create, _private, _listed, _back, _settings, _logout, _name,
			_code_input.get_parent() as Control]:
		TouchUi.apply_min_height(target, on)
	var top_actions := get_node_or_null("TopActions") as Control
	if top_actions != null:
		top_actions.offset_bottom = 62.0 if on else 42.0


## `from_room`: the player is still in a room and may go back to it (Quay lại).
func open(display_name: String, from_room: bool = false) -> void:
	_back.visible = from_room
	_name.text = display_name
	_on_name_changed(display_name)
	_status.text = ""
	_set_busy(false)
	show()
	if _touch_enabled:
		if RoomRules.is_valid_name(display_name):
			_join_public.grab_focus()
	else:
		(_join_public if RoomRules.is_valid_name(display_name) else _name).grab_focus()


## Gives keyboard focus back before hiding: a name or code field that kept focus would keep the OS text input on, and
## the movement keys would go to it instead of the game.
func close() -> void:
	if _compose_bar != null:
		_compose_bar.dismiss(false)
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and is_ancestor_of(focused):
		focused.release_focus()
	hide()


## The shared room's player count and the first few names (from the server).
func set_room_info(count: int, names: PackedStringArray) -> void:
	_shared_names = names
	_count.text = ONLINE_FORMAT % [count, RoomRules.MAX_PLAYERS]
	var shown := Array(names).slice(0, NAME_COUNT)
	_names.text = NOBODY if names.is_empty() else ", ".join(shown) + ("…" if names.size() > NAME_COUNT else "")
	_bar.max_value = RoomRules.MAX_PLAYERS
	_bar.value = count


func show_refusal(reason: RoomRules.Refusal) -> void:
	_status.text = RoomRules.name_refusal_text(_name.text, _asked_names) if reason == RoomRules.Refusal.BAD_NAME else RoomRules.refusal_text(reason)
	_set_busy(false)


## The server did not answer the join in time (UI-02): the buttons, Quay lại too, come back with `text`.
func show_no_answer(text: String) -> void:
	_status.text = text
	_set_busy(false)


func code() -> String:
	return RoomRules.filter_code(_code_input.text)


func listed() -> bool:
	return _listed.button_pressed


func _on_name_changed(text: String) -> void:
	var name := RoomRules.clean_name(text)
	_greeting.text = GREETING % name if not name.is_empty() else GREETING_EMPTY


func _on_code_changed(text: String) -> void:
	var filtered := RoomRules.filter_code(text)
	if filtered != text:
		_code_input.text = filtered
		_code_input.caret_column = filtered.length()
	for i in _code_boxes.size():
		_code_boxes[i].text = filtered[i] if i < filtered.length() else ""


func _checked_name() -> String:
	var name := RoomRules.clean_name(_name.text)
	if not RoomRules.is_valid_name(name):
		show_refusal(RoomRules.Refusal.BAD_NAME)
		if not _touch_enabled:
			_name.grab_focus()
		return ""
	return name


func _on_join_public() -> void:
	var name := _checked_name()
	if not name.is_empty():
		_asked_names = _shared_names
		_set_busy(true)
		join_requested.emit(name, RoomRules.PUBLIC_CODE)


func _on_join_code() -> void:
	var name := _checked_name()
	if name.is_empty():
		return
	if not RoomRules.is_private_code(code()):
		show_refusal(RoomRules.Refusal.BAD_CODE)
		if not _touch_enabled:
			_code_input.grab_focus()
		return
	_asked_names = PackedStringArray()
	_set_busy(true)
	join_requested.emit(name, code())


func _on_create() -> void:
	var name := _checked_name()
	if not name.is_empty():
		_asked_names = PackedStringArray()
		_set_busy(true)
		create_requested.emit(name, listed())


## Waiting for the server's answer to a join or a new room. The request cannot be taken back, so Quay lại waits too:
## going back to the old room and then being moved out of it would be worse.
func is_busy() -> bool:
	return _busy


func _set_busy(busy: bool) -> void:
	_busy = busy
	for button: Button in [_join_public, _join_code, _create, _back]:
		button.disabled = busy
	if busy:
		_status.text = WAITING
