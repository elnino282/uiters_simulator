extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/game_menu_test.gd
## G10, PD-057: the Esc menu in the shell (it replaces the pause flow: nothing pauses the online game). Esc while
## exploring opens the first tab (Thẻ SV) and Esc closes it; the bar's six tabs move between the wardrobe,
## the level's map (drawn under the bar, with the exploration column and the bar on Bản đồ), Bạn bè, Sổ tay and Cài
## đặt, one open at a time, each holding the controls; M opens the map tab directly and I the first tab. A locked
## map answers with the notice. Esc does not open the menu during a dialogue or a minigame. Sổ tay shows the quest's
## steps, the places and the bests; visiting a place raises the exploration share (HUD, map column, notebook, and
## the progress JSON). Cài đặt reads, applies and saves the volumes on this device, restores the defaults, calibrates
## and logs out. The HUD's clock shows Việt Nam's date, time and period (WallClock). Keys 1–6 pick a tab while the menu
## is open and do nothing while it is closed; the bar shows them on a computer, not on touch (MENU-01).

const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_game_menu_settings.cfg"
const GUIDE := &"npc_student_binh"

var game: GameShell
var gameplay: GameplayRoot
var menu: GameMenu
var wardrobe: WardrobeScreen
var map: CampusPixelMap


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	_test_wall_clock()
	game = (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	current_scene = game
	await ticks(3)
	gameplay = game.gameplay
	menu = game.game_menu
	wardrobe = game.wardrobe_screen
	map = game.level_host.facade().campus_map
	await _test_esc_and_tabs()
	await _test_map_tab()
	await _test_tab_keys()
	await _test_not_in_other_modes()
	await _test_exploration_and_notebook()
	await _test_settings()
	await _test_settings_layout()
	await _test_settings_reselect()
	await _test_net_stats()
	await _test_clock_panel()
	check(not paused, "Nothing ever paused the game")
	game.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _test_wall_clock() -> void:
	# 2026-11-16 17:00:00 UTC is Tuesday 2026-11-17 00:00 in Việt Nam.
	var midnight := 1794848400
	var now := WallClock.vn_now(midnight)
	check(int(now.day) == 17 and int(now.month) == 11 and int(now.hour) == 0 and int(now.weekday) == 2, "Việt Nam is seven hours ahead of UTC")
	check_eq(WallClock.date_line(midnight + 14 * 3600 + 5 * 60), "T3 17/11 · 14:05", "The date line")
	var periods := {0: "Đêm", 4: "Đêm", 5: "Sáng", 10: "Sáng", 11: "Trưa", 13: "Chiều", 17: "Chiều", 18: "Tối", 21: "Tối", 22: "Đêm"}
	for hour: int in periods:
		check_eq(WallClock.period_of(hour), periods[hour], "%d h is %s" % [hour, periods[hour]])


## A real key press and release (the map listens to keys, not to bare actions).
func _tap_key(keycode: Key, shift: bool = false) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = keycode
		key.keycode = keycode
		key.shift_pressed = shift
		key.pressed = pressed
		Input.parse_input_event(key)
		await ticks(1)


func _texts(node: Node) -> Array:
	return node.find_children("*", "Label", true, false).map(func(label: Node) -> String: return (label as Label).text)


func _tabs(bar_owner: Node) -> TabBar:
	return bar_owner.get_node("%Tabs") as TabBar


func _test_esc_and_tabs() -> void:
	check(not (game.get_node("HUD/PauseMenu") as PauseMenu).listens, "The pause menu is out of the flow")
	await tap_action(&"pause")
	check(wardrobe.visible and not menu.visible and gameplay.modes.current() == ModeController.Mode.MENU, "Esc opens the menu")
	check(wardrobe.page == WardrobeScreen.Page.CARD and _tabs(wardrobe).current_tab == GameMenu.Tab.CARD, "on Thẻ SV")
	check(not paused, "without pausing the game")
	check_eq(_tabs(wardrobe).get_global_rect(), _tabs(menu).get_rect(), "Both screens have the tab bar in the same place")
	await tap_action(&"pause")
	check(not wardrobe.visible and gameplay.modes.is_exploring(), "Esc closes it")
	await tap_action(&"toggle_bag")
	check(wardrobe.visible and wardrobe.page == WardrobeScreen.Page.WARDROBE and _tabs(wardrobe).current_tab == GameMenu.Tab.WARDROBE, "I opens Tủ đồ")
	_tabs(wardrobe).current_tab = GameMenu.Tab.CARD
	await ticks(2)
	check(wardrobe.visible and wardrobe.page == WardrobeScreen.Page.CARD and (wardrobe.find_child("CardPage", true, false) as Control).visible,
			"Picking Thẻ SV turns the page without leaving the screen")
	_tabs(wardrobe).current_tab = GameMenu.Tab.NOTEBOOK
	await ticks(2)
	check(not wardrobe.visible and menu.visible and menu.current_tab() == GameMenu.Tab.NOTEBOOK and (menu.page(GameMenu.Tab.NOTEBOOK) as Control).visible, "Picking Sổ tay on the bar switches to its page")
	check_eq(gameplay.modes.current(), ModeController.Mode.MENU, "which holds the controls")
	check_eq(range(6).map(func(i: int) -> String: return _tabs(menu).get_tab_title(i)), ["1 Thẻ SV", "2 Tủ đồ", "3 Bản đồ", "4 Bạn bè", "5 Sổ tay", "6 Cài đặt"], "The six tabs, each with its key on a computer")
	check_eq(range(6).map(func(i: int) -> String: return _tabs(wardrobe).get_tab_title(i)), range(6).map(func(i: int) -> String: return _tabs(menu).get_tab_title(i)), "the same on both bars")
	_tabs(menu).current_tab = GameMenu.Tab.SETTINGS
	await ticks(2)
	check((menu.page(GameMenu.Tab.SETTINGS) as Control).visible and not (menu.page(GameMenu.Tab.NOTEBOOK) as Control).visible, "Cài đặt replaces it: one page at a time")
	_tabs(menu).current_tab = GameMenu.Tab.FRIENDS
	await ticks(2)
	check((menu.page(GameMenu.Tab.FRIENDS) as Control).visible, "Bạn bè has its page")
	_tabs(menu).current_tab = GameMenu.Tab.WARDROBE
	await ticks(2)
	check(wardrobe.visible and not menu.visible, "Tủ đồ goes back to the wardrobe")
	_tabs(wardrobe).current_tab = GameMenu.Tab.SETTINGS
	await ticks(2)
	await tap_action(&"pause")
	check(not menu.visible and gameplay.modes.is_exploring(), "Esc closes a page and gives the controls back")
	var before := gameplay.player.global_position
	await tap_action(&"move_right")
	await ticks(4)
	check(gameplay.player.global_position != before or gameplay.modes.is_exploring(), "The player can walk again")


func _test_map_tab() -> void:
	gameplay.state.set_flag(&"map_unlocked")
	gameplay.guidance.refresh()
	check(not map.locked, "(the map is unlocked for this test)")
	await _tap_key(KEY_M)
	check(map.visible and gameplay.modes.current() == ModeController.Mode.MAP, "M opens the map directly")
	check(menu.visible and menu.over_map and menu.current_tab() == GameMenu.Tab.MAP, "with the menu's bar on Bản đồ over it")
	check((menu.get_node("%MapSide") as Control).visible and not (menu.get_node("%Overlay") as Control).visible, "and the exploration column beside it")
	check_eq(map.panel, MenuWiring.MAP_PANEL, "The map is drawn under the tab bar")
	check(MenuWiring.MAP_PANEL.end.x <= (menu.get_node("%MapSide") as Control).position.x, "left of the column")
	_tabs(menu).current_tab = GameMenu.Tab.NOTEBOOK
	await ticks(2)
	check(not map.visible and menu.visible and not menu.over_map and gameplay.modes.current() == ModeController.Mode.MENU, "From the map the bar goes to another tab")
	_tabs(menu).current_tab = GameMenu.Tab.MAP
	await ticks(2)
	check(map.visible and menu.over_map and gameplay.modes.current() == ModeController.Mode.MAP, "and back to the map")
	_check_map_tags("in the menu's frame")
	var spot := map.play_spot_marker_position(0)
	check(map.hover_at(spot) == 0 and not map.hovered_spot_name().is_empty(), "Pointing at a play spot names it (%s)" % map.hovered_spot_name())
	check(map.hover_at(spot + Vector2(40, 40)) == -1 and map.hovered_spot_name().is_empty(), "and the name goes away off it")
	var toa_a: Control = null
	for row in menu.map_side().place_rows():
		if ((row.get_child(0)) as Label).text == "Tòa A":
			toa_a = row
	check(toa_a != null, "The column lists Tòa A")
	if toa_a != null:
		toa_a.mouse_entered.emit()
		check_eq(map.highlighted_label(), "Tòa A", "Pointing at a place rings its building on the map")
		toa_a.mouse_exited.emit()
		check_eq(map.highlighted_label(), "", "and leaving it clears the ring")
	# Every place of the column is marked on the map: a building's or a gate's tag, or the place's own spot.
	for row in menu.map_side().place_rows():
		var place := (row.get_child(0) as Label).text
		row.mouse_entered.emit()
		check_eq(map.highlighted_label(), place, "Pointing at %s marks it on the map" % place)
		row.mouse_exited.emit()
	for place: String in ["Sân bóng rổ", "Nhà xe"]:
		map.set_highlighted_label(place)
		check(map.place_marker_position() != Vector2.INF and map.tag_area().grow(8).has_point(map.place_marker_position()), "%s has no tag: its spot is ringed, on the map (%s)" % [place, map.place_marker_position()])
	map.set_highlighted_label("Cổng A")
	check(map.place_marker_position() == Vector2.INF and map.highlighted_label() == "Cổng A", "Cổng A rings the gate's own tag")
	map.set_highlighted_label("")
	# The keyboard reaches the places: Tab to the first, the arrows along the list, Enter as a click.
	var rows := menu.map_side().place_rows()
	var named := record(menu.map_side().place_focused)
	await tap_action(&"ui_focus_next")
	check(rows[0].has_focus() and map.highlighted_label() == (rows[0].get_child(0) as Label).text, "Tab goes to the first place and marks it")
	await tap_action(&"ui_down")
	check(rows[2].has_focus() and map.highlighted_label() == (rows[2].get_child(0) as Label).text, "Down goes to the one below (two to a line)")
	await tap_action(&"ui_focus_next")
	check(rows[3].has_focus() and map.highlighted_label() == (rows[3].get_child(0) as Label).text, "and Tab to the next")
	named.clear()
	await tap_action(&"ui_accept")
	check_eq(named, [[(rows[3].get_child(0) as Label).text]], "Enter does what a click does")
	rows[3].release_focus()
	check_eq(map.highlighted_label(), "", "Leaving the row clears the mark")
	var canteen := menu.map_side().place_rows().any(func(row: Control) -> bool: return (row.get_child(0) as Label).text == "Canteen")
	check(canteen, "The column calls building_03 Canteen, as the map does")
	(menu.get_node("%Close") as Button).pressed.emit()
	await ticks(2)
	check(not map.visible and not menu.visible and gameplay.modes.is_exploring(), "Đóng over the map closes the map and the bar")
	game.menu.open(GameMenu.Tab.MAP)
	await ticks(2)
	map.set_panel(CampusPixelMap.PANEL)
	_check_map_tags("in the full frame")
	map.set_panel(MenuWiring.MAP_PANEL)
	await _tap_key(KEY_ESCAPE)
	check(not map.visible and not menu.visible and gameplay.modes.is_exploring(), "Esc closes the map and the bar")
	# A level with no map at all (no cached campus to lend one): Bản đồ says so and the open tab stays (UX audit 2026-12-02).
	var indoors := LevelFacade.new()
	game.menu.bind_level(indoors)
	check(game.menu.open(GameMenu.Tab.SETTINGS), "Cài đặt opens indoors")
	_tabs(menu).current_tab = GameMenu.Tab.MAP
	await ticks(2)
	check(menu.visible and menu.current_tab() == GameMenu.Tab.SETTINGS, "Bản đồ indoors keeps the menu open on its tab")
	check(game.toast.current() == Toast.MAP_INDOORS or game.toast._queue.has(Toast.MAP_INDOORS), "and says to go outside")
	game.menu.close()
	game.menu.bind_level(game.level_host.facade())
	indoors.free()
	map.set_locked(true)
	var shown := record(game.toast.visibility_changed)
	check(not game.menu.open(GameMenu.Tab.MAP) and not map.visible and not menu.visible, "A locked map does not open from the bar")
	check(not shown.is_empty() or game.toast.visible, "and the notice says so")
	map.set_locked(false)


## Every name tag on the open map sits inside the frame, overlaps no other one and leaves the "Bạn" tag clear.
func _check_map_tags(where: String) -> void:
	var rects := map.label_rects()
	check_eq(rects.size(), map.label_count(), "Every name has a tag " + where)
	var area := map.tag_area()
	var outside := rects.filter(func(r: Rect2) -> bool: return not area.encloses(r))
	check(outside.is_empty(), "All name tags stay inside the frame %s (%s)" % [where, outside])
	var overlaps := 0
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]):
				overlaps += 1
	check_eq(overlaps, 0, "No two name tags overlap " + where)
	var pin := map.pin_rect()
	check(pin.has_area() and not rects.any(func(r: Rect2) -> bool: return r.intersects(pin)), "No name tag is under the Bạn tag " + where)


