extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/wardrobe_screen_test.gd
## G5b UI (Figma 85:110 "11 · Thẻ SV & Tủ đồ"): the wardrobe tab's copy and layout, the four other tabs disabled,
## the student card status, clothes offered (the UIT polo only once owned), the freshman cap put on and taken off,
## Hoàn tác and Lưu. Then the shell: I opens it while exploring (offline it applies at once), and online the server
## stores the new look, refuses a cap the player does not own, and another player sees the cap.

const SCREEN := "res://scenes/ui/wardrobe_screen.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_wardrobe_settings.cfg"
const SAFE := Rect2(8, 8, 624, 344)
const SHIRT := preload("res://data/items/item_uit_shirt.tres")
const CAP := preload("res://data/items/item_freshman_cap.tres")
const FIGMA_TEXT := {
	"CloseHint/CloseLabel": "Đóng", "MenuPanel/Columns/CardColumn/Header/HeaderText": "THẺ SINH VIÊN UIT",
	"MenuPanel/Columns/CardColumn/CardSlot/Line/CardLabel": "Thẻ SV", "MenuPanel/Columns/CardColumn/ReceivedTitle": "Đã nhận",
	"MenuPanel/Columns/PreviewColumn/PreviewTitle": "Xem trước", "MenuPanel/Columns/WardrobeColumn/WardrobeTitle": "Tủ đồ",
	"MenuPanel/Columns/WardrobeColumn/TopRow/Label": "Áo", "MenuPanel/Columns/WardrobeColumn/BottomRow/Label": "Quần",
	"MenuPanel/Columns/WardrobeColumn/AccessoriesTitle": "Phụ kiện", "%Undo": "Hoàn tác", "%Save": "Lưu",
}


func run_tests() -> void:
	await _test_screen()
	await _test_shell_offline()
	await _test_shell_online()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _fits(control: Control) -> bool:
	var bold := control is Button or control.theme_type_variation in [&"OnlineTitle", &"OnlineOnDark"]
	var room := control.size.x
	if control is Button:
		room -= control.get_theme_stylebox(&"normal").get_minimum_size().x
	return text_width(control.get("text"), bold) <= room + 0.5


func _accessory(screen: WardrobeScreen, id: String) -> Button:
	return screen.get_node("%Accessories").get_node_or_null("Accessory_" + id) as Button


func _note(button: Button) -> String:
	return (button.find_child("Note", true, false) as Label).text


