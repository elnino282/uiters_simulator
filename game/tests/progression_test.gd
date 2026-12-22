extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/progression_test.gd
## G12b (PD-076): the ĐRL road. The milestone table: rising, its rewards are real items the server and the client both
## know, titles in road order. TitleRules: AUTO is Thủ khoa > Chăm chỉ > the highest ĐRL title; a chosen title shows
## while held and falls back to AUTO when it runs out. AvatarLook keeps the title choice (older looks unchanged; the
## strict check refuses a title not held). OverheadLabels: the year badge before the name. With a real server and two
## clients: Năm 1 gear on entering a room, the items of each milestone reached once, a new school year and its badge
## seen by the other client, a title item over the name, a chosen title, and graduation told to every room.

const OVERHEAD_SCENE := "res://scenes/ui/overhead_labels.tscn"
const MILESTONES := "res://data/progression/drl_milestones.tres"
const SERVER_SCENE := "res://scenes/net/server_main.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
## Monday 2026-11-16 00:00 in Vietnam (UTC+7).
const MONDAY := 1794762000


func run_tests() -> void:
	_test_table()
	_test_titles()
	_test_look()
	await _test_badge()
	await _test_reward_ui()
	await _test_server()


func _item_ids(scene_path: String) -> Array[StringName]:
	var out: Array[StringName] = []
	var text := FileAccess.get_file_as_string(scene_path)
	for line in text.split("\n"):
		if line.begins_with("[ext_resource type=\"Resource\" path=\"res://data/items/"):
			out.append(StringName(line.get_slice("res://data/items/", 1).get_slice(".tres", 0)))
	return out


func _test_table() -> void:
	var list := load(MILESTONES) as DrlMilestoneList
	check_eq(list.milestones.size(), 10, "Ten milestones from Năm 1 to graduation")
	var last := -1
	var rising := true
	for step in list.milestones:
		rising = rising and step.drl > last and not step.label.is_empty() and not step.rewards.is_empty()
		last = step.drl
	check(rising, "rising, each with a label and rewards")
	var years := list.milestones.filter(func(step: DrlMilestone) -> bool: return step.is_year).map(func(step: DrlMilestone) -> int: return step.drl)
	check(years == [200, 400, 600, 800], "The years start at 200, 400, 600 and 800")
	var on_server := _item_ids(SERVER_SCENE)
	var in_game := _item_ids(GAME_SCENE)
	var known := true
	for item_id in list.reward_order():
		var definition := load("res://data/items/%s.tres" % item_id) as ItemDefinition
		known = known and definition != null and definition.item_id == item_id and on_server.has(item_id) and in_game.has(item_id)
	check(known, "Every reward is an item that the server and the game both list")
	check(list.reached(199).size() == 2 and list.reached(200).size() == 3, "reached() counts the milestones passed")
	check(list.next_after(550).drl == 600 and list.next_after(800) == null, "next_after() gives the next one, none at the end")
	var titles: Array = []
	for item_id in list.reward_order():
		var definition := load("res://data/items/%s.tres" % item_id) as ItemDefinition
		if not definition.title_text.is_empty():
			titles.append(definition.title_text)
	check(titles == ["Qua môn", "Sinh viên 5 tốt", "Đạt chuẩn đầu ra ngoại ngữ"], "The three ĐRL titles in road order")


func _test_titles() -> void:
	var owned := {&"item_title_qua_mon": "Qua môn", &"item_title_sv5t": "Sinh viên 5 tốt"}
	check_eq(TitleRules.pick(TitleRules.AUTO, "", false, {}), "", "AUTO with nothing held: no title")
	check_eq(TitleRules.pick(TitleRules.AUTO, "", false, owned), "Sinh viên 5 tốt", "AUTO: the highest ĐRL title")
	check_eq(TitleRules.pick(TitleRules.AUTO, "", true, owned), DailyRules.TITLE, "Chăm chỉ before a ĐRL title")
	check_eq(TitleRules.pick(TitleRules.AUTO, "Thủ khoa Mạng", true, owned), "Thủ khoa Mạng", "Thủ khoa before all")
	check_eq(TitleRules.pick(&"item_title_qua_mon", "Thủ khoa Mạng", true, owned), "Qua môn", "A chosen title shows")
	check_eq(TitleRules.pick(TitleRules.DILIGENT, "", true, owned), DailyRules.TITLE, "Chăm chỉ chosen while held")
	check_eq(TitleRules.pick(TitleRules.DILIGENT, "", false, owned), "Sinh viên 5 tốt", "and AUTO while it is not held")
	check_eq(TitleRules.pick(&"item_title_english", "", false, owned), "Sinh viên 5 tốt", "A title not held falls back to AUTO")
	check(TitleRules.is_valid_choice(TitleRules.AUTO, []) and TitleRules.is_valid_choice(TitleRules.CHAMPION, []),
			"AUTO and the temporary titles can always be chosen")
	check(TitleRules.is_valid_choice(&"item_title_sv5t", [&"item_title_sv5t"]) and not TitleRules.is_valid_choice(&"item_title_sv5t", []),
			"a title item only when held")


