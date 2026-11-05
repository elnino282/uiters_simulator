class_name JournalScreen
extends Control
## Sổ tay frame (UI_STYLE §6): two tabbed pages of slots and a progress bar. Only a view for now: whoever
## opens it pushes content through set_progress() and set_entry(); JournalSystem does not exist yet.

signal closed

@onready var _tabs: UiTabBar = %Tabs
@onready var _bar: UiProgressBar = %Progress
@onready var _percent: Label = %Percent
@onready var _close: UiMenuButton = %Close
@onready var _pages: Array[Control] = [%PlacesPage, %PeoplePage]
@onready var _grids: Array[GridContainer] = [%PlacesGrid, %PeopleGrid]


func _ready() -> void:
	hide()
	_tabs.tab_changed.connect(_show_page)
	_close.pressed.connect(close)
	_show_page(_tabs.current_tab)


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


func _show_page(index: int) -> void:
	for i in _pages.size():
		_pages[i].visible = i == index
