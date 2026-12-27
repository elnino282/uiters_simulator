extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/wardrobe_screen_test.gd
## G12c/G12d (PD-076; Figma 25 "Thẻ SV" 195:4218, 26 "Tủ đồ" 195:4306): the menu's first two tabs.
## Thẻ SV: the shared StudentCard with the player's name, major, MSSV and Khoá; the Hồ sơ strip (year, title, badges);
## the ĐRL, the bar to the next year, the road of nine milestones (done, next, locked) and Hôm nay with the stamps of
## the check-in card; its button opens the DrlTable, whose numbers are DrlRules' (PX-22). Tủ đồ: ten named categories (Q / E), "đã có x/y", items not owned greyed with their condition,
## worn ones ticked, new ones dotted until seen, event items "Giới hạn"; pressing wears at once, a worn optional item
## comes off, the bachelor's gown covers the bottom, the title choice; closing saves the look once. Text fits. Then the
## shell: offline a change applies on closing; online the server stores the look (a backpack and a hat the player
## owns), refuses one it does not own, and another player sees it.

const SCREEN := "res://scenes/ui/wardrobe_screen.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_wardrobe_settings.cfg"
const SAFE := Rect2(8, 8, 624, 344)
const STATE := {"drl": 320, "badge": 2, "next_year_at": 400, "today_drl": 32, "today_cap": 40, "card_stamps": 4,
		"minigame_today": 12, "awards": {"checkin": 1, "daily": 1, "daily_all": 0, "class": 1, "quest": 1, "explore": 7},
		"mssv": "26520001", "cohort": 2026}


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	await _test_card_page()
	await _test_wardrobe_page()
	await _test_stage()
	await _test_shell_offline()
	await _test_shell_online()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _items(ids: Array) -> Array[ItemDefinition]:
	var out: Array[ItemDefinition] = []
	for id: String in ids:
		out.append(load("res://data/items/%s.tres" % id))
	return out


func _open(screen: WardrobeScreen, owned: Array) -> void:
	var look := AvatarLook.new()
	look.lanyard = true
	screen.show_drl(STATE, "")
	screen.open(look, "Quỳnh", &"major_se", true, _items(owned))


