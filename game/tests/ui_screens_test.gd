extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/ui_screens_test.gd
## Title screen, pause menu and Sổ tay frame follow docs/art/UI_STYLE.md: signals, first focus, keyboard
## navigation, locked button, pausing, overlay colour, tabs, progress bar and the static preview page.

const TITLE_SCREEN := "res://scenes/ui/title_screen.tscn"
const PAUSE_MENU := "res://scenes/ui/pause_menu.tscn"
const JOURNAL_SCREEN := "res://scenes/ui/journal_screen.tscn"
const PREVIEW := "res://scenes/tests/gallery/screens_preview.tscn"
const SCREEN_SIZE := Vector2(640, 360)
const BUTTON_HEIGHT := 32.0
const BUTTON_GAP := 4.0
const SAFE_MARGIN := 8.0


## Stands in for the campus map, which closes on Esc from _unhandled_key_input.
class EscapeOwner:
	extends Node
	var consumed: int = 0

	func _unhandled_key_input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			consumed += 1
			get_viewport().set_input_as_handled()


func run_tests() -> void:
	await _test_title_signals()
	await _test_title_navigation()
	await _test_title_web()
	await _test_title_save()
	await _test_title_layout()
	_test_pause_action()
	await _test_pause_open_close()
	await _test_pause_buttons()
	await _test_pause_layout()
	await _test_pause_yields_to_esc_owner()
	await _test_pause_freed_while_open()
	await _test_journal_tabs()
	await _test_journal_slots()
	await _test_journal_progress()
	await _test_journal_layout()
	await _test_journal_album()
	await _test_menu_button_look()
	await _test_preview()
	await _test_navigation_handlers()


func _test_title_signals() -> void:
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	var cell := await _mount(TITLE_SCREEN, {"handle_navigation": false})
	var screen := cell.get_child(0) as TitleScreen
	var start_calls := record(screen.start_requested)
	var quit_calls := record(screen.quit_requested)
	check_eq((screen.get_node("%Title") as Label).text, ProjectSettings.get_setting("application/config/name"), "Title comes from config/name")
	check((screen.get_node("%Start") as Button).has_focus(), "Bắt đầu takes first focus")
	await tap_action(&"ui_accept")
	check_eq(start_calls.size(), 1, "ui_accept on Bắt đầu emits start_requested")
	await tap_action(&"ui_down")
	await tap_action(&"ui_down")
	await tap_action(&"ui_accept")
	check_eq(quit_calls.size(), 1, "ui_accept on Thoát emits quit_requested")
	check(ResourceLoader.exists(TitleScreen.GAME_SCENE), "Bắt đầu points at a real scene")
	check_eq(ProjectSettings.get_setting("application/run/main_scene"), main_scene, "Main scene is unchanged")
	check_eq(TitleScreen.GAME_SCENE, "res://scenes/main/main.tscn", "Bắt đầu enters the campus")
	cell.free()


func _test_title_navigation() -> void:
	var cell := await _mount(TITLE_SCREEN, {"handle_navigation": false})
	var screen := cell.get_child(0) as TitleScreen
	var start := screen.get_node("%Start") as UiMenuButton
	var locked := screen.get_node("%Continue") as UiMenuButton
	var quit_button := screen.get_node("%Quit") as UiMenuButton
	var hint := screen.get_node("%Hint") as Label
	var start_calls := record(screen.start_requested)
	var quit_calls := record(screen.quit_requested)
	var locked_calls := record(locked.pressed)
	check(locked.disabled, "Tiếp tục is locked without a save")
	check_eq(hint.text, "", "No lock reason before the locked button has focus")
	await tap_action(&"ui_down")
	check(locked.has_focus(), "ui_down reaches the locked button")
	check(locked.shows_focus(), "Focused locked button shows the cursor")
	check(not hint.text.is_empty() and hint.text == locked.lock_reason, "Focused locked button shows why it is locked")
	await tap_action(&"ui_accept")
	check_eq(locked_calls.size() + start_calls.size() + quit_calls.size(), 0, "Locked button does not press")
	await tap_action(&"ui_down")
	check(quit_button.has_focus(), "ui_down moves past the locked button")
	check_eq(hint.text, "", "Lock reason clears when focus leaves")
	await tap_action(&"ui_down")
	check(quit_button.has_focus(), "ui_down stops at the last button")
	await tap_action(&"ui_up")
	await tap_action(&"ui_up")
	check(start.has_focus(), "ui_up returns to the first button")
	await tap_action(&"ui_left")
	check(start.has_focus(), "ui_left stays in the column")
	await tap_action(&"ui_right")
	check(start.has_focus(), "ui_right stays in the column")
	cell.free()