## MENU-01: keys 1–6 move between the tabs as clicks on the bar do, only while the menu is open.
func _test_tab_keys() -> void:
	check(gameplay.modes.is_exploring() and not menu.visible and not wardrobe.visible, "(exploring, the menu closed)")
	await _tap_key(KEY_6)
	await _tap_key(KEY_2)
	check(not menu.visible and not wardrobe.visible and gameplay.modes.is_exploring(), "With the menu closed 6 and 2 do nothing")
	await _tap_key(KEY_ESCAPE)
	await _tap_key(KEY_2)
	check(wardrobe.visible and wardrobe.page == WardrobeScreen.Page.WARDROBE and _tabs(wardrobe).current_tab == GameMenu.Tab.WARDROBE, "2 turns the wardrobe to Tủ đồ")
	await _tap_key(KEY_1)
	check(wardrobe.visible and wardrobe.page == WardrobeScreen.Page.CARD, "1 back to Thẻ SV")
	await _tap_key(KEY_5)
	check(not wardrobe.visible and menu.visible and menu.current_tab() == GameMenu.Tab.NOTEBOOK and (menu.page(GameMenu.Tab.NOTEBOOK) as Control).visible, "5 opens Sổ tay from the wardrobe")
	await tap_action(&"menu_tab_6")
	check((menu.page(GameMenu.Tab.SETTINGS) as Control).visible and menu.current_tab() == GameMenu.Tab.SETTINGS, "menu_tab_6 shows Cài đặt")
	check_eq(gameplay.modes.current(), ModeController.Mode.MENU, "which holds the controls")
	await _tap_key(KEY_4)
	check((menu.page(GameMenu.Tab.FRIENDS) as Control).visible and not (menu.page(GameMenu.Tab.SETTINGS) as Control).visible, "4 shows Bạn bè")
	await _tap_key(KEY_5)
	check((menu.page(GameMenu.Tab.NOTEBOOK) as Control).visible and not (menu.page(GameMenu.Tab.FRIENDS) as Control).visible,
			"and 5 goes on from there: Bạn bè does not open with the focus in its name field")
	await _tap_key(KEY_4)
	var friend_name := menu.page(GameMenu.Tab.FRIENDS).find_child("FriendName", true, false) as LineEdit
	friend_name.grab_focus()
	await tap_action(&"menu_tab_6")
	check((menu.page(GameMenu.Tab.FRIENDS) as Control).visible, "A digit typed in the friend's name field stays there")
	friend_name.release_focus()
	await _tap_key(KEY_3)
	check(map.visible and menu.over_map and menu.current_tab() == GameMenu.Tab.MAP and gameplay.modes.current() == ModeController.Mode.MAP, "3 opens the map with the bar over it")
	await _tap_key(KEY_6)
	check(not map.visible and (menu.page(GameMenu.Tab.SETTINGS) as Control).visible, "and 6 goes from the map to Cài đặt")
	await _tap_key(KEY_ESCAPE)
	check(not menu.visible and gameplay.modes.is_exploring(), "Esc closes it")
	# Keyboard only, from walking to Đăng xuất: Esc, 6, Shift+Tab (the page's last control), Enter (it asks once more).
	await _tap_key(KEY_ESCAPE)
	await _tap_key(KEY_6)
	await _tap_key(KEY_TAB, true)
	var logout := menu.page(GameMenu.Tab.SETTINGS).get_node("%Logout") as Button
	check(logout.has_focus(), "Shift+Tab on Cài đặt reaches Đăng xuất (focus on %s)" % root.gui_get_focus_owner())
	await _tap_key(KEY_ENTER)
	check_eq(logout.text, SettingsPage.LOGOUT_CONFIRM, "Enter presses it: four keys from walking")
	logout.release_focus()
	await _tap_key(KEY_ESCAPE)
	check(not menu.visible and gameplay.modes.is_exploring(), "(closed again)")
	# On touch the bar shows the names only.
	game.game_menu.set_touch_enabled(true)
	wardrobe.set_touch_enabled(true)
	check_eq(GameMenu.tab_titles(_tabs(menu)), PackedStringArray(["Thẻ SV", "Tủ đồ", "Bản đồ", "Bạn bè", "Sổ tay", "Cài đặt"]), "On touch the tabs have no keys")
	check_eq(GameMenu.tab_titles(_tabs(wardrobe)), GameMenu.tab_titles(_tabs(menu)), "on both bars")
	game.game_menu.set_touch_enabled(false)
	wardrobe.set_touch_enabled(false)
	check_eq(_tabs(wardrobe).get_tab_title(5), "6 Cài đặt", "and they come back off touch")


