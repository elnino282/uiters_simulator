extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/chat_panel_test.gd
## G2c UI (Figma 57:76): the chat box (open, send, close, Esc, log), the key hints, the name tag and
## chat bubble above a head, and the shell flow against a real server: joining shows the chat and "Bạn"; typing holds
## MENU so the player stands still; Esc closes the chat without pausing; a dialogue hides the bottom HUD.

const CHAT_PANEL := "res://scenes/ui/chat_panel.tscn"
const KEY_HINTS := "res://scenes/ui/key_hints.tscn"
const OVERHEAD := "res://scenes/ui/overhead_labels.tscn"
const TOUCH_HUD := "res://scenes/ui/touch/campus_touch_hud.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_chat_settings.cfg"
## Figma frames sit 10 px from the sides and 8 px from the bottom.
const SAFE := Rect2(8, 8, 624, 344)


func run_tests() -> void:
	await _test_panel()
	await _test_composer()
	await _test_finder()
	await _test_bottom_layout()
	await _test_touch_layout()
	await _test_chat_settings()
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
	check_eq(input.placeholder_text, ChatPanel.ROOM_PLACEHOLDER, "The empty field says what Tab does")
	# Folded (owner, 2026-11-28): closed, the box is a thin line with the key that opens it.
	var log := panel.get_node("%Log") as Control
	var hint := panel.get_node("%Hint") as Button
	check(panel.is_folded() and hint.visible and not input.is_visible_in_tree() and not log.visible, "Closed, the box folds to its key hint")
	check_eq(panel.theme_type_variation, &"HudChip", "as a thin line")
	check(panel.size.y <= 26.0 and panel.size.x < 80.0, "that takes little of the screen (%s)" % panel.size)
	check_eq(panel.get_global_rect().end.y, 352.0, "and stands 8 px above the bottom")
	await _press(&"chat_open")
	check(not panel.is_open(), "chat_open does nothing while the panel is disabled")
	panel.enabled = true
	await _press(&"chat_open")
	check(panel.is_open() and input.has_focus() and opened.size() == 1, "T or Enter opens the field and focuses it")
	await ticks(1)
	check(input.is_editing(), "and starts editing it, so the Web build's text input (IME) is on after a key")
	# The N/120 count (UX audit 2026-12-02): from 90 characters, in the accent from 110.
	var counter := panel.get_node("%Counter") as Label
	for pair: Array in [[ChatPanel.COUNT_FROM - 1, false], [ChatPanel.COUNT_FROM, true], [ChatPanel.COUNT_WARN, true]]:
		input.text = "a".repeat(pair[0])
		input.text_changed.emit(input.text)
		check_eq(counter.visible, pair[1], "The count shows at %d characters: %s" % [pair[0], pair[1]])
	check_eq(counter.text, "%d/%d" % [ChatPanel.COUNT_WARN, ChatRules.MAX_LENGTH], "as N/120")
	check_eq(counter.get_theme_color(&"font_color"), panel.get_theme_color(&"whisper_color", &"ChatLog"), "in the accent near the end")
	input.text = "a".repeat(ChatPanel.COUNT_FROM)
	input.text_changed.emit(input.text)
	check(counter.get_theme_color(&"font_color") != panel.get_theme_color(&"whisper_color", &"ChatLog"), "and in the plain colour before")
	input.clear()
	input.text_changed.emit(input.text)
	check(not counter.visible, "An empty field has no count")
	await ticks(1)
	check(not panel.is_folded() and not hint.visible and log.visible and panel.theme_type_variation == &"OnlinePanel", "Open, it is the whole box")
	check_eq(log.size.y, ChatPanel.LOG_HEIGHT, "with six lines of log")
	check_eq(log.mouse_filter, Control.MOUSE_FILTER_STOP, "that the wheel scrolls")
	check_eq(panel.get_global_rect().size.x, ChatPanel.OPEN_WIDTH, "220 px wide (Figma 440)")
	check_eq((panel.get_theme_stylebox(&"panel") as StyleBoxTexture).region_rect, Rect2(0, 0, 48, 48), "in the kit's wood panel")
	check(text_width(input.placeholder_text) <= input.size.x - input.get_theme_stylebox(&"normal").get_minimum_size().x, "The placeholder fits the field")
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
	check(panel.is_folded() and not log.visible, "With nothing said, the closed box shows no lines")
	var unread := record(panel.unread_changed)
	var hint_label := panel.get_node("%HintLabel") as Label
	panel.add_message("Minh Anh", "ra sân bóng không?")
	await ticks(1)
	check(log.visible and log.size.y == ChatPanel.RECENT_HEIGHT and hint.visible, "A message shows on the folded box, two lines high")
	check_eq(log.mouse_filter, Control.MOUSE_FILTER_IGNORE, "and lets clicks through to the campus")
	check(panel.unread() == 1 and unread == [[1]] and hint_label.text == "Chat · 1", "It counts as unread on the folded box")
	panel.add_system("Thu Trang đã vào phòng")
	check_eq(panel.unread(), 1, "System lines are not counted")
	panel.add_message("Bạn", "chờ chút", false)
	check_eq(panel.unread(), 1, "nor the player's own messages")
	check(panel.get_global_rect().end.y == 352.0 and SAFE.encloses(panel.get_global_rect()), "which stays in its corner")
	await ticks(int(ChatPanel.RECENT_SECONDS * 60.0) + 2)
	check(not log.visible and hint.visible, "and leaves after a while")
	hint.pressed.emit()
	await ticks(1)
	check(panel.is_open() and panel.unread() == 0 and unread.back() == [0], "A click on the folded box opens it and clears the count")
	check_eq(hint_label.text, "Chat", "which the box no longer shows")
	await _press(&"pause")
	panel.set_touch_enabled(true)
	await ticks(1)
	check(panel.is_folded() and not hint.visible and not input.is_visible_in_tree(), "On touch the closed box folds too, without a key: the Chat button opens it (owner, 2026-12-01)")
	check(log.visible and panel.self_modulate.a == 1.0, "Just closed, it shows the last lines")
	await ticks(int(ChatPanel.RECENT_SECONDS * 60.0) + 2)
	check(not log.visible and panel.self_modulate.a == 0.0, "then, with no lines to show, leaves no empty chip")
	panel.open()
	await ticks(1)
	check(input.is_visible_in_tree() and log.size.y == ChatPanel.TOUCH_LOG_HEIGHT, "Open on touch it keeps three lines above the keyboard")
	check(input.size.x >= 120.0, "and its field shows a short sentence beside the three buttons (%s px)" % input.size.x)
	panel.close()
	panel.set_touch_enabled(false)
	panel.add_message("Gia Huy", "đợi tui đánh xong bài này")
	check_eq(panel.log_text(), "Minh Anh: ra sân bóng không?\nHệ thống: Thu Trang đã vào phòng\nBạn: chờ chút\nGia Huy: đợi tui đánh xong bài này", "The log reads like Figma")
	panel.add_message("Lan", "[b]không phải BBCode[/b]")
	check(panel.log_text().ends_with("Lan: [b]không phải BBCode[/b]"), "Messages are shown as plain text, not markup")
	for i in ChatPanel.MAX_MESSAGES + 5:
		panel.add_message("An", "tin %d" % i)
	check_eq(panel.log_text().split("\n").size(), ChatPanel.MAX_MESSAGES, "The log keeps the latest %d messages" % ChatPanel.MAX_MESSAGES)
	check(panel.log_text().ends_with("tin %d" % (ChatPanel.MAX_MESSAGES + 4)), "The newest message is last")
	# Reading back: scrolled up, new lines are counted below and one click goes back down.
	panel.open()
	await ticks(2)
	var bar := (log as RichTextLabel).get_v_scroll_bar()
	var new_below := panel.get_node("%NewBelow") as Button
	check(bar.max_value > bar.page, "Fifty lines overflow the open log, so it scrolls")
	bar.value = 0.0
	await ticks(1)
	panel.add_message("An", "tin mới 1")
	panel.add_message("An", "tin mới 2")
	await ticks(1)
	check(panel.new_below() == 2 and new_below.visible and new_below.text == "Xem 2 tin mới", "Scrolled up, new lines are counted below (%d)" % panel.new_below())
	check_eq(bar.value, 0.0, "without pulling the view down")
	new_below.pressed.emit()
	await ticks(1)
	check(panel.new_below() == 0 and not new_below.visible, "The button goes back to the newest line")
	check(bar.value >= bar.max_value - bar.page - 1.0, "at the bottom")
	# Every fixed text of the box has its glyphs in the font that draws it (a missing one shows as a box on Web).
	var log_font := (log as RichTextLabel).get_theme_font(&"normal_font")
	for text in [ChatPanel.ROOM_PLACEHOLDER, ChatPanel.PRIVATE_PLACEHOLDER, ChatPanel.TOUCH_PLACEHOLDER, ChatPanel.HINT_TEXT, ChatPanel.UNREAD_FORMAT, ChatPanel.PLACE_FORMAT,
			ChatPanel.PRIVATE_PREFIX_FORMAT, ChatPanel.PRIVATE_OUT_FORMAT, ChatPanel.PRIVATE_IN_FORMAT, ChatPanel.SENDING_FORMAT, ChatPanel.FAILED_FORMAT, ChatPanel.OFFLINE_FORMAT]:
		check(_missing_glyphs(log_font, text).is_empty(), "The chat font draws '%s' (missing: %s)" % [text, _missing_glyphs(log_font, text)])
	check(_missing_glyphs(new_below.get_theme_font(&"font"), ChatPanel.NEW_BELOW_FORMAT).is_empty(), "The new-lines count's font draws its text")
	# A speaker's name opens that player's card (PD-097).
	var names := record(panel.name_pressed)
	(log as RichTextLabel).meta_clicked.emit([7, "Lan"])
	check(names.size() == 1 and names[0].slice(0, 2) == [7, "Lan"], "A name in the log asks for that player's card")
	panel.close()
	panel.get_parent().free()


