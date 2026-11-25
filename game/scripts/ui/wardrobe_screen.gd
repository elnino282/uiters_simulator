class_name WardrobeScreen
extends Control
## Thẻ SV & Tủ đồ (G5b, Figma 85:110 "11 · Thẻ SV & Tủ đồ", half scale): the first tab of the future menu (GDD #14).
## Only this tab works; the other four are disabled ("Sắp có") until G10. Left: the student card, whether the card
## (and its lanyard) was received, and the items received. Middle: the preview with turn buttons. Right: the
## wardrobe: top and bottom cyclers (the choosable clothes plus the ones the player owns, such as the UIT polo) and
## the accessories (an owned one is put on or taken off; a locked one shows its unlock hint). Hair and skin stay as
## created. Only a view: I (`toggle_bag`) asks to open (`open_requested`); the shell opens it with the player's data,
## Lưu emits `look_saved`, and Esc or I closes it (`closed`).

signal open_requested
signal look_saved(avatar_json: String)
signal closed
## Another tab of the menu was picked (G10): the shell closes this screen and opens that tab.
signal tab_requested(tab: int)

const CARD_RECEIVED := "Đã nhận · đeo dây"
const CARD_MISSING := "Chưa nhận · đến quầy tòa A"
const WORN := "Đang đội · nhấn để bỏ"
const PUT_ON := "Nhấn để đội"
const SOON := "Sắp có"
const WAITING := "Đang lưu…"
const PREVIEW_SCALE := 4
const PORTRAIT_SCALE := 3

@export var catalog: AvatarCatalog = preload("res://data/avatar/avatar_catalog.tres")
@export var majors: MajorList = preload("res://data/avatar/majors.tres")

## The look being edited, and the one the screen opened with (Hoàn tác).
var look := AvatarLook.new()
var _opened_look := AvatarLook.new()
## Avatar option IDs the player owns (locked options it may wear).
var _owned: Array[StringName] = []
var _turn: int = 0
var _touch_enabled: bool = false

@onready var _preview: Paperdoll = %Preview
@onready var _portrait: Paperdoll = %Portrait
@onready var _status: Label = %Status
@onready var _save: Button = %Save
@onready var _tabs: TabBar = %Tabs


func _ready() -> void:
	hide()
	_tabs.current_tab = 0
	_tabs.tab_changed.connect(func(tab: int) -> void:
		if tab != 0:
			_tabs.set_block_signals(true)
			_tabs.current_tab = 0
			_tabs.set_block_signals(false)
			tab_requested.emit(tab))
	(%RotateLeft as Button).pressed.connect(_rotate.bind(-1))
	(%RotateRight as Button).pressed.connect(_rotate.bind(1))
	(%TopPrev as Button).pressed.connect(cycle.bind(&"top", -1))
	(%TopNext as Button).pressed.connect(cycle.bind(&"top", 1))
	(%BottomPrev as Button).pressed.connect(cycle.bind(&"bottom", -1))
	(%BottomNext as Button).pressed.connect(cycle.bind(&"bottom", 1))
	(%Undo as Button).pressed.connect(undo)
	(%Close as Button).pressed.connect(close)
	_save.pressed.connect(_on_save)
	_portrait.set_process(false)
	(%PreviewStage as Control).resized.connect(_place_dolls)
	(%PortraitStage as Control).resized.connect(_place_dolls)


## Adapts close button, tab bar height, and wardrobe cyclers for touch screens (Figma A13).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	TouchUi.apply_close_button(get_node_or_null("CloseHint") as Control, get_node_or_null("%Close") as Button, on)
	if _tabs != null:
		_tabs.custom_minimum_size.y = 40.0 if on else 0.0
		_tabs.offset_top = 12.0 if on else 23.0
		_tabs.offset_bottom = 52.0
	for path: String in ["%RotateLeft", "%RotateRight"]:
		var btn := get_node_or_null(path) as Button
		if btn != null:
			btn.custom_minimum_size = Vector2(38, 30) if on else Vector2(32, 22)
	for path: String in ["%TopPrev", "%TopNext", "%BottomPrev", "%BottomNext"]:
		var btn := get_node_or_null(path) as Button
		if btn != null:
			btn.custom_minimum_size = Vector2(28, 30) if on else Vector2(22, 22)
	TouchUi.apply_min_height(%Undo, on, 36.0)
	TouchUi.apply_min_height(%Save, on, 36.0)


## While open, I and Esc close it before anything else sees them (the pause menu also listens to Esc).
func _input(event: InputEvent) -> void:
	if visible and not event.is_echo() and (event.is_action_pressed(&"toggle_bag") or event.is_action_pressed(&"pause")):
		get_viewport().set_input_as_handled()
		close()


## Closed, I asks the shell to open it (a focused text field, such as the chat, takes the key first).
func _unhandled_input(event: InputEvent) -> void:
	if not visible and not event.is_echo() and event.is_action_pressed(&"toggle_bag"):
		get_viewport().set_input_as_handled()
		open_requested.emit()