func _test_not_in_other_modes() -> void:
	var npc: Node2D = null
	for candidate in gameplay.npcs.get_children():
		if candidate.get(&"definition") != null and (candidate.get(&"definition") as NPCDefinition).npc_id == GUIDE:
			npc = candidate
	if npc != null:
		gameplay.player.global_position = npc.global_position + Vector2(0, 14)
		await ticks(8)
		await tap_action(&"interact")
		await ticks(2)
	if gameplay.modes.current() == ModeController.Mode.DIALOGUE:
		await tap_action(&"pause")
		check(not wardrobe.visible and not menu.visible and gameplay.modes.current() == ModeController.Mode.DIALOGUE, "Esc does not open the menu during a dialogue")
		for step in 12:
			if gameplay.modes.is_exploring():
				break
			await tap_action(&"interact")
			await ticks(30)
	check(gameplay.modes.is_exploring(), "(the dialogue is over)")
	check(game.minigames.basketball.open(&"loc_basketball_court_1"), "A minigame opens")
	await _tap_key(KEY_M)
	check(not map.visible and not menu.visible, "M does nothing in a minigame")
	await tap_action(&"pause")
	check(not game.minigames.basketball.is_open() and not wardrobe.visible and not menu.visible, "Esc there belongs to the minigame, not to the menu")