func _missing_glyphs(font: Font, text: String) -> String:
	var missing := ""
	for c in text:
		if not font.has_char(c.unicode_at(0)):
			missing += c
	return missing


func _test_bottom_layout() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var rects: Array[Rect2] = []
	for path in [CHAT_PANEL, KEY_HINTS]:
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
	for index in 2:
		check_eq((cell.get_child(index) as Control).theme_type_variation, &"HudChip", "%s is a thin line" % cell.get_child(index).name)
		check(rects[index].size.y <= 26.0, "%s is at most 26 px tall (%s)" % [cell.get_child(index).name, rects[index].size])
	check(rects[0].end.x < rects[1].position.x, "Chat and key hints do not overlap")
	check_eq(rects[0].position.x, 8.0, "The chat box starts 8 px from the left")
	check_eq(rects[1].end.x, 632.0, "The key hints end 8 px from the right")
	# The key hints always spell the keys out (owner, 2026-12-07).
	var hints := cell.get_child(1) as KeyHints
	var map_label := hints.get_node("Row/MapLabel") as Control
	var menu_label := hints.get_node("Row/MenuLabel") as Control
	check(map_label.visible and menu_label.visible, "The key hints say what M and Esc do")
	hints.set_map_available(false)
	check(not (hints.get_node("Row/MapKey") as Control).visible and not map_label.visible and menu_label.visible, "Where there is no map, M is not offered")
	hints.set_map_available(true)
	await ticks(1)
	check(map_label.visible and hints.get_global_rect().end.x == 632.0, "and back outdoors it is, still in the corner (%s)" % hints.size)
	# Nói nhanh lives in the chat box alone (owner, 2026-12-08): the bottom of the HUD has no bar for it.
	check_eq(Array(ChatPanel.QUICK_LINES), ["Chào!", "Tới ngay", "Chờ chút", "Hay quá!"], "The owner's four quick lines (2026-12-07)")
	check_eq(cell.find_children("*", "PanelContainer", false, false).size(), 2, "Two chips at the bottom: the chat box and the key hints")
	var keys: Array = cell.find_children("*", "KeyCap", true, false)
	check_eq(keys.map(func(k: KeyCap) -> String: return k.text), ["Enter", "M", "Esc"], "Keys Enter, M and Esc")
	for key: KeyCap in keys:
		check(key.size.y == KeyCap.HEIGHT and int(key.size.x) % 2 == 0, "Key %s is 19 px tall with an even width (%s)" % [key.text, key.size])
		check(text_width(key.text) <= key.size.x - 2.0 * (KeyCap.PADDING + 1.0), "Key %s fits its text" % key.text)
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


