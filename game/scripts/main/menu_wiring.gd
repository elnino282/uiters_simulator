class_name MenuWiring
extends RefCounted
## The Esc menu's tabs across their screens (G10, PD-057), created by the shell. The six tabs live in three places:
## Thẻ SV and Tủ đồ are the pages of the WardrobeScreen, Bản đồ the level's own map (it keeps its M key and MAP mode),
## and Bạn bè, Sổ tay and Cài đặt are pages of GameMenu, which also shows the tab bar over the open map. open(tab)
## closes whatever is open and opens the screen of that tab, so the player moves between tabs as in one menu. Esc while
## exploring opens the first tab, I opens Tủ đồ. The pages hold the MENU mode; nothing pauses the game. Inside a
## building Bản đồ is the campus map lent by the cached campus (LevelHost.away_map). Bản đồ that cannot open (a level
## with no map at all, or before the gate) says why in a toast and leaves the open tab as it is. Pointing at a
## place in the map's column (or moving the keyboard focus to it) rings it on the map.

## Where the level's map is drawn while the menu's bar is over it: under the tab bar, left of the exploration column.
const MAP_PANEL := Rect2(25, 52, 395, 300)
## The places of the map's column: the map marks the ones that are no building of its own.
const PLACES: ExplorationPlaces = preload("res://data/exploration/places.tres")

var modes: ModeController
var menu: GameMenu
var wardrobe: WardrobeScreen
var toast: Toast
## Opens the wardrobe with the player's look (the shell's own function); a no-argument Callable.
var open_wardrobe: Callable
## Fills the page of a tab just before it shows: (tab) -> void.
var fill_page: Callable
var _map: CampusPixelMap
var _holds_menu: bool = false


func _init(mode_controller: ModeController, game_menu: GameMenu, wardrobe_screen: WardrobeScreen, hud_toast: Toast) -> void:
	modes = mode_controller
	menu = game_menu
	wardrobe = wardrobe_screen
	toast = hud_toast
	menu.can_open = modes.is_exploring
	menu.open_requested.connect(open.bind(GameMenu.Tab.CARD))
	menu.tab_requested.connect(open)
	menu.closed.connect(_on_page_closed)
	menu.close_map_requested.connect(func() -> void:
		if _map != null and is_instance_valid(_map):
			_map.hide())
	menu.map_side().place_focused.connect(func(place_name: String) -> void:
		if _map != null and is_instance_valid(_map):
			_map.set_highlighted_label(place_name))
	wardrobe.open_requested.connect(func() -> void:
		if modes.is_exploring():
			open(GameMenu.Tab.WARDROBE))
	wardrobe.tab_requested.connect(func(tab: int) -> void: open(tab as GameMenu.Tab))


## Where each of `places` is in the level, by its name in the menu's list: the anchors of the level's own location
## triggers (the ones that record the visit), so the map marks a place where the player finds it.
static func place_positions(places: ExplorationPlaces, locations: CampusLocations) -> Dictionary[String, Vector2]:
	var out: Dictionary[String, Vector2] = {}
	for child in locations.get_children():
		var location: CampusLocation = child.get(&"location")
		if child is Node2D and location != null and places.names.has(location.location_id):
			out[places.names[location.location_id]] = (child as Node2D).global_position
	return out


## The level's map, or `away_map` where the level has none (indoors: the cached campus's), joins the menu: it is drawn
## under the tab bar, and the bar shows while it is open.
func bind_level(level: LevelFacade, away_map: CampusPixelMap = null) -> void:
	if _map != null and is_instance_valid(_map) and _map.visibility_changed.is_connected(_on_map_visibility):
		_map.visibility_changed.disconnect(_on_map_visibility)
	_map = level.campus_map if level.campus_map != null else away_map
	if level.campus_map != null and level.locations != null:
		level.campus_map.set_places(place_positions(PLACES, level.locations))
	if _map != null:
		_place_map()
		_map.visibility_changed.connect(_on_map_visibility)
		if not menu.item_rect_changed.is_connected(_place_map):
			menu.item_rect_changed.connect(_place_map)


## The map is drawn in the view, the menu in the 640x360 stage in its middle (PD-069): the panel moves with the menu.
func _place_map() -> void:
	if _map != null and is_instance_valid(_map):
		_map.set_panel(Rect2(MAP_PANEL.position + menu.global_position, MAP_PANEL.size))


## Closes what is open and opens the screen of `tab`. False if that tab cannot open now.
func open(tab: GameMenu.Tab) -> bool:
	if tab == GameMenu.Tab.MAP and (_map == null or _map.locked):
		# Checked before anything closes: the tab that is open stays open (UX audit 2026-12-02).
		toast.show_message(Toast.MAP_INDOORS if _map == null else Toast.MAP_LOCKED)
		if menu.visible:
			menu.reselect_shown()
		return false
	close()
	if not modes.is_exploring():
		return false
	match tab:
		GameMenu.Tab.CARD, GameMenu.Tab.WARDROBE:
			wardrobe.page = WardrobeScreen.Page.CARD if tab == GameMenu.Tab.CARD else WardrobeScreen.Page.WARDROBE
			open_wardrobe.call()
			return wardrobe.visible
		GameMenu.Tab.MAP:
			_map.set_highlighted_label("")
			_map.show()
			return _map.visible
	if not modes.request(ModeController.Mode.MENU):
		return false
	_holds_menu = true
	if fill_page.is_valid():
		fill_page.call(tab)
	menu.open(tab)
	return true


## The page of `tab` alone over the online screens (Cài đặt from the login or room screen, MENU-03): those screens
## keep the controls, so it takes no mode, and the tab bar is hidden. The page is alone, so Cài đặt has no account
## buttons (the room screen has its own Đăng xuất). Closing it shows the screen under it again.
func open_over_screens(tab: GameMenu.Tab) -> void:
	menu.open(tab, true)
	if fill_page.is_valid():
		fill_page.call(tab)


## Closes the menu, whichever tab is open.
func close() -> void:
	if wardrobe.visible:
		wardrobe.close()
	if _map != null and is_instance_valid(_map) and _map.visible:
		_map.hide()
	menu.close()


func is_open() -> bool:
	return wardrobe.visible or menu.visible


func _on_page_closed() -> void:
	if _holds_menu:
		_holds_menu = false
		modes.release(ModeController.Mode.MENU)


func _on_map_visibility() -> void:
	if _map.visible:
		if fill_page.is_valid():
			fill_page.call(GameMenu.Tab.MAP)
		menu.show_over_map()
	elif menu.over_map:
		menu.close()