func _test_look() -> void:
	var catalog := load("res://data/avatar/avatar_catalog.tres") as AvatarCatalog
	var look := AvatarLook.new()
	check(not look.to_json().contains("title"), "A look with AUTO writes no title (older looks stay the same)")
	look.title = &"item_title_qua_mon"
	var copy := AvatarLook.from_json(look.to_json(), catalog)
	check(copy.title == &"item_title_qua_mon" and copy.equals(look), "A chosen title goes through JSON")
	var owned: Array[StringName] = []
	check(AvatarLook.from_json(look.to_json(), catalog, true, owned) == null, "The strict check refuses a title not held")
	owned.append(&"item_title_qua_mon")
	check(AvatarLook.from_json(look.to_json(), catalog, true, owned) != null, "and takes one held")
	check_eq(AvatarLook.from_json("{\"top\":\"tee\"}", catalog).title, TitleRules.AUTO, "An old look reads as AUTO")


func _test_badge() -> void:
	var labels := (load(OVERHEAD_SCENE) as PackedScene).instantiate() as OverheadLabels
	root.add_child(labels)
	labels.set_year(2)
	var badge := labels.get_node("Badge") as TextureRect
	var tag := labels.get_node("Tag") as Label
	check(not badge.visible, "No badge without a name")
	labels.set_display_name("Quỳnh")
	await ticks(1)
	check(badge.visible and badge.texture == OverheadLabels.BADGES[2], "The year's badge shows before the name")
	check(badge.position.x + badge.size.x < tag.position.x and is_equal_approx(badge.size.x, 9.0), "left of the tag, 9 px")
	var middle := (badge.position.x + tag.position.x + tag.size.x) / 2.0
	check(absf(middle) <= 1.0, "badge and tag are centred together")
	check(badge.position.y >= tag.position.y and badge.position.y + badge.size.y <= tag.position.y + tag.size.y, "level with the tag")
	labels.set_year(5)
	check(badge.texture == OverheadLabels.BADGES[5], "Graduated: the bachelor's cap")
	labels.set_year(0)
	check(not badge.visible, "0 hides it")
	labels.queue_free()
	await ticks(1)


