extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/student_card_test.gd
## G12c (PROGRESSION.md §2.6, §2.8): the student card. LoginRules: the MSSV is the part of the UIT email before "@"
## when it is 8 digits; the Khoá is 2000 + its first two digits, else the account's year. NetConfig --dev-mssv.
## StudentCard: the real card's parts, the name in capitals, "—" without an MSSV, the intern card, text that fits.
## With a real server and two clients: a dev login stores the MSSV, the ĐRL state carries it; the gate check-in counts
## once a day (+3) and the fifth stamp of a card gives +15, whatever weeks they fall in (PX-25); only on the campus; another member's mini card comes
## with its data and the friend state, never for someone outside the room. PlayerPicker: the member under a point.
## MiniCard: its data, "Kết bạn" or the friend state, inside the screen.

const CARD := "res://scenes/ui/student_card.tscn"
const MINI := "res://scenes/ui/mini_card.tscn"
## Monday 2027-01-04 00:00 in Vietnam (UTC+7), after the check-in cards began (DrlRules.CARDS_SINCE).
const MONDAY := 1798995600
const SAFE := Rect2(8, 8, 624, 344)


func run_tests() -> void:
	_test_rules()
	await _test_card()
	await _test_mini_card()
	_test_mini_card_layer()
	await _test_picker()
	await _test_server()


func _test_rules() -> void:
	check_eq(LoginRules.mssv_from_email("26520001@gm.uit.edu.vn"), "26520001", "An 8-digit email gives the MSSV")
	check_eq(LoginRules.mssv_from_email("lan.nguyen@gm.uit.edu.vn"), "", "a name is not one")
	check_eq(LoginRules.mssv_from_email("2652000@gm.uit.edu.vn"), "", "seven digits are not")
	check_eq(LoginRules.mssv_from_email("265200011@gm.uit.edu.vn"), "", "nor nine")
	check_eq(LoginRules.mssv_from_email(""), "", "nor nothing")
	check_eq(LoginRules.cohort("19520324", "2026-11-20T01:02:03"), 2019, "Khoá 2019 from 19…")
	check_eq(LoginRules.cohort("", "2026-11-20T01:02:03"), 2026, "without an MSSV: the account's year")
	check_eq(LoginRules.cohort("", ""), 0, "neither: none")
	check_eq(NetConfig.dev_mssv(PackedStringArray(["--dev-mssv=26520001"]), false), "26520001", "--dev-mssv in a dev build")
	check_eq(NetConfig.dev_mssv(PackedStringArray(["--dev-mssv", "abc"]), false), "", "a bad one is ignored")
	check_eq(NetConfig.dev_mssv(PackedStringArray(["--dev-mssv=26520001"]), true), "", "never in a release export")