func _test_screen() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var screen := (load(SCREEN) as PackedScene).instantiate() as WardrobeScreen
	cell.add_child(screen)
	await ticks(2)
	check(not screen.visible, "The wardrobe starts hidden")
	var saved := record(screen.look_saved)
	var look := AvatarLook.new()
	look.lanyard = true
	look.set_id(&"top", &"uit_polo")
	var owned: Array[ItemDefinition] = [SHIRT, CAP]
	screen.open(look, "Nguyễn Văn A", &"major_se", true, owned)
	await ticks(3)
	check(screen.visible and (screen.get_node("%Save") as Button).has_focus(), "open() shows it with Lưu focused")
	for path: String in FIGMA_TEXT:
		check_eq(screen.get_node(path).get("text"), FIGMA_TEXT[path], "Figma copy: " + path)
	check_eq((screen.get_node("CloseHint/EscKey") as KeyCap).text, "Esc", "Figma copy: the Esc key")
	var tabs := screen.get_node("%Tabs") as TabBar
	check_eq(range(tabs.tab_count).map(func(i: int) -> String: return tabs.get_tab_title(i)),
			["Thẻ SV & Tủ đồ", "Bản đồ", "Bạn bè", "Sổ tay", "Cài đặt"], "Figma's five menu tabs")
	check(tabs.current_tab == 0 and not tabs.is_tab_disabled(0), "Thẻ SV & Tủ đồ is the open tab")
	check(range(1, 5).all(func(i: int) -> bool: return not tabs.is_tab_disabled(i)), "the others are open since G10")
	var asked := record(screen.tab_requested)
	tabs.current_tab = 3
	check(asked == [[3]] and tabs.current_tab == 0, "Picking another tab asks the shell for it; this screen stays the first tab")
	var panel := (screen.get_node("MenuPanel") as Control).get_global_rect()
	for i in tabs.tab_count:
		var tab := tabs.get_tab_rect(i)
		tab.position += tabs.global_position
		check(SAFE.encloses(tab), "Tab %d stays in the safe margin" % i)
	check_eq(tabs.get_global_rect().end.y, panel.position.y, "The tabs stand on the panel's top line")
	check(SAFE.encloses(panel) and panel.position == panel.position.round(), "The panel stays in the safe margin on whole pixels")
	check(SAFE.encloses((screen.get_node("CloseHint") as Control).get_global_rect()), "Esc Đóng stays in the safe margin")
	for node in screen.get_node("MenuPanel").find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.size == Vector2.ZERO:
			continue
		check(panel.grow(0.5).encloses(control.get_global_rect()), "%s stays inside the panel" % control.name)
		var plain_label := control is Label and (control as Label).autowrap_mode == TextServer.AUTOWRAP_OFF \
				and (control as Label).text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING
		if plain_label or (control is Button and not (control as Button).text.is_empty()):
			check(_fits(control), "Text fits: %s '%s'" % [control.name, control.get("text")])
	var preview := screen.get_node("%Preview") as Paperdoll
	var stage := (screen.get_node("%PreviewStage") as Control).get_global_rect()
	check(stage.encloses(Rect2(preview.global_position + Vector2(-32, -96), Vector2(64, 128))), "The 4x preview fits its box")

	# Card and received items.
	check_eq((screen.get_node("%CardName") as Label).text, "Nguyễn Văn A", "The card shows the name")
	check_eq((screen.get_node("%CardMajor") as Label).text, "Kỹ thuật Phần mềm", "and the major")
	check_eq((screen.get_node("%CardStatus") as Label).text, WardrobeScreen.CARD_RECEIVED, "Đã nhận · đeo dây")
	var received := (screen.get_node("%Received") as Node).get_children()
	check_eq(received.map(func(r: Node) -> String: return (r.find_child("Name", true, false) as Label).text), ["Polo UIT", "Mũ tân SV"], "Đã nhận lists the polo and the cap")
	check(received.all(func(r: Node) -> bool: return (r.find_child("Note", true, false) as Label).text == "Tòa A"), "each received in Tòa A")

	# Clothes.
	check_eq((screen.get_node("%TopValue") as Label).text, "Polo UIT", "The polo is worn")
	check_eq(screen.offered(&"top").map(func(o: AvatarOption) -> StringName: return o.id), [&"tee", &"shirt", &"hoodie", &"uit_polo"], "Owned, the polo is offered after the free tops")
	(screen.get_node("%TopNext") as Button).pressed.emit()
	check_eq(screen.look.get_id(&"top"), &"tee", "> wraps to the tee")
	(screen.get_node("%BottomNext") as Button).pressed.emit()
	check_eq(screen.look.get_id(&"bottom"), &"kaki", "> changes the bottom")
	check(preview.look.equals(screen.look) and (screen.get_node("%Portrait") as Paperdoll).look.equals(screen.look), "The preview and portrait follow")

	# Accessories.
	await ticks(1)
	var cap := _accessory(screen, "freshman_cap")
	check(cap != null and not cap.disabled and _note(cap) == WardrobeScreen.PUT_ON, "The owned cap can be put on")
	check_eq((screen.get_node("%Accessories") as Node).get_children().map(func(n: Node) -> String: return String(n.name)),
			["Accessory_freshman_cap", "Accessory_headphones", "Accessory_headband"], "Owned accessories come first (Figma)")
	check(_accessory(screen, "headphones").disabled and _note(_accessory(screen, "headphones")) == "Khóa · Piano hạng A", "Locked accessories show their hint")
	cap.pressed.emit()
	await ticks(1)
	check_eq(screen.look.get_id(&"accessory"), &"freshman_cap", "Pressing it puts the cap on")
	check(preview.layer_texture(&"accessory") != null and _note(_accessory(screen, "freshman_cap")) == WardrobeScreen.WORN, "drawn, and the row says Đang đội")
	screen.toggle_accessory(&"headband")
	check_eq(screen.look.get_id(&"accessory"), &"freshman_cap", "A locked accessory cannot be worn")
	check(screen.look.lanyard, "The lanyard stays")
	(screen.get_node("%Save") as Button).pressed.emit()
	check(saved.size() == 1 and AvatarLook.from_json(saved[0][0], screen.catalog).equals(screen.look), "Lưu sends the look")
	check((screen.get_node("%Save") as Button).disabled and (screen.get_node("%Status") as Label).visible, "and waits for the server")
	screen.show_refusal("Ngoại hình không hợp lệ, thử lại")
	check(not (screen.get_node("%Save") as Button).disabled, "A refusal gives Lưu back")
	(screen.get_node("%Undo") as Button).pressed.emit()
	check(screen.look.equals(look), "Hoàn tác returns to the look it opened with")

	# Without the card and the polo.
	var none: Array[ItemDefinition] = []
	screen.open(AvatarLook.new(), "Lan", &"major_cs", false, none)
	await ticks(1)
	check_eq((screen.get_node("%CardStatus") as Label).text, WardrobeScreen.CARD_MISSING, "Chưa nhận · đến quầy tòa A")
	check(not screen.offered(&"top").any(func(o: AvatarOption) -> bool: return o.id == &"uit_polo"), "No polo before it is owned")
	check(_accessory(screen, "freshman_cap").disabled, "and no cap")
	check_eq((screen.get_node("%Received") as Node).get_child_count(), 0, "and nothing received")
	var closes := record(screen.closed)
	screen.close()
	check(not screen.visible and closes.size() == 1, "close() hides it and says so")
	cell.free()


