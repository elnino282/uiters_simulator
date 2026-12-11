extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/character_screen_test.gd
## G4 UI (Figma 56:85): the character creator's copy, layout and controls (cyclers that never offer the UIT polo,
## colour swatches, random, turning, the student card, the major), and the shell flow against a real dev-login server:
## a new account creates its character, goes straight into the shared room (ONB-02), the server keeps the look, the
## local player wears it, and another player sees it.

const SCREEN := "res://scenes/ui/character_screen.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_character_settings.cfg"
const SAFE := Rect2(8, 8, 624, 344)
const FIGMA_TEXT := {
	"TitleFrame/Heading": "Tạo nhân vật", "PreviewPanel/Rows/PreviewTitle": "Xem trước", "%Random": "Ngẫu nhiên",
	"CustomPanel/Rows/HairStyleRow/Label": "Kiểu tóc", "CustomPanel/Rows/HairColourRow/Label": "Màu tóc",
	"CustomPanel/Rows/SkinRow/Label": "Màu da", "CustomPanel/Rows/TopRow/Label": "Áo", "CustomPanel/Rows/BottomRow/Label": "Quần",
	"CustomPanel/Rows/AccessoriesTitle": "Phụ kiện mở khóa", "CardPanel/Rows/Header/HeaderText": "THẺ SINH VIÊN UIT",
	"CardPanel/Rows/NameTitle": "Tên hiển thị", "CardPanel/Rows/MajorTitle": "Ngành", "%Continue": "Tiếp tục",
}


func run_tests() -> void:
	await _test_screen()
	await _test_shell_flow()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _fits(control: Control) -> bool:
	var bold := control is Button or control.theme_type_variation in [&"OnlineTitle", &"OnlineOnDark"]
	var width := text_width(control.get("text"), bold) * (2.0 if control.theme_type_variation == &"OnlineHeading" else 1.0)
	var room := control.size.x
	if control is Button:
		room -= control.get_theme_stylebox(&"normal").get_minimum_size().x
	return width <= room + 0.5