func _fits_all(screen: Control, page: String) -> void:
	for node in screen.find_children("*", "Label", true, false):
		var label := node as Label
		if not label.is_visible_in_tree() or label.clip_text or label.autowrap_mode != TextServer.AUTOWRAP_OFF or label.text.is_empty():
			continue
		var width := label.get_theme_font(&"font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x
		check(width <= label.size.x + 0.5, "%s: text fits '%s'" % [page, label.text])
	var panel := (screen.get_node("MenuPanel") as Control).get_global_rect()
	check(SAFE.encloses(panel), "%s: the panel stays in the safe margin" % page)
	for node in screen.get_node("MenuPanel").find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree() and not control is Label and control.size.x > 0:
			if not panel.grow(1).encloses(control.get_global_rect()):
				check(false, "%s: %s stays inside the panel (%s)" % [page, control.name, control.get_global_rect()])


func _test_card_page() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var screen := (load(SCREEN) as PackedScene).instantiate() as WardrobeScreen
	screen.settings_path = TEST_SETTINGS
	cell.add_child(screen)
	await ticks(1)
	_open(screen, ["item_student_card", "item_title_qua_mon"])
	await ticks(3)
	check(screen.visible and screen.page == WardrobeScreen.Page.CARD, "The screen opens on Thẻ SV")
	var card := screen.find_child("StudentCard", true, false) as StudentCard
	check(card != null and card.text_of(&"name") == "QUỲNH" and card.text_of(&"major") == "Kỹ thuật Phần mềm", "The shared card: name in capitals, the major")
	check(card.text_of(&"mssv") == "26520001" and card.text_of(&"cohort") == "Khoá 2026", "the MSSV and the Khoá")
	check_eq((screen.find_child("DrlTotal", true, false) as Label).text, "320", "The ĐRL total")
	var road := screen.find_child("Road", true, false)
	check_eq(road.get_child_count(), 9, "Nine milestones from 100 to 800")
	var row_400 := road.get_node("Milestone400")
	check(row_400.find_child("*", true, false) != null and _text_in(row_400).contains("Tiếp theo"), "400 is next")
	check(not _text_in(road.get_node("Milestone300")).contains("Tiếp theo"), "300 is done")
	check(_text_in(screen.find_child("Today", true, false)).contains("32 / 40 ĐRL")
			and _text_in(screen.find_child("Today", true, false)).contains("4/5 dấu · +15 ĐRL"), "Hôm nay: today's ĐRL and the check-in card")
	check_eq(screen._ui.stamps.map(func(m: TextureRect) -> bool: return m.texture != null), [true, true, true, true, false],
			"with a tick on each of its four stamps")
	check(_text_in(screen.find_child("Profile", true, false)).contains("Năm 2"), "The Hồ sơ strip shows the year")
	# The year leads the box on a highlight band, and the five years are a track (owner, 2026-12-08).
	var band := screen.find_child("YearBand", true, false) as PanelContainer
	check(band != null and (band.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color == WardrobeScreen.HIGHLIGHT, "The year sits on a highlight band")
	check_eq((band.find_child("Year", true, false) as Label).text, "Năm 2", "naming the year")
	var year_badge := band.find_children("*", "TextureRect", true, false)[0] as TextureRect
	check(year_badge.texture == OverheadLabels.BADGES[2] and year_badge.size == Vector2(18, 18), "beside its badge at twice its size")
	for i in 5:
		var frame := screen.find_child("Year%d" % (i + 1), true, false) as PanelContainer
		var slot := frame.get_child(0) as TextureRect
		check(slot.texture == (OverheadLabels.BADGES[i + 1] if i < 2 else WardrobeScreen.LOCK), "Track %d: the badge of a year reached, a lock for one ahead" % (i + 1))
		check_eq(slot.modulate, Color.WHITE, "drawn at full strength (no alpha, UI_STYLE §1)")
		check_eq((frame.get_theme_stylebox(&"panel") as StyleBoxFlat).border_color == WardrobeScreen.INK, i == 1, "Only the current year is framed in ink (%d)" % (i + 1))
	_fits_all(screen, "Thẻ SV")
	ContrastSupport.check_text(self, screen.find_child("CardPage", true, false), "Thẻ SV", [card])
	_no_scale_overrides(screen.find_child("CardPage", true, false), "Thẻ SV", [card])
	await _test_drl_table(screen)
	var change := screen.find_child("ChangeTitle", true, false) as Button
	check(change.theme_type_variation == &"UiSmall" and change.get_theme_font_size(&"font_size") == 9, "Đổi is 9 px through UiSmall")
	check(change.get_theme_stylebox(&"normal") == ThemeDB.get_project_theme().get_stylebox(&"normal", &"Button"),
			"and keeps the theme's button look")
	(screen.find_child("ChangeTitle", true, false) as Button).pressed.emit()
	check(screen.page == WardrobeScreen.Page.WARDROBE and WardrobeScreen.CATEGORIES[screen.category][0] == &"title", "Đổi opens the wardrobe on Danh hiệu")
	check_eq((screen.get_node("%Tabs") as TabBar).current_tab, GameMenu.Tab.WARDROBE, "and the bar follows")
	cell.queue_free()
	await ticks(1)


## PX-22: "Hôm nay" opens the table of the sources in place of the card page.
func _test_drl_table(screen: WardrobeScreen) -> void:
	var table := screen.find_child("DrlTable", true, false) as DrlTable
	var card_page := screen.find_child("CardPage", true, false) as Control
	check(not table.visible, "The ĐRL table is closed at first")
	(screen.find_child("TodayButton", true, false) as Button).pressed.emit()
	await ticks(2)
	check(table.visible and not card_page.visible, "Pressing Hôm nay opens it on the page")
	var left := {}
	for row in DrlTable.rows(STATE):
		left[row[0]] = row[2]
	check_eq(left.values(), ["Xong", "4/5 dấu", "+15", "+8", "tối đa +8", "+9", "Xong", "—", "—"], "What is left today of each source")
	check_eq(DrlTable.rows({}).map(func(row: PackedStringArray) -> String: return row[2]),
			["+3", "0/5 dấu", "+20", "+20", "tối đa +16", "+30", "+30", "—", "—"], "all of it for a new account")
	for points: int in DrlRules.POINTS.values():
		check(_text_in(table).contains("+%d" % points), "The table names the +%d of DrlRules" % points)
	check(_text_in(table).contains("Mục tiêu mỗi ngày là %d ĐRL" % DrlRules.DAY_TARGET), "and the day's goal")
	_fits_all(screen, "Bảng ĐRL")
	ContrastSupport.check_text(self, table, "Bảng ĐRL")
	table.back.pressed.emit()
	check(card_page.visible and not table.visible, "Quay lại shows the card again")
	(screen.find_child("TodayButton", true, false) as Button).pressed.emit()
	screen.show_page(WardrobeScreen.Page.WARDROBE)
	check(not table.visible, "Another tab closes the table")
	screen.show_page(WardrobeScreen.Page.CARD)
	check(card_page.visible and not table.visible, "and Thẻ SV opens on the card")


## UI-03: 9 and 10 px come from the theme (UiSmall, the default); only headline sizes off the type scale
## (12, 13, 20 px) stay overrides.
func _no_scale_overrides(page: Node, what: String, skip: Array = []) -> void:
	for node in page.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.has_theme_font_size_override(&"font_size") or skip.any(func(s: Node) -> bool: return s.is_ancestor_of(control)):
			continue
		var size := control.get_theme_font_size(&"font_size")
		check(size > 10, "%s: '%s' takes %d px from the theme, not an override" % [what, control.name, size])


func _text_in(node: Node) -> String:
	var parts := PackedStringArray()
	for label in node.find_children("*", "Label", true, false):
		parts.append((label as Label).text)
	return " ".join(parts)


func _test_wardrobe_page() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var screen := (load(SCREEN) as PackedScene).instantiate() as WardrobeScreen
	screen.settings_path = TEST_SETTINGS
	cell.add_child(screen)
	await ticks(1)
	var saved := record(screen.look_saved)
	_open(screen, ["item_student_card", "item_uit_shirt", "item_uit_helmet", "item_uit_backpack_red", "item_club_shirt",
			"item_grad_gown", "item_santa_hat", "item_title_qua_mon", "item_intern_card"])
	screen.show_page(WardrobeScreen.Page.WARDROBE)
	await ticks(2)
	var stage := screen.find_child("Stage", true, false) as WardrobeStage
	for turn_name: String in ["RotateLeft", "RotateRight"]:
		check(stage.get_global_rect().encloses((screen.find_child(turn_name, true, false) as Control).get_global_rect()), "%s is on the stage" % turn_name)
	for i in WardrobeScreen.CATEGORIES.size():
		var tab := screen.find_child("Category_" + String(WardrobeScreen.CATEGORIES[i][0]), true, false) as Button
		check(tab.tooltip_text.begins_with(WardrobeScreen.CATEGORIES[i][1] + ": ") and _text_in(tab) == WardrobeScreen.CATEGORIES[i][1]
				and tab.find_children("*", "TextureRect", true, false).size() == 1,
				"Tab %s: an icon, its name, and what is worn as a tooltip" % WardrobeScreen.CATEGORIES[i][1])
	screen.show_category(1)
	await ticks(1)
	var tops := screen.entries(&"top")
	check_eq(tops.size(), 11, "Áo lists every top")
	# A phone shows no tooltip: opening a category names what it wears in the details.
	check(not screen.worn_name(&"top").is_empty() and _text_in(screen.find_child("Detail", true, false)).contains(screen.worn_name(&"top")),
			"Opening Áo names the worn top in the details, not only in the tab's tooltip")
	check(tops[0].owned and not tops.back().owned, "owned first, then the ones to unlock")
	var grid := screen.find_child("Grid", true, false) as GridContainer
	check(grid.columns == 6 and grid.get_child_count() == 11, "in a grid of six columns")
	var youth := grid.get_node("Item_youth_union")
	check((youth as Control).tooltip_text.contains("Năm 2"), "A locked top shows its condition in the tooltip")
	check(youth.find_children("*", "Label", true, false).is_empty(), "and no tiny text in the cell")
	var club: Dictionary = screen.entries(&"top").filter(func(e: Dictionary) -> bool: return e.id == &"club_shirt")[0]
	check(club.new, "A milestone top not seen yet is new")
	check(screen.has_new(), "so the tab has a red dot")
	screen.press(&"club_shirt")
	check_eq(screen.look.get_id(&"top"), &"club_shirt", "Pressing an owned top wears it at once")
	check(stage.is_celebrating() and stage.facing() == &"down", "Wearing it turns the doll to the front and celebrates")
	var top_tab := screen.find_child("Category_top", true, false) as Button
	var top_icon := top_tab.find_children("*", "TextureRect", true, false)[0] as TextureRect
	var lifted := false
	for tick in 15:
		await ticks(1)
		lifted = lifted or top_icon.position.y < WardrobeScreen.TAB_ICON.position.y
		check(top_tab.scale == Vector2.ONE and top_icon.position == top_icon.position.round(), "The icon pops in whole pixels")
	check(lifted and top_icon.position == WardrobeScreen.TAB_ICON.position, "The icon settles back in its slot")
	screen.press(&"youth_union")
	check_eq(screen.look.get_id(&"top"), &"club_shirt", "a top not owned is not worn")
	check(_text_in(screen.find_child("Detail", true, false)).contains("Mở khóa: Năm 2"), "its details show how to unlock it")
	check(not (screen.find_child("Wear", true, false) as Control).visible, "with nothing to press")
	screen.press(&"grad_gown")
	var doll := screen.find_child("Paperdoll", true, false) as Paperdoll
	check(doll.layer_texture(&"bottom") == null, "The bachelor's gown covers the bottom in the preview")
	(screen.find_child("Category_bag", true, false) as Button).pressed.emit()
	check_eq(WardrobeScreen.CATEGORIES[screen.category][0], &"bag", "A category tab opens its items")
	check(not screen.entries(&"top").filter(func(e: Dictionary) -> bool: return e.id == &"club_shirt")[0].new, "Leaving Áo marks its items seen")
	screen.press(&"uit_red")
	check_eq(screen.look.get_id(&"bag"), &"uit_red", "Balo: the UIT backpack goes on")
	screen.press(&"uit_red")
	check_eq(screen.look.get_id(&"bag"), &"", "and comes off when pressed again")
	screen.show_category(0)
	var santa: Dictionary = screen.entries(&"accessory").filter(func(e: Dictionary) -> bool: return e.id == &"santa_hat")[0]
	check(santa.limited, "The Santa hat is a limited item")
	check((screen.find_child("Grid", true, false).get_node("Item_santa_hat")).find_children("*", "Label", true, false)
			.any(func(l: Node) -> bool: return (l as Label).text == WardrobeScreen.LIMITED), "marked Giới hạn")
	screen.press(&"santa_hat")
	var line := screen._ui.detail.line as Label
	await ticks(2)
	check(line.text.contains("Quay lại mỗi tháng 12") and line.get_line_count() <= line.max_lines_visible,
			"and its details say it comes back every December (PX-25)")
	screen.press(&"helmet_uit")
	check(not line.text.contains("Quay lại"), "which another item does not")
	screen.show_category(5)
	screen.press(&"intern")
	check_eq(screen.look.get_id(&"card"), &"intern", "Thẻ: the intern card instead of the student card")
	screen.show_category(6)
	screen.press(&"item_title_qua_mon")
	check_eq(screen.look.title, &"item_title_qua_mon", "Danh hiệu: a title item is chosen")
	screen.press(&"item_title_sv5t")
	check_eq(screen.look.title, &"item_title_qua_mon", "a title not held is not")
	# Decision #3 (PD-078): separate Glasses slot and unlocked Hair / Hair Colour in Wardrobe.
	screen.show_category(7)
	screen.press(&"glasses_square")
	check_eq(screen.look.get_id(&"glasses"), &"glasses_square", "Kính: square glasses go on independently of hats")
	screen.show_category(8)
	screen.press(&"curly")
	check_eq(screen.look.get_id(&"hair_style"), &"curly", "Tóc: hair style can be changed in the wardrobe")
	screen.show_category(9)
	screen.press(&"hair_dark_brown")
	check_eq(screen.look.get_id(&"hair_colour"), &"hair_dark_brown", "Màu: hair colour can be changed in the wardrobe")
	screen.show_category(6)
	screen.show_page(WardrobeScreen.Page.WARDROBE)
	await ticks(2)
	_fits_all(screen, "Tủ đồ")
	ContrastSupport.check_text(self, screen.find_child("WardrobePage", true, false), "Tủ đồ", [stage])
	_no_scale_overrides(screen.find_child("WardrobePage", true, false), "Tủ đồ")
	var mode := screen.find_child("SchoolMode", true, false) as Button
	check(mode.theme_type_variation == WardrobeScreen.MODE_FONT and mode.get_theme_font_size(&"font_size") == 9, "Đi học is 9 px through UiSmall")
	for node in screen.find_child("WardrobePage", true, false).find_children("*", "Label", true, false):
		var label := node as Label
		if label.is_visible_in_tree():
			check(label.get_theme_font_size(&"font_size") >= 9, "Tủ đồ: '%s' is at least 9 px" % label.text)
	Input.action_press(&"wardrobe_prev")
	var event := InputEventAction.new()
	event.action = &"wardrobe_prev"
	event.pressed = true
	screen._input(event)
	check_eq(screen.category, 5, "Q goes to the previous category")
	event.action = &"wardrobe_next"
	screen._input(event)
	check_eq(screen.category, 6, "E to the next")
	Input.action_release(&"wardrobe_prev")
	screen.close()
	check(saved.size() == 1, "Closing saves the look once")
	var stored := AvatarLook.from_json(saved[0][0], screen.catalog)
	check(stored.get_id(&"accessory") == &"helmet_uit" and stored.get_id(&"glasses") == &"glasses_square"
			and stored.get_id(&"hair_style") == &"curly" and stored.get_id(&"hair_colour") == &"hair_dark_brown"
			and stored.get_id(&"top") == &"grad_gown" and stored.get_id(&"card") == &"intern"
			and stored.title == &"item_title_qua_mon", "with helmet + glasses + edited hair + gown + intern card + title")
	screen.show_drl(STATE)
	_open(screen, ["item_student_card"])
	screen.close()
	check_eq(saved.size(), 1, "Closing without a change saves nothing")
	cell.queue_free()
	await ticks(1)


## The doll faces front until the player turns it; opening the screen faces front again.
func _test_stage() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var screen := (load(SCREEN) as PackedScene).instantiate() as WardrobeScreen
	screen.settings_path = TEST_SETTINGS
	cell.add_child(screen)
	await ticks(1)
	_open(screen, ["item_student_card"])
	screen.show_page(WardrobeScreen.Page.WARDROBE)
	await ticks(1)
	var stage := screen.find_child("Stage", true, false) as WardrobeStage
	check_eq(screen.facing(), &"down", "The doll faces front")
	stage._process(10.0)
	check_eq(screen.facing(), &"down", "and stays so")
	(screen.find_child("RotateRight", true, false) as Button).pressed.emit()
	check_eq(screen.facing(), &"right", "until the player turns it")
	var doll := stage.doll()
	check(doll.is_processing(), "The doll keeps its idle animation")
	screen.close()
	_open(screen, ["item_student_card"])
	check_eq(screen.facing(), &"down", "Opening again faces front")
	cell.queue_free()
	await ticks(1)


func _test_shell_offline() -> void:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	await ticks(3)
	var wardrobe := game.wardrobe_screen
	var doll := game.gameplay.player.paperdoll()
	game.gameplay.inventory.give(GameState.STUDENT_CARD)
	var original := doll.look.duplicate_look()
	var gifts := _items(["item_uit_shirt", "item_freshman_cap", "item_faculty_shirt"])
	for item in gifts:
		game.gameplay.inventory.give(item.item_id)
	await ticks(1)
	check(original.lanyard and doll.look.equals(original), "Only the student card changes the look")
	check(game.reward_dialog.visible, "The three clothing rewards share one box")
	(game.reward_dialog.find_child("Accept", true, false) as Button).pressed.emit()
	await ticks(1)
	check(doll.look.equals(original) and not game.reward_dialog.visible, "Nhận closes the box without changing clothes")
	for item in gifts:
		check(game.gameplay.inventory.has_item(item.item_id), "Nhận keeps %s in the wardrobe" % item.item_id)
	await tap_action(&"toggle_bag")
	check(wardrobe.visible and game.gameplay.modes.current() == ModeController.Mode.MENU, "I opens the wardrobe, holding MENU")
	check(not game.gameplay.player.controls_enabled and not game.key_hints.visible, "The player stands still and the key hints hide")
	wardrobe.show_category(0)
	wardrobe.press(&"freshman_cap")
	await tap_action(&"toggle_bag")
	await ticks(1)
	check(not wardrobe.visible and game.gameplay.modes.is_exploring(), "I closes it")
	check_eq(game.gameplay.player.paperdoll().look.get_id(&"accessory"), &"freshman_cap", "and offline the look applies at once")
	game.gameplay.modes.request(ModeController.Mode.DIALOGUE)
	await tap_action(&"toggle_bag")
	check(not wardrobe.visible, "I does nothing during a dialogue")
	game.gameplay.modes.release(ModeController.Mode.DIALOGUE)
	# More clothes arrived together than fit in one row. The backpack is owned but not shown.
	gifts.append_array(_items(["item_uit_helmet", "item_uit_backpack_red"]))
	for item in gifts:
		game.gameplay.inventory.take(item.item_id)
		game.gameplay.inventory.give(item.item_id)
	await ticks(1)
	check(game.reward_dialog.find_child("Item_item_uit_backpack_red", true, false) == null, "The backpack is outside the row")
	(game.reward_dialog.find_child("WearNow", true, false) as Button).pressed.emit()
	check(doll.look.get_id(&"top") == &"uit_polo" and doll.look.get_id(&"accessory") == &"freshman_cap",
			"Mặc ngay uses the first shirt and the cap even when a second shirt follows")
	check(doll.look.get_id(&"bag").is_empty(), "Mặc ngay leaves the hidden backpack in the wardrobe")
	game.queue_free()
	await ticks(2)


func _join_uit(server: NetServer) -> GameShell:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.handle_navigation = false
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	check(await NetTestSupport.login_shell(self, game, "Thanh Tam"), "The shell logs in")
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.chat_panel.visible), "and joins UIT")
	return game