func _test_exploration_and_notebook() -> void:
	var places: ExplorationPlaces = load("res://data/exploration/places.tres")
	check(places.names.size() >= 8 and places.has(&"loc_toa_b_door") and not places.has(&"loc_nowhere"), "The exploration list names the campus places")
	var facade := game.level_host.facade()
	for id: StringName in places.names:
		check(facade.locations.get_location_ids().has(id) or id == &"loc_toa_a_lobby", "%s is a location of the game" % id)
	var before := places.percent(gameplay.state.visited)
	var events := record(gameplay.quest_event)
	gameplay._on_location_entered(&"loc_nha_an_door")
	check(gameplay.state.visited.has(&"loc_nha_an_door") and places.percent(gameplay.state.visited) > before, "A first visit raises the exploration share")
	check(events.has([QuestTracker.VISITED, &"loc_nha_an_door"]), "and is reported to the server")
	gameplay._on_location_entered(&"loc_nha_an_door")
	check_eq(events.count([QuestTracker.VISITED, &"loc_nha_an_door"]), 1, "A second visit is not")
	var copy := GameState.new()
	copy.apply_progress_json(gameplay.state.to_progress_json())
	check(copy.visited.has(&"loc_nha_an_door"), "Visited places are in the progress")
	check(str(game.clock_panel.get_node("%Status").get(&"text")).ends_with("Khám phá %d%%" % places.percent(gameplay.state.visited)), "The HUD shows the share")

	check(game.menu.open(GameMenu.Tab.NOTEBOOK), "Sổ tay opens")
	var page := menu.page(GameMenu.Tab.NOTEBOOK) as NotebookPage
	var quest := gameplay.quest_tracker.quests()[0]
	check_eq(str(page.get_node("%QuestTitle").get(&"text")), quest.title, "It names the quest")
	check_eq(page.get_node("%Steps").get_child_count(), quest.objectives.size(), "with one line per step")
	check_eq(str(page.get_node("%ExplorePercent").get(&"text")), "%d%%" % places.percent(gameplay.state.visited), "the exploration share")
	check_eq(page.get_node("%NotebookPlaces").get_child_count(), places.names.size(), "every place")
	check_eq((page.get_node("%NotebookBar") as UiProgressBar).percent, places.percent(gameplay.state.visited), "and the bar")
	check_eq(page.get_node("%Records").get_child_count(), 4, "and four bests")
	check_eq([str(page.get_node("%RecordsTitle").get(&"text")), page.get_node("%Stars").get_child_count()], ["Thành tích · 0/45 sao đấu với máy", 5], "and the stars of the five match games (PX-36)")
	var first_tile := page.get_node("%Records").get_child(0)
	check_eq(_texts(first_tile), ["—", "Kỷ lục ném bóng"], "A best that does not exist yet is a dash over its name")
	var tile_labels := first_tile.find_children("*", "Label", true, false)
	check_eq([(tile_labels[0] as Label).theme_type_variation, (tile_labels[1] as Label).theme_type_variation], [&"UiSection", &"Label"],
			"A tile is its number in the section type over its caption, a dash included (owner, 2026-12-08)")
	check_eq((page.get_node("%Records") as GridContainer).get_theme_constant(&"h_separation"), 8, "with the tiles 8 px apart")
	ContrastSupport.check_text(self, page, "Sổ tay")
	game.menu.close()
	# In a room Thành tích starts with the year and the ĐRL; once the quests are done, today's challenges replace
	# them (UX audit 2026-12-02).
	game.drl.state = {"drl": 75, "badge": 1, "today_drl": 12, "today_cap": 60}
	game.menu.open(GameMenu.Tab.NOTEBOOK)
	var records := page.get_node("%Records")
	check_eq(records.get_child_count(), 6, "In a room Thành tích has the ĐRL rows first")
	check_eq([_texts(records.get_child(0)), _texts(records.get_child(1))],
			[["Năm 1", "75 ĐRL"], ["+12/60", "ĐRL hôm nay"]], "the year with the ĐRL, and today's")
	await ticks(2)
	check(Rect2(0, 0, 640, 354).encloses(page.get_global_rect()), "Sổ tay stays on the screen (%s)" % page.get_global_rect())
	for node in page.find_children("*", "Control", true, false):
		check(page.get_global_rect().encloses((node as Control).get_global_rect()), "Sổ tay: %s fits the page (%s)" % [node.name, (node as Control).get_global_rect()])
	ContrastSupport.check_text(self, page, "Sổ tay in a room")
	check_eq(str(page.get_node("%QuestTitle").get(&"text")), quest.title, "While the quest runs, Nhiệm vụ keeps it")
	game.menu.close()
	game.drl.state = {"drl": 420, "badge": 5, "today_drl": 0, "today_cap": 60}
	game.menu.open(GameMenu.Tab.NOTEBOOK)
	check_eq(_texts(records.get_child(0)), ["Tốt nghiệp", "420 ĐRL"], "A graduate says so")
	game.menu.close()
	game.drl.state = {}
	page.show_daily([{"text": "Ghé Thư viện", "progress": 0, "target": 1, "done": false},
			{"text": "Ném trúng 10 quả", "progress": 4, "target": 10, "done": false},
			{"text": "Chào 3 người", "progress": 3, "target": 3, "done": true}])
	var steps := page.get_node("%Steps")
	check_eq(str(page.get_node("%QuestTitle").get(&"text")), "Thử thách hôm nay · 1/3", "Today's challenges have their title")
	check_eq([_texts(steps.get_child(1)), _texts(steps.get_child(2))], [["Ném trúng 10 quả", "4/10"], ["Chào 3 người", "Xong"]],
			"each with its progress or Xong")
	var statuses := gameplay.state.quest_status.duplicate()
	for done_quest in gameplay.quest_tracker.quests():
		gameplay.state.quest_status[done_quest.quest_id] = GameState.QuestStatus.COMPLETED
	# Tới đó beside what is open, for a game the player can be taken to (PX-16): it closes the menu and goes there.
	game.daily.challenges = [{"text": "Bida: đấu một trận với máy", "game": "pool_npc", "progress": 0, "target": 1, "done": false},
			{"text": "Piano: đạt 70% chính xác ở một bài", "game": "piano", "progress": 70, "target": 70, "done": true},
			{"text": "Bóng đá: ghi 3 bàn trong một trận với máy", "game": "football_npc", "progress": 1, "target": 3, "done": false}]
	for touch: bool in [true, false]:
		game.menu.open(GameMenu.Tab.NOTEBOOK)
		page.set_touch_enabled(touch)
		await ticks(2)
		var ways := steps.find_children("*", "Button", true, false)
		check(ways.size() == 2 and (not touch or (ways[0] as Button).size.y >= TouchUi.DEFAULT_TOUCH_MIN_HEIGHT) and page.get_global_rect().end.y <= 352.0
				and (touch or page.get_global_rect().encloses((page.get_node("%Stars") as Control).get_global_rect())),
				"Two ways, and the page keeps its size (touch=%s, %s)" % [touch, page.get_global_rect()])
		for row in steps.get_children():
			check((row.get_child(1) as Label).get_minimum_size().x <= (row.get_child(1) as Label).size.x + 0.5
					and text_width((row.get_child(1) as Label).text) <= (row.get_child(1) as Label).size.x, "Its text is not cut: %s" % (row.get_child(1) as Label).text)
		if not touch:
			# The shell's own answer (travel) would open the pitch's menu, which return_test covers with Chơi tiếp.
			for link: Dictionary in page.travel_requested.get_connections():
				check_eq((link.callable as Callable).get_method(), &"travel", "Tới đó goes to the shell's travel")
				page.travel_requested.disconnect(link.callable)
			var asked := record(page.travel_requested)
			(ways[1] as Button).pressed.emit()
			check_eq(asked, [[&"football"]], "Tới đó names the pitch")
		game.menu.close()
	game.daily.challenges = [{"text": "Ghé Thư viện", "progress": 1, "target": 1, "done": true}]
	game.menu.open(GameMenu.Tab.NOTEBOOK)
	check_eq(str(page.get_node("%QuestTitle").get(&"text")), "Thử thách hôm nay · 1/1", "Once the quests are done, Sổ tay shows them")
	game.menu.close()
	game.daily.challenges = []
	gameplay.state.quest_status = statuses
	gameplay.state.set_flag(&"map_unlocked")
	await _tap_key(KEY_M)
	var side := menu.map_side()
	check_eq(str(side.get_node("%ExploreTitle").get(&"text")), "Khám phá trường · %d%%" % places.percent(gameplay.state.visited), "The map's column shows the same share")
	check(side.get_node("%Places").get_child_count() == places.names.size() and side.get_node("%FriendsInRoom").get_child_count() == 1, "with the places, and no friends yet")
	await _tap_key(KEY_M)
	check(not map.visible and not menu.visible, "M closes the map and the bar")


