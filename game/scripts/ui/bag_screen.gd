class_name BagScreen
extends Control
## Túi đồ (CHAPTER_1 step 6, PD-034): the key items on the left, the chosen one's name, description and action on
## the right. Only a view: whoever opens it pushes the rows through set_items() and listens to wear_requested.
## I (`toggle_bag`) opens and closes it and Esc closes it; it listens in _unhandled_key_input so it closes before
## the pause menu sees Esc. Items have no icons yet (the bag shows names only).

signal closed
signal wear_requested(item_id: StringName)

const WEAR := "Mặc"
const WORN := "Đang mặc"
const EMPTY := "Túi đang trống"
const ITEM_BUTTON_SIZE := Vector2(240, 24)

## One dictionary per owned item: {id, name, description, wearable, worn}.
var _rows: Array[Dictionary] = []
var _selected: int = 0

@onready var _items: VBoxContainer = %Items
@onready var _name: Label = %ItemName
@onready var _description: Label = %Description
@onready var _action: UiMenuButton = %Action
@onready var _close: UiMenuButton = %Close


func _ready() -> void:
	hide()
	_close.pressed.connect(close)
	_action.pressed.connect(_on_action_pressed)
	_show_selected()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(&"toggle_bag"):
		get_viewport().set_input_as_handled()
		if visible:
			close()
		else:
			open()
	elif visible and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()


func open() -> void:
	show()
	if _items.get_child_count() > 0:
		(_items.get_child(_selected) as Control).grab_focus()
	else:
		_close.grab_focus()


func close() -> void:
	hide()
	closed.emit()


func set_items(rows: Array[Dictionary]) -> void:
	var same_items := rows.size() == _rows.size()
	for i in mini(rows.size(), _rows.size()):
		same_items = same_items and rows[i]["id"] == _rows[i]["id"]
	_rows = rows
	_selected = clampi(_selected, 0, maxi(rows.size() - 1, 0))
	if not same_items:
		_rebuild_buttons()
	_show_selected()


## Shows item `index` on the right (focusing its button does this).
func select(index: int) -> void:
	_selected = index
	_show_selected()


func selected_item() -> StringName:
	return _rows[_selected]["id"] if _selected < _rows.size() else &""


func _rebuild_buttons() -> void:
	for child in _items.get_children():
		_items.remove_child(child)
		child.queue_free()
	for i in _rows.size():
		var button := UiMenuButton.new()
		button.text = _rows[i]["name"]
		button.custom_minimum_size = ITEM_BUTTON_SIZE
		button.focus_entered.connect(select.bind(i))
		button.pressed.connect(_on_item_pressed.bind(i))
		_items.add_child(button)


func _on_item_pressed(index: int) -> void:
	select(index)
	if _action.visible and not _action.disabled:
		_action.grab_focus()


func _on_action_pressed() -> void:
	if _selected < _rows.size():
		wear_requested.emit(_rows[_selected]["id"])


func _show_selected() -> void:
	if _rows.is_empty():
		_name.text = EMPTY
		_description.text = ""
		_action.hide()
		return
	var row := _rows[_selected]
	_name.text = row["name"]
	_description.text = row["description"]
	_action.visible = row["wearable"]
	_action.text = WORN if row["worn"] else WEAR
	_action.disabled = row["worn"]