## Shows the screen for a player: its look, card details, whether it has the student card, and the items it owns
## (those with an avatar option unlock it here).
func open(current: AvatarLook, display_name: String, major: StringName, has_card: bool,
		owned_items: Array[ItemDefinition]) -> void:
	look = current.duplicate_look()
	_opened_look = current.duplicate_look()
	_owned.clear()
	for item in owned_items:
		if not item.avatar_option.is_empty():
			_owned.append(item.avatar_option)
	(%CardName as Label).text = display_name
	(%CardMajor as Label).text = majors.name_of(major)
	(%CardYear as Label).text = CharacterScreen.YEAR_TEXT
	(%CardStatus as Label).text = CARD_RECEIVED if has_card else CARD_MISSING
	_build_received(owned_items)
	_turn = 0
	_save.disabled = false
	_set_status("")
	_refresh()
	show()
	_save.grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func show_refusal(text: String) -> void:
	_save.disabled = false
	_set_status(text)


## The options `kind` (top, bottom) offers here: the choosable ones, then the locked ones the player owns.
func offered(kind: StringName) -> Array[AvatarOption]:
	var list := catalog.choosable(kind)
	for option in catalog.options(kind):
		if option.locked and _owned.has(option.id):
			list.append(option)
	return list


func cycle(kind: StringName, step: int) -> void:
	var options := offered(kind)
	var index := options.map(func(o: AvatarOption) -> StringName: return o.id).find(look.get_id(kind))
	look.set_id(kind, options[posmod(index + step, options.size())].id)
	_refresh()


## Puts on an owned accessory, or takes it off if it is worn. Locked ones do nothing.
func toggle_accessory(id: StringName) -> void:
	if not _owned.has(id):
		return
	look.set_id(&"accessory", &"" if look.get_id(&"accessory") == id else id)
	_refresh()


func undo() -> void:
	look = _opened_look.duplicate_look()
	_set_status("")
	_refresh()


## The direction the preview faces.
func facing() -> StringName:
	return CharacterScreen.TURN_ORDER[_turn]


func _rotate(step: int) -> void:
	_turn = posmod(_turn + step, CharacterScreen.TURN_ORDER.size())
	_preview.set_facing(facing())


func _on_save() -> void:
	_save.disabled = true
	_set_status(WAITING)
	look_saved.emit(look.to_json())


func _refresh() -> void:
	_preview.apply(look)
	_preview.set_facing(facing())
	_portrait.apply(look)
	for kind: StringName in [&"top", &"bottom"]:
		var option := catalog.find(kind, look.get_id(kind))
		(get_node("%" + String(kind).capitalize() + "Value") as Label).text = option.display_name if option != null else ""
	_build_accessories()


func _build_received(owned_items: Array[ItemDefinition]) -> void:
	var list := %Received as VBoxContainer
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	for item in owned_items:
		var option := _option(item.avatar_option)
		if option != null:
			list.add_child(_row(option.display_name, item.received_at))


func _build_accessories() -> void:
	var list := %Accessories as VBoxContainer
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	# Owned accessories first (Figma 85:110), each group in catalog order.
	var ordered := catalog.accessories.filter(func(o: AvatarOption) -> bool: return _owned.has(o.id))
	ordered.append_array(catalog.accessories.filter(func(o: AvatarOption) -> bool: return not _owned.has(o.id)))
	for option: AvatarOption in ordered:
		var owned := _owned.has(option.id)
		var hint := option.unlock_hint
		if owned:
			hint = WORN if look.get_id(&"accessory") == option.id else PUT_ON
		var button := Button.new()
		button.name = "Accessory_" + String(option.id)
		button.theme_type_variation = &"AvatarSlotButton"
		button.disabled = not owned
		button.custom_minimum_size = Vector2(0, 21)
		var row := _row(option.display_name, hint, owned)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		button.add_child(row)
		button.pressed.connect(toggle_accessory.bind(option.id))
		list.add_child(button)


## A slot row: a name on the left, a note on the right (dark when it is the player's own state, light for hints).
func _row(left: String, right: String, bright: bool = false) -> Control:
	var slot := PanelContainer.new()
	slot.theme_type_variation = &"AvatarSlot"
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_label := Label.new()
	name_label.name = "Name"
	name_label.text = left
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var note := Label.new()
	note.name = "Note"
	note.text = right
	if not bright:
		note.theme_type_variation = &"OnlineMeta"
	line.add_child(name_label)
	line.add_child(note)
	slot.add_child(line)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return slot


func _option(id: StringName) -> AvatarOption:
	for kind: StringName in AvatarCatalog.KINDS:
		var option := catalog.find(kind, id)
		if option != null:
			return option
	return null


## The preview's feet near the bottom of its box; the portrait's head in the middle of its box.
func _place_dolls() -> void:
	var stage := %PreviewStage as Control
	_preview.scale = Vector2.ONE * PREVIEW_SCALE
	_preview.position = Vector2(roundf(stage.size.x / 2.0), stage.size.y - 8.0 * PREVIEW_SCALE - 4.0)
	var portrait_stage := %PortraitStage as Control
	_portrait.scale = Vector2.ONE * PORTRAIT_SCALE
	_portrait.position = Vector2(roundf(portrait_stage.size.x / 2.0),
			roundf(portrait_stage.size.y / 2.0 + CharacterScreen.HEAD_CENTRE * PORTRAIT_SCALE))


func _set_status(text: String) -> void:
	_status.text = text
	_status.visible = not text.is_empty()