func _test_title_web() -> void:
	var cell := await _mount(TITLE_SCREEN, {"handle_navigation": false})
	var screen := cell.get_child(0) as TitleScreen
	var quit_button := screen.get_node("%Quit") as Button
	check(quit_button.visible, "Thoát shows on desktop")
	screen.apply_platform(true)
	check(not quit_button.visible, "Thoát hides on Web")
	await tap_action(&"ui_down")
	await tap_action(&"ui_down")
	check((screen.get_node("%Continue") as Button).has_focus(), "Focus never lands on the hidden Thoát")
	cell.free()


func _test_title_layout() -> void:
	var cell := await _mount(TITLE_SCREEN, {"handle_navigation": false})
	var screen := cell.get_child(0) as TitleScreen
	check_eq((screen.get_node("Background") as ColorRect).color.to_html(false), "674c3b", "Background is the wood colour")
	check_eq((screen.get_node("%Title") as Label).theme_type_variation, &"UiTitleLabel", "Game title uses the title tier")
	check_eq((screen.get_node("%Hint") as Label).theme_type_variation, &"UiMetaLabel", "Lock reason uses the label tier")
	_check_list([screen.get_node("%Start"), screen.get_node("%Continue"), screen.get_node("%Quit")], "Title")
	_check_screen(screen, "Title")
	cell.free()


func _test_pause_action() -> void:
	check(InputMap.has_action(&"pause"), "InputMap has the pause action")
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	check(InputMap.event_is_action(esc, &"pause"), "Physical Esc triggers pause")


func _test_pause_open_close() -> void:
	var cell := await _mount(PAUSE_MENU, {"handle_navigation": false})
	var menu := cell.get_child(0) as PauseMenu
	var opened_calls := record(menu.opened)
	var closed_calls := record(menu.closed)
	check(not menu.visible, "Pause menu starts hidden")
	check(not paused, "Tree starts running")
	check_eq(menu.process_mode, Node.PROCESS_MODE_ALWAYS, "Pause menu keeps processing while paused")
	await tap_action(&"pause")
	check(menu.visible and menu.is_open(), "pause opens the menu")
	check(paused, "Opening pauses the tree")
	check((menu.get_node("%Resume") as Button).has_focus(), "Tiếp tục takes first focus")
	await tap_action(&"ui_down")
	var desk := menu.get_node("%Desk") as UiMenuButton
	check(desk.has_focus() and desk.disabled, "ui_down reaches Về bàn phát thẻ, locked by default (VS7)")
	check_eq(desk.lock_reason, "Qua cổng trước đã", "The desk button says why it is locked")
	await tap_action(&"ui_down")
	check((menu.get_node("%ToTitle") as Button).has_focus(), "ui_down works while paused")
	await tap_action(&"pause")
	check(not menu.visible and not menu.is_open(), "pause closes the menu")
	check(not paused, "Closing resumes the tree")
	check_eq(root.gui_get_focus_owner(), null, "Closing leaves no menu focus behind")
	await _tap_key(KEY_ESCAPE)
	check(menu.visible and paused, "The real Esc key opens the menu")
	await _tap_key(KEY_ESCAPE)
	check(not menu.visible and not paused, "The real Esc key closes the menu")
	check_eq(opened_calls.size(), 2, "opened fires once per open")
	check_eq(closed_calls.size(), 2, "closed fires once per close")
	cell.free()