func _fits(label: Label) -> bool:
	var width := label.get_theme_font(&"font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x
	return width <= label.size.x + 0.5


func _test_card() -> void:
	var card := (load(CARD) as PackedScene).instantiate() as StudentCard
	root.add_child(card)
	await ticks(1)
	check_eq(card.size, StudentCard.SIZE, "The card keeps the CR80 proportions (240 x 152)")
	check(absf(card.size.x / card.size.y - 85.6 / 54.0) < 0.02, "85.6 : 54")
	card.show_card({"name": "Hồ Ngọc Quỳnh", "major": "Kỹ thuật Phần mềm", "mssv": "26520001", "cohort": 2026})
	await ticks(1)
	check_eq(card.text_of(&"name"), "HỒ NGỌC QUỲNH", "The name in capitals")
	check(card.text_of(&"title") == StudentCard.TITLE and card.text_of(&"band_school") == StudentCard.SCHOOL
			and card.text_of(&"band_top") == StudentCard.SCHOOL_TOP and card.text_of(&"website") == StudentCard.WEBSITE, "The real card's lines")
	check(card.text_of(&"cohort") == "Khoá 2026" and card.text_of(&"mssv") == "26520001" and card.text_of(&"major") == "Kỹ thuật Phần mềm",
			"Khoá, MSSV and the major (not the faculty)")
	for part: StringName in [&"band_top", &"band_school", &"website", &"title", &"name", &"cohort", &"major", &"mssv"]:
		var label := card.label(part)
		check(_fits(label) and Rect2(Vector2.ZERO, card.size).encloses(label.get_rect()), "Text fits on the card: %s" % part)
	card.show_card({"name": "Lan", "major": "", "mssv": "", "cohort": 0})
	check(card.text_of(&"mssv") == StudentCard.NO_MSSV and card.text_of(&"cohort").is_empty(), "Without an MSSV: an empty line")
	card.show_card({"name": "Lan", "intern": true})
	check(card.is_intern() and card.text_of(&"title") == StudentCard.INTERN_TITLE and card.text_of(&"band_school") == StudentCard.INTERN_COMPANY,
			"The intern card: same layout, the company and THẺ THỰC TẬP SINH")
	card.show_look(AvatarLook.new())
	check(card.photo().get_node("Picture").visible == false, "A look draws the photo from the paperdoll")
	# Head and shoulders: the top of the doll's cell (a bun, the tallest hat) 2 px under the photo's top, the chin
	# (cell row 15) well above the frame along the bottom (3 px), the shoulders under it.
	var doll := card.photo().get_children().filter(func(n: Node) -> bool: return n is Paperdoll)[0] as Paperdoll
	var top := doll.position.y + Paperdoll.CELL_OFFSET.y * doll.scale.y
	var chin := doll.position.y + (Paperdoll.CELL_OFFSET.y + 15) * doll.scale.y
	check(is_equal_approx(top, StudentCard.PORTRAIT_TOP), "The photo shows the whole head (cell top at %.0f)" % top)
	check(chin < card.photo().size.y - 6, "and the chin above the frame (%.0f)" % chin)
	card.show_picture(load("res://assets/ui/login/ui_portrait_dau_dau_v01.png"))
	check((card.photo().get_node("Picture") as TextureRect).visible, "or a picture (Đậu Đậu on the login card)")
	card.queue_free()
	await ticks(1)


func _test_mini_card() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var mini := (load(MINI) as PackedScene).instantiate() as MiniCard
	cell.add_child(mini)
	await ticks(1)
	var requests := record(mini.friend_requested)
	mini.show_profile({"peer": 5, "name": "Lan Anh", "major": "major_is", "cohort": 2024, "badge": 2,
			"title": "Qua môn", "drl": 320, "avatar_json": "", "friend": "none"}, Vector2(600, 200))
	await ticks(2)
	check(mini.visible and mini.card().text_of(&"name") == "LAN ANH" and mini.card().text_of(&"mssv") == StudentCard.NO_MSSV, "The other player's card, without the MSSV (PD-100)")
	check_eq(mini.card().text_of(&"major"), (load("res://data/avatar/majors.tres") as MajorList).name_of(&"major_is"), "with the major's name")
	check(SAFE.encloses(mini.get_rect()), "inside the safe margin, even near the right edge (%s)" % mini.get_rect())
	check(mini.get_rect().end.x <= 600 - MiniCard.GAP + 0.5, "on the player's left when there is no room on its right")
	var add := mini.find_child("AddFriend", true, false) as Button
	check(add.visible, "Not friends: Kết bạn")
	add.pressed.emit()
	check(requests.size() == 1 and requests[0][0] == "Lan Anh" and not add.visible, "Kết bạn asks for the request and shows it sent")
	mini.show_profile({"peer": 5, "name": "Lan Anh", "badge": 5, "drl": 800, "friend": "friend"}, Vector2(100, 100))
	check(not add.visible and mini.find_children("*", "Label", true, false).any(func(l: Node) -> bool: return (l as Label).text == MiniCard.FRIEND),
			"Friends: Đã là bạn")
	await _test_mini_greeting(mini)
	cell.queue_free()
	await ticks(1)


## In the shell the card draws over the panels of the play HUD, and so gets the mouse before them.
func _test_mini_card_layer() -> void:
	var game := (load("res://scenes/main/game.tscn") as PackedScene).instantiate()
	var hud := game.get_node("HUD")
	var layer := hud.get_node("MiniCard").get_index()
	for path: String in ["RoomPanel", "QuestHud", "ChatPanel", "KeyHints", "NetStats", "CampusTouchHud", "InteractionPrompt", "ClockPanel"]:
		check(hud.get_node(path).get_index() < layer, "The mini card is over %s" % path)
	for path: String in ["RewardDialog", "GameMenu", "MinigameHost", "ConnectionScreen"]:
		check(hud.get_node(path).get_index() > layer, "and under %s" % path)
	game.free()


## Chào on the card and what the two share (PX-14, PX-27); Esc closes the card and nothing else.
func _test_mini_greeting(mini: MiniCard) -> void:
	var greet := mini.find_child("Greet", true, false) as Button
	var common := mini.find_child("Common", true, false) as Label
	var profile := {"peer": 5, "name": "Lan Anh", "badge": 2, "friend": "none", "common": ["Cùng ngành", "Cùng khóa"],
			"greeting": ChatRules.Greeting.OPEN}
	mini.show_profile(profile, Vector2(100, 100))
	await ticks(1)
	var row := (mini.find_child("Actions", true, false) as Control).get_children().filter(func(b: Node) -> bool: return (b as Control).visible)
	check_eq(row.map(func(b: Node) -> String: return (b as Button).text), [MiniCard.GREET, MiniCard.MEET, MiniCard.ADD, MiniCard.MORE], "The main row: Chào, Rủ chơi, Kết bạn, ···")
	check(common.is_visible_in_tree() and common.text == "Cùng ngành · Cùng khóa" and common.get_global_rect().end.y <= (mini.find_child("Info", true, false) as Control).get_global_rect().position.y
			and common.get_global_rect().position.y >= mini.card().get_global_rect().end.y, "What the two share stands right under the student card")
	var greets := record(mini.greet_requested)
	greet.pressed.emit()
	check_eq(greets, [[5]], "Chào asks to greet that player")
	mini.show_greeting(ChatRules.Greeting.SAID)
	check(greet.disabled and greet.text == MiniCard.GREETED, "Once said it reads Đã chào")
	mini.show_greeting(ChatRules.Greeting.HEARD)
	check(not greet.disabled and greet.text == MiniCard.GREET_BACK, "To someone who greeted first it is Chào lại")
	mini.show_greeting(ChatRules.Greeting.MET)
	check(greet.disabled and common.text == "Cùng ngành · Cùng khóa · " + MiniCard.MET, "When both have greeted the card says so (%s)" % common.text)
	profile.erase("greeting")
	mini.show_profile(profile, Vector2(100, 100))
	check(not greet.visible, "Without the server's word (a block, an old server) there is no Chào")
	profile["greeting"] = ChatRules.Greeting.OPEN
	profile["hidden"] = true
	mini.show_profile(profile, Vector2(100, 100))
	check(not greet.visible, "nor to someone whose chat is hidden")
	(mini.find_child("Hide", true, false) as Button).pressed.emit()
	check(greet.visible, "until it is shown again")
	var past := EscProbe.new()
	root.add_child(past)
	var closed := record(mini.dismissed)
	await tap_action(&"pause")
	check(not mini.visible and closed.size() == 1 and past.seen == 0, "Esc closes the card and goes no further")
	await tap_action(&"pause")
	check(closed.size() == 1 and past.seen == 1, "With the card closed Esc is the menu's again")
	past.queue_free()


## Counts the Esc presses nothing else took, as the game menu would.
class EscProbe extends Node:
	var seen: int = 0

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed(&"pause"):
			seen += 1


func _test_picker() -> void:
	var picker := PlayerPicker.new()
	root.add_child(picker)
	picker.candidates = func() -> Array: return [[7, Vector2(100, 100)], [8, Vector2(104, 110)]]
	check_eq(picker.peer_at(Vector2(93, 90)), 7, "A point on a member's sprite picks it")
	check_eq(picker.peer_at(Vector2(104, 100)), 8, "where two overlap, the one in front")
	check_eq(picker.peer_at(Vector2(200, 200)), 0, "nothing elsewhere")
	var picks := record(picker.picked)
	var releases := record(picker.released)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = picker.get_viewport().get_canvas_transform() * Vector2(93, 90)
	picker._unhandled_input(click)
	check(picks.size() == 1 and picks[0][0] == 7 and picker.current == 7, "A click picks it")
	click.position = Vector2(600, 20)
	picker._unhandled_input(click)
	check(releases.size() == 1 and picker.current == 0, "a click elsewhere lets go")
	# Touch: a finger is far wider than the 16x34 sprite, so a tap picks the nearest member within TOUCH_RADIUS of its
	# box centre; the mouse stays exact.
	var to_screen := picker.get_viewport().get_canvas_transform()
	var centre := Vector2(100, 100) + PlayerPicker.BOX.get_center()
	var beside := centre + Vector2(PlayerPicker.TOUCH_RADIUS - 2.0, 0)
	picker.candidates = func() -> Array: return [[7, Vector2(100, 100)], [8, Vector2(160, 100)]]
	check_eq(picker.peer_at(beside), 0, "A point beside the sprite is not on it")
	click.position = to_screen * beside
	picker._unhandled_input(click)
	check(picks.size() == 1 and picker.current == 0, "so a mouse click there picks nobody")
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	tap.position = to_screen * beside
	picker._unhandled_input(tap)
	check(picks.size() == 1, "nor does a tap while touch mode is off")
	check(picker.pointer_world().is_finite(), "Without touch the pointer is the mouse")
	picker.set_touch_enabled(true)
	check(not picker.pointer_world().is_finite(), "On touch there is no pointer before a tap")
	picker._unhandled_input(tap)
	check(picks.size() == 2 and picks[1][0] == 7 and picker.current == 7, "On touch a tap within 22 px of a member picks it")
	check_eq(picker.pointer_world(), beside, "and the pointer is where the tap landed")
	# The click the engine makes from that tap neither lets go nor hovers.
	var emulated := InputEventMouseButton.new()
	emulated.device = InputEvent.DEVICE_ID_EMULATION
	emulated.button_index = MOUSE_BUTTON_LEFT
	emulated.pressed = true
	emulated.position = tap.position
	picker._unhandled_input(emulated)
	check(releases.size() == 1 and picker.current == 7, "The emulated click of the tap does not let go")
	picker.candidates = func() -> Array: return [[7, Vector2(100, 100)], [8, Vector2(130, 100)]]
	tap.position = to_screen * Vector2(118, 91)
	picker._unhandled_input(tap)
	check(picks.size() == 3 and picks[2][0] == 8, "Between two members the nearer one is picked")
	tap.position = to_screen * (centre + Vector2(0, PlayerPicker.TOUCH_RADIUS + 12.0))
	picker._unhandled_input(tap)
	check(releases.size() == 2 and picker.current == 0, "A tap farther than that lets go")
	click.position = to_screen * Vector2(93, 90)
	picker._unhandled_input(click)
	check(picks.size() == 4 and picks[3][0] == 7, "A real mouse click still picks exactly")
	picker.set_touch_enabled(false)
	picker.candidates = func() -> Array: return []
	check_eq(picker.peer_at(Vector2(100, 90)), 0, "Without candidates (a menu open) nothing is picked")
	picker.queue_free()
	await ticks(1)


func _test_server() -> void:
	var server := NetTestSupport.start_server(self)
	server.login.dev_mssv = "26520001"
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
	var b_id := net_b.api.get_unique_id()
	var account := server.login.account_of(a_id)
	check_eq(str(server.accounts.player(account).mssv), "26520001", "The login stores the MSSV")
	var states := record(net_a.drl_received)
	var profiles := record(net_a.profile_received)
	net_a.join("Minh Khoa", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return states.size() >= 1), "A enters the room")
	check(str(states[0][0].mssv) == "26520001" and int(states[0][0].cohort) == 2026, "The ĐRL state carries the MSSV and the Khoá")

	# Another member's mini card: only in the same room.
	net_a.request_profile(b_id)
	await ticks(20)
	check(profiles.is_empty(), "No card for someone outside the room")
	net_b.join("Bao Ngoc", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return server.lobby.room(RoomRules.PUBLIC_CODE).player_node(b_id) != null), "B enters the room")
	net_a.request_profile(b_id)
	check(await NetTestSupport.wait_until(self, func() -> bool: return profiles.size() >= 1), "A asks for B's card")
	var card: Dictionary = profiles[0][0]
	check(int(card.peer) == b_id and str(card.name) == "Bao Ngoc" and int(card.badge) == 1, "and gets B's name and year")
	check(not card.has("mssv"), "but not B's MSSV (PD-100)")
	check((card.common as Array).has(MeetRules.SAME_COHORT_FORMAT % 2026), "Two students of one Khoá share it")
	server.accounts.set_mssv(server.login.account_of(b_id), "26991234")
	net_a.request_profile(b_id)
	check(await NetTestSupport.wait_until(self, func() -> bool: return profiles.size() >= 2), "A asks for the card of a player from outside UIT")
	check((profiles[1][0].common as Array).is_empty() and int(profiles[1][0].cohort) == 2026, "whose made-up Khoá is shown but not shared")
	check_eq(str(card.friend), "none", "not friends yet")
	server.accounts.add_friend_request(account, server.login.account_of(b_id), now[0])
	net_a.request_profile(b_id)
	check(await NetTestSupport.wait_until(self, func() -> bool: return profiles.size() >= 3) and str(profiles[2][0].friend) == "pending",
			"a sent request shows as pending")

	# The gate check-in: once a day, the fifth stamp +15, only on the campus.
	var day := DailyRules.day_of(now[0])
	net_a.report_checkin()
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.accounts.drl_count(account, DrlRules.CHECKIN, day, day) == 1),
			"The first swipe of the day is the check-in")
	var after_one := server.accounts.drl_total(account)
	net_a.report_checkin()
	await ticks(20)
	check_eq(server.accounts.drl_total(account), after_one, "a second swipe that day counts nothing")
	server.lobby.room(RoomRules.PUBLIC_CODE).player_node(a_id).level_id = &"level_toa_a"
	now[0] += DailyRules.DAY
	net_a.report_checkin()
	await ticks(20)
	check_eq(server.accounts.drl_count(account, DrlRules.CHECKIN, day, day + 6), 1, "A swipe reported from inside Tòa A is not counted")
	server.lobby.room(RoomRules.PUBLIC_CODE).player_node(a_id).level_id = &""
	# NET-16: like a round at a court, the swipe counts only at the gate.
	var a_on_server := server.lobby.room(RoomRules.PUBLIC_CODE).player_node(a_id)
	var player_a := a.player as Node2D
	player_a.position = NetMovementRules.GATE + Vector2(0, -NetMovementRules.GATE_REACH - 200.0)
	check(await NetTestSupport.wait_until(self, func() -> bool: return not NetMovementRules.is_at_gate(a_on_server.net_position)), "A walks away from the gate")
	net_a.report_checkin()
	await ticks(20)
	check_eq(server.accounts.drl_count(account, DrlRules.CHECKIN, day, day + 6), 1, "A swipe reported far from the gate is not counted")
	player_a.position = NetServer.SPAWN
	check(await NetTestSupport.wait_until(self, func() -> bool: return a_on_server.net_position.is_equal_approx(NetServer.SPAWN)), "A walks back to the gate")
	for i in 3:
		net_a.report_checkin()
		check(await NetTestSupport.wait_until(self, func() -> bool:
			return server.accounts.drl_count(account, DrlRules.CHECKIN, day, day + 6) == i + 2), "Day %d checks in" % (i + 2))
		now[0] += DailyRules.DAY
	var cards := func() -> int: return server.accounts.drl_count(account, DrlRules.CHECKIN_CARD, 0, day + 60)
	check_eq(cards.call(), 0, "Four stamps: no card bonus yet")
	# PX-25: the stamps wait for the player, past Sunday and for as long as it takes.
	for away: int in [1, 3, 20]:
		now[0] += away * DailyRules.DAY
		check_eq(server.drl.card_stamps(account, DailyRules.day_of(now[0])), 4, "%d more days away: the four stamps are still there" % away)
	net_a.report_checkin()
	check(await NetTestSupport.wait_until(self, func() -> bool: return cards.call() == 1), "The fifth stamp, weeks later, gives the card's +15")
	check(await NetTestSupport.wait_until(self, func() -> bool: return int(states.back()[0].card_stamps) == 5),
			"and the state shows the full card")
	check(int(states.back()[0].gained) == 3 + 15 and states.back()[0].reasons == [DrlRules.CHECKIN, DrlRules.CHECKIN_CARD],
			"with both sources in what was gained")
	now[0] += DailyRules.DAY
	net_a.report_checkin()
	check(await NetTestSupport.wait_until(self, func() -> bool: return int(states.back()[0].card_stamps) == 1), "The next check-in starts a new card")
	check_eq(cards.call(), 1, "A card pays once")
	_test_card_change(server, server.login.account_of(b_id))
	NetTestSupport.cleanup(server, [a, b])
	await ticks(2)


