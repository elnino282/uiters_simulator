extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/room_screen_test.gd
## G2b UI (Figma 15:548, 57:76): the room screen (name and code checks, requests, refusals, layout and text fit), the
## HUD room panel, and the shell flow against a real server: connect → room screen holds the controls → join → the
## room panel shows and the quest card moves below it. ONB-02: a remembered login goes from the start of the shell
## straight back into its last room, and a refused one or one with no answer (UI-02) opens the room screen with the reason.

const ROOM_SCREEN := "res://scenes/ui/room_screen.tscn"
const ROOM_PANEL := "res://scenes/ui/room_panel.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_settings.cfg"
const SAFE := Rect2(8, 8, 624, 344)


func run_tests() -> void:
	await _test_screen()
	await _test_layout()
	await _test_panel()
	_test_settings()
	await _test_shell_flow()
	await _test_remembered_room()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _mount(path: String) -> Control:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var scene := (load(path) as PackedScene).instantiate() as Control
	cell.add_child(scene)
	await ticks(2)
	return scene


func _test_screen() -> void:
	var screen := await _mount(ROOM_SCREEN) as RoomScreen
	check(not screen.visible, "The room screen starts hidden")
	var joins := record(screen.join_requested)
	var creates := record(screen.create_requested)
	var name_input := screen.get_node("%NameInput") as LineEdit
	var status := screen.get_node("%Status") as Label
	var join_public := screen.get_node("%JoinPublic") as Button
	screen.open("")
	await ticks(1)
	check(screen.visible and name_input.has_focus(), "Without a saved name the name field takes focus")
	check_eq((screen.get_node("%Greeting") as Label).text, RoomScreen.GREETING_EMPTY, "Greeting without a name")
	join_public.pressed.emit()
	check(joins.is_empty() and status.text == RoomRules.refusal_text(RoomRules.Refusal.BAD_NAME), "An empty name is not sent")
	screen.open("Lan")
	await ticks(1)
	check(join_public.has_focus(), "With a saved name, Vào phòng takes focus")
	check_eq((screen.get_node("%Greeting") as Label).text, "Xin chào, Lan", "The greeting uses the name")
	join_public.pressed.emit()
	check_eq(joins, [["Lan", RoomRules.PUBLIC_CODE]], "Vào phòng asks for the shared room")
	check(join_public.disabled and status.text == RoomScreen.WAITING, "The buttons wait for the answer")
	screen.show_refusal(RoomRules.Refusal.BAD_NAME)
	check_eq(status.text, RoomRules.NOT_ALLOWED_TEXT, "The server refusing a well-formed name says it has a blocked word or poses as Hệ thống")
	screen.show_refusal(RoomRules.Refusal.FULL)
	check(not join_public.disabled and status.text == RoomRules.refusal_text(RoomRules.Refusal.FULL), "A refusal is shown and the buttons come back")
	# Đổi phòng: Quay lại waits with the others, so nobody goes back to a room they are about to be moved out of.
	var back := screen.get_node("%Back") as Button
	var backs := record(screen.back_requested)
	screen.open("Lan", true)
	await ticks(1)
	check(back.visible and not back.disabled and not screen.is_busy(), "From a room, Quay lại is there")
	join_public.pressed.emit()
	joins.remove_at(joins.size() - 1)
	check(screen.is_busy() and back.disabled and status.text == RoomScreen.WAITING, "While the other room is asked for, Quay lại waits too, under Đang vào phòng…")
	back.grab_focus()
	await tap_action(&"ui_accept")
	check(backs.is_empty(), "and does nothing")
	screen.show_refusal(RoomRules.Refusal.FULL)
	check(not screen.is_busy() and not back.disabled and status.text == RoomRules.refusal_text(RoomRules.Refusal.FULL), "A refusal says why and gives Quay lại back")
	back.pressed.emit()
	check_eq(backs.size(), 1, "which then leads back to the room")
	screen.open("Lan")
	await ticks(1)

	var code_input := screen.get_node("%CodeInput") as LineEdit
	(screen.get_node("%JoinCode") as Button).pressed.emit()
	check(joins.size() == 1 and status.text == RoomRules.refusal_text(RoomRules.Refusal.BAD_CODE), "No code: not sent")
	code_input.text = "k7f 2q-a9"
	code_input.text_changed.emit(code_input.text)
	var boxes := ""
	for i in range(1, 7):
		boxes += (screen.get_node("%%Code%d" % i) as Label).text
	check_eq(boxes, "K7F2QA", "The six boxes show the code, upper-cased and filtered")
	check_eq(screen.code(), "K7F2QA", "code() is the filtered code")
	(screen.get_node("%JoinCode") as Button).pressed.emit()
	check_eq(joins[-1], ["Lan", "K7F2QA"], "Vào phòng bạn asks for that room")
	screen.show_refusal(RoomRules.Refusal.NO_SUCH_ROOM)

	check(not screen.listed(), "A new room is Riêng tư by default")
	(screen.get_node("%Listed") as Button).button_pressed = true
	(screen.get_node("%Create") as Button).pressed.emit()
	check_eq(creates, [["Lan", true]], "Tạo mã phòng asks for a Công khai room")
	check(not (screen.get_node("%Private") as Button).button_pressed, "The two modes exclude each other")

	screen.set_room_info(12, PackedStringArray(["Minh Anh", "Gia Huy", "Thu Trang", "Lan"]))
	check_eq((screen.get_node("%OnlineCount") as Label).text, "12/20 người đang chơi", "Shared room count")
	check_eq((screen.get_node("%OnlineNames") as Label).text, "Minh Anh, Gia Huy, Thu Trang…", "The first three names")
	check_eq((screen.get_node("%OnlineBar") as ProgressBar).value, 12.0, "The bar shows the count")
	# SEC-04: the server refuses a name someone in the room has as NAME_TAKEN, so the screen says so in any room; a
	# BAD_NAME for the same well-formed name keeps the blocked-word text (owner's review of #276).
	(screen.get_node("%JoinCode") as Button).pressed.emit()
	screen.show_refusal(RoomRules.Refusal.NAME_TAKEN)
	check_eq(status.text, "Tên đã có người dùng trong phòng", "A taken name is said to be taken, in a private room too")
	screen.show_refusal(RoomRules.Refusal.BAD_NAME)
	check_eq(status.text, RoomRules.NOT_ALLOWED_TEXT, "and a refused one is not")
	screen.set_room_info(0, PackedStringArray())
	check_eq((screen.get_node("%OnlineNames") as Label).text, RoomScreen.NOBODY, "An empty room says so")
	screen.get_parent().free()


