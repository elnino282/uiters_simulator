extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/toast_test.gd
## PR 1.3: the Toast (queue, timing, placement, pause, copy length) and the campus map lock (`toggle_map`, refusal,
## Esc closes, unlocked by default).

var ui: Control


func run_tests() -> void:
	ui = Control.new()
	ui.size = Vector2(640, 360)
	root.add_child(ui)
	await _test_toast()
	await _test_below()
	await _test_repeat_and_wrap()
	await _test_hold()
	_test_copy()
	await _test_map_lock()
	ui.free()
	await _test_shell()


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await ticks(1)


func _test_toast() -> void:
	var toast := (load("res://scenes/ui/toast.tscn") as PackedScene).instantiate() as Toast
	ui.add_child(toast)
	toast.seconds = 0.2
	await ticks(1)
	check(not toast.visible, "Starts hidden")
	toast.show_message(Toast.MAP_LOCKED)
	toast.show_message("Nhận: Thẻ sinh viên")
	await ticks(2)
	check(toast.visible and toast.current() == Toast.MAP_LOCKED, "The first message shows at once")
	check_eq(toast.pending(), 1, "The second waits in the queue")
	var rect := toast.get_global_rect()
	check(Rect2(8, 8, 624, 344).encloses(rect), "Inside the safe margin (%s)" % rect)
	check_eq(rect.position, rect.position.round(), "On whole pixels")
	check_eq(rect.end.x, 632.0, "Pinned to the right margin")
	check(rect.position.x >= 336.0, "Clear of the 320 px quest card on the left")
	paused = true
	await create_timer(0.4, true).timeout
	check_eq(toast.current(), Toast.MAP_LOCKED, "The timer stops while paused")
	paused = false
	await create_timer(0.3).timeout
	await ticks(1)
	check_eq(toast.current(), "Nhận: Thẻ sinh viên", "The next message follows")
	await create_timer(0.3).timeout
	await ticks(1)
	check(not toast.visible and toast.current() == "", "Hidden when the queue is empty")
	toast.free()


## The same notice again only keeps it longer; a long one wraps and stays in the right half (UX audit 2026-12-02).
func _test_repeat_and_wrap() -> void:
	var toast := (load("res://scenes/ui/toast.tscn") as PackedScene).instantiate() as Toast
	ui.add_child(toast)
	toast.seconds = 0.3
	await ticks(1)
	toast.show_message(Toast.MAP_LOCKED)
	await create_timer(0.2).timeout
	toast.show_message(Toast.MAP_LOCKED)
	check_eq(toast.pending(), 0, "The notice that shows is not queued again")
	await create_timer(0.2).timeout
	check_eq(toast.current(), Toast.MAP_LOCKED, "but shows longer")
	toast.show_message(Toast.MAP_INDOORS)
	toast.show_message(Toast.MAP_INDOORS)
	check_eq(toast.pending(), 1, "The last waiting notice is not queued twice")
	toast.free()
	toast = (load("res://scenes/ui/toast.tscn") as PackedScene).instantiate() as Toast
	ui.add_child(toast)
	await ticks(1)
	var long_text := "Không vào được phòng này vì phòng đã đủ người, hãy thử một phòng khác hoặc tạo phòng riêng"
	check(text_width(long_text) > Toast.MAX_TEXT_WIDTH, "The sample is wider than one row")
	toast.show_message(long_text)
	await ticks(2)
	check_eq(toast.current(), long_text, "The long notice shows")
	var label := toast.get_node("%Message") as Label
	check_eq(label.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART, "and wraps")
	check(label.get_line_count() > 1, "onto more rows (%d)" % label.get_line_count())
	var rect := toast.get_global_rect()
	check(Rect2(8, 8, 624, 344).encloses(rect) and rect.position.x >= 336.0, "inside the right half (%s)" % rect)
	toast.free()


## ONB-03: while a dialogue holds the toast, notices wait (the one showing with them) and then show one after another,
## each for its full time.
func _test_hold() -> void:
	var toast := (load("res://scenes/ui/toast.tscn") as PackedScene).instantiate() as Toast
	ui.add_child(toast)
	toast.seconds = 0.3
	await ticks(1)
	toast.show_message(Toast.ITEM_FORMAT % "Thẻ sinh viên")
	await create_timer(0.1).timeout
	toast.hold(true)
	toast.show_message(Toast.ITEM_FORMAT % "Áo đồng phục UIT")
	check(not toast.visible and toast.pending() == 2, "Held: nothing shows and both notices wait")
	await create_timer(0.6).timeout
	check(not toast.visible and toast.pending() == 2, "Held: none of them runs out meanwhile")
	toast.hold(false)
	check_eq(toast.current(), Toast.ITEM_FORMAT % "Thẻ sinh viên", "Released: the card shows first")
	await create_timer(0.25).timeout
	check_eq(toast.current(), Toast.ITEM_FORMAT % "Thẻ sinh viên", "for its full time")
	await create_timer(0.1).timeout
	await ticks(1)
	check_eq(toast.current(), Toast.ITEM_FORMAT % "Áo đồng phục UIT", "then the polo")
	await create_timer(0.35).timeout
	await ticks(1)
	check(not toast.visible and toast.pending() == 0, "then nothing")
	toast.free()