func _test_screen() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var screen := (load(SCREEN) as PackedScene).instantiate() as CharacterScreen
	cell.add_child(screen)
	await ticks(2)
	check(not screen.visible, "The creator starts hidden")
	var sent := record(screen.profile_submitted)
	screen.open("Nguyễn Văn A", &"major_se")
	await ticks(3)
	check(screen.visible and (screen.get_node("%Continue") as Button).has_focus(), "With a valid name, Tiếp tục takes focus")
	for path: String in FIGMA_TEXT:
		check_eq(screen.get_node(path).get("text"), FIGMA_TEXT[path], "Figma copy: " + path)
	check_eq((screen.get_node("%CardName") as Label).text, "Nguyễn Văn A", "The card shows the name")
	check_eq((screen.get_node("%CardMajor") as Label).text, "Kỹ thuật Phần mềm", "and the full major")
	check_eq((screen.get_node("%MajorValue") as Label).text, "Kỹ thuật PM", "The selector shows Figma's short major")
	check_eq((screen.get_node("%CardYear") as Label).text, "Khóa 2026", "Khóa 2026")
	for panel_name in ["PreviewPanel", "CustomPanel", "CardPanel", "TitleFrame"]:
		var rect := (screen.get_node(panel_name) as Control).get_global_rect()
		check(SAFE.encloses(rect), "%s stays in the safe margin (%s)" % [panel_name, rect])
		check_eq(rect.position, rect.position.round(), panel_name + " sits on whole pixels")
		for node in screen.get_node(panel_name).find_children("*", "Control", true, false):
			var control := node as Control
			if not control.is_visible_in_tree() or control.size == Vector2.ZERO:
				continue
			check(rect.grow(0.5).encloses(control.get_global_rect()), "%s stays inside %s" % [control.name, panel_name])
			var plain_label := control is Label and (control as Label).autowrap_mode == TextServer.AUTOWRAP_OFF \
					and (control as Label).text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING
			if plain_label or (control is Button and not (control as Button).text.is_empty()):
				check(_fits(control), "Text fits: %s '%s'" % [control.name, control.get("text")])
	var preview := screen.get_node("%Preview") as Paperdoll
	var stage := (screen.get_node("%PreviewStage") as Control).get_global_rect()
	check(stage.has_point(preview.global_position) and preview.scale == Vector2(4, 4), "The preview stands in its box at 4x")
	check(stage.encloses(Rect2(preview.global_position + Vector2(-48, -96), Vector2(96, 128))), "and the whole 96x128 (24x32 at 4x) figure fits")
	var portrait := screen.get_node("%Portrait") as Paperdoll
	check((screen.get_node("%PortraitStage") as Control).get_global_rect().has_point(portrait.global_position - Vector2(0, 16 * 3)), "The portrait frames the head")

	# Cyclers, swatches, random, turning.
	var hair_value := screen.get_node("%HairStyleValue") as Label
	check_eq(hair_value.text, "Ngắn gọn", "Figma's first hair style")
	(screen.get_node("%HairStyleNext") as Button).pressed.emit()
	check(screen.look.get_id(&"hair_style") == &"side_part" and hair_value.text == "Rẽ ngôi", "> picks the next hair style")
	(screen.get_node("%HairStylePrev") as Button).pressed.emit()
	(screen.get_node("%HairStylePrev") as Button).pressed.emit()
	check_eq(screen.look.get_id(&"hair_style"), &"bun", "< wraps around")
	var tops := {}
	for i in 8:
		(screen.get_node("%TopNext") as Button).pressed.emit()
		tops[screen.look.get_id(&"top")] = true
	check(tops.size() == 3 and not tops.has(&"uit_polo"), "The top cycler never offers the UIT polo (%s)" % [tops.keys()])
	var hair_swatches := (screen.get_node("%HairColourSwatches") as Node).get_children()
	check_eq(hair_swatches.size(), 6, "Six hair colours (Figma)")
	check_eq((screen.get_node("%SkinSwatches") as Node).get_child_count(), 3, "Three skin tones (Figma)")
	(hair_swatches[5] as Button).pressed.emit()
	check(screen.look.get_id(&"hair_colour") == &"hair_red" and (hair_swatches[5] as Button).button_pressed, "A swatch picks its colour and shows as chosen")
	check(not (hair_swatches[0] as Button).button_pressed, "Only one swatch is chosen")
	(screen.get_node("%Random") as Button).pressed.emit()
	check(AvatarLook.from_json(screen.look.to_json(), screen.catalog, true) != null, "Ngẫu nhiên gives a valid, unlocked look")
	check(preview.look.equals(screen.look) and portrait.look.equals(screen.look), "The preview and the portrait follow the look")
	(screen.get_node("%RotateRight") as Button).pressed.emit()
	check_eq(preview.facing, &"right", "> turns the preview")
	(screen.get_node("%RotateLeft") as Button).pressed.emit()
	(screen.get_node("%RotateLeft") as Button).pressed.emit()
	check_eq(preview.facing, &"left", "< turns it back the other way")
	(screen.get_node("%MajorPrev") as Button).pressed.emit()
	check(screen.major == &"major_cs" and (screen.get_node("%CardMajor") as Label).text == "Khoa học Máy tính", "< on Ngành changes the card's major")

	# Tiếp tục.
	var name_input := screen.get_node("%NameInput") as LineEdit
	name_input.text = "x"
	name_input.text_changed.emit(name_input.text)
	(screen.get_node("%Continue") as Button).pressed.emit()
	check(sent.is_empty() and (screen.get_node("%Status") as Label).visible, "A bad name is not sent and the panel says why")
	name_input.text = "  Lan   Anh "
	name_input.text_changed.emit(name_input.text)
	check_eq((screen.get_node("%CardName") as Label).text, "Lan Anh", "The card follows the typed name")
	(screen.get_node("%Continue") as Button).pressed.emit()
	check(sent.size() == 1 and sent[0][0] == "Lan Anh" and sent[0][1] == &"major_cs", "Tiếp tục sends the name and major")
	check(not sent.is_empty() and AvatarLook.from_json(sent[0][2], screen.catalog).equals(screen.look), "and the look")
	check((screen.get_node("%Continue") as Button).disabled, "and waits for the server")
	screen.show_refusal("Ngoại hình không hợp lệ, thử lại")
	check(not (screen.get_node("%Continue") as Button).disabled, "A refusal gives the button back")
	screen.close()
	check(not screen.visible and name_input.get_viewport().gui_get_focus_owner() == null, "close() hides and frees the keyboard")
	cell.free()


