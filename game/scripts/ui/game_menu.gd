class_name GameMenu
extends Control
## The Esc menu (G10, GDD #14, PD-057): six tabs: Thẻ SV · Tủ đồ · Bản đồ · Bạn bè · Sổ tay · Cài đặt. The first two are
## the pages of the WardrobeScreen and the third the level's map; both keep their own screens and show the same tab bar
## in the same place, so moving between tabs looks like one menu. This node is the tab bar plus the pages of the
## other three tabs, and, while the map is open, the bar over it with the exploration column beside it (Figma
## 60:54). It holds no mode itself: MenuWiring opens and closes the right screen for a tab. Esc opens the menu
## (first tab) while exploring and closes a page. While the menu is open with its whole bar, keys 1–6 (menu_tab_1…6)
## pick a tab as a click on the bar does (MENU-01); on a computer the bar shows each tab's key before its name.
## open_over() shows one page alone over a minigame (the Cài đặt of a match's pause, MENU-02): the bar shows only that
## tab, keys 1–6 do nothing, and the menu is drawn above the minigame host until it closes.

## CARD and WARDROBE are WardrobeScreen.Page, in its order.
enum Tab { CARD, WARDROBE, MAP, FRIENDS, NOTEBOOK, SETTINGS }

## The key of each tab, in Tab order (keys 1–6). Only read while the menu is open: the classroom's cl_answer_1…4 share
## the keys.
const TAB_ACTIONS: Array[StringName] = [&"menu_tab_1", &"menu_tab_2", &"menu_tab_3", &"menu_tab_4", &"menu_tab_5",
		&"menu_tab_6"]
## A tab's title with its key in front, on a computer.
const TAB_KEY_FORMAT := "%d %s"

## A tab was picked on the bar.
signal tab_requested(tab: Tab)
## Esc with nothing open: the shell opens the first tab if the player is exploring.
signal open_requested
## A page (Bạn bè, Sổ tay, Cài đặt) was closed.
signal closed
## Đóng while the bar is over the map: MenuWiring closes the map.
signal close_map_requested

## Says whether Esc may open the menu now (the shell: only while exploring).
var can_open: Callable = func() -> bool: return false
## True while the bar sits over the level's map instead of over one of this node's pages.
var over_map: bool = false
## True while open_over() or open(tab, true) shows one page alone; `_home_index` is where the menu sits among its
## siblings while it is drawn above a minigame (-1: in its own place).
var _alone: bool = false
var _home_index: int = -1
var _touch_enabled: bool = false
## The tabs' titles as the scene has them, without their keys.
var _titles: PackedStringArray = []

@onready var _tabs: TabBar = %Tabs
@onready var _overlay: Control = %Overlay
@onready var _pages: Dictionary[Tab, Control] = {Tab.FRIENDS: %Friends, Tab.NOTEBOOK: %Notebook, Tab.SETTINGS: %Settings}
@onready var _map_side: Control = %MapSide


func _ready() -> void:
	hide()
	_titles = tab_titles(_tabs)
	show_tab_keys(_tabs, _titles, not _touch_enabled)
	_tabs.tab_changed.connect(func(tab: int) -> void: tab_requested.emit(tab as Tab))
	_tabs.tab_selected.connect(_on_tab_selected)
	(%Close as Button).pressed.connect(_on_close_pressed)


## Adapts menu chrome (44x44 Close button, taller touch tabs) and inner pages for touch screens (A13–A17).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	TouchUi.apply_close_button(get_node_or_null("CloseHint") as Control, get_node_or_null("%Close") as Button, on)
	if _tabs != null:
		_tabs.custom_minimum_size.y = 44.0 if on else 0.0
		_tabs.offset_top = 8.0 if on else 23.0
		_tabs.offset_bottom = 52.0
		show_tab_keys(_tabs, _titles, not on)
	if _pages[Tab.SETTINGS].has_method(&"set_touch_enabled"):
		_pages[Tab.SETTINGS].call(&"set_touch_enabled", on)
	(_pages[Tab.NOTEBOOK] as NotebookPage).set_touch_enabled(on)
	if _pages[Tab.FRIENDS].has_method(&"set_touch_enabled"):
		_pages[Tab.FRIENDS].call(&"set_touch_enabled", on)


## The titles of `tabs` as they are now.
static func tab_titles(tabs: TabBar) -> PackedStringArray:
	var out: PackedStringArray = []
	for index in tabs.tab_count:
		out.append(tabs.get_tab_title(index))
	return out