## Under a panel in the same corner (the shell's clock): below it while it shows, never behind it.
func _test_below() -> void:
	var panel := Panel.new()
	panel.position = Vector2(490, 6)
	panel.size = Vector2(144, 52)
	ui.add_child(panel)
	var toast := (load("res://scenes/ui/toast.tscn") as PackedScene).instantiate() as Toast
	toast.below = panel
	ui.add_child(toast)
	await ticks(1)
	toast.show_message(Toast.MAP_UNLOCKED)
	await ticks(2)
	var rect := toast.get_global_rect()
	check(not rect.intersects(panel.get_global_rect()), "Clear of the panel in its corner (%s)" % rect)
	check_eq(rect.position.y, 62.0, "4 px under the panel")
	check_eq(rect.end.x, 632.0, "Still pinned to the right margin")
	panel.hide()
	await ticks(1)
	check_eq(toast.get_global_rect().position.y, 8.0, "Back at the top margin when the panel hides")
	check_eq(toast.get_global_rect().size, rect.size, "with the same size")
	panel.show()
	await ticks(1)
	check_eq(toast.get_global_rect().position.y, 62.0, "and under it again when it returns")
	panel.size = Vector2(144, 74)
	await ticks(1)
	check_eq(toast.get_global_rect().position.y, 84.0, "and shifts when the panel grows (ClockPanel indoor/status line)")
	toast.free()
	panel.free()


## In the shell the clock owns the top-right corner (G10): a notice shows under it and over nothing else.
func _test_shell() -> void:
	var game := (load("res://scenes/main/game.tscn") as PackedScene).instantiate() as GameShell
	root.add_child(game)
	await ticks(3)
	check(game.toast.below == game.clock_panel and game.clock_panel.visible, "The shell's toast knows the clock, which shows while exploring")
	game.toast.show_message(Toast.ITEM_FORMAT % "Thẻ sinh viên")
	await ticks(2)
	var rect := game.toast.get_global_rect()
	check(game.toast.visible and Rect2(0, 0, 640, 360).encloses(rect), "The notice is on screen (%s)" % rect)
	for block: Control in [game.clock_panel, game.quest_hud, game.key_hints, game.room_panel]:
		check(not block.visible or not rect.intersects(block.get_global_rect()), "The notice is clear of " + block.name)
	# A dialogue holds the notices (ONB-03): they show once it closes.
	check(game.gameplay.modes.request(ModeController.Mode.DIALOGUE), "A dialogue takes the controls")
	check(not game.toast.visible and game.toast.pending() == 1, "Its notice waits while the dialogue is open")
	game.toast.show_message(Toast.ITEM_FORMAT % "Mũ tân sinh viên")
	check(not game.toast.visible, "and so does a new one")
	game.gameplay.modes.release(ModeController.Mode.DIALOGUE)
	check_eq(game.toast.current(), Toast.ITEM_FORMAT % "Thẻ sinh viên", "The dialogue closed: the first notice shows")
	check_eq(game.toast.pending(), 1, "and the cap waits its turn")
	game.queue_free()
	await ticks(1)


func _test_copy() -> void:
	for text in [Toast.MAP_UNLOCKED, Toast.MAP_LOCKED, Toast.PLAY_SPOTS]:
		check(text_width(text) <= Toast.MAX_TEXT_WIDTH, "Notice fits one row: " + text)
	for file in DirAccess.get_files_at("res://data/items"):
		# The folder also holds the item catalog (an ItemCatalog), which has no notice of its own.
		var item := load("res://data/items/" + file) as ItemDefinition if file.ends_with(".tres") else null
		if item != null:
			var text := Toast.ITEM_FORMAT % item.display_name
			check(text_width(text) <= Toast.MAX_TEXT_WIDTH, "Item notice fits one row: " + text)


func _test_map_lock() -> void:
	var map := CampusPixelMap.new()
	map.hide()
	ui.add_child(map)
	var refused := record(map.open_refused)
	check(not map.locked, "The map is unlocked by default (review scenes)")
	await _key(KEY_M)
	check(map.visible, "toggle_map (M) opens an unlocked map")
	await _key(KEY_ESCAPE)
	check(not map.visible, "Esc closes the map")
	map.set_locked(true)
	await _key(KEY_M)
	check(not map.visible and refused.size() == 1, "A locked map refuses to open and says so")
	map.set_locked(false)
	map.show()
	map.set_locked(true)
	check(not map.visible, "Locking closes an open map")
	map.free()