## PX-25: the cards took over from the weekly bonus in the week of DrlRules.CARDS_SINCE. What the ledger holds from the old
## rule: that week's check-ins are stamps, a bonus already paid covers five of them, older weeks are not paid again.
func _test_card_change(server: NetServer, player: int) -> void:
	var since := SeasonRules.day_number(DrlRules.CARDS_SINCE)
	check_eq(posmod(since + 3, 7), 0, "The cards begin on a Monday")
	var check_in := func(day: int) -> void:
		server.accounts.add_drl_event(player, DrlRules.CHECKIN, str(day), DrlRules.POINTS[DrlRules.CHECKIN], day, DailyRules.day_start(day))
	for day in range(since - 7, since - 3):
		check_in.call(day)
	check_eq(server.drl.card_stamps(player, since), 0, "Four check-ins of the week before give no stamp")
	for i in 4:
		check_in.call(since + i)
		check_eq(server.drl.card_stamps(player, since + i), i + 1, "Check-in %d of that week is a stamp" % (i + 1))
	check_eq(server.drl.card_stamps(player, since + 7), 4, "kept in the next week")
	check_in.call(since + 4)
	server.accounts.add_drl_event(player, DrlRules.CHECKIN_CARD, str(DailyRules.day_start(since)), 15, since + 4, DailyRules.day_start(since + 4))
	check_eq(server.drl.card_stamps(player, since + 4), 5, "The old weekly bonus counts as a full card that day")
	check_in.call(since + 5)
	check_eq(server.drl.card_stamps(player, since + 5), 1, "and the sixth check-in of the week starts a new one")