func _test_shell_offline() -> void:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	await ticks(3)
	var wardrobe := game.wardrobe_screen
	for id: StringName in [GameState.STUDENT_CARD, &"item_uit_shirt", &"item_freshman_cap"]:
		game.gameplay.inventory.give(id)
	await ticks(1)
	check(game.gameplay.player.paperdoll().look.lanyard and game.gameplay.player.paperdoll().look.get_id(&"top") == &"uit_polo", "The card and polo show (G5a)")
	check_eq(game.gameplay.player.paperdoll().look.get_id(&"accessory"), &"", "The cap is only unlocked")
	await tap_action(&"toggle_bag")
	check(wardrobe.visible and game.gameplay.modes.current() == ModeController.Mode.MENU, "I opens the wardrobe, holding MENU")
	check(not game.gameplay.player.controls_enabled and not game.key_hints.visible, "The player stands still and the key hints hide")
	wardrobe.toggle_accessory(&"freshman_cap")
	(wardrobe.get_node("%Save") as Button).pressed.emit()
	await ticks(1)
	check(not wardrobe.visible and game.gameplay.modes.is_exploring(), "Offline Lưu applies and closes")
	check_eq(game.gameplay.player.paperdoll().look.get_id(&"accessory"), &"freshman_cap", "The player wears the cap")
	await tap_action(&"toggle_bag")
	check(wardrobe.visible, "I opens it again")
	await tap_action(&"toggle_bag")
	check(not wardrobe.visible and game.gameplay.modes.is_exploring(), "and I closes it")
	game.gameplay.modes.request(ModeController.Mode.DIALOGUE)
	await tap_action(&"toggle_bag")
	check(not wardrobe.visible, "I does nothing during a dialogue")
	game.gameplay.modes.release(ModeController.Mode.DIALOGUE)
	game.queue_free()
	await ticks(2)


func _test_shell_online() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var server := NetTestSupport.start_server(self)
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	check(await NetTestSupport.login_shell(self, game, "Thanh Tam"), "The shell logs in")
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.chat_panel.visible), "and joins UIT")
	var peer := game.net.api.get_unique_id()
	for npc: StringName in [&"npc_gate_guard", &"npc_guide_an", &"npc_desk_staff"]:
		game.gameplay._on_dialogue_finished(npc)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		var state := server.progress.state_of(peer)
		return state != null and state.items.has(&"item_freshman_cap")), "The server gives the polo and the cap")

	var other: Dictionary = NetTestSupport.make_client(self, "Other")
	var other_net := other.net as NetClient
	other_net.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return other_net.is_online()), "Another player connects")
	check(await NetTestSupport.login(self, other, "Khach Ba"), "and logs in")
	var refused := record(other_net.profile_refused)
	other_net.save_profile("Khach Ba", &"major_it", AvatarLook.new().to_json().replace('"accessory":""', '"accessory":"freshman_cap"'))
	check(await NetTestSupport.wait_until(self, func() -> bool: return refused.size() == 1), "The server refuses a cap the player does not own")
	other_net.join("Khach Ba", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return other_net.room != null and other_net.room.player_node(peer) != null), "and sees the first player")

	var wardrobe := game.wardrobe_screen
	await tap_action(&"toggle_bag")
	check(wardrobe.visible, "I opens the wardrobe")
	check_eq((wardrobe.get_node("%CardName") as Label).text, "Thanh Tam", "with the account's name on the card")
	wardrobe.toggle_accessory(&"freshman_cap")
	wardrobe.cycle(&"top", 1)
	check_eq(wardrobe.look.get_id(&"top"), &"tee", "The polo is taken off")
	(wardrobe.get_node("%Save") as Button).pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return not wardrobe.visible), "The server saves and the wardrobe closes")
	check(game.room_panel.visible and not game.room_screen.visible, "The room screen does not open again")
	var stored := AvatarLook.from_json(str(server.accounts.player(server.login.account_of(peer)).avatar_json), wardrobe.catalog)
	check(stored.get_id(&"accessory") == &"freshman_cap" and stored.get_id(&"top") == &"tee" and stored.lanyard, "The account keeps the cap, the tee and the lanyard")
	check_eq(game.gameplay.player.paperdoll().look.get_id(&"accessory"), &"freshman_cap", "The local player wears the cap")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		var node := other_net.room.player_node(peer)
		return node != null and node.paperdoll().look.get_id(&"accessory") == &"freshman_cap"), "The other player sees the cap")
	other_net.disconnect_from_server()
	(other.holder as Node).free()
	game.net.disconnect_from_server()
	game.queue_free()
	server.stop()
	server.queue_free()
	await ticks(2)