func _test_settings() -> void:
	check(game.menu.open(GameMenu.Tab.SETTINGS), "Cài đặt opens")
	var page := menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	var piano_bus := AudioServer.get_bus_index(&"Piano")
	check(piano_bus >= 0 and AudioServer.get_bus_index(&"Music") >= 0 and AudioServer.get_bus_index(&"SFX") >= 0, "The three buses exist")
	var slider := page.get_node("%PianoSlider") as HSlider
	var chat_changes := record(page.chat_settings_changed)
	var touch_changes := record(page.touch_mode_changed)
	var local := LocalSettings.new(TEST_SETTINGS)
	local.set_value("other", "kept", 42)
	check_eq(int(slider.value), SettingsPage.DEFAULT_VOLUME, "Volumes start at the default")
	slider.value = 40
	check_eq(str(page.get_node("%PianoPercent").get(&"text")), "40%", "Moving a slider shows the percent")
	check(is_equal_approx(AudioServer.get_bus_volume_db(piano_bus), linear_to_db(0.4)), "and is heard at once")
	check(not page.has_node("%Save"), "There is no Lưu button: every change is kept at once")
	slider.drag_ended.emit(true)
	check_eq(int(LocalSettings.new(TEST_SETTINGS).value("settings", "piano", -1)), 40, "Letting go of a slider keeps it on this device")
	check_eq(str(page.get_node("%Status").get(&"text")), "Đã lưu", "and says so")
	check(chat_changes.is_empty() and touch_changes.is_empty(), "Volume changes leave chat and touch layout alone")
	(page.get_node("%TextLarge") as Button).button_pressed = true
	check(bool(LocalSettings.new(TEST_SETTINGS).value("settings", SettingsPage.CHAT_LARGE, false)), "A toggle is kept at once")
	(page.get_node("%TextNormal") as Button).button_pressed = true
	(page.get_node("%FootballReduced") as Button).button_pressed = true
	check(chat_changes.size() == 2 and touch_changes.is_empty(), "Only the two text changes refresh the chat")
	check(bool(LocalSettings.new(TEST_SETTINGS).value("settings", SettingsPage.FOOTBALL_REDUCED, false)), "Bóng đá: giảm chuyển động is kept at once")
	var vibration := page.get_node("%VibrationRow") as Control
	check(not vibration.visible and SettingsPage.vibrates(LocalSettings.new(TEST_SETTINGS)), "A computer has no vibration row, and it is on by default")
	(page as SettingsPage).set_touch_enabled(true)
	check(vibration.visible, "With touch controls Rung điện thoại shows")
	(page.get_node("%VibrationOff") as Button).button_pressed = true
	check(not SettingsPage.vibrates(LocalSettings.new(TEST_SETTINGS)), "Tắt is kept at once")
	(page as SettingsPage).set_touch_enabled(false)
	slider.value = 0
	check(AudioServer.is_bus_mute(piano_bus), "Zero mutes the bus")
	(page.get_node("%Defaults") as Button).pressed.emit()
	check(chat_changes.size() == 3 and touch_changes.size() == 1, "Restoring all defaults updates each group once")
	check_eq(local.value("other", "kept", 0), 42, "Batch saving keeps changes made elsewhere while the page was open")
	check(int(slider.value) == SettingsPage.DEFAULT_VOLUME and not AudioServer.is_bus_mute(piano_bus), "Khôi phục mặc định puts the default back")
	check_eq(int(LocalSettings.new(TEST_SETTINGS).value("settings", "piano", -1)), SettingsPage.DEFAULT_VOLUME, "and keeps it")
	check(not bool(LocalSettings.new(TEST_SETTINGS).value("settings", SettingsPage.FOOTBALL_REDUCED, true)), "and turns less motion off again")
	check(SettingsPage.vibrates(LocalSettings.new(TEST_SETTINGS)) and (page.get_node("%VibrationOn") as Button).button_pressed, "and the vibration on")
	var right := page.get_node("%Columns/Right") as Control
	check(right.get_combined_minimum_size().y <= right.size.y and page.get_rect().end.y <= 352.0,
			"The motion row fits in Cài đặt (%s of %s, page end %s)" % [right.get_combined_minimum_size().y, right.size.y, page.get_rect().end.y])
	slider.value = 40
	check_eq(int(LocalSettings.new(TEST_SETTINGS).value("settings", "piano", -1)), SettingsPage.DEFAULT_VOLUME, "A slider moved by keys is not written at every step")
	game.menu.close()
	check_eq(int(LocalSettings.new(TEST_SETTINGS).value("settings", "piano", -1)), 40, "but is kept when the page closes")
	check(game.menu.open(GameMenu.Tab.SETTINGS), "Cài đặt opens again")
	check_eq(int(slider.value), 40, "with the kept volume")
	var lighting := page.get_node("%Columns/Left/LightRow") as Control
	check(lighting.tooltip_text == "Sắp có" and lighting.find_children("*", "BaseButton").is_empty(),
			"Upcoming lighting is labelled and has no actionable toggle")
	check((page.get_node("%LightSoon") as Label).is_visible_in_tree() and (page.get_node("%LightSoon") as Label).text == "Sắp có", "and says Sắp có on screen")
	var keys: Array[String] = []
	for i in 5:
		var row := right.get_node("Key%d" % i)
		var caps: Array[String] = []
		for cap in row.get_children():
			if cap.name.begins_with("Cap"):
				caps.append(str(cap.get(&"text")))
		keys.append("%s %s" % [str((row.get_node("Label") as Label).text), " ".join(caps)])
	check_eq(keys, ["Di chuyển W A S D", "Tương tác E", "Bản đồ M", "Nhiệm vụ / Tủ đồ Tab I", "Chat T Enter"], "The keys listed are the game's keys")
	for i in 5:
		var row := right.get_node("Key%d" % i) as Control
		check(row.get_combined_minimum_size().x <= row.size.x + 0.5, "Key row %d fits its column" % i)
	check(not (page.get_node("%TextLarge") as Button).disabled, "Cỡ chữ is live (chat audit P1-8)")
	var left := page.get_node("%Columns/Left") as Control
	check(left.get_combined_minimum_size().y <= left.size.y and page.get_node("%ChatPresence").is_visible_in_tree(),
			"The chat row fits in Cài đặt without pushing the buttons out (%s of %s)" % [left.get_combined_minimum_size().y, left.size.y])
	AudioServer.set_bus_volume_db(piano_bus, 0.0)
	SettingsPage.apply_saved(LocalSettings.new(TEST_SETTINGS))
	check(is_equal_approx(AudioServer.get_bus_volume_db(piano_bus), linear_to_db(0.4)), "The saved volumes are applied when the game starts")
	(page.get_node("%Calibrate") as Button).pressed.emit()
	await ticks(2)
	var calibration: PianoCalibration = null
	for child in menu.get_children():
		if child is PianoCalibration:
			calibration = child
	check(calibration != null and calibration.visible, "Hiệu chỉnh opens the piano's calibration over the menu")
	await tap_action(&"menu_tab_1")
	await tap_action(&"menu_tab_4")
	check(calibration.visible and page.visible and menu.current_tab() == GameMenu.Tab.SETTINGS and not wardrobe.visible,
			"Keys 1–6 do not leave Cài đặt while the calibration is over it (MENU-01)")
	calibration.saved.emit(55)
	await ticks(2)
	check(not calibration.visible and LocalSettings.new(TEST_SETTINGS).piano_offset_ms() == 55, "Its result is saved on this device")
	check_eq(str(page.get_node("%Offset").get(&"text")), "Độ trễ âm thanh: +55 ms", "and shows in Cài đặt")
	var asked := record(game.menu_pages.logout_requested)
	var logout := page.get_node("%Logout") as Button
	check_eq(logout.text, "Đăng xuất", "Đăng xuất is there")
	logout.pressed.emit()
	check(asked.is_empty() and logout.text == SettingsPage.LOGOUT_CONFIRM, "Its first press only asks again")
	check(not (page.get_node("%SwitchRoom") as Control).visible, "Đổi phòng is hidden outside a room")
	game.menu.close()
	AudioServer.set_bus_volume_db(piano_bus, 0.0)