func _test_pause_buttons() -> void:
	var cell := await _mount(PAUSE_MENU, {"handle_navigation": false})
	var menu := cell.get_child(0) as PauseMenu
	var title_calls := record(menu.title_requested)
	menu.open()
	await tap_action(&"ui_accept")
	check(not menu.visible and not paused, "Tiếp tục closes the menu and resumes")
	check_eq(title_calls.size(), 0, "Tiếp tục does not leave the game")
	menu.open()
	check((menu.get_node("%Resume") as Button).has_focus(), "Reopening resets focus to Tiếp tục")
	var desk_calls := record(menu.desk_requested)
	await tap_action(&"ui_down")
	await tap_action(&"ui_accept")
	check(desk_calls.is_empty() and menu.visible, "The locked desk button does nothing")
	menu.set_desk_available(true)
	await tap_action(&"ui_accept")
	check(desk_calls.size() == 1 and not menu.visible and not paused, "Về bàn phát thẻ closes the menu, then asks")
	menu.open()
	await tap_action(&"ui_down")
	await tap_action(&"ui_down")
	await tap_action(&"ui_accept")
	check_eq(title_calls.size(), 1, "One press emits title_requested (the game saves first, VS6)")
	check_eq((menu.get_node("%ToTitle") as Button).text, "Về màn hình chính", "No second-press warning")
	check(not menu.visible and not paused, "Leaving for the title screen resumes the tree")
	check(ResourceLoader.exists(PauseMenu.TITLE_SCENE), "Về màn hình chính points at a real scene")
	cell.free()


func _test_pause_layout() -> void:
	var cell := await _mount(PAUSE_MENU, {"handle_navigation": false})
	var menu := cell.get_child(0) as PauseMenu
	menu.open()
	await ticks(2)
	var overlay := menu.get_node("%Overlay") as ColorRect
	check_eq(overlay.color.to_html(false), "222034", "Overlay is the ink colour")
	check_eq(overlay.color.a8, 179, "Overlay alpha is 179/255")
	check_eq(overlay.get_global_rect(), Rect2(Vector2.ZERO, SCREEN_SIZE), "Overlay covers the whole screen")
	var panel := (menu.get_node("%Panel") as Control).get_global_rect()
	check_eq(panel.get_center(), SCREEN_SIZE / 2.0, "Panel sits in the middle of the screen")
	check_eq((menu.get_node("%Title") as Label).theme_type_variation, &"UiTitleLabel", "Pause title uses the title tier")
	check_eq((menu.get_node("%Title") as Label).text, "Tạm dừng", "Pause title text")
	_check_list([menu.get_node("%Resume"), menu.get_node("%Desk"), menu.get_node("%ToTitle")], "Pause")
	var key_text := ""
	for row in (menu.get_node("%Keys") as Control).get_children():
		check_eq((row as Label).theme_type_variation, &"UiMetaLabel", "The key list uses the label tier")
		key_text += (row as Label).text + "\n"
	check(key_text.contains("Tab") and key_text.contains("M bản đồ") and key_text.contains("E tương tác"), "Pause lists the game keys")
	check(key_text.contains("C chụp") and key_text.contains("J sổ tay") and key_text.contains("I túi"), "Pause lists the menu keys (VS7)")
	_check_screen(menu, "Pause")
	menu.close()
	cell.free()


## The campus map keeps Esc while it is open: it closes first and the game does not pause.
func _test_pause_yields_to_esc_owner() -> void:
	var cell := await _mount(PAUSE_MENU, {"handle_navigation": false})
	var menu := cell.get_child(0) as PauseMenu
	var esc_owner := EscapeOwner.new()
	cell.add_child(esc_owner)
	await _tap_key(KEY_ESCAPE)
	check_eq(esc_owner.consumed, 1, "An _unhandled_key_input owner sees Esc first")
	check(not menu.visible and not paused, "A consumed Esc does not pause the game")
	esc_owner.free()
	await _tap_key(KEY_ESCAPE)
	check(menu.visible and paused, "Esc pauses once nothing else claims it")
	menu.close()
	cell.free()


func _test_pause_freed_while_open() -> void:
	var cell := await _mount(PAUSE_MENU, {"handle_navigation": false})
	(cell.get_child(0) as PauseMenu).open()
	check(paused, "Menu is open before it is freed")
	cell.free()
	check(not paused, "Freeing an open menu does not leave the tree paused")


