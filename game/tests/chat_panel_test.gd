extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/chat_panel_test.gd
## G2c UI (Figma 57:76): the chat box (open, send, close, Esc, log), the emote bar and key hints, the name tag and
## chat bubble above a head, and the shell flow against a real server: joining shows the chat and "Bạn"; typing holds
## MENU so the player stands still; Esc closes the chat without pausing; a dialogue hides the bottom HUD.

const CHAT_PANEL := "res://scenes/ui/chat_panel.tscn"
const EMOTE_BAR := "res://scenes/ui/emote_bar.tscn"
const KEY_HINTS := "res://scenes/ui/key_hints.tscn"
const OVERHEAD := "res://scenes/ui/overhead_labels.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_chat_settings.cfg"
## Figma frames sit 10 px from the sides and 8 px from the bottom.
const SAFE := Rect2(8, 8, 624, 344)


func run_tests() -> void:
	await _test_panel()
	await _test_bottom_layout()
	await _test_overhead()
	await _test_shell_flow()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _mount(path: String) -> Node:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var scene := (load(path) as PackedScene).instantiate()
	cell.add_child(scene)
	await ticks(2)
	return scene


func _press(action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	await ticks(1)
	var release := InputEventAction.new()
	release.action = action
	Input.parse_input_event(release)
	await ticks(1)


func _test_panel() -> void:
	var panel := await _mount(CHAT_PANEL) as ChatPanel
	var input := panel.get_node("%Input") as LineEdit
	var sent := record(panel.message_submitted)
	var opened := record(panel.opened)
	check_eq(input.placeholder_text, "Nhấn Enter để chat…", "Placeholder copied from Figma")
	check_eq(input.max_length, ChatRules.MAX_LENGTH, "The field stops at 120 characters")
	await _press(&"chat_open")
	check(not panel.is_open(), "chat_open does nothing while the panel is disabled")
	panel.enabled = true
	await _press(&"chat_open")
	check(panel.is_open() and input.has_focus() and opened.size() == 1, "T or Enter opens the field and focuses it")
	input.text = "Chào cả phòng"
	input.text_submitted.emit(input.text)
	check_eq(sent, [["Chào cả phòng"]], "Enter sends the message")
	check(panel.is_open() and input.text.is_empty(), "and keeps the field open, emptied")
	input.text_submitted.emit("   ")
	check(not panel.is_open() and not input.has_focus(), "Enter on an empty field closes it and frees the keyboard")
	check_eq(sent.size(), 1, "An empty field sends nothing")
	await _press(&"chat_open")
	check(panel.is_open(), "Opens again")
	await _press(&"pause")
	check(not panel.is_open() and not input.has_focus(), "Esc closes the field")
	panel.add_message("Minh Anh", "ra sân bóng không?")
	panel.add_message("Gia Huy", "đợi tui đánh xong bài này")
	panel.add_system("Thu Trang đã vào phòng")
	check_eq(panel.log_text(), "Minh Anh: ra sân bóng không?\nGia Huy: đợi tui đánh xong bài này\nHệ thống: Thu Trang đã vào phòng", "The log reads like Figma")
	panel.add_message("Lan", "[b]không phải BBCode[/b]")
	check(panel.log_text().ends_with("Lan: [b]không phải BBCode[/b]"), "Messages are shown as plain text, not markup")
	for i in ChatPanel.MAX_MESSAGES + 5:
		panel.add_message("An", "tin %d" % i)
	check_eq(panel.log_text().split("\n").size(), ChatPanel.MAX_MESSAGES, "The log keeps the latest 50 messages")
	check(panel.log_text().ends_with("tin %d" % (ChatPanel.MAX_MESSAGES + 4)), "The newest message is last")
	panel.get_parent().free()


func _test_bottom_layout() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var rects: Array[Rect2] = []
	for path in [CHAT_PANEL, EMOTE_BAR, KEY_HINTS]:
		var node := (load(path) as PackedScene).instantiate() as Control
		cell.add_child(node)
	await ticks(3)
	for node in cell.get_children():
		var control := node as Control
		var rect := control.get_global_rect()
		rects.append(rect)
		check(SAFE.encloses(rect), "%s stays in the safe margin (%s)" % [control.name, rect])
		check_eq(rect.position, rect.position.round(), control.name + " sits on whole pixels")
		check_eq(rect.end.y, 352.0, control.name + " stands 8 px above the bottom")
		check_eq((control.get_theme_stylebox(&"panel") as StyleBoxTexture).region_rect, Rect2(0, 0, 48, 48), control.name + " is the kit's wood panel")
	check(rects[0].end.x < rects[1].position.x and rects[1].end.x < rects[2].position.x, "Chat, emote bar and key hints do not overlap")
	check_eq(rects[0].position.x, 10.0, "The chat box starts 10 px from the left (Figma 20)")
	check_eq(rects[0].size.x, 220.0, "and is 220 px wide (Figma 440)")
	check_eq(rects[1].position.x, 245.0, "The emote bar starts at 245 (Figma 490)")
	check_eq(rects[2].end.x, 630.0, "The key hints end 10 px from the right")
	var slots := (cell.get_child(1) as Control).find_children("Slot*", "Panel", true, false)
	check_eq(slots.size(), 6, "Six empty emote slots")
	check(slots.all(func(s: Panel) -> bool: return s.size == Vector2(22, 22)), "Each slot is 22×22 (Figma 44)")
	var keys: Array = cell.find_children("*", "KeyCap", true, false)
	check_eq(keys.map(func(k: KeyCap) -> String: return k.text), ["T", "M", "Esc"], "Keys T, M and Esc")
	for key: KeyCap in keys:
		check(key.size.y == KeyCap.HEIGHT and int(key.size.x) % 2 == 0, "Key %s is 19 px tall with an even width (%s)" % [key.text, key.size])
		check(text_width(key.text) <= key.size.x - 2.0 * (KeyCap.PADDING + 1.0), "Key %s fits its text" % key.text)
	var input := cell.get_node("ChatPanel").get_node("%Input") as LineEdit
	check(text_width(input.placeholder_text) <= input.size.x - input.get_theme_stylebox(&"normal").get_minimum_size().x, "The placeholder fits the field")
	cell.free()


func _test_overhead() -> void:
	var holder := Node2D.new()
	root.add_child(holder)
	var overhead := (load(OVERHEAD) as PackedScene).instantiate() as OverheadLabels
	overhead.bubble_seconds = 0.2
	holder.add_child(overhead)
	await ticks(1)
	check(not (overhead.get_node("Tag") as Label).visible, "No name, no tag")
	overhead.set_display_name("Minh Anh")
	var tag := overhead.get_node("Tag") as Label
	check(tag.visible and tag.size.y == 18.0, "The tag is one 18 px row (%s)" % tag.size)
	check(int(tag.size.x) % 2 == 0 and tag.position.x == -tag.size.x / 2.0, "The tag is centred over the head on whole pixels")
	check_eq(tag.position.y + tag.size.y, -OverheadLabels.GAP, "The tag sits 2 px above the head")
	overhead.say("Ra sân bóng không?")
	var bubble := overhead.get_node("Bubble") as Label
	await ticks(1)
	check_eq(overhead.bubble_text(), "Ra sân bóng không?", "say() shows the bubble")
	check(bubble.size.y == 22.0 and bubble.get_line_count() == 1, "A short message is one line (%s)" % bubble.size)
	check_eq(bubble.position.y + bubble.size.y, tag.position.y - OverheadLabels.GAP, "The bubble sits 2 px above the tag")
	check(int(bubble.size.x) % 2 == 0 and bubble.position.x == -bubble.size.x / 2.0, "The bubble is centred on whole pixels")
	overhead.say("x ".repeat(60).strip_edges())
	await ticks(1)
	check_eq(bubble.size.x, OverheadLabels.BUBBLE_MAX_WIDTH, "A long message wraps at 160 px")
	check(bubble.get_visible_line_count() <= OverheadLabels.BUBBLE_MAX_LINES and bubble.size.y <= 40.0, "and shows at most two lines (%s)" % bubble.size)
	await create_timer(0.3).timeout
	await ticks(1)
	check_eq(overhead.bubble_text(), "", "The bubble hides after its time")
	holder.free()


## The shell against a real server: join, the bottom HUD and "Bạn", chat while standing still, Esc, dialogue.
func _test_shell_flow() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var server := NetTestSupport.start_server(self)
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	var chat := game.chat_panel
	var modes := game.gameplay.modes
	await ticks(3)
	check(await NetTestSupport.login_shell(self, game, "Lan"), "Logging in opens the room screen (G3)")
	check(not game.key_hints.visible, "The room screen hides the bottom HUD")
	(game.room_screen.get_node("%NameInput") as LineEdit).text = "Lan"
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return chat.visible), "Joining shows the chat box")
	# The emote bar stays hidden until there are emotes (GameShell.EMOTES_READY, audit 2026-11-24).
	check(game.key_hints.visible and game.emote_bar.visible == GameShell.EMOTES_READY, "and the key hints; the emote bar only once it has emotes")
	var player := game.gameplay.player
	check_eq(player.overhead().display_name(), "Bạn", "'Bạn' shows above the player")
	check(await NetTestSupport.wait_until(self, func() -> bool: return chat.log_text().contains("Lan đã vào phòng")), "The log says the player joined")

	await _press(&"chat_open")
	check(chat.is_open() and modes.current() == ModeController.Mode.MENU, "T opens the chat and holds MENU")
	check(not player.controls_enabled, "The player cannot walk while typing")
	var before := player.global_position
	Input.action_press(&"move_right")
	await ticks(10)
	Input.action_release(&"move_right")
	check_eq(player.global_position, before, "Holding a move key while typing does not move the player")
	var input := chat.get_node("%Input") as LineEdit
	input.text = "Chào mọi người"
	input.text_submitted.emit(input.text)
	check(await NetTestSupport.wait_until(self, func() -> bool: return chat.log_text().ends_with("Lan: Chào mọi người")), "The message comes back from the server into the log")
	check_eq(player.overhead().bubble_text(), "Chào mọi người", "and into a bubble over the player")
	await _press(&"pause")
	check(not chat.is_open() and modes.is_exploring() and player.controls_enabled, "Esc closes the chat and gives the controls back")
	check(not paused and not (game.get_node("HUD/PauseMenu") as Control).visible, "without opening the pause menu")

	modes.request(ModeController.Mode.DIALOGUE)
	await ticks(1)
	check(not chat.visible and not game.emote_bar.visible and not game.key_hints.visible, "A dialogue hides the bottom HUD")
	await _press(&"chat_open")
	check(not chat.is_open(), "and chat cannot open during it")
	modes.release(ModeController.Mode.DIALOGUE)
	await ticks(1)
	check(chat.visible and game.key_hints.visible, "The bottom HUD comes back after it")

	server.stop()
	check(await NetTestSupport.wait_until(self, func() -> bool: return not chat.visible), "Losing the server hides the chat box")
	check(not game.emote_bar.visible and player.overhead().display_name() == "", "the emote bar and the 'Bạn' tag")
	# A lost connection asks what to do (ConnectionScreen, audit 2026-11-24); the HUD is back once the player goes on.
	check(game.connection_screen.visible and not game.key_hints.visible, "The connection screen holds the controls")
	(game.connection_screen.get_node("%Offline") as Button).pressed.emit()
	await ticks(1)
	check(game.key_hints.visible, "Out of a room only the key hints stay")
	game.queue_free()
	server.queue_free()
	await ticks(2)