## Hiện ping và FPS: off by default, kept at once; its line covers no HUD part, with a mouse and with touch controls, and
## gives way to the menu.
func _test_net_stats() -> void:
	var line := game.net_stats
	check(not line.visible and not SettingsPage.shows_net_stats(LocalSettings.new(TEST_SETTINGS)), "The ping and FPS line is off by default")
	check(game.menu.open(GameMenu.Tab.SETTINGS), "Cài đặt opens")
	var page := menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	check((page.get_node("%StatsOff") as Button).button_pressed, "Tắt is pressed")
	(page.get_node("%StatsOn") as Button).button_pressed = true
	check(SettingsPage.shows_net_stats(LocalSettings.new(TEST_SETTINGS)), "Bật is kept at once")
	check(not line.visible, "The line stays away while the menu is open")
	game.menu.close()
	await ticks(2)
	check(line.is_visible_in_tree(), "and shows on the campus")
	var text := line.get_node("%Text") as Label
	check(text.text.ends_with(" FPS") and not text.text.contains("Ping"), "Offline it has only the frame rate (%s)" % text.text)
	game.net.ping_ms = 1234
	line._show_numbers()
	check(text.text.begins_with("Ping 1234 ms · "), "Online the ping too (%s)" % text.text)
	await ticks(2)
	check_eq([line.mouse_filter, text.mouse_filter], [Control.MOUSE_FILTER_IGNORE, Control.MOUSE_FILTER_IGNORE], "It takes no click or touch")
	game.chat_panel.visible = true
	await ticks(1)
	_check_clear_of(line, [game.key_hints, game.chat_panel, game.clock_panel, game.quest_hud])
	TouchSettings.set_mode(LocalSettings.new(TEST_SETTINGS), TouchSettings.Mode.ON)
	game._refresh_bottom_hud()
	await ticks(2)
	var touch := game.touch_hud
	check(touch.is_visible_in_tree() and line.is_visible_in_tree(), "Touch controls and the line show together")
	_check_clear_of(line, [touch.get_node("Stick"), touch.get_node("RightButtons/InteractBtn"), touch.get_node("RightButtons/JumpBtn"), touch.get_node("RightButtons/ChatBtn"), touch.get_node("MenuBtn")])
	TouchSettings.set_mode(LocalSettings.new(TEST_SETTINGS), TouchSettings.Mode.AUTO)
	check(game.menu.open(GameMenu.Tab.SETTINGS), "Cài đặt opens again")
	(page.get_node("%Defaults") as Button).pressed.emit()
	game.menu.close()
	await ticks(2)
	check(not line.visible, "Khôi phục mặc định turns the line off")
	game.net.ping_ms = -1