func _test_journal_tabs() -> void:
	var cell := await _mount(JOURNAL_SCREEN)
	var screen := cell.get_child(0) as JournalScreen
	var tabs := screen.get_node("%Tabs") as UiTabBar
	var places := screen.get_node("%PlacesPage") as Control
	var people := screen.get_node("%PeoplePage") as Control
	var close_button := screen.get_node("%Close") as UiMenuButton
	var closed_calls := record(screen.closed)
	check(not screen.visible, "Sổ tay starts hidden")
	screen.open()
	await ticks(2)
	check(screen.visible, "open() shows the screen")
	check(tabs.has_focus(), "The tab bar takes first focus")
	check_eq(tabs.tab_count, 2, "Sổ tay has two tabs")
	check(places.is_visible_in_tree() and not people.is_visible_in_tree(), "First tab shows the first page")
	await tap_action(&"ui_right")
	check_eq(tabs.current_tab, 1, "ui_right changes the tab")
	check(people.is_visible_in_tree() and not places.is_visible_in_tree(), "Second tab shows the second page")
	await tap_action(&"ui_left")
	check_eq(tabs.current_tab, 0, "ui_left changes the tab back")
	check(places.is_visible_in_tree() and not people.is_visible_in_tree(), "First page returns")
	await tap_action(&"ui_down")
	check(close_button.has_focus(), "ui_down moves from the tabs to Đóng")
	await tap_action(&"ui_up")
	check(tabs.has_focus(), "ui_up returns to the tabs")
	await tap_action(&"ui_down")
	await tap_action(&"ui_accept")
	check(not screen.visible, "Đóng closes the screen")
	check_eq(closed_calls.size(), 1, "Đóng emits closed")
	cell.free()


func _test_journal_slots() -> void:
	var cell := await _mount(JOURNAL_SCREEN)
	var screen := cell.get_child(0) as JournalScreen
	screen.open()
	await ticks(2)
	var grid := screen.get_node("%PlacesGrid") as GridContainer
	check(grid.get_child_count() > 0, "The page has slots")
	for slot in grid.get_children():
		var label := slot.get_node("%Title") as Label
		check_eq(label.text, "???", "Undiscovered slot shows ???")
		check_eq(label.theme_type_variation, &"UiMetaLabel", "??? uses the label tier")
		check(not (slot.get_node("%Check") as UiCheckMark).checked, "Undiscovered slot has no check")
	var meta_color := screen.get_theme_color(&"font_color", &"UiMetaLabel")
	check_eq(meta_color.to_html(false), "987051", "??? is #987051")
	var paper := (screen.get_node("Panel/Frame") as Control).get_theme_stylebox(&"panel", &"UiFrame") as StyleBoxFlat
	check_eq(paper.bg_color.to_html(false), "eee5cf", "??? sits on the paper colour")
	screen.set_entry(0, 1, "Mục đã xong", true)
	var slot := grid.get_child(1)
	check_eq((slot.get_node("%Title") as Label).text, "Mục đã xong", "A shown entry replaces ???")
	check_eq((slot.get_node("%Title") as Label).theme_type_variation, &"", "A shown entry uses body text")
	check((slot.get_node("%Check") as UiCheckMark).checked, "A finished entry shows the check")
	check_eq(UiMarks.DONE.to_html(false), "527a49", "The check is #527a49")
	check_eq((grid.get_child(0).get_node("%Title") as Label).text, "???", "Other slots stay undiscovered")
	cell.free()


func _test_journal_progress() -> void:
	var cell := await _mount(JOURNAL_SCREEN)
	var screen := cell.get_child(0) as JournalScreen
	screen.open()
	await ticks(2)
	var bar := screen.get_node("%Progress") as UiProgressBar
	var label := screen.get_node("%Percent") as Label
	var inner_width := bar.size.x - 2.0
	check_eq(bar.size.x, roundf(bar.size.x), "Bar width is a whole pixel count")
	check_eq(bar.size.y, 12.0, "Bar height")
	check_eq(bar.fill_width(), 0, "Bar starts empty")
	screen.set_progress(40)
	check_eq(label.text, "40%", "Label shows the percentage")
	check_eq(bar.fill_width(), roundi(inner_width * 0.4), "Fill follows the percentage")
	screen.set_progress(100)
	check_eq(bar.fill_width(), int(inner_width), "Full bar fills the frame exactly")
	screen.set_progress(150)
	check_eq(bar.percent, 100, "Percent clamps high")
	check_eq(label.text, "100%", "Label shows the clamped value")
	screen.set_progress(-5)
	check_eq(bar.percent, 0, "Percent clamps low")
	check_eq(UiProgressBar.BORDER.to_html(false), "674c3b", "Bar border colour")
	check_eq(UiProgressBar.TRACK.to_html(false), "dfbf8a", "Bar track colour")
	check_eq(UiProgressBar.FILL.to_html(false), "a4bb72", "Bar fill colour")
	check_eq(UiProgressBar.FILL_EDGE.to_html(false), "527a49", "Bar bottom row colour")
	cell.free()