## Emoji go into the draft, quick lines go out at once where the box writes to, and 120 characters never cut an emoji.
func _test_composer() -> void:
	var panel := await _mount(CHAT_PANEL) as ChatPanel
	var cell := panel.get_parent()
	panel.enabled = true
	panel.set_room_name("Phòng UIT")
	panel.set_friends({5: true, 6: false})
	var said := record(panel.message_submitted)
	var whispered := record(panel.whisper_submitted)
	panel.open()
	await ticks(2)
	var input := panel.get_node("%Input") as LineEdit
	var emoji := panel.get_node("%Emoji") as Button
	var quick := panel.get_node("%Quick") as Button
	var emojis := panel.get_node("%EmojiDrawer") as Control
	var lines := panel.get_node("%QuickDrawer") as Control
	check(not emojis.visible and not lines.visible, "The drawers start closed")
	emoji.pressed.emit()
	check(emojis.visible and not lines.visible and emojis.get_child_count() == ChatEmoji.PICKER.size(), "😀 opens the emoji")
	await ticks(2)
	check(SAFE.encloses(panel.get_global_rect()), "and the box stays on screen (%s)" % panel.get_global_rect())
	var font := ThemeDB.get_project_theme().default_font if ThemeDB.get_project_theme() != null else panel.get_theme_default_font()
	for one: String in ChatEmoji.PICKER + ["👍🏽", "👩\u200d🎓", "🇻🇳"]:
		check(Array(range(one.length())).all(func(i: int) -> bool: return font.has_char(one.unicode_at(i))), "The font draws %s" % one)
	input.text = "ab"
	input.caret_column = 1
	(emojis.get_child(16) as Button).pressed.emit()
	check_eq(input.text, "a❤️b", "An emoji goes in where the caret is")
	check(said.is_empty() and emojis.visible, "and nothing is sent")
	# A click on a slot gives it the focus first: the field keeps its selection, and the emoji takes its place.
	var heart := emojis.get_child(16) as Button
	input.text = "Xin chào!"
	panel._on_text_changed(input.text)
	input.grab_focus()
	input.select(8, 9)
	heart.grab_focus()
	check(heart.has_focus() and input.get_selected_text() == "!", "The selection stays while an emoji slot has the focus")
	heart.pressed.emit()
	check_eq(input.text, "Xin chào❤️", "An emoji takes the place of the selected text")
	check(not input.has_selection() and input.caret_column == 10, "with the caret after it")
	var packed := "x".repeat(120)
	input.text = packed
	panel._on_text_changed(packed)
	input.grab_focus()
	input.select(10, 12)
	heart.grab_focus()
	heart.pressed.emit()
	check_eq(input.text, "x".repeat(10) + "❤️" + "x".repeat(108), "On a full line it fits in the place of two characters")
	input.grab_focus()
	input.select(10, 11)
	heart.grab_focus()
	heart.pressed.emit()
	check(input.text == "x".repeat(10) + "❤️" + "x".repeat(108) and input.get_selected_text() == "❤️".left(1), "Too long for the place of one: the line and the selection stay as they were")
	input.deselect()
	input.text = "a❤️b"
	panel._on_text_changed(input.text)
	quick.pressed.emit()
	check(lines.visible and not emojis.visible, "Nói nhanh takes the drawer's place")
	check_eq((panel.get_node("%QuickTitle") as Label).text, "Gửi ngay cho phòng UIT", "and says where it goes")
	var hay := panel.get_node("%QuickRow").get_child(3) as Button
	hay.pressed.emit()
	check(said == [["Hay quá!"]] and input.text == "a❤️b" and not lines.visible, "A quick line goes to the room at once; the draft stays")
	panel.start_whisper(5, "Minh Anh")
	quick.pressed.emit()
	check_eq((panel.get_node("%QuickTitle") as Label).text, "Gửi ngay cho riêng Minh Anh", "In a private conversation it goes to that friend")
	hay.pressed.emit()
	check(whispered == [[5, "Hay quá!"]] and said.size() == 1, "and not to the room")
	panel.start_whisper(6, "Lan")
	quick.pressed.emit()
	check(hay.disabled, "To a friend who is offline it cannot be sent")
	panel.send_quick("Hay quá!")
	check_eq(whispered.size(), 1, "and nothing goes out")
	panel.select(ChatPanel.ROOM)
	# Typing and pasting at the limit.
	var full := "x".repeat(118)
	input.text = full
	panel._on_text_changed(full)
	var typed := full + "👩\u200d🎓"
	input.text = typed
	input.caret_column = typed.length()
	panel._on_text_changed(typed)
	check_eq(input.text, full, "An emoji that does not fit whole is left out")
	input.text = full.left(60) + "y".repeat(10) + full.right(58)
	panel._on_text_changed(input.text)
	check(input.text == full.left(60) + "yy" + full.right(58) and input.caret_column == 62, "A paste in the middle is cut to what fits; the rest stays")
	panel.insert_emoji("🔥")
	check_eq(input.text.length(), 120, "A full line takes no emoji")
	panel.set_touch_enabled(true)
	emoji.pressed.emit()
	await ticks(2)
	check(not (panel.get_node("%Log") as Control).visible and panel.get_global_rect().end.y <= 190.0, "On touch the drawer takes the log's place, above the keyboard (%s)" % panel.get_global_rect())
	var shown := emojis.get_children().filter(func(b: Button) -> bool: return b.visible)
	check(shown.size() == 16 and shown.all(func(b: Button) -> bool: return b.size.x >= 44.0 and b.size.y >= 44.0), "with two rows of finger-sized emoji")
	panel.close()
	check(not emojis.visible, "Closing the box closes the drawer")
	cell.free()