func _check_clear_of(line: Control, others: Array) -> void:
	var rect := line.get_global_rect()
	check(root.get_visible_rect().encloses(rect), "The line is on the screen (%s)" % rect)
	for other: Control in others:
		check(not other.is_visible_in_tree() or not rect.intersects(other.get_global_rect()),
				"It does not cover %s (%s, %s)" % [other.name, rect, other.get_global_rect()])


func _test_settings_layout() -> void:
	check(game.menu.open(GameMenu.Tab.SETTINGS), "Open settings to compare input modes")
	var page := menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	var scroll := page.get_node("%SettingsScroll") as ScrollContainer
	var left := page.get_node("%Columns/Left") as Control
	var right := page.get_node("%Columns/Right") as Control
	var account := page.get_node("%Account") as Label
	var logout := page.get_node("%Logout") as Button
	var status := page.get_node("%Status") as Label
	var local := LocalSettings.new(TEST_SETTINGS)
	# Rebuild the compact layout after scrolling on touch as well.
	for touch: bool in [false, true, false]:
		menu.set_touch_enabled(touch)
		page.open(local, "W".repeat(RoomRules.NAME_MAX), true)
		await ticks(3)
		var content := scroll.get_global_rect()
		check_eq(page.size, Vector2(590, 300), "The settings frame keeps its size (touch=%s)" % touch)
		check_eq(scroll.get_v_scroll_bar().visible, touch, "Only touch needs scrolling")
		check(absf(left.size.x - right.size.x) <= 1.0, "Both columns get equal space")
		check(left.get_global_rect().end.x < right.global_position.x and right.get_global_rect().end.x <= content.end.x,
				"The columns fit next to each other")
		var before := right.get_global_rect()
		var music := page.get_node("%MusicSlider") as HSlider
		music.grab_focus()
		music.value = 100 if music.value < 100 else 95
		music.drag_ended.emit(true)
		await ticks(2)
		check_eq(right.get_global_rect(), before, "Volume and save feedback cannot move either column")
		check_eq(status.text, SettingsPage.SAVED, "A slider release confirms the save")
		var feedback := status.get_global_rect()
		check(not feedback.intersects(_tabs(menu).get_global_rect()) and not feedback.intersects((menu.get_node("%Close") as Control).get_global_rect()),
				"Save feedback clears the tabs and Close")
		for path: String in ["%MusicSlider", "%SfxSlider", "%PianoSlider", "%TouchAuto", "%TouchOff", "%Calibrate", "%StatsOn", "%StatsOff"] + ([] if touch else ["%FullscreenOn"]):
			check(content.encloses((page.get_node(path) as Control).get_global_rect()), "%s starts fully visible" % path)
		if touch:
			check_eq((left.get_node("StatsRow/DisplayTitle") as Control).global_position.y,
					(right.get_node("MinigameTitle") as Control).global_position.y, "Touch section headings line up")
			check(right.get_global_rect().end.x < scroll.get_v_scroll_bar().global_position.x, "Space before the scroll bar")
			scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
			await ticks(2)
		check_eq(status.get_global_rect(), feedback, "Saving stays visible when scrolled")
		check(account.size.x >= text_width(account.text) and account.get_global_rect().end.y <= logout.global_position.y,
				"The longest name has its own line above the account actions")
		var account_area := account.get_global_rect()
		logout.pressed.emit()
		await ticks(2)
		check_eq(account.get_global_rect(), account_area, "Asking again before logout cannot shorten the account name")
		for path: String in ["%FullscreenOn", "%TextLarge", "%Defaults", "%Privacy", "%Linked", "%SwitchRoom", "%Logout"]:
			var control := page.get_node(path) as Control
			check(content.encloses(control.get_global_rect()) and (not touch or control.size.y >= 50.0),
					"%s is fully reachable at the bottom" % path)
		check_eq((page.get_node("%Defaults") as Control).global_position.y, logout.global_position.y, "The action rows line up")
	menu.close()


