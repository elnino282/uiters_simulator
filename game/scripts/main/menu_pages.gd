class_name MenuPages
extends RefCounted
## What the Esc menu's pages show (G10), split from the shell: when a tab opens, fill() gives its page the numbers
## it needs (the quest and its steps, the places visited, the minigames' bests, the saved settings). Cài đặt's
## buttons: Hiệu chỉnh opens the piano's calibration over the menu and saves its result on this device; Đăng xuất
## leaves the room and goes back to the title screen; Đổi phòng opens the room screen (PD-088). The exploration share
## also goes to the HUD's clock panel. Cài đặt in a match's pause opens the page alone over the match
## (open_settings_over, MENU-02); closing it gives the keyboard back to the pause.

## Đăng xuất was pressed (twice).
signal logout_requested
## Đăng xuất mọi nơi was pressed (twice).
signal logout_everywhere_requested
## Xóa tài khoản was pressed (twice).
signal account_deletion_requested
signal switch_room_requested

const CALIBRATION := preload("res://scenes/minigames/piano/piano_calibration.tscn")

var gameplay: GameplayRoot
var menu: GameMenu
var clock_panel: ClockPanel
var basketball: BasketballWiring
var piano: PianoWiring
var settings_path: String
var places: ExplorationPlaces = preload("res://data/exploration/places.tres")
var catalog: AvatarCatalog = preload("res://data/avatar/avatar_catalog.tres")
## The account's display name (the shell sets it), the player's versus rating (-1: unknown) and the names of the
## friends in the room (FriendsWiring sets them, and fills the Bạn bè page).
var display_name: String = ""
var elo: int = -1
var friends_in_room := PackedStringArray()
## True while the player is in a room online (Cài đặt then offers Đổi phòng).
var in_room: bool = false
## The level the player is in (the shell sets it): Đi nhanh does not offer a place in it online (QuickTravel.can_go),
## and offers nothing online before the polo step (QuickTravel.unlocked).
var level_id: StringName = &""
var friends: FriendsWiring
## The room's ĐRL and today's challenges for Sổ tay (the shell sets them; either may be null).
var drl: DrlWiring
## The stars against the computer, for Sổ tay: () → [[game, how many of nine]] (MinigamesWiring.stars).
var stars: Callable
var daily: DailyWiring
var _calibration: PianoCalibration
## What had the keyboard when Cài đặt opened over a match (the pause's Cài đặt); it gets it back when the page closes.
var _back_focus: Control


func _init(root: GameplayRoot, game_menu: GameMenu, clock: ClockPanel, basketball_wiring: BasketballWiring,
		piano_wiring: PianoWiring, local_settings_path: String) -> void:
	gameplay = root
	menu = game_menu
	clock_panel = clock
	basketball = basketball_wiring
	piano = piano_wiring
	settings_path = local_settings_path
	var page := menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	page.logout_requested.connect(logout_requested.emit)
	page.logout_everywhere_requested.connect(logout_everywhere_requested.emit)
	page.account_deletion_requested.connect(account_deletion_requested.emit)
	page.switch_room_requested.connect(switch_room_requested.emit)
	page.calibrate_requested.connect(_calibrate)
	menu.closed.connect(_on_menu_closed)
	basketball.versus.rating_received.connect(func(rating: int) -> void: elo = rating)
	SettingsPage.apply_saved(LocalSettings.new(settings_path))


## The share of the campus explored, for the HUD.
func refresh_explored() -> void:
	clock_panel.show_explored(places.percent(gameplay.state.visited))


## Fills the page of `tab` (MenuWiring calls it just before the page shows).
func fill(tab: GameMenu.Tab) -> void:
	match tab:
		GameMenu.Tab.MAP:
			menu.map_side().show_explored(places, gameplay.state.visited)
			menu.map_side().show_friends(friends_in_room)
			var rows: Array = []
			if QuickTravel.unlocked(gameplay.quest_tracker, in_room):
				rows = QuickTravel.ORDER.map(func(id: StringName) -> Array:
					var blocked := "" if QuickTravel.can_go(id, level_id, in_room) else MapSide.HERE
					if in_room and not QuickTravel.is_known(id, gameplay.state.visited):
						blocked = MapSide.WALK_FIRST
					return [id, QuickTravel.name_of(id), blocked])
			menu.map_side().show_travel(rows)
		GameMenu.Tab.FRIENDS:
			friends.open()
		GameMenu.Tab.NOTEBOOK:
			var page := menu.page(tab) as NotebookPage
			_fill_quest(page)
			page.show_explored(places, gameplay.state.visited)
			var owned := 0
			for option in catalog.accessories:
				for item_id in gameplay.state.items:
					var item := gameplay.inventory.definition(item_id)
					if item != null and item.avatar_option == option.id:
						owned += 1
			page.show_records(basketball.best_points, piano.best_letter(), elo, owned, catalog.accessories.size(),
					drl.state if drl != null else {})
			if stars.is_valid():
				page.show_stars(stars.call())
			basketball.versus.request_rating()
		GameMenu.Tab.SETTINGS:
			var page := menu.page(tab) as SettingsPage
			page.open(LocalSettings.new(settings_path), display_name, in_room, menu.is_alone())
			page.focus_default()


## Cài đặt over a minigame (a match's pause, MENU-02): the page alone, drawn above `host`, without the account's
## buttons. The match goes on under it as its pause says (stopped against the computer, running online).
func open_settings_over(host: Control) -> void:
	_back_focus = menu.get_viewport().gui_get_focus_owner()
	menu.open_over(GameMenu.Tab.SETTINGS, host)
	fill(GameMenu.Tab.SETTINGS)


## The first quest that is still running, with its steps; once all are done, today's challenges, or else the last
## quest.
func _fill_quest(page: NotebookPage) -> void:
	var tracker := gameplay.quest_tracker
	var shown: QuestDefinition = null
	for quest in tracker.quests():
		shown = quest
		if tracker.current_objective(quest) != null:
			break
	if (shown == null or tracker.current_objective(shown) == null) and daily != null and not daily.challenges.is_empty():
		page.show_daily(daily.challenges, daily.challenges.map(func(row: Dictionary) -> StringName:
			var target := ReturnWiring.target_of(str(row.get("game", "")))
			return target if target != &"" and QuickTravel.unlocked(tracker, in_room) and QuickTravel.can_go(target, level_id, in_room) else &""))
		return
	if shown == null:
		page.show_quest("", [])
		return
	var current := tracker.current_objective(shown)
	var index := shown.objectives.find(current) if current != null else shown.objectives.size()
	var steps: Array = []
	for step in shown.objectives.size():
		steps.append([shown.objectives[step].description, signi(step - index)])
	page.show_quest(shown.title, steps)


func _calibrate() -> void:
	if _calibration == null:
		_calibration = CALIBRATION.instantiate() as PianoCalibration
		menu.add_child(_calibration)
		_calibration.saved.connect(func(offset: int) -> void:
			LocalSettings.new(settings_path).set_piano_offset_ms(offset)
			_calibration.close()
			fill(GameMenu.Tab.SETTINGS))
		_calibration.cancelled.connect(func() -> void:
			_calibration.close()
			fill(GameMenu.Tab.SETTINGS))
	_calibration.set_touch_enabled(TouchSettings.is_enabled(LocalSettings.new(settings_path)))
	_calibration.open(LocalSettings.new(settings_path).piano_offset_ms())


func _on_menu_closed() -> void:
	if _back_focus != null and is_instance_valid(_back_focus) and _back_focus.is_visible_in_tree():
		_back_focus.grab_focus()
	_back_focus = null