## On touch (Figma A08, owner 2026-12-01): the chat box folded to its last lines, the stick and the
## right buttons share the bottom without overlapping; the Chat button carries the unread count.
func _test_touch_layout() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var chat := (load(CHAT_PANEL) as PackedScene).instantiate() as ChatPanel
	var hud := (load(TOUCH_HUD) as PackedScene).instantiate() as CampusTouchHud
	for node in [chat, hud]:
		cell.add_child(node)
	chat.set_touch_enabled(true)
	hud.configure(true, true, true)
	chat.unread_changed.connect(hud.set_chat_unread)
	chat.add_message("Minh Anh", "ra sân bóng không?")
	await ticks(3)
	var rects := {"chat": chat.get_global_rect(),
			"stick": (hud.get_node("%Stick") as Control).get_global_rect(),
			"buttons": (hud.get_node("RightButtons") as Control).get_global_rect()}
	for key: String in rects:
		check(SAFE.encloses(rects[key]), "%s stays on screen (%s)" % [key, rects[key]])
	var keys := rects.keys()
	for i in keys.size():
		for j in range(i + 1, keys.size()):
			check(not (rects[keys[i]] as Rect2).intersects(rects[keys[j]]), "%s and %s do not overlap" % [keys[i], keys[j]])
	check_eq(hud.chat_unread(), 1, "The Chat button counts the unread message")
	chat.open()
	check_eq(hud.chat_unread(), 0, "and clears once the chat opens")
	# A finger drag scrolls the open log (RichTextLabel takes the wheel and its bar only).
	for i in ChatPanel.MAX_MESSAGES:
		chat.add_message("An", "tin %d" % i, true, "", 7)
	await ticks(3)
	var log := chat.get_node("%Log") as RichTextLabel
	var bar := log.get_v_scroll_bar()
	var bottom := bar.value
	check(bar.max_value > bar.page and bottom >= bar.max_value - bar.page - 1.0, "The open touch log overflows and starts at its last line")
	var at := log.get_global_rect().get_center()
	var names := record(chat.name_pressed)
	await _drag_log(at, 30.0)
	check_eq(bar.value, bottom - 30.0, "Dragging a finger down 30 px shows 30 px of older lines")
	log.meta_clicked.emit([7, "An"])
	check(names.is_empty(), "Lifting the finger after a drag opens nobody's card")
	chat.add_message("An", "tin mới")
	await ticks(1)
	var new_below := chat.get_node("%NewBelow") as Button
	check(chat.new_below() == 1 and new_below.visible and bar.value == bottom - 30.0, "Scrolled up by finger, a new line is counted below")
	await _drag_log(at, -400.0)
	check(chat.new_below() == 0 and not new_below.visible, "Dragging back to the bottom clears the count")
	await _drag_log(at, 0.0)
	log.meta_clicked.emit([7, "An"])
	check(names.size() == 1 and names[0].slice(0, 2) == [7, "An"], "A tap without a drag still opens the speaker's card")
	chat.set_touch_enabled(false)
	await ticks(3)
	bar.value = 0.0
	await _drag_log(log.get_global_rect().get_center(), -30.0)
	check_eq(bar.value, 0.0, "Without touch mode a drag leaves the log alone")
	cell.free()