func _test_journal_layout() -> void:
	var cell := await _mount(JOURNAL_SCREEN)
	var screen := cell.get_child(0) as JournalScreen
	screen.open()
	await ticks(2)
	var panel := screen.get_node("%Panel") as Control
	var tabs := screen.get_node("%Tabs") as Control
	check(tabs.get_index() > panel.get_index(), "The tab bar stands after the panel in the tree")
	check_eq(tabs.get_global_rect().end.y, panel.get_global_rect().position.y, "Tabs stand on the panel's top line")
	check_eq(panel.get_global_rect(), Rect2(8, 40, 624, 312), "Panel keeps the safe margin")
	_check_screen(screen, "Journal")
	await tap_action(&"ui_right")
	await ticks(2)
	_check_screen(screen, "Journal second page")
	cell.free()


## PR 1.4: the album card shows the focused place slot; undiscovered slots show ??? whatever they are given.
func _test_journal_album() -> void:
	var cell := await _mount(JOURNAL_SCREEN)
	var screen := cell.get_child(0) as JournalScreen
	var location := load("res://data/locations/loc_toa_e_door.tres") as CampusLocation
	var title := screen.get_node("%CardTitle") as Label
	var image := screen.get_node("%CardImage") as TextureRect
	screen.set_place(0, location.album_title, true, location.album_image, location.album_appearance, location.album_note)
	screen.set_place(1, "Bí mật", false, location.album_image, "lộ", "lộ")
	screen.open()
	await ticks(2)
	check_eq(title.text, location.album_title, "The card shows slot 1 at first")
	check(image.texture == location.album_image, "with its picture")
	check_eq((screen.get_node("%CardAppearance") as Label).text, location.album_appearance, "and its appearance line")
	check_eq((screen.get_node("%CardNote") as Label).text, JournalScreen.FICTION_FORMAT % location.album_note, "and the note marked as fiction")
	var grid := screen.get_node("%PlacesGrid") as GridContainer
	check_eq(grid.columns, 3, "Places sit in three columns")
	var second := grid.get_child(1) as JournalSlot
	check_eq((second.get_node("%Title") as Label).text, "???", "An undiscovered slot hides its name")
	second.grab_focus()
	await ticks(1)
	check_eq(screen.selected_place(), 1, "Focusing a slot selects it")
	check(title.text == "???" and image.texture == null, "The card hides an undiscovered place")
	check_eq((screen.get_node("%CardAppearance") as Label).text, JournalScreen.NOT_TAKEN, "and says it is not taken yet")
	check_eq((second.get_node("%Title") as Label).theme_type_variation, &"UiInkLabel", "The focused slot uses ink text on the highlight")
	await tap_action(&"ui_left")
	check_eq(screen.selected_place(), 0, "Arrow keys move between slots")
	_check_screen(screen, "Journal album")
	var page := (screen.get_node("%PlacesPage") as Control).get_global_rect()
	check(page.encloses((screen.get_node("%Card") as Control).get_global_rect()), "The card fits on the page")
	cell.free()


func _test_menu_button_look() -> void:
	var cell := await _mount(TITLE_SCREEN, {"handle_navigation": false})
	var screen := cell.get_child(0) as TitleScreen
	var start := screen.get_node("%Start") as UiMenuButton
	var locked := screen.get_node("%Continue") as UiMenuButton
	var quit_button := screen.get_node("%Quit") as UiMenuButton
	check(start.get_theme_stylebox(&"focus") is StyleBoxEmpty, "The focus style cannot paint over other states")
	check_eq(_bg(start, &"normal"), "e5ac69", "Focused button uses the focus colour")
	check_eq(start.get_theme_color(&"font_color").to_html(false), "222034", "Focused button uses the ink text")
	check_eq(_bg(start, &"pressed"), "c49a6c", "Pressed colour stays available while focused")
	check_eq(_bg(quit_button, &"normal"), "dfbf8a", "Unfocused button keeps the normal colour")
	check_eq(quit_button.get_theme_color(&"font_color").to_html(false), "3f3f55", "Unfocused button keeps the normal text")
	check(not quit_button.shows_focus(), "Unfocused button has no cursor")
	check_eq(UiMenuButton.INNER_BORDER.to_html(false), "674c3b", "Inner border colour")
	check_eq(UiMarks.INK.to_html(false), "222034", "Cursor colour")
	var text_left := (start.size.x - 10.0 * start.text.length()) / 2.0
	var cursor := start.cursor_origin()
	check(cursor.x + UiMarks.CURSOR_SIZE.x < text_left, "Cursor stands left of the label")
	check(cursor.x >= 2.0, "Cursor stays inside the borders")
	check_eq(cursor, cursor.floor(), "Cursor sits on whole pixels")
	await tap_action(&"ui_down")
	check_eq(_bg(locked, &"disabled"), "c7c7b3", "Focused locked button keeps the locked colour")
	check_eq(locked.get_theme_color(&"font_disabled_color").to_html(false), "696a6a", "Focused locked button keeps the locked text")
	check(locked.get_draw_mode() == BaseButton.DRAW_DISABLED, "Focused locked button still draws as locked")
	check_eq(_bg(start, &"normal"), "dfbf8a", "Losing focus restores the normal colour")
	start.focus_look = true
	check(start.shows_focus() and not start.has_focus(), "focus_look draws focus without taking it")
	check_eq(_bg(start, &"normal"), "e5ac69", "focus_look uses the focus colour")
	start.focus_look = false
	check_eq(_bg(start, &"normal"), "dfbf8a", "Clearing focus_look restores the normal colour")
	cell.free()