func _test_reward_ui() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var dialog := (load("res://scenes/ui/reward_dialog.tscn") as PackedScene).instantiate() as RewardDialog
	cell.add_child(dialog)
	await ticks(1)
	var opened := record(dialog.opened)
	var closed := record(dialog.closed)
	var year2: Array[ItemDefinition] = [load("res://data/items/item_club_shirt.tres"), load("res://data/items/item_youth_union_shirt.tres")]
	var title: Array[ItemDefinition] = [load("res://data/items/item_title_qua_mon.tres")]
	dialog.add_reward(title, 0, 100)
	dialog.add_reward(year2, 2, 200)
	await ticks(2)
	check(dialog.visible and opened.size() == 1 and dialog.pending() == 1, "The box opens with the first reward; the next waits")
	check_eq(dialog.title_text(), RewardDialog.RECEIVED, "A milestone without a year: Nhận vật phẩm")
	(dialog.find_child("Accept", true, false) as Button).pressed.emit()
	await ticks(2)
	check_eq(dialog.title_text(), "Lên Năm 2!", "A new school year: Lên Năm 2!")
	var row := dialog.find_child("Items", true, false)
	check(row.get_child_count() == 2 and row.get_node_or_null("Item_item_club_shirt") != null, "with its two shirts")
	# UI-03, A11Y-03: an item's explanation is 9 px from the theme (UiSmall) in the body colour, readable on paper.
	var description := (row.get_node("Item_item_club_shirt") as Control).get_child(2) as Label
	check(description.theme_type_variation == &"UiSmall" and not description.has_theme_font_size_override(&"font_size")
			and description.get_theme_font_size(&"font_size") == 9, "An item's line is 9 px through UiSmall, not an override")
	check(ContrastSupport.ratio(description.get_theme_color(&"font_color"), ContrastSupport.PAPER) >= ContrastSupport.MIN_RATIO,
			"and reads at 4.5:1 or more on paper")
	var panel := (dialog.find_child("Panel", true, false) as Control).get_global_rect()
	check(Rect2(8, 8, 624, 344).encloses(panel), "inside the safe margin (%s)" % panel)
	(dialog.find_child("Accept", true, false) as Button).pressed.emit()
	await ticks(1)
	check(not dialog.visible and closed.size() == 1, "Nhận on the last closes it")
	# A11Y-05: E stays Nhận; Enter presses the focused button, so ← then Enter opens the wardrobe.
	var asked := record(dialog.wardrobe_requested)
	dialog.add_reward(title, 0, 100)
	dialog.add_reward(year2, 2, 200)
	await ticks(2)
	check(dialog.get_viewport().gui_get_focus_owner() == dialog.find_child("Accept", true, false), "Nhận takes the focus")
	await tap_action(&"ui_accept")
	check(dialog.visible and dialog.title_text() == RewardDialog.RECEIVED, "Enter on the focused Nhận right after the box shows does nothing (GF-09)")
	await tap_action(&"interact")
	check(dialog.visible and dialog.title_text() == RewardDialog.RECEIVED, "E right after the box shows does nothing (GF-09)")
	await create_timer(RewardDialog.OPEN_GUARD).timeout
	await tap_action(&"interact")
	check(dialog.visible and dialog.title_text() == "Lên Năm 2!" and asked.is_empty(), "E is Nhận")
	await tap_action(&"ui_left")
	check(dialog.get_viewport().gui_get_focus_owner() == dialog.find_child("OpenWardrobe", true, false), "← moves the focus to Mở Tủ đồ")
	await tap_action(&"ui_accept")
	check(dialog.visible and asked.is_empty(), "Enter on Mở Tủ đồ right after the next reward shows does nothing (GF-09)")
	await create_timer(RewardDialog.OPEN_GUARD).timeout
	await tap_action(&"ui_accept")
	check(not dialog.visible and asked.size() == 1, "Enter on Mở Tủ đồ asks for the wardrobe and closes the box")
	var party := (load("res://scenes/ui/celebration.tscn") as PackedScene).instantiate() as Celebration
	cell.add_child(party)
	await ticks(1)
	party.celebrate("Chúc mừng Minh Khoa đã tốt nghiệp UIT!", true)
	check(party.visible and party.piece_count() == Celebration.PIECES, "Graduation: the banner and confetti in that room")
	party.celebrate("Chúc mừng Minh Khoa đã tốt nghiệp UIT!", false)
	check(party.visible and party.piece_count() == 0, "elsewhere the banner only")
	party._process(Celebration.SECONDS + 0.1)
	check(not party.visible, "It goes after a few seconds")
	# UI-04: the confetti is in warm colours of upl_core_v1; the banner's explanation is in the body colour (A11Y-03).
	var palette := _palette()
	for colour: Color in Celebration.COLOURS:
		check(palette.has(colour.to_html(false)), "Confetti colour %s is in upl_core_v1" % colour.to_html(false))
	var subtitle := party.find_child("Subtitle", true, false) as Label
	check(ContrastSupport.ratio(subtitle.get_theme_color(&"font_color"), ContrastSupport.PAPER) >= ContrastSupport.MIN_RATIO,
			"The banner's line under the title reads at 4.5:1 or more")
	cell.queue_free()
	await ticks(1)


## The colours of upl_core_v1, as lower-case hex without '#'.
func _palette() -> Dictionary:
	var colours := {}
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art_source/palettes/upl_core_v1.json"))
	for colour: Dictionary in data.colors:
		colours[(colour.hex as String).trim_prefix("#").to_lower()] = true
	return colours