## Gives the tabs of `tabs` the `titles`, with each tab's key in front when `with_keys` (a computer; not on touch).
static func show_tab_keys(tabs: TabBar, titles: PackedStringArray, with_keys: bool) -> void:
	for index in titles.size():
		tabs.set_tab_title(index, TAB_KEY_FORMAT % [index + 1, titles[index]] if with_keys else titles[index])


## The tab whose key `event` presses (menu_tab_1…6), or -1. None while a text field has the focus, so a digit typed
## there stays in it.
static func tab_key(event: InputEvent, viewport: Viewport) -> int:
	if event.is_echo():
		return -1
	var focused := viewport.gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		return -1
	for index in TAB_ACTIONS.size():
		if event.is_action_pressed(TAB_ACTIONS[index]):
			return index
	return -1


## TabBar also emits tab_selected when the player picks the current tab again.
func _on_tab_selected(tab: int) -> void:
	if tab == Tab.SETTINGS and _pages[Tab.SETTINGS].is_visible_in_tree():
		(_pages[Tab.SETTINGS] as SettingsPage).return_to_main()


func _on_close_pressed() -> void:
	if over_map:
		close_map_requested.emit()
	else:
		close()


func current_tab() -> Tab:
	return _tabs.current_tab as Tab


## Puts the bar back on the tab that is showing (a tab that could not open was picked).
func reselect_shown() -> void:
	if over_map:
		_select(Tab.MAP)
		return
	for key: Tab in _pages:
		if _pages[key].visible:
			_select(key)


## A red dot on a tab (G12d: new items in the wardrobe), or none.
func set_tab_dot(tab: Tab, on: bool) -> void:
	_tabs.set_tab_icon(tab, WardrobeScreen.NEW_DOT if on else null)


func page(tab: Tab) -> Control:
	return _pages.get(tab)


func map_side() -> MapSide:
	return _map_side as MapSide


## Opens the page of `tab` (Bạn bè, Sổ tay or Cài đặt); `alone` shows it alone (is_alone()) and hides the tab bar
## (Cài đặt over the online screens, MENU-03, where the other tabs have nothing to show).
func open(tab: Tab, alone: bool = false) -> void:
	over_map = false
	_select(tab)
	_tabs.visible = not alone
	if alone:
		_alone = true
	_overlay.show()
	_map_side.hide()
	for key: Tab in _pages:
		_pages[key].visible = key == tab
	show()


## Opens the page of `tab` alone over `above`, a sibling drawn after the menu (the minigame host): the bar shows only
## that tab, and close() puts the menu and its bar back.
func open_over(tab: Tab, above: Control) -> void:
	open(tab)
	_alone = true
	for key in _tabs.tab_count:
		_tabs.set_tab_hidden(key, key != tab)
	if _home_index < 0 and above.get_parent() == get_parent() and above.get_index() > get_index():
		_home_index = get_index()
		get_parent().move_child(self, above.get_index())


## True while open_over() or open(tab, true) shows a page alone (MenuPages keeps the account buttons out of it).
func is_alone() -> bool:
	return _alone


## Shows the bar (on Bản đồ) and the exploration column over the level's open map.
func show_over_map() -> void:
	over_map = true
	_select(Tab.MAP)
	_tabs.show()
	_overlay.hide()
	for key: Tab in _pages:
		_pages[key].hide()
	_map_side.show()
	show()


func close() -> void:
	if not visible:
		return
	hide()
	if _alone:
		_alone = false
		for key in _tabs.tab_count:
			_tabs.set_tab_hidden(key, false)
	if _home_index >= 0:
		get_parent().move_child(self, _home_index)
		_home_index = -1
	if not over_map:
		closed.emit()
	over_map = false


func _select(tab: Tab) -> void:
	_tabs.set_block_signals(true)
	_tabs.current_tab = tab
	_tabs.set_block_signals(false)


## Esc closes an open page before anything else sees it (over the map, the map closes itself). Keys 1–6 pick a tab;
## while a page shows alone they do nothing and go no further.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	var tab := tab_key(event, get_viewport())
	if tab >= 0:
		get_viewport().set_input_as_handled()
		if _alone:
			return
		if tab == current_tab():
			_on_tab_selected(tab)
		else:
			tab_requested.emit(tab as Tab)
		return
	if not over_map and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()


func _unhandled_input(event: InputEvent) -> void:
	if not visible and not event.is_echo() and event.is_action_pressed(&"pause") and can_open.call():
		get_viewport().set_input_as_handled()
		open_requested.emit()