func _test_preview() -> void:
	var host_button := Button.new()
	root.add_child(host_button)
	host_button.grab_focus()
	var preview := (load(PREVIEW) as PackedScene).instantiate() as Control
	root.add_child(preview)
	await process_frame
	await process_frame
	await process_frame
	check(host_button.has_focus(), "Preview leaves the host page's focus alone")
	host_button.free()
	check_eq(preview.size, Vector2(1920, 360), "Preview is three screens wide")
	check_eq(preview.theme, null, "Preview inherits the project theme")
	var samples: Array[Control] = preview.get("samples")
	check_eq(samples.size(), 3, "Preview lists its samples")
	for i in samples.size():
		var cell := Rect2(640.0 * i, 0, 640, 360)
		check(samples[i].is_visible_in_tree(), "Preview shows " + samples[i].name)
		check_eq(samples[i].get_global_rect(), cell, samples[i].name + " fills its own cell")
		_check_inside(samples[i], cell)
	check(not paused, "Preview does not pause the tree")
	check_eq(root.gui_get_focus_owner(), null, "Preview takes no focus")
	var title := preview.get_node("ScreenTitle/TitleScreen") as TitleScreen
	var menu := preview.get_node("ScreenPause/PauseMenu") as PauseMenu
	var journal := preview.get_node("ScreenJournal/JournalScreen") as JournalScreen
	check((title.get_node("%Start") as UiMenuButton).shows_focus(), "Title sample draws the focused look")
	check_eq((journal.get_node("%Progress") as UiProgressBar).percent, 40, "Journal sample shows 40%")
	check((journal.get_node("%PlacesGrid").get_child(0).get_node("%Check") as UiCheckMark).checked, "Journal sample has a finished entry")
	check_eq((journal.get_node("%PlacesGrid").get_child(1).get_node("%Title") as Label).text, "???", "Journal sample keeps ??? slots")
	await tap_action(&"pause")
	await tap_action(&"ui_accept")
	check(not paused and not menu.is_open(), "Preview ignores Esc")
	check(menu.visible and title.visible, "Preview stays as it was")
	preview.free()


## VS6: a save unlocks Tiếp tục and moves first focus to it; Bắt đầu over a save asks for a second press, and
## leaving the button cancels the question.
func _test_title_save() -> void:
	var service := SaveService.new(SaveService.default_path())
	check(service.save(GameState.new().to_snapshot()), "A test save is written")
	var cell := await _mount(TITLE_SCREEN, {"handle_navigation": false})
	var screen := cell.get_child(0) as TitleScreen
	var start := screen.get_node("%Start") as UiMenuButton
	var resume := screen.get_node("%Continue") as UiMenuButton
	var starts := record(screen.start_requested)
	var resumes := record(screen.continue_requested)
	check(not resume.disabled and resume.has_focus(), "A save unlocks Tiếp tục and gives it first focus")
	await tap_action(&"ui_accept")
	check_eq(resumes.size(), 1, "Tiếp tục asks to resume")
	start.grab_focus()
	await tap_action(&"ui_accept")
	check(starts.is_empty() and start.text == TitleScreen.CONFIRM_NEW_TEXT, "Bắt đầu over a save asks first")
	resume.grab_focus()
	check_eq(start.text, TitleScreen.START_TEXT, "Leaving the button cancels the question")
	start.grab_focus()
	await tap_action(&"ui_accept")
	await tap_action(&"ui_accept")
	check_eq(starts.size(), 1, "The second press starts a new game")
	var font := start.get_theme_font(&"font")
	check(font.get_string_size(TitleScreen.CONFIRM_NEW_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, start.get_theme_font_size(&"font_size")).x + 16 <= start.size.x, "The question fits the button with its cursor")
	cell.free()
	service.delete()