## A finger pressed at `at` on the log, dragged `down` pixels in three steps and lifted (through the real GUI input).
func _drag_log(at: Vector2, down: float) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = at
	touch.pressed = true
	root.push_input(touch)
	for i in 3 if down != 0.0 else 0:
		var drag := InputEventScreenDrag.new()
		drag.position = at + Vector2(0.0, down * (i + 1) / 3.0)
		drag.relative = Vector2(0.0, down / 3.0)
		root.push_input(drag)
	var lift := InputEventScreenTouch.new()
	lift.position = at + Vector2(0.0, down)
	root.push_input(lift)
	await ticks(1)


## Chat settings and places (chat audit P1-5, P1-8): a speaker elsewhere is named with the place, the text can be
## larger, and the settings turn bubbles and join lines off.
func _test_chat_settings() -> void:
	check(ChatRules.is_presence_line("Lan đã vào phòng") and ChatRules.is_presence_line("Lan đã rời phòng"), "Join and leave lines are known")
	check(not ChatRules.is_presence_line("Gửi chậm lại: mỗi giây một tin"), "other system lines are not")
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var panel := (load(CHAT_PANEL) as PackedScene).instantiate() as ChatPanel
	var net := NetClient.new()
	for node in [panel, net]:
		cell.add_child(node)
	await ticks(1)
	panel.add_message("Lan", "ai lên Tòa A không", true, "Tòa A")
	check(panel.log_text().ends_with("Lan · Tòa A: ai lên Tòa A không"), "A speaker elsewhere is named with the place")
	var log := panel.get_node("%Log") as RichTextLabel
	var folded := log.custom_minimum_size.y
	panel.set_text_large(true)
	await ticks(1)
	check(log.get_theme_font_size(&"normal_font_size") == ChatPanel.TEXT_LARGE and log.custom_minimum_size.y > folded, "Large text is larger, and the folded lines grow with it")
	panel.set_text_large(false)
	var path := "user://test_chat_settings_p18.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var local := LocalSettings.new(path)
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	cell.add_child(player)
	await ticks(1)
	var chat := ChatWiring.new(net, panel, null, func() -> Player: return player, func() -> LevelPresence: return null)
	chat.apply_settings(local)
	check(not panel.is_text_large(), "By default the text is normal")
	net.system_message.emit("Chi đã vào phòng")
	check(panel.log_text().ends_with("Hệ thống: Chi đã vào phòng"), "and join lines show")
	local.set_value(SettingsPage.SECTION, SettingsPage.CHAT_LARGE, true)
	local.set_value(SettingsPage.SECTION, SettingsPage.CHAT_BUBBLES, false)
	local.set_value(SettingsPage.SECTION, SettingsPage.CHAT_PRESENCE, false)
	chat.apply_settings(LocalSettings.new(path))
	check(panel.is_text_large(), "The saved setting makes the text large")
	net.system_message.emit("Chi đã rời phòng")
	net.system_message.emit("Gửi chậm lại: mỗi giây một tin")
	check(not panel.log_text().contains("Chi đã rời phòng") and panel.log_text().ends_with("Gửi chậm lại: mỗi giây một tin"), "Join and leave lines can be hidden, not other system lines")
	# Expressions (item 13): apart from the bubbles.
	chat._on_friends({"friends": [{"id": 5, "online": true, "peer": 70}]})
	check(chat.shows_expressions(70) and chat.shows_expressions(80), "Everyone's expressions show by default, with the bubbles off too")
	local.set_value(SettingsPage.SECTION, SettingsPage.EXPRESSIONS_FRIENDS, true)
	chat.apply_settings(LocalSettings.new(path))
	check(chat.shows_expressions(70) and not chat.shows_expressions(80), "Only friends' when so asked")
	chat.set_hidden(70, true)
	check(not chat.shows_expressions(70), "and not those of someone whose chat is hidden")
	chat.set_hidden(70, false)
	local.set_value(SettingsPage.SECTION, SettingsPage.EXPRESSIONS_REDUCED, true)
	chat.apply_settings(LocalSettings.new(path))
	check(not chat.shows_expressions(70), "None when reduced")
	var menu := (load("res://scenes/ui/game_menu.tscn") as PackedScene).instantiate() as GameMenu
	cell.add_child(menu)
	await ticks(1)
	var page := menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	var changed := record(page.chat_settings_changed)
	page.open(LocalSettings.new(path), "Lan")
	check((page.get_node("%TextLarge") as Button).button_pressed and not (page.get_node("%TextLarge") as Button).disabled, "Cài đặt shows the saved chat text size, no longer locked")
	check(not (page.get_node("%ChatBubbles") as Button).button_pressed and not (page.get_node("%ChatPresence") as Button).button_pressed, "and the chat toggles")
	check((page.get_node("%ExpressionsReduced") as Button).button_pressed and (page.get_node("%ExpressionsFriends") as Button).button_pressed, "and the expressions")
	page.restore_defaults()
	check(not bool(LocalSettings.new(path).value(SettingsPage.SECTION, SettingsPage.EXPRESSIONS_REDUCED, true)), "The defaults show every expression")
	var saved := LocalSettings.new(path)
	check(changed.size() == 1 and not bool(saved.value(SettingsPage.SECTION, SettingsPage.CHAT_LARGE, true))
			and bool(saved.value(SettingsPage.SECTION, SettingsPage.CHAT_BUBBLES, false)), "Khôi phục mặc định saves the defaults back and says the chat settings changed once")
	check(not (page.get_node("%TextLarge") as Button).button_pressed, "and shows them")
	cell.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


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
	var pointer := game.get_node("HUD/ObjectivePointer") as ObjectivePointer
	for path: String in ["%Stick", "RightButtons", "%MenuBtn"]:
		check(pointer.avoid.has(game.touch_hud.get_node(path) as Control), "The quest arrow keeps clear of the touch HUD's %s" % path)
	check(await NetTestSupport.login_shell(self, game, "Lan"), "Logging in opens the room screen (G3)")
	check(not game.key_hints.visible, "The room screen hides the bottom HUD")
	# Another student already stands on the spawn: the shell's player steps aside when it joins (chat audit A1).
	var other: Dictionary = NetTestSupport.make_client(self, "ClientMai")
	(other.net as NetClient).connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return (other.net as NetClient).is_online()), "A second client connects")
	check(await NetTestSupport.login(self, other, "Mai"), "and logs in")
	(other.net as NetClient).join("Mai", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return (other.net as NetClient).room_code == RoomRules.PUBLIC_CODE), "and joins the shared room first")
	var spawn := game.gameplay.player.global_position
	(game.room_screen.get_node("%NameInput") as LineEdit).text = "Lan"
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return chat.visible), "Joining shows the chat box")
	check(game.key_hints.visible and game.get_node_or_null("HUD/EmoteBar") == null, "and the key hints; the HUD has no quick-line bar (owner, 2026-12-08)")
	var player := game.gameplay.player
	check_eq(player.overhead().display_name(), "Bạn", "'Bạn' shows above the player")
	check(await NetTestSupport.wait_until(self, func() -> bool: return player.global_position.distance_to(spawn) >= 24.0),
			"The second member steps off the spawn (%s → %s)" % [spawn, player.global_position])
	check(player.global_position == player.global_position.round(), "onto whole pixels")
	await ticks(2)
	check((game.key_hints as KeyHints).shows_move_hint(), "A step aside is no walk: the key hints still say how to move (ONB-01)")
	check(not game.key_hints.get_global_rect().intersects(chat.get_global_rect()),
			"and they stay clear of the chat box (%s, %s)" % [game.key_hints.get_global_rect(), chat.get_global_rect()])
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.chat.speakers_here().size() == 2), "The bubble arranger sees both students")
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
	# A Vietnamese IME (Telex composes with W, A, S, D) can swallow a key's release while the field has the keys
	# (playtest 2026-11-28): the move key then stays "pressed" and walked the player once the chat closed.
	var stuck := InputEventKey.new()
	stuck.physical_keycode = KEY_W
	stuck.pressed = true
	Input.parse_input_event(stuck)
	await ticks(1)
	check(Input.is_action_pressed(&"move_up"), "A move key pressed while typing whose release never arrives")
	await _press(&"pause")
	check(not chat.is_open() and modes.is_exploring() and player.controls_enabled, "Esc closes the chat and gives the controls back")
	before = player.global_position
	await ticks(10)
	check(not Input.is_action_pressed(&"move_up") and player.global_position == before, "does not walk the player when the chat closes")
	check(not paused and not (game.get_node("HUD/PauseMenu") as Control).visible, "without opening the pause menu")
	# Right after a line (owner, 2026-12-01: three at once, then one a second): the quick line is not refused.
	chat.open()
	chat.send_quick(ChatPanel.QUICK_LINES[0])
	check(await NetTestSupport.wait_until(self, func() -> bool: return chat.log_text().ends_with("Lan: Chào!")), "A quick line of the chat box goes through the chat, even right after a message")
	check_eq(player.overhead().bubble_text(), "Chào!", "into a bubble")
	await _press(&"pause")
	check(not chat.is_open() and modes.is_exploring(), "and Esc closes the box again")
	# A lost connection picked up again rejoins the same room: the lines stay (P1-9); another room starts empty.
	var lines := chat.log_text()
	game._on_room_joined(RoomRules.PUBLIC_CODE)
	check_eq(chat.log_text(), lines, "Joining the same room again keeps the chat")
	game._on_room_joined("ABC234")
	check_eq(chat.log_text(), "", "Another room starts with an empty chat")
	game._on_room_joined(RoomRules.PUBLIC_CODE)
	check_eq(chat.unread(), 0, "The player's own quick line is not unread")

	modes.request(ModeController.Mode.DIALOGUE)
	await ticks(1)
	check(not chat.visible and not game.key_hints.visible, "A dialogue hides the bottom HUD")
	await _press(&"chat_open")
	check(not chat.is_open(), "and chat cannot open during it")
	modes.release(ModeController.Mode.DIALOGUE)
	await ticks(1)
	check(chat.visible and game.key_hints.visible, "The bottom HUD comes back after it")

	server.stop()
	check(await NetTestSupport.wait_until(self, func() -> bool: return not chat.visible), "Losing the server hides the chat box")
	check(player.overhead().display_name() == "", "and the 'Bạn' tag")
	# A lost connection asks what to do (ConnectionScreen, audit 2026-11-24); the HUD is back once the player goes on.
	check(game.connection_screen.visible and not game.key_hints.visible, "The connection screen holds the controls")
	(game.connection_screen.get_node("%Offline") as Button).pressed.emit()
	await ticks(1)
	check(game.key_hints.visible, "Out of a room only the key hints stay")
	(other.net as NetClient).disconnect_from_server()
	(other.holder as Node).free()
	game.queue_free()
	server.queue_free()
	await ticks(2)