func _fits(control: Control) -> bool:
	var font := control.get_theme_font(&"font")
	var size := control.get_theme_font_size(&"font_size")
	var text: String = control.get("text")
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var room := control.size.x
	if control is Button:
		var style := control.get_theme_stylebox(&"normal")
		room -= style.get_margin(SIDE_LEFT) + style.get_margin(SIDE_RIGHT)
	return width <= room + 0.5


func _test_layout() -> void:
	var screen := await _mount(ROOM_SCREEN) as RoomScreen
	screen.open("Nguyễn Văn A")
	screen.set_room_info(12, PackedStringArray(["Minh Anh", "Gia Huy", "Thu Trang", "Lan"]))
	await ticks(2)
	check(screen.theme == null, "The room screen uses the project theme (G2f: one theme, one font)")
	var font := screen.get_theme_font(&"font")
	var base := (font as FontVariation).base_font if font is FontVariation else font
	check(base.resource_path.ends_with("be_vietnam_pro_medium.ttf"), "Text uses Be Vietnam Pro (%s)" % base.resource_path)
	check_eq(screen.get_theme_font_size(&"font_size"), 10, "at 10 px logical")
	for card_name in ["CardPublic", "CardCode", "CardCreate", "NamePanel", "TitleFrame"]:
		var card := screen.get_node(card_name) as NinePatchRect
		var rect := card.get_global_rect()
		check(SAFE.encloses(rect), "%s stays inside the safe margin (%s)" % [card_name, rect])
		check_eq(rect.position, rect.position.round(), card_name + " sits on whole pixels")
		check_eq(card.region_rect, Rect2(0, 0, 48, 48), card_name + " is the kit's wood panel")
		for node in card.find_children("*", "Control", true, false):
			var control := node as Control
			if not control.is_visible_in_tree() or control.size == Vector2.ZERO:
				continue
			check(rect.grow(0.5).encloses(control.get_global_rect()), "%s stays inside %s" % [control.name, card_name])
			if (control is Label and (control as Label).autowrap_mode == TextServer.AUTOWRAP_OFF \
					and (control as Label).text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING) or control is Button:
				check(_fits(control), "Text fits: %s '%s'" % [control.name, control.get("text")])
	for path in ["CardCode/Margin/Stack/CodeHint", "CardCreate/Margin/Stack/CreateHint"]:
		check((screen.get_node(path) as Label).get_line_count() <= 2, path + " needs at most two lines")
	check(_fits(screen.get_node("TitleFrame/Heading") as Control), "The heading fits its frame")
	# Quay lại, Cài đặt (MENU-03) and Đăng xuất: in the corner, clear of the title, their text whole.
	screen.open("Nguyễn Văn A", true)
	await ticks(2)
	var actions := screen.get_node("TopActions") as Control
	check(SAFE.encloses(actions.get_global_rect()) and not actions.get_global_rect().intersects((screen.get_node("TitleFrame") as Control).get_global_rect()),
			"The top buttons stay in the corner, clear of the title (%s)" % actions.get_global_rect())
	for button_name: String in ["Back", "Settings", "Logout"]:
		var button := screen.get_node("%" + button_name) as Button
		check(button.is_visible_in_tree() and _fits(button), "Text fits: %s '%s'" % [button_name, button.text])
	screen.get_parent().free()