func _test_shell_online() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var server := NetTestSupport.start_server(self)
	var game := await _join_uit(server)
	var peer := game.net.api.get_unique_id()
	var original := game.gameplay.player.paperdoll().look.duplicate_look()
	original.lanyard = true
	# The server counts each step only where it happens (SEC-M4): the shell's reports are held back and sent below, its
	# copy of the player on the server put at each step's place.
	var held := record(game.gameplay.quest_event)
	game.gameplay.quest_event.disconnect(game.net.report_quest_event)
	for npc: StringName in [&"npc_gate_guard", &"npc_guide_an", &"npc_desk_staff"]:
		game.gameplay._on_dialogue_finished(npc)
	game.gameplay._on_location_entered(&"loc_toa_a_piano")
	game.gameplay.quest_event.connect(game.net.report_quest_event)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return server.room_of(peer) != "" and server.lobby.room(server.room_of(peer)).player_node(peer) != null), "The player stands in the room")
	var placed := server.lobby.room(server.room_of(peer)).player_node(peer)
	check_eq(held.size(), 4, "The four steps are reported")
	for step in held.size():
		var target: StringName = held[step][1]
		placed.level_id = ServerProgress.SPOTS[target][0]
		placed.net_position = ServerProgress.SPOTS[target][1]
		game.net.report_quest_event(held[step][0], target)
		check(await NetTestSupport.wait_until(self, func() -> bool:
			return server.progress.state_of(peer).step_of(&"quest_orientation_day") == step + 1), "The server counts " + target)
	placed.level_id = &""
	placed.net_position = NetServer.SPAWN
	check(await NetTestSupport.wait_until(self, func() -> bool:
		var state := server.progress.state_of(peer)
		return state != null and state.items.has(&"item_freshman_cap") and state.items.has(&"item_uit_backpack_red")),
			"The server gives the polo, the cap and the Năm 1 gear")
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.gameplay.state.items.has(&"item_uit_backpack_red")),
			"and the client receives them")
	check(await NetTestSupport.wait_until(self, func() -> bool: return int(game.drl.state.get("badge", 0)) == 1), "with its ĐRL state")
	await ticks(10)
	# The quest's clothes come in the reward box (ONB-03): Nhận closes it.
	check(game.reward_dialog.visible and (game.reward_dialog.find_child("WearNow", true, false) as Control).visible,
			"The polo and the cap show in the reward box, with Mặc ngay")
	(game.reward_dialog.find_child("Accept", true, false) as Button).pressed.emit()
	# Huy's first play offer follows the box; Để sau leaves the player where it stands.
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.gameplay.dialogue.is_active()), "Huy's play offer follows the box")
	game.gameplay.dialogue.choose(game.gameplay.dialogue.current_choices().size() - 1)
	game.gameplay.dialogue.advance()
	await ticks(2)
	check(not game.reward_dialog.visible and game.gameplay.modes.is_exploring(), "Năm 1 gear on entering a room comes quietly (no box)")
	check(game.gameplay.player.paperdoll().look.equals(original), "Online Nhận keeps the original clothes and the lanyard")
	check(game.game_menu.get_node("%Tabs").get_tab_icon(GameMenu.Tab.WARDROBE) != null, "the menu's Tủ đồ tab has a red dot")

	await game.online.logout()
	game.queue_free()
	await ticks(2)
	game = await _join_uit(server)
	peer = game.net.api.get_unique_id()
	var doll := game.gameplay.player.paperdoll()
	check(game.gameplay.inventory.has_item(&"item_uit_shirt") and game.gameplay.inventory.has_item(&"item_uit_backpack_red"),
			"Logging back in restores the polo and backpack in the wardrobe")
	check(doll.look.equals(original) and doll.layer_texture(&"bag") == null, "Nhận leaves the backpack off across logins")
	# The daily challenges briefly cover the room panel when returning after the quest.
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return not game.daily.challenges.is_empty() and game.room_panel.visible), "The room panel returns after the daily card")

	var other: Dictionary = NetTestSupport.make_client(self, "Other")
	var other_net := other.net as NetClient
	other_net.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return other_net.is_online()), "Another player connects")
	check(await NetTestSupport.login(self, other, "Khach Ba"), "and logs in")
	var refused := record(other_net.profile_refused)
	other_net.save_profile("Khach Ba", &"major_it", AvatarLook.new().to_json().replace('"bag":""', '"bag":"uit_red"'))
	check(await NetTestSupport.wait_until(self, func() -> bool: return refused.size() == 1), "The server refuses a backpack the player does not own")
	other_net.join("Khach Ba", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return other_net.room != null and other_net.room.player_node(peer) != null), "and sees the first player")

	var wardrobe := game.wardrobe_screen
	await tap_action(&"toggle_bag")
	check(wardrobe.visible, "I opens the wardrobe")
	var card := wardrobe.find_child("StudentCard", true, false) as StudentCard
	check_eq(card.text_of(&"name"), "THANH TAM", "with the account's name on the card")
	wardrobe.show_category(0)
	wardrobe.press(&"freshman_cap")
	wardrobe.show_category(3)
	wardrobe.press(&"uit_red")
	wardrobe.show_category(1)
	wardrobe.press(&"tee")
	await tap_action(&"toggle_bag")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		var row := server.accounts.player(server.login.account_of(peer))
		var stored := AvatarLook.from_json(str(row.avatar_json), wardrobe.catalog)
		return stored.get_id(&"bag") == &"uit_red"), "Closing sends the look and the server keeps it")
	var stored := AvatarLook.from_json(str(server.accounts.player(server.login.account_of(peer)).avatar_json), wardrobe.catalog)
	check(stored.get_id(&"accessory") == &"freshman_cap" and stored.get_id(&"top") == &"tee" and stored.lanyard, "with the cap, the tee and the lanyard")
	check(game._in_room and not game.room_screen.visible, "The room screen does not open again")
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.gameplay.player.paperdoll().look.get_id(&"bag") == &"uit_red"),
			"The local player wears the backpack")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		var node := other_net.room.player_node(peer)
		return node != null and node.paperdoll().look.get_id(&"bag") == &"uit_red"), "The other player sees it")
	other_net.disconnect_from_server()
	(other.holder as Node).free()
	game.net.disconnect_from_server()
	game.queue_free()
	server.stop()
	server.queue_free()
	await ticks(2)
