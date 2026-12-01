extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/meet_test.gd
## Meeting invitations (PD-085): MeetRules (places, the invitation line, what two players share); a real server and
## three clients: an invitation reaches the member, an answer reaches the inviter once, a wrong place, oneself or a
## block is refused, and the profile card carries `common`; then the client: the mini card's Rủ chơi row and common
## line, the invite card's countdown and answers, the places of a level and the pointer that leads to one.

const MINI_CARD := "res://scenes/ui/mini_card.tscn"
const INVITE_CARD := "res://scenes/ui/invite_card.tscn"
const POINTER := "res://scenes/ui/objective_pointer.tscn"

var server: NetServer
var clients: Array = []


func run_tests() -> void:
	_test_rules()
	await _test_server()
	await _test_cards()
	await _test_places_and_pointer()


func _test_rules() -> void:
	check(MeetRules.is_spot(MeetRules.HERE) and MeetRules.is_spot("court_basketball_1") and not MeetRules.is_spot("x"), "Known places only")
	check_eq(MeetRules.invite_text("Lan", "court_basketball_1"), "Lan rủ bạn ra sân bóng rổ", "The invitation reads like a sentence")
	check_eq(MeetRules.invite_text("Lan", MeetRules.HERE), "Lan rủ bạn tới chỗ bạn ấy", "and so does the inviter's own spot")
	check_eq(MeetRules.invite_text("Lan", "x"), "", "An unknown place has no line")
	check_eq(MeetRules.common("cntt", "cntt", 2024, 2024), PackedStringArray(["Cùng ngành", "Cùng khóa 2024"]), "Same major and cohort")
	check(MeetRules.common("", "", 0, 0).is_empty() and MeetRules.common("ktpm", "cntt", 2023, 2024).is_empty(), "Nothing shared, nothing said")
	for spot: String in MeetRules.SPOTS:
		check(not MeetRules.label(spot).is_empty() and text_width(MeetRules.label(spot)) <= 60.0, "Place %s has a short label" % spot)