## Tab in the field finds a friend to write to (owner, 2026-12-08): the list narrows as the player types, Up and Down
## move the mark, Enter opens that friend's conversation; Tab or Esc goes back to the line being written.
func _test_finder() -> void:
	var panel := await _mount(CHAT_PANEL) as ChatPanel
	var cell := panel.get_parent()
	panel.enabled = true
	panel.set_room_name("Phòng UIT")
	panel.set_friends({5: true, 6: false, 7: true, 8: true}, {5: "Minh Anh", 6: "Lan", 7: "Đức", 8: "Lan"})
	var said := record(panel.message_submitted)
	var whispered := record(panel.whisper_submitted)
	var input := panel.get_node("%Input") as LineEdit
	var finder := panel.get_node("%Finder") as Control
	var list := panel.get_node("%FinderList") as Control
	var title := panel.get_node("%FinderTitle") as Label
	var prefix := panel.get_node("%Prefix") as Button
	var rows := func() -> Array:
		return list.get_children().filter(func(row: Button) -> bool: return row.visible).map(func(row: Button) -> String: return row.text)
	await _press(&"ui_focus_next")
	check(not panel.is_finding() and not panel.is_open(), "Closed, Tab does not reach the chat box")
	panel.open()
	await ticks(2)
	check(not finder.visible and prefix.is_visible_in_tree() and prefix.text == "Phòng UIT:", "Open, the box writes to the room, as the prefix says")
	input.text = "đang viết dở"
	await _press(&"ui_focus_next")
	check(panel.is_finding() and finder.visible, "Tab in the field starts finding a friend")
	check(not (panel.get_node("%Log") as Control).visible, "The list takes the log's place")
	check(input.text == "" and input.placeholder_text == ChatPanel.FIND_PLACEHOLDER and input.has_focus(), "The field is now the search, still under the keys")
	check(prefix.is_visible_in_tree() and prefix.text == ChatPanel.FIND_PREFIX, "after \"Tới\"")
	check_eq(rows.call(), ["> Đức", "Lan", "Minh Anh", "Lan · ngoại tuyến"], "Every friend is listed, those online first, the first one marked")
	check(SAFE.encloses(panel.get_global_rect()), "and the box stays on screen (%s)" % panel.get_global_rect())
	input.text = "LAN"
	input.text_changed.emit(input.text)
	check_eq(rows.call(), ["> Lan", "Lan · ngoại tuyến"], "Typing narrows the list, whatever the capitals")
	input.text = "duc"
	input.text_changed.emit(input.text)
	check_eq(rows.call(), ["> Đức"], "and whatever the marks")
	input.text = "zz"
	input.text_changed.emit(input.text)
	check(rows.call().is_empty() and title.text == ChatPanel.FIND_NONE, "A name nobody carries says so")
	input.text_submitted.emit(input.text)
	check(panel.is_finding() and panel.is_open() and said.is_empty() and whispered.is_empty(), "and Enter then neither sends nor closes")
	input.text = "an"
	input.text_changed.emit(input.text)
	check_eq(rows.call(), ["> Lan", "Minh Anh", "Lan · ngoại tuyến"], "\"an\" finds three friends")
	await _press(&"ui_down")
	check_eq(rows.call(), ["Lan", "> Minh Anh", "Lan · ngoại tuyến"], "Down moves the mark")
	await _press(&"ui_up")
	await _press(&"ui_up")
	check_eq(rows.call(), ["Lan", "Minh Anh", "> Lan · ngoại tuyến"], "and Up goes round")
	await _press(&"ui_down")
	await _press(&"ui_down")
	input.text_submitted.emit(input.text)
	check(not panel.is_finding() and not finder.visible and panel.whisper_target() == 5, "Enter opens the conversation with the friend marked")
	check((panel.get_node("%Log") as Control).visible, "and the log is back")
	check(input.text == "" and prefix.text == "Tới Minh Anh:" and said.is_empty() and whispered.is_empty(), "with an empty line to that friend, and nothing sent yet")
	input.text = "ê"
	input.text_submitted.emit(input.text)
	check_eq(whispered, [[5, "ê"]], "The next line goes to that friend")
	# Tab in a friend's field goes back to the room's; the next search starts on that friend, selected.
	await _press(&"ui_focus_next")
	check(not panel.is_finding() and panel.whisper_target() == ChatPanel.ROOM and input.text == "đang viết dở", "Tab in a friend's field goes back to the room's line")
	await _press(&"ui_focus_next")
	check(panel.is_finding() and input.text == "Minh Anh" and input.get_selected_text() == "Minh Anh", "Tab again asks for a friend, starting on the last one, selected")
	check_eq(rows.call(), ["> Minh Anh"], "who is the one listed")
	await _press(&"ui_focus_next")
	check(not panel.is_finding() and panel.whisper_target() == 5 and input.text == "", "and one more Tab writes to that friend again")
	# Two friends of one name are told apart by account, not by name.
	await _press(&"ui_focus_next")
	await _press(&"ui_focus_next")
	input.text = "lan"
	input.text_changed.emit(input.text)
	await _press(&"ui_down")
	input.text_submitted.emit(input.text)
	check_eq(panel.whisper_target(), 6, "The second Lan is the offline one's own conversation")
	check((panel.get_node("%Status") as Label).visible, "which says that friend is offline")
	# Going back keeps what was being written.
	panel.select(ChatPanel.ROOM)
	check_eq(input.text, "đang viết dở", "The room still holds its unfinished line")
	await _press(&"ui_focus_next")
	input.text = "mi"
	input.text_changed.emit(input.text)
	await _press(&"ui_focus_next")
	check(not panel.is_finding() and panel.whisper_target() == 5 and whispered.size() == 1, "Tab completes the name typed: the field writes to that friend, nothing sent")
	await _press(&"ui_focus_next")
	check(panel.whisper_target() == ChatPanel.ROOM and input.text == "đang viết dở", "and Tab goes back to the room's line")
	await _press(&"ui_focus_next")
	input.text = "zz"
	input.text_changed.emit(input.text)
	await _press(&"ui_focus_next")
	check(not panel.is_finding() and input.text == "đang viết dở" and panel.whisper_target() == ChatPanel.ROOM, "Tab on a name nobody carries goes back to the line")
	await _press(&"ui_focus_next")
	await _press(&"pause")
	check(not panel.is_finding() and panel.is_open() and input.text == "đang viết dở", "Esc leaves the search first, not the box")
	await _press(&"pause")
	check(not panel.is_open(), "and then closes the box")
	# The mark stays on the friend when the list is sorted again, and never moves to another friend by itself.
	var all_online := {5: true, 6: false, 7: true, 8: true}
	var all_names := {5: "Minh Anh", 6: "Lan", 7: "Đức", 8: "Lan"}
	panel.open()
	await ticks(2)
	await _press(&"ui_focus_next")
	input.text = ""
	input.text_changed.emit(input.text)
	await _press(&"ui_down")
	check_eq(rows.call(), ["Đức", "> Lan", "Minh Anh", "Lan · ngoại tuyến"], "Down marks the online Lan")
	panel.set_friends({5: true, 6: false, 7: false, 8: true}, all_names)
	check_eq(rows.call(), ["> Lan", "Minh Anh", "Đức · ngoại tuyến", "Lan · ngoại tuyến"], "A friend going offline sorts the list again: the mark follows Lan")
	input.text_submitted.emit(input.text)
	check_eq(panel.whisper_target(), 8, "Enter opens the friend marked, not the one now on that row")
	panel.select(ChatPanel.ROOM)
	panel.set_friends(all_online, all_names)
	await _press(&"ui_focus_next")
	input.text = ""
	input.text_changed.emit(input.text)
	await _press(&"ui_down")
	panel.set_friends({5: true, 6: false, 7: true}, {5: "Minh Anh", 6: "Lan", 7: "Đức"})
	check_eq(rows.call(), ["Đức", "Minh Anh", "Lan · ngoại tuyến"], "The marked friend leaving the list leaves no mark")
	input.text_submitted.emit(input.text)
	check(panel.is_finding() and panel.whisper_target() == ChatPanel.ROOM, "Enter then opens nobody")
	await _press(&"ui_focus_next")
	check(panel.is_finding() and panel.whisper_target() == ChatPanel.ROOM, "nor does Tab")
	await _press(&"ui_down")
	check_eq(rows.call(), ["> Đức", "Minh Anh", "Lan · ngoại tuyến"], "Down chooses again, from the top")
	panel.set_friends(all_online, all_names)
	await _press(&"pause")
	await _press(&"pause")
	check(not panel.is_open(), "Esc twice closes the search and the box")
	# Touch: the Riêng button and a tap on a name.
	panel.set_touch_enabled(true)
	panel.open()
	await ticks(2)
	prefix.pressed.emit()
	await ticks(2)
	check(panel.is_finding() and not (panel.get_node("%Log") as Control).visible, "On touch a tap on the prefix opens the list in the log's place")
	check(rows.call().size() == 4 and input.text == "", "the whole list, with no name filled in")
	var second := list.get_child(1) as Button
	check(second.size.y >= ChatPanel.TOUCH_TARGET and prefix.size.y >= ChatPanel.TOUCH_TARGET, "with finger-sized rows (%s)" % second.size)
	second.pressed.emit()
	check(not panel.is_finding() and panel.whisper_target() == 8, "A tap on a name opens that friend's conversation")
	panel.close()
	# Nobody to find.
	panel.set_touch_enabled(false)
	panel.set_friends({}, {})
	panel.open()
	await ticks(1)
	await _press(&"ui_focus_next")
	check(rows.call().is_empty() and title.text == ChatPanel.FIND_NO_FRIENDS, "Without friends the list says so")
	panel.close()
	check(not panel.is_finding(), "Closing the box ends the search")
	cell.queue_free()
	await ticks(1)