## The thin handlers really change scene: title -> campus, then pause menu -> title.
func _test_navigation_handlers() -> void:
	var cell := await _mount(TITLE_SCREEN)
	await tap_action(&"ui_accept")
	await ticks(3)
	check_eq(current_scene.scene_file_path, TitleScreen.GAME_SCENE, "Bắt đầu enters the game scene")
	cell.free()
	var menu := (load(PAUSE_MENU) as PackedScene).instantiate() as PauseMenu
	current_scene.add_child(menu)
	await ticks(1)
	menu.open()
	await tap_action(&"ui_down")
	await tap_action(&"ui_down")
	await tap_action(&"ui_accept")
	await ticks(3)
	check(not paused, "Leaving for the title screen leaves the tree running")
	check_eq(current_scene.scene_file_path, PauseMenu.TITLE_SCENE, "Về màn hình chính opens the title screen")
	current_scene.free()


## Mounts a scene in a 640x360 cell, as the game viewport and the gallery both do.
func _mount(path: String, properties: Dictionary = {}) -> Control:
	var cell := Control.new()
	cell.size = SCREEN_SIZE
	root.add_child(cell)
	var scene := (load(path) as PackedScene).instantiate() as Control
	for key: String in properties:
		scene.set(key, properties[key])
	cell.add_child(scene)
	await ticks(2)
	return cell


func _tap_key(keycode: Key) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = keycode
	press.pressed = true
	Input.parse_input_event(press)
	await ticks(1)
	var release := InputEventKey.new()
	release.physical_keycode = keycode
	release.pressed = false
	Input.parse_input_event(release)
	await ticks(1)


func _bg(button: Button, style: StringName) -> String:
	return (button.get_theme_stylebox(style) as StyleBoxFlat).bg_color.to_html(false)


## §4: buttons are 32 px tall, 4 px apart.
func _check_list(buttons: Array, label: String) -> void:
	for i in buttons.size():
		var rect: Rect2 = (buttons[i] as Control).get_global_rect()
		check_eq(rect.size.y, BUTTON_HEIGHT, "%s button %d height" % [label, i])
		if i > 0:
			var previous: Rect2 = (buttons[i - 1] as Control).get_global_rect()
			check_eq(rect.position.y - previous.end.y, BUTTON_GAP, "%s button %d gap" % [label, i])


## Every visible control sits on whole pixels inside the safe margin and has no text it cannot show.
func _check_screen(screen: Control, label: String) -> void:
	var safe := Rect2(Vector2.ZERO, SCREEN_SIZE).grow(-SAFE_MARGIN)
	for control: Control in _visible_controls(screen):
		var rect := control.get_global_rect()
		var where := "%s %s" % [label, control.name]
		check_eq(rect.position, rect.position.round(), where + " position is on whole pixels")
		check_eq(rect.size, rect.size.round(), where + " size is on whole pixels")
		if control is ColorRect or control == screen:
			continue
		check(safe.encloses(rect), where + " stays inside the safe margin")
		_check_text(control, where)


func _check_text(control: Control, where: String) -> void:
	var text: String = control.get("text") if control is Label or control is Button else ""
	if control is TabBar:
		for i in (control as TabBar).tab_count:
			text += (control as TabBar).get_tab_title(i)
	var font := control.get_theme_font(&"font")
	for c in text:
		check(font.has_char(c.unicode_at(0)), "%s: VT323 has '%s'" % [where, c])
	if control is Label or control is Button:
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, control.get_theme_font_size(&"font_size")).x
		check(width <= control.size.x, where + " text fits")


func _check_inside(screen: Control, cell: Rect2) -> void:
	for control: Control in _visible_controls(screen):
		check(cell.encloses(control.get_global_rect()), "%s stays in its cell" % control.name)


func _visible_controls(node: Node) -> Array[Control]:
	var found: Array[Control] = []
	if node is Control and (node as Control).is_visible_in_tree():
		found.append(node as Control)
	for child in node.get_children():
		found.append_array(_visible_controls(child))
	return found