func _test_server() -> void:
	var server := NetTestSupport.start_server(self)
	var now := [MONDAY + 3600]
	var clock := func() -> int: return now[0]
	server.scores.clock = clock
	server.daily.clock = clock
	server.drl.clock = clock
	var a: Dictionary = NetTestSupport.make_client(self, "A")
	var b: Dictionary = NetTestSupport.make_client(self, "B")
	var net_a := a.net as NetClient
	var net_b := b.net as NetClient
	for net: NetClient in [net_a, net_b]:
		net.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_a.is_online() and net_b.is_online()), "Two clients connect")
	check(await NetTestSupport.login(self, a, "Minh Khoa") and await NetTestSupport.login(self, b, "Bao Ngoc"), "and log in")
	var a_id := net_a.api.get_unique_id()
	var account := server.login.account_of(a_id)
	var states := record(net_a.drl_received)
	var news := record(net_b.announcement)
	net_a.join("Minh Khoa", RoomRules.PUBLIC_CODE)
	net_b.join("Bao Ngoc", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return states.size() >= 1), "Entering the room sends the state")
	var first: Dictionary = states[0][0]
	check((first.items as Array).has("item_uit_helmet") and (first.items as Array).has("item_uit_backpack_red")
			and (first.milestones as Array).size() == 1, "Năm 1 gear is given at 0 ĐRL, told once")
	check(int(first.badge) == 1 and not bool(first.year_up), "Year 1, no new year")
	check(int(first.next_milestone) == 100 and str(first.next_label).contains("Qua môn"), "The next milestone and its label")
	var room := server.lobby.room(RoomRules.PUBLIC_CODE)
	check_eq(room.player_node(a_id).year, 1, "The node carries the badge")
	var seen_by_b := func() -> RemotePlayer:
		var room_b := (b.lobby as NetLobby).room(RoomRules.PUBLIC_CODE)
		return room_b.players.get_node_or_null(str(a_id)) as RemotePlayer if room_b != null else null
	check(await NetTestSupport.wait_until(self, func() -> bool: return seen_by_b.call() != null and seen_by_b.call().year == 1),
			"The other client sees it")

	# 100 ĐRL: the first title, over the name.
	server.drl.add(a_id, DrlRules.SECRET, "a", 100)
	server.drl.send(a_id)
	check(await NetTestSupport.wait_until(self, func() -> bool: return (states.back()[0].items as Array).has("item_title_qua_mon")),
			"100 ĐRL gives “Qua môn”")
	check_eq(room.player_node(a_id).title, "Qua môn", "and it shows over the name")
	server.drl.send(a_id)
	check(await NetTestSupport.wait_until(self, func() -> bool: return states.size() >= 3)
			and (states.back()[0].items as Array).is_empty(), "No item is given twice")

	# 200 ĐRL: Năm 2.
	server.drl.add(a_id, DrlRules.SECRET, "b", 100)
	server.drl.send(a_id)
	check(await NetTestSupport.wait_until(self, func() -> bool: return bool(states.back()[0].year_up)), "200 ĐRL: a new school year")
	var year2: Dictionary = states.back()[0]
	check(int(year2.badge) == 2 and (year2.items as Array).has("item_club_shirt") and (year2.items as Array).has("item_youth_union_shirt"),
			"Năm 2 with the club and Đoàn shirts")
	check(await NetTestSupport.wait_until(self, func() -> bool: return seen_by_b.call().year == 2), "The other client sees Năm 2")
	check(server.progress.state_of(a_id).items.has(&"item_club_shirt"), "The items are in the saved progress")

	# A chosen title: one held is taken, one not held refused.
	var look := AvatarLook.from_json(server.login.avatar_of(a_id), server.progress.catalog)
	look.title = &"item_title_sv5t"
	check(server.login.save_profile(a_id, "Minh Khoa", "major_se", look.to_json()) == LoginRules.Refusal.BAD_LOOK, "A title not held is refused")
	look.title = TitleRules.DILIGENT
	check_eq(server.login.save_profile(a_id, "Minh Khoa", "major_se", look.to_json()), LoginRules.Refusal.NONE, "Chăm chỉ can be chosen")
	check_eq(server.daily.title_of(a_id), "Qua môn", "and while it is not held the title falls back to AUTO")

	# 800 ĐRL: graduation, told to every room; the gown, the cap and the diploma.
	server.drl.add(a_id, DrlRules.SECRET, "c", 600)
	server.drl.send(a_id)
	check(await NetTestSupport.wait_until(self, func() -> bool: return bool(states.back()[0].just_graduated)), "800 ĐRL: graduated")
	var grad: Dictionary = states.back()[0]
	check(int(grad.badge) == 5 and (grad.items as Array).has("item_grad_gown") and (grad.items as Array).has("item_diploma"),
			"the graduate badge, the gown and the diploma (and every milestone in between)")
	check((grad.items as Array).has("item_intern_card") and (grad.milestones as Array).size() == 7, "all seven milestones passed")
	check(await NetTestSupport.wait_until(self, func() -> bool: return news.size() >= 1), "Every player is told")
	check(str(news[0][0]).contains("Minh Khoa") and bool(news[0][1]), "with the name; the same room celebrates")
	server.drl.send(a_id)
	await ticks(10)
	check_eq(news.size(), 1, "Graduation is told once")
	check_eq(server.accounts.drl_total(account), 800, "The ledger holds 800")
	NetTestSupport.cleanup(server, [a, b])
	await ticks(2)