func _test_panel() -> void:
	var panel := await _mount(ROOM_PANEL) as RoomPanel
	check(not panel.visible, "The room panel starts hidden")
	var copies := record(panel.code_copied)
	panel.show_room("K7F2QA", 8)
	await ticks(1)
	var copy := panel.get_node("%CopyCode") as Button
	check(panel.visible and copy.visible, "A private room shows its code and a copy button")
	check_eq((panel.get_node("%RoomTitle") as Label).text, "Phòng K7F2QA", "Private room title")
	check_eq((panel.get_node("%RoomCount") as Label).text, "· 8/20", "Member count")
	copy.pressed.emit()
	check_eq(copies, [["K7F2QA"]], "Sao chép mã reports the code")
	# WebShare: the copy buttons also open a phone browser's share sheet; elsewhere they only copy.
	check(not WebShare.copy("K7F2QA"), "Off the Web a copy opens no share sheet")
	check_eq(WebShare.share_data("https://game.test/game/#match=K7F2QA"), {"url": "https://game.test/game/#match=K7F2QA"},
			"A link is shared as a URL")
	check_eq(WebShare.share_data("K7F2QA"), {"text": "K7F2QA"}, "and a code or a name as text")
	var script := WebShare.share_script("a\"); alert(1); (\"\n")
	check(script.contains("if (!navigator.share) { return false; }"), "The page script gives up without navigator.share")
	check(script.contains(JSON.stringify({"text": "a\"); alert(1); (\"\n"})) and not script.contains("\n"),
			"and carries the text as JSON, never as script")
	script = WebShare.title_script("● a\"); alert(1); (\" đang chờ bạn")
	check(script.ends_with("(%s)" % JSON.stringify("● a\"); alert(1); (\" đang chờ bạn")), "So does the tab's title, with a player's name in it (PX-26)")
	check(SAFE.encloses(panel.get_global_rect()) and _fits(copy), "The panel fits the corner and its button text fits")
	panel.show_room(RoomRules.PUBLIC_CODE, 12)
	check(not copy.visible and (panel.get_node("%RoomTitle") as Label).text == RoomPanel.PUBLIC_TITLE, "The shared room has no code to copy")
	await ticks(1)
	check(panel.size.y <= 22.0 and panel.size.y == panel.bottom() - panel.offset_top, "It is one thin line (%s)" % panel.size)
	panel.set_count(13)
	check_eq((panel.get_node("%RoomCount") as Label).text, "· 13/20", "The count updates")
	panel.clear()
	check(not panel.visible, "Leaving hides the panel")
	panel.get_parent().free()


func _test_settings() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var settings := LocalSettings.new(TEST_SETTINGS)
	check_eq(settings.display_name(), "", "No settings file: no name")
	settings.set_display_name("Nguyễn Văn A")
	check_eq(LocalSettings.new(TEST_SETTINGS).display_name(), "Nguyễn Văn A", "The name is remembered")


## The shell against a real server: the room screen opens on connect and holds the controls; joining shows the panel.
func _test_shell_flow() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var server := NetTestSupport.start_server(self)
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	var screen := game.room_screen
	var panel := game.room_panel
	var quest := game.quest_hud
	var quest_top := quest.offset_top
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.login_screen.visible), "Connecting opens the login screen (G3)")
	check(await NetTestSupport.login_shell(self, game, "Lan"), "Logging in opens the room screen")
	check_eq(game.gameplay.modes.current(), ModeController.Mode.MENU, "The room screen holds the controls")
	check(not game.gameplay.player.controls_enabled, "The player cannot walk behind it")
	var name_input := screen.get_node("%NameInput") as LineEdit
	name_input.grab_focus()
	name_input.text = "Lan"
	(screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return not screen.visible), "Joining closes the room screen")
	var focus_owner := game.get_viewport().gui_get_focus_owner()
	check(focus_owner == null or not screen.is_ancestor_of(focus_owner), "No field of the closed room screen keeps the keyboard")
	check(game.gameplay.modes.is_exploring() and game.gameplay.player.controls_enabled, "The player walks again")
	# The top-left corner holds one big panel at a time (audit 2026-11-24): the open quest card, then the room with the
	# quest chip under it.
	var tracker := quest as QuestHud
	if tracker.view != QuestHud.View.CARD:
		tracker.toggle()
	await ticks(1)
	check(panel.room_code == RoomRules.PUBLIC_CODE and not panel.visible and quest.offset_top == quest_top, "The open quest card has the corner; the room waits")
	tracker.toggle()
	await ticks(1)
	check(panel.visible and panel.room_code == RoomRules.PUBLIC_CODE, "The room panel shows the shared room")
	check(quest.offset_top >= panel.get_rect().end.y and quest.offset_top <= 40.0, "The quest chip moves just below the room line (%s)" % quest.offset_top)
	game.gameplay.modes.request(ModeController.Mode.MINIGAME)
	check(not panel.visible, "An overlay (a minigame, a menu, the map) hides the room panel")
	game.gameplay.modes.release(ModeController.Mode.MINIGAME)
	check(panel.visible, "and it comes back with the controls")
	check_eq(LocalSettings.new(TEST_SETTINGS).display_name(), "Lan", "The typed name is remembered")
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.net.room != null and game.net.room.players.get_child_count() == 1), "The player's own node is spawned")
	check(server.members(RoomRules.PUBLIC_CODE).size() == 1, "The server has one member in UIT")
	server.stop()
	check(await NetTestSupport.wait_until(self, func() -> bool: return not panel.visible), "Losing the server hides the panel")
	check_eq(quest.offset_top, quest_top, "and puts the quest card back")
	# Losing the server started picking the connection up: stop it, or its retry timers outlive the freed shell.
	game.connection.give_up()
	game.queue_free()
	server.queue_free()
	await ticks(2)