func _test_server() -> void:
	server = NetTestSupport.start_server(self)
	for branch in ["A", "B", "C"]:
		var client: Dictionary = NetTestSupport.make_client(self, "Client" + branch)
		clients.append(client)
		(client.net as NetClient).connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return clients.all(func(c: Dictionary) -> bool: return (c.net as NetClient).is_online())), "Three clients connect")
	var names := ["An", "Binh", "Chi"]
	for i in clients.size():
		check(await NetTestSupport.login(self, clients[i], names[i]), "%s logs in" % names[i])
		(clients[i].net as NetClient).join(names[i], RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return clients.all(func(c: Dictionary) -> bool: return (c.net as NetClient).room_code == RoomRules.PUBLIC_CODE)), "and joins the shared room")
	var net_a := clients[0].net as NetClient
	var net_b := clients[1].net as NetClient
	var net_c := clients[2].net as NetClient
	var peer_a := net_a.api.get_unique_id()
	var peer_b := net_b.api.get_unique_id()
	var peer_c := net_c.api.get_unique_id()

	for peer in [peer_a, peer_b]:
		var account := server.login.account_of(peer)
		var row := server.accounts.player(account)
		server.accounts.set_profile(account, str(row.name), "cntt", str(row.avatar_json))
	var profiles := record(net_a.profile_received)
	net_a.request_profile(peer_b)
	check(await _wait(func() -> bool: return not profiles.is_empty()), "A opens B's card")
	check((profiles[0][0].get("common", []) as Array).has(MeetRules.SAME_MAJOR) if not profiles.is_empty() else false,
			"which says they study the same major (%s)" % str(profiles[0][0].get("common", []) if not profiles.is_empty() else []))
	net_a.request_profile(peer_c)
	check(await _wait(func() -> bool: return profiles.size() == 2), "A opens C's card")
	check(not (profiles[1][0].get("common", []) as Array).has(MeetRules.SAME_MAJOR) if profiles.size() > 1 else false, "who studies something else")

	var b_offers := record(net_b.friends.meet_received)
	var a_events := record(net_a.friends.event_received)
	var a_refusals := record(net_a.friends.refused)
	net_a.friends.meet(peer_b, "court_basketball_1")
	check(await _wait(func() -> bool: return not b_offers.is_empty()), "A asks B to the basketball court")
	check_eq(b_offers[0] if not b_offers.is_empty() else [], [peer_a, "An", "court_basketball_1"], "B gets who and where")
	net_b.friends.meet_reply(peer_a, true)
	check(await _wait(func() -> bool: return a_events.any(func(e: Array) -> bool: return e == ["coming", "Binh"])), "B says yes: A reads that B is coming")
	net_b.friends.meet_reply(peer_a, true)
	await ticks(20)
	check_eq(a_events.filter(func(e: Array) -> bool: return e[0] == "coming").size(), 1, "An answer counts once")
	net_a.friends.meet(peer_b, "nowhere")
	check(await _wait(func() -> bool: return a_refusals.size() == 1), "An unknown place is refused")
	net_a.friends.meet(peer_a, MeetRules.HERE)
	check(await _wait(func() -> bool: return a_refusals.size() == 2), "and so is oneself")
	check_eq(a_refusals[1][0] if a_refusals.size() > 1 else -1, FriendRules.Refusal.NOT_HERE, "as not here")
	var c_offers := record(net_c.friends.meet_received)
	await _later(5.1)
	net_a.friends.meet(peer_c, MeetRules.HERE)
	check(await _wait(func() -> bool: return not c_offers.is_empty()), "A asks C to come over")
	net_c.friends.meet_reply(peer_a, false)
	check(await _wait(func() -> bool: return a_events.any(func(e: Array) -> bool: return e == ["busy", "Chi"])), "C says no: A reads that C is busy")
	net_c.friends.block(peer_a)
	check(await _wait(func() -> bool: return server.accounts.blocks(server.login.account_of(peer_c), server.login.account_of(peer_a))), "C blocks A")
	await _later(5.1)
	net_a.friends.meet(peer_c, MeetRules.HERE)
	check(await _wait(func() -> bool: return a_refusals.size() == 3), "No invitation crosses a block")
	check_eq(a_refusals[2][0] if a_refusals.size() > 2 else -1, FriendRules.Refusal.BLOCKED, "refused as blocked")
	check_eq(c_offers.size(), 1, "C gets nothing")
	NetTestSupport.cleanup(server, clients)
	clients.clear()


