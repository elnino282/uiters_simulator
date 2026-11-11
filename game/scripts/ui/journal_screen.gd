class_name JournalScreen
extends Control
## Sổ tay frame (UI_STYLE §6): two tabbed pages of slots and a progress bar. Only a view: whoever opens it pushes
## content through set_progress(), set_place() and set_entry(). The "Địa điểm" page is the album (PD-035): its slots
## are focusable and the card under them shows the focused one (picture, name, appearance, a fictional note).
## J (`toggle_journal`) opens and closes it and Esc closes it; it listens in _unhandled_key_input so it closes
## before the pause menu sees Esc.

signal closed

const UNKNOWN := "???"
const NOT_TAKEN := "Chưa chụp"
const FICTION_FORMAT := "(Hư cấu) %s"

@onready var _tabs: UiTabBar = %Tabs
@onready var _bar: UiProgressBar = %Progress
@onready var _percent: Label = %Percent
@onready var _close: UiMenuButton = %Close
@onready var _pages: Array[Control] = [%PlacesPage, %PeoplePage]
@onready var _grids: Array[GridContainer] = [%PlacesGrid, %PeopleGrid]
@onready var _card_image: TextureRect = %CardImage
@onready var _card_title: Label = %CardTitle
@onready var _card_appearance: Label = %CardAppearance
@onready var _card_note: Label = %CardNote

## What each album slot shows: {title, done, image, appearance, note}. Empty: undiscovered.
var _places: Array[Dictionary] = []
var _selected: int = 0


func _ready() -> void:
	hide()
	_tabs.tab_changed.connect(_show_page)
	_close.pressed.connect(close)
	for i in _grids[0].get_child_count():
		var slot := _grids[0].get_child(i) as JournalSlot
		slot.focus_mode = Control.FOCUS_ALL
		slot.focus_entered.connect(select_place.bind(i))
		_places.append({})
	_show_page(_tabs.current_tab)
	_show_card()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(&"toggle_journal"):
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
	_tabs.grab_focus()


func close() -> void:
	hide()
	closed.emit()


func set_progress(percent: int) -> void:
	_bar.percent = percent
	_percent.text = "%d%%" % _bar.percent


func set_entry(page: int, index: int, title: String, done: bool) -> void:
	(_grids[page].get_child(index) as JournalSlot).show_entry(title, done)


## One album slot. An undiscovered slot shows ??? whatever it is given.
func set_place(index: int, title: String, done: bool, image: Texture2D = null, appearance: String = "", note: String = "") -> void:
	_places[index] = {"title": title, "done": done, "image": image, "appearance": appearance, "note": note} if done else {}
	set_entry(0, index, title if done else UNKNOWN, done)
	if index == _selected:
		_show_card()


## Shows album slot `index` on the card (focusing a slot does this).
func select_place(index: int) -> void:
	_selected = index
	_show_card()


func selected_place() -> int:
	return _selected


func _show_card() -> void:
	var place := _places[_selected]
	var done: bool = place.get("done", false)
	_card_image.texture = place.get("image") if done else null
	_card_title.text = place.get("title", UNKNOWN) if done else UNKNOWN
	_card_appearance.text = place.get("appearance", "") if done else NOT_TAKEN
	var note: String = place.get("note", "")
	_card_note.text = FICTION_FORMAT % note if done and not note.is_empty() else ""


func _show_page(index: int) -> void:
	for i in _pages.size():
		_pages[i].visible = i == index