func _test_settings_reselect() -> void:
	check(game.menu.open(GameMenu.Tab.SETTINGS), "Open Cài đặt for subpage navigation")
	var page := menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	var scroll := page.get_node("%SettingsScroll") as ScrollContainer
	var music := page.get_node("%MusicSlider") as HSlider
	var tabs := _tabs(menu)
	var closed := record(menu.closed)
	music.value = 35
	(page.get_node("%Linked") as Button).pressed.emit()
	await ticks(2)
	check((page.get_node("%LinkedInfo") as Control).is_visible_in_tree(), "Liên kết opens")
	var point := tabs.global_position + tabs.get_tab_rect(GameMenu.Tab.SETTINGS).get_center()
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = point
		root.push_input(click, true)
		await ticks(1)
	check(scroll.is_visible_in_tree() and music.has_focus(), "Clicking Cài đặt leaves Liên kết and focuses Nhạc nền")
	(page.get_node("%Privacy") as Button).pressed.emit()
	await _tap_key(KEY_6)
	check(scroll.is_visible_in_tree() and music.has_focus(), "6 also returns from Quyền riêng tư")
	menu.set_touch_enabled(true)
	await ticks(2)
	var privacy := page.get_node("%Privacy") as Button
	scroll.ensure_control_visible(privacy)
	await ticks(1)
	check(scroll.scroll_vertical > 0, "Scroll to Quyền riêng tư on touch")
	privacy.pressed.emit()
	await ticks(1)
	check((page.get_node("%PrivacyInfo") as Control).is_visible_in_tree(), "Quyền riêng tư opens")
	point = tabs.global_position + tabs.get_tab_rect(GameMenu.Tab.SETTINGS).get_center()
	for down in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.pressed = down
		tap.position = root.get_final_transform() * point
		Input.parse_input_event(tap)
		await ticks(2)
	check(scroll.is_visible_in_tree() and scroll.scroll_vertical == 0 and music.has_focus(),
			"Tapping Cài đặt returns to the top of the settings page")
	check(closed.is_empty() and menu.current_tab() == GameMenu.Tab.SETTINGS, "Reselecting the tab keeps the menu open")
	check_eq(music.value, 35.0, "Reselecting the tab preserves the current slider value")
	game.menu.close()
	menu.set_touch_enabled(false)


func _test_clock_panel() -> void:
	var panel := game.clock_panel
	panel.clock = func() -> int: return 1794848400 + 9 * 3600 + 30 * 60
	panel.show_explored(42)
	check_eq(str(panel.get_node("%Date").get(&"text")), "T3 17/11 · 09:30", "The HUD shows Việt Nam's date and time")
	check_eq(str(panel.get_node("%Status").get(&"text")), "Sáng · Khám phá 42%", "the period and the exploration share")
	var status := panel.get_node("%Status") as Control
	check(status.visible, "which show for a moment when they change")
	# The shell puts the real share back within a few frames, which shows the line once more.
	await ticks(int(ClockPanel.PEEK_SECONDS * 60.0) + 60)
	check(not status.visible and panel.size.y <= 22.0, "and then leave one thin line (%s)" % panel.size)
	panel.show_explored(43)
	check(status.visible, "A new share of the campus shows them again")
	check(panel.visible and panel.get_global_rect().end.x <= 640.0 and panel.get_global_rect().position.x > 400.0, "at the top right")
	var periods := record(panel.period_changed)
	panel.clock = func() -> int: return 1794848400 + 23 * 3600
	panel.refresh()
	panel.refresh()
	check_eq(periods, [["Đêm"]], "The clock says once when the period of the day changes")