func _test_cards() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var card := (load(MINI_CARD) as PackedScene).instantiate() as MiniCard
	cell.add_child(card)
	await ticks(1)
	var asked := record(card.meet_requested)
	card.set_meet_spots([[MeetRules.HERE, "Chỗ mình"], ["court_basketball_1", "Bóng rổ"]])
	card.show_profile({"peer": 9, "name": "Chi", "friend": "none", "common": ["Cùng ngành", "Cùng khóa 2024"]}, Vector2(200, 180))
	await ticks(1)
	var common := card.find_child("Common", true, false) as Label
	check(common.visible and common.text == "Cùng ngành · Cùng khóa 2024", "The card says what the two share")
	card.set_meet_spots(MeetWiring.spots_of(null) + [["court_basketball_1", "Bóng rổ"], ["pitch_football", "Bóng đá"],
			["court_badminton_1", "Cầu lông"], ["door_toa_a", "Piano"], ["door_toa_c_classroom", "Lớp học"]])
	var width := card.size.x
	(card.find_child("Meet", true, false) as Button).pressed.emit()
	await ticks(2)
	var row := card.find_child("MeetRow", true, false) as Control
	check(row.visible and row.find_child("Spot_court_basketball_1", true, false) != null, "Rủ chơi lists the places")
	check(MiniCard.SAFE.encloses(card.get_global_rect()) and card.size.x <= width, "and all six fit: the card keeps its width, on screen (%s)" % card.get_global_rect())
	(row.find_child("Spot_court_basketball_1", true, false) as Button).pressed.emit()
	check(asked == [[9, "Chi", "court_basketball_1"]] and not card.visible, "A place sends the invitation and closes the card")
	card.show_profile({"peer": 9, "name": "Chi", "friend": "none"}, Vector2(200, 180))
	check(not common.visible and not row.visible, "No common line when nothing is shared; the row starts closed")

	var invite := (load(INVITE_CARD) as PackedScene).instantiate() as InviteCard
	cell.add_child(invite)
	await ticks(1)
	var answers := record(invite.meet_answered)
	var matches := record(invite.accepted)
	invite.offer_meet("Lan rủ bạn ra sân bóng rổ", 4, "court_basketball_1")
	await ticks(2)
	var bar := invite.get_node("%Countdown") as Control
	check(invite.visible and invite.time_left() > 0.9 and bar.size.x > 200.0, "A meeting invitation shows with a full bar")
	await ticks(int(InviteCard.SECONDS * 30.0))
	check(invite.time_left() < 0.6 and bar.size.x < 150.0, "that shrinks with the time left (%s)" % bar.size.x)
	(invite.get_node("%Accept") as Button).pressed.emit()
	check(answers == [[4, "court_basketball_1", true]] and matches.is_empty() and not invite.visible, "Đồng ý answers yes to the inviter")
	invite.offer_meet("Lan rủ bạn tới chỗ bạn ấy", 4, MeetRules.HERE)
	(invite.get_node("%Decline") as Button).pressed.emit()
	check_eq(answers.back(), [4, MeetRules.HERE, false], "Bỏ qua answers no")
	invite.offer("Lan mời bạn đấu", &"court_1", &"1v1")
	(invite.get_node("%Decline") as Button).pressed.emit()
	check(matches.is_empty() and answers.size() == 2, "A match invitation turned down sends nothing (as before)")
	invite.offer_meet("Lan rủ bạn ra sân bóng rổ", 4, "court_basketball_1")
	await ticks(int(InviteCard.SECONDS * 60.0) + 2)
	check(not invite.visible and answers.size() == 2, "An invitation that runs out goes away without an answer")
	cell.free()


func _test_places_and_pointer() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var facade := LevelFacade.new()
	world.add_child(facade)
	var court := Interactable.new()
	court.subject_id = &"court_basketball_1"
	court.position = Vector2(300, 0)
	var door := Interactable.new()
	door.subject_id = &"door_nha_an"
	world.add_child(court)
	world.add_child(door)
	facade.play_spots = [court, door] as Array[Interactable]
	check_eq(MeetWiring.spots_of(facade), [[MeetRules.HERE, "Chỗ mình"], ["court_basketball_1", "Bóng rổ"]], "A level offers the player's spot and the places MeetRules knows")
	check_eq(MeetWiring.spots_of(null), [[MeetRules.HERE, "Chỗ mình"]], "Without a level, only the player's spot")
	check_eq(MeetWiring.place_of("court_basketball_1", 4, facade, null), court, "A place leads to its play spot")
	check(MeetWiring.place_of("pitch_football", 4, facade, null) == null, "A place this level lacks leads nowhere")

	var pointer := (load(POINTER) as PackedScene).instantiate() as ObjectivePointer
	var hud := Control.new()
	hud.size = Vector2(640, 360)
	root.add_child(hud)
	hud.add_child(pointer)
	var tracker := QuestTracker.new(GameState.new(), [] as Array[QuestDefinition])
	var guidance := GuidanceWiring.new(tracker, null, null, pointer, null, null)
	guidance.refresh()
	check(pointer.target == null, "No quest: the pointer points at nothing")
	guidance.set_meet_target(court)
	check(pointer.target == court and guidance.meet_target() == court, "An accepted meeting takes the pointer")
	guidance.set_meet_target(null)
	check(pointer.target == null, "and gives it back")
	hud.free()
	world.free()


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)


func _later(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	await _wait(func() -> bool: return Time.get_ticks_msec() >= until)