## ONB-02: with a saved session and a character, starting the shell (Bắt đầu) goes back into the last room without the
## login and room screens; a join that gets no answer in time, or a remembered room that is gone, opens the room screen
## with the reason.
func _test_remembered_room() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var server := NetTestSupport.start_server(self)
	var game := _remembering_shell(server)
	check(await NetTestSupport.login_shell(self, game, "Lan"), "A first login opens the room screen (the helper turns quick join off)")
	game.room_screen.join_requested.emit("Lan", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.net.room_code == RoomRules.PUBLIC_CODE), "and the player joins UIT")
	check_eq(game.session.last_room(), RoomRules.PUBLIC_CODE, "The room is remembered with the session")
	game.session.remember_room(RoomRules.public_code(2))
	check_eq(game.session.last_room(), RoomRules.PUBLIC_CODE, "An overflow shared room is remembered as UIT")
	game.queue_free()
	await NetTestSupport.wait_until(self, func() -> bool: return server.login._account_of.is_empty())
	game = _remembering_shell(server)
	var seen := [false]
	var watch := func() -> void: seen[0] = seen[0] or game.login_screen.visible or game.room_screen.visible
	process_frame.connect(watch)
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.net.room_code == RoomRules.PUBLIC_CODE), "The next start goes back into UIT")
	process_frame.disconnect(watch)
	check(not seen[0], "without the login screen or the room screen")
	check(game.gameplay.modes.is_exploring() and game.gameplay.player.controls_enabled, "and the player walks")
	check_eq(server.accounts.count(), 1, "as the same account")
	game.queue_free()
	await NetTestSupport.wait_until(self, func() -> bool: return server.login._account_of.is_empty())
	# The server's answer to the join is held back by unhooking its handler.
	server.lobby.join_requested.disconnect(server._on_join_requested)
	game = _remembering_shell(server)
	game.online.answer_seconds = 0.5
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.room_screen.visible), "A remembered room with no answer opens the room screen")
	var join := game.room_screen.get_node("%JoinPublic") as Button
	check_eq((game.room_screen.get_node("%Status") as Label).text, OnlineScreensWiring.NO_ANSWER, "which says the server did not answer")
	check(not game.room_screen.is_busy() and not join.disabled and game.gameplay.modes.current() == ModeController.Mode.MENU,
			"with its buttons back, holding the controls")
	server.lobby.join_requested.connect(server._on_join_requested)
	join.pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.net.room_code == RoomRules.PUBLIC_CODE and not game.room_screen.visible),
			"and trying again joins UIT")
	game.queue_free()
	await NetTestSupport.wait_until(self, func() -> bool: return server.login._account_of.is_empty())
	LocalSettings.new(TEST_SETTINGS).set_value(SessionWiring.SECTION, SessionWiring.ROOM_KEY, "ABCDEF")
	game = _remembering_shell(server)
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.room_screen.visible), "A remembered room that is gone opens the room screen")
	check_eq((game.room_screen.get_node("%Status") as Label).text, RoomRules.refusal_text(RoomRules.Refusal.NO_SUCH_ROOM), "with the reason")
	check_eq(game.gameplay.modes.current(), ModeController.Mode.MENU, "holding the controls")
	game.session.forget()
	check(game.session.last_room().is_empty() and game.session.saved_token().is_empty(), "Forgetting the session forgets the room")
	game.queue_free()
	server.stop()
	server.queue_free()
	await ticks(2)


func _remembering_shell(server: NetServer) -> GameShell:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.persist_session = true
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	return game
