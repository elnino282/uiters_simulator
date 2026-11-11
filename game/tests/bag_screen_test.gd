extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/bag_screen_test.gd
## VS5: the bag (rows, selection, Mặc / Đang mặc, keys, layout) and the chapter-end screen (numbers, time format,
## arming, Esc, layout).

const SAFE := Rect2(8, 8, 624, 344)

var ui: Control


func run_tests() -> void:
	ui = Control.new()
	ui.size = Vector2(640, 360)
	root.add_child(ui)
	await _test_bag()
	await _test_bag_layout()
	_test_time_format()
	await _test_chapter_screen()
	ui.free()


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await ticks(1)


func _rows(worn: bool) -> Array[Dictionary]:
	return [
		{"id": &"item_admission_letter", "name": "Giấy báo nhập học", "description": "Tờ giấy.", "wearable": false, "worn": false},
		{"id": &"item_uit_shirt", "name": "Áo đồng phục UIT", "description": "Áo polo trắng.", "wearable": true, "worn": worn},
	] as Array[Dictionary]


func _bag() -> BagScreen:
	var bag := (load("res://scenes/ui/bag_screen.tscn") as PackedScene).instantiate() as BagScreen
	ui.add_child(bag)
	return bag


func _test_bag() -> void:
	var bag := _bag()
	await ticks(2)
	var wears := record(bag.wear_requested)
	var closes := record(bag.closed)
	var action := bag.get_node("%Action") as UiMenuButton
	var item_name := bag.get_node("%ItemName") as Label
	check(not bag.visible, "Starts hidden")
	check(item_name.text == BagScreen.EMPTY and not action.visible, "An empty bag says so")
	bag.set_items(_rows(false))
	await _key(KEY_I)
	check(bag.visible, "I opens it")
	var items := bag.get_node("%Items") as VBoxContainer
	check_eq(items.get_child_count(), 2, "One button per item")
	check((items.get_child(0) as Control).has_focus(), "The first item takes focus")
	check(item_name.text == "Giấy báo nhập học" and not action.visible, "Not wearable: no action")
	await tap_action(&"ui_down")
	check_eq(bag.selected_item(), &"item_uit_shirt", "↓ selects the next item")
	check(action.visible and action.text == BagScreen.WEAR and not action.disabled, "Wearable: Mặc")
	await tap_action(&"ui_accept")
	check(action.has_focus(), "Choosing the item moves focus to its action")
	await tap_action(&"ui_accept")
	check_eq(wears, [[&"item_uit_shirt"]], "Mặc asks to wear the shirt")
	var before := items.get_child(1)
	bag.set_items(_rows(true))
	check(items.get_child(1) == before, "Same items: the buttons are kept")
	check(action.text == BagScreen.WORN and action.disabled, "Worn: Đang mặc, locked")
	await _key(KEY_ESCAPE)
	check(not bag.visible and closes.size() == 1, "Esc closes it")
	await _key(KEY_I)
	await _key(KEY_I)
	check(not bag.visible, "I closes it too")
	bag.free()


func _test_bag_layout() -> void:
	var bag := _bag()
	await ticks(2)
	bag.set_items(_rows(false))
	bag.open()
	bag.select(1)
	await ticks(2)
	for control: Control in [bag.get_node("%Panel"), bag.get_node("%Items"), bag.get_node("%ItemName"), bag.get_node("%Description"), bag.get_node("%Action"), bag.get_node("%Close")]:
		var rect := control.get_global_rect()
		check(SAFE.encloses(rect), "%s stays inside the safe margin (%s)" % [control.name, rect])
		check_eq(rect.position, rect.position.round(), "%s on whole pixels" % control.name)
	for button in (bag.get_node("%Items") as VBoxContainer).get_children():
		_check_fits(button as Button)
	_check_fits(bag.get_node("%ItemName"))
	var shirt := load("res://data/items/item_uit_shirt.tres") as ItemDefinition
	var description := bag.get_node("%Description") as Label
	description.text = shirt.description
	await ticks(1)
	check(description.get_line_count() <= 3, "The shirt description fits in 3 lines")
	bag.free()


func _check_fits(control: Control) -> void:
	var font := control.get_theme_font(&"font")
	var text: String = control.get("text")
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, control.get_theme_font_size(&"font_size")).x
	check(width <= control.size.x, "Text fits: " + text)
	for c in text:
		check(font.has_char(c.unicode_at(0)), "VT323 has '%s'" % c)


func _test_time_format() -> void:
	check_eq(ChapterCompleteScreen.format_time(0.0), "0:00", "0 s")
	check_eq(ChapterCompleteScreen.format_time(65.9), "1:05", "65.9 s")
	check_eq(ChapterCompleteScreen.format_time(754.0), "12:34", "754 s")


func _test_chapter_screen() -> void:
	var screen := (load("res://scenes/ui/chapter_complete_screen.tscn") as PackedScene).instantiate() as ChapterCompleteScreen
	ui.add_child(screen)
	await ticks(2)
	var closes := record(screen.closed)
	var button := screen.get_node("%Continue") as UiMenuButton
	check(not screen.visible, "Starts hidden")
	screen.open(4, 6, 754.0)
	await ticks(2)
	check(screen.visible, "open() shows it")
	check_eq((screen.get_node("%Photos") as Label).text, "Ảnh: 4/6", "Photos")
	check_eq((screen.get_node("%Time") as Label).text, "Thời gian: 12:34", "Time")
	check(not button.has_focus(), "The button is not armed at once")
	await create_timer(ChapterCompleteScreen.ARM_SECONDS + 0.1).timeout
	check(button.has_focus(), "It takes focus after the arming delay")
	for control: Control in [screen.get_node("%Panel"), screen.get_node("%Photos"), screen.get_node("%Time"), screen.get_node("%Hook"), button]:
		var rect := control.get_global_rect()
		check(SAFE.encloses(rect), "%s stays inside the safe margin (%s)" % [control.name, rect])
		check_eq(rect.position, rect.position.round(), "%s on whole pixels" % control.name)
	for control: Control in [screen.get_node("Panel/Frame/Content/Title"), screen.get_node("%Hook"), button]:
		_check_fits(control)
	await _key(KEY_ESCAPE)
	check(not screen.visible and closes.size() == 1, "Esc closes it")
	screen.open(1, 6, 1.0)
	await create_timer(ChapterCompleteScreen.ARM_SECONDS + 0.1).timeout
	await tap_action(&"ui_accept")
	check(not screen.visible and closes.size() == 2, "Tiếp tục khám phá closes it")
	screen.free()