func _test_shell_flow() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var server := NetTestSupport.start_server(self)
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.login_screen.visible), "Connecting opens the login screen")
	(game.login_screen.get_node("%DevName") as LineEdit).text = "Minh Anh"
	(game.login_screen.get_node("%DevLogin") as Button).pressed.emit()
	var creator := game.character_screen
	check(await NetTestSupport.wait_until(self, func() -> bool: return creator.visible), "A new account opens the character creator")
	check(not game.room_screen.visible and game.gameplay.modes.current() == ModeController.Mode.MENU, "before the room screen, holding the controls")
	check_eq((creator.get_node("%NameInput") as LineEdit).text, "Minh Anh", "with the account's name")
	creator.pick(&"hair_style", &"ponytail")
	creator.pick(&"hair_colour", &"hair_dark_brown")
	# SEC-04: the server refuses a name posing as Hệ thống, and the creator says why (not the form rule).
	(creator.get_node("%NameInput") as LineEdit).text = "He Thong"
	(creator.get_node("%Continue") as Button).pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return (creator.get_node("%Status") as Label).text == RoomRules.NOT_ALLOWED_TEXT),
			"A name posing as Hệ thống is refused with its own text")
	check(creator.visible and not (creator.get_node("%Continue") as Button).disabled, "and the creator stays open")
	(creator.get_node("%NameInput") as LineEdit).text = "Minh Anh"
	var rooms_seen := [false]
	var watch := func() -> void: rooms_seen[0] = rooms_seen[0] or game.room_screen.visible
	process_frame.connect(watch)
	(creator.get_node("%Continue") as Button).pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.chat_panel.visible), "Saving goes straight into a room (ONB-02)")
	process_frame.disconnect(watch)
	check_eq(game.net.room_code, RoomRules.PUBLIC_CODE, "the shared room UIT")
	check(not rooms_seen[0], "without the room screen")
	check(not creator.visible and game.gameplay.modes.is_exploring(), "The creator is closed and the player walks")
	var player_look := game.gameplay.player.paperdoll().look
	check(player_look.get_id(&"hair_style") == &"ponytail" and player_look.get_id(&"hair_colour") == &"hair_dark_brown", "The local player wears the new look")
	check_eq(server.accounts.count(), 1, "The server made one account")
	check(not game.persist_session and game.session.last_room().is_empty(), "A desktop build remembers no room")
	var other: Dictionary = NetTestSupport.make_client(self, "Other")
	var other_net := other.net as NetClient
	other_net.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return other_net.is_online()), "Another player connects")
	check(await NetTestSupport.login(self, other, "Khach Hai"), "and logs in")
	other_net.join("Khach Hai", RoomRules.PUBLIC_CODE)
	var my_id := game.net.api.get_unique_id()
	check(await NetTestSupport.wait_until(self, func() -> bool: return other_net.room != null and other_net.room.players.get_node_or_null(str(my_id)) != null), "and sees the player")
	var seen := other_net.room.players.get_node_or_null(str(my_id)) as RemotePlayer
	check(seen != null and seen.paperdoll().look.get_id(&"hair_style") == &"ponytail", "with the player's look")
	other_net.disconnect_from_server()
	(other.holder as Node).free()
	server.stop()
	check(await NetTestSupport.wait_until(self, func() -> bool: return not game.chat_panel.visible), "Losing the server leaves the room")
	game.queue_free()
	server.queue_free()
	await ticks(2)
