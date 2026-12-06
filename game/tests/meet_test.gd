extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/meet_test.gd
## Meeting invitations (PD-085): MeetRules (places, the invitation line, what two players share); a real server and
## three clients: an invitation reaches the member, an answer reaches the inviter once, a wrong place, oneself or a
## block is refused, the profile card carries `common`, and the invited member sees which level the inviter is in (and,
## on the same floor, their stand-in); then the client: the mini card's Rủ chơi row and common line, the invite card's
## countdown and answers, the places of a level, the doors and stairs that lead to a place in another level, and the
## pointer that follows a meeting from one level to the next.

const MINI_CARD := "res://scenes/ui/mini_card.tscn"
const INVITE_CARD := "res://scenes/ui/invite_card.tscn"
const POINTER := "res://scenes/ui/objective_pointer.tscn"
const TOAST := "res://scenes/ui/toast.tscn"
const FLOOR_2 := &"level_toa_c_f2"

var server: NetServer
var clients: Array = []


func run_tests() -> void:
	_test_rules()
	await _test_server()
	await _test_cards()
	await _test_places_and_pointer()
	await _test_places_across_levels()
	await _test_guide_across_levels()


func _test_rules() -> void:
	check(MeetRules.is_spot(MeetRules.HERE) and MeetRules.is_spot("court_basketball_1") and not MeetRules.is_spot("x"), "Known places only")
	check_eq(MeetRules.invite_text("Lan", "court_basketball_1"), "Lan rủ bạn ra sân bóng rổ", "The invitation reads like a sentence")
	check_eq(MeetRules.invite_text("Lan", MeetRules.HERE), "Lan rủ bạn tới chỗ bạn ấy", "and so does the inviter's own spot")
	check_eq(MeetRules.invite_text("Lan", MeetRules.HERE, "Tòa C tầng 2"), "Lan rủ bạn tới chỗ bạn ấy · Tòa C tầng 2", "with the inviter's level when it is another one")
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

	# Floors (PD-090): the level A is in reaches B, so B is led to A's floor, and on that floor to A's stand-in.
	net_a.set_level(FLOOR_2)
	var a_seen_by_b := func() -> RemotePlayer: return net_b.room.players.get_node_or_null(str(peer_a)) as RemotePlayer
	check(await _wait(func() -> bool: return a_seen_by_b.call() != null and (a_seen_by_b.call() as RemotePlayer).level_id == FLOOR_2), "B sees that A went up to Tòa C floor 2")
	var holder := Node2D.new()
	root.add_child(holder)
	var campus := _facade(holder, QuestObjective.CAMPUS)
	var toa_c := _door(holder, &"door_toa_c_classroom", &"level_toa_c_f1", [&"level_toa_c_classroom", FLOOR_2, &"level_toa_c_f3"])
	campus.exits = [toa_c] as Array[LevelExit]
	check_eq(MeetWiring.place_of(MeetRules.HERE, a_seen_by_b.call(), campus), toa_c, "From the campus, A's spot is through the Tòa C door")
	var floor_2 := _facade(holder, FLOOR_2)
	floor_2.presence = LevelPresence.new()
	holder.add_child(floor_2.presence)
	floor_2.presence.bind(net_b, FLOOR_2)
	net_b.set_level(FLOOR_2)
	check(await _wait(func() -> bool: return floor_2.presence.proxy_of(peer_a) != null), "B comes up to floor 2 and draws A there")
	check_eq(MeetWiring.place_of(MeetRules.HERE, a_seen_by_b.call(), floor_2), floor_2.presence.proxy_of(peer_a), "On the same floor, A's spot is A's stand-in")
	holder.free()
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
	check_eq(MeetWiring.place_of("court_basketball_1", null, facade), court, "A place leads to its play spot")
	facade.level_id = QuestObjective.CAMPUS
	check(MeetWiring.place_of("pitch_football", null, facade) == null, "A place the campus lacks leads nowhere")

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


## Places in other levels: a play spot on the campus, seen from an interior, is the way out; the inviter's spot is the
## door towards their level; "Piano" inside Tòa A is the piano; a door is never the meeting place itself.
func _test_places_across_levels() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var campus := _facade(world, QuestObjective.CAMPUS)
	campus.net_lobby = NetLobby.new()
	var court := _spot(world, &"court_basketball_1", Vector2(300, 0))
	campus.play_spots = [court] as Array[Interactable]
	var toa_a := _door(world, &"door_toa_a", &"level_toa_a_f1", [&"level_toa_a_f2"])
	var toa_c := _door(world, &"door_toa_c_classroom", &"level_toa_c_f1", [&"level_toa_c_classroom", FLOOR_2])
	campus.exits = [toa_a, toa_c] as Array[LevelExit]
	var floor_2 := _facade(world, FLOOR_2)
	var down := _door(world, &"stair_toa_c_a", &"level_toa_c_f1", [QuestObjective.CAMPUS, &"level_toa_c_classroom"])
	var up := _door(world, &"stair_toa_c_b", &"level_toa_c_f3", [])
	floor_2.exits = [up, down] as Array[LevelExit]
	floor_2.presence = LevelPresence.new()
	world.add_child(floor_2.presence)
	var lobby_a := _facade(world, &"level_toa_a_f1")
	var piano := _spot(world, &"piano_toa_a", Vector2(40, 0))
	lobby_a.play_spots = [piano] as Array[Interactable]

	check_eq(MeetWiring.place_of("court_basketball_1", null, floor_2), down, "From floor 2, the court is down the stair that leads to the campus")
	check(not MeetWiring.is_destination("court_basketball_1", down) and MeetWiring.is_destination("court_basketball_1", court), "The stair is on the way, the court is the place")
	check_eq(MeetWiring.place_of("door_toa_a", null, lobby_a), piano, "In the Tòa A lobby, Piano is the piano")
	check(MeetWiring.is_destination("door_toa_a", piano) and MeetWiring.is_destination("door_toa_a", toa_a), "and both it and the campus door are the place")

	var inviter := RemotePlayer.new()
	inviter.peer_id = 4
	inviter.level_id = FLOOR_2
	check_eq(MeetWiring.place_of(MeetRules.HERE, inviter, campus), toa_c, "An inviter on floor 2: from the campus, the Tòa C door")
	check(MeetWiring.place_of(MeetRules.HERE, inviter, floor_2) == null, "on floor 2 itself, their stand-in (none drawn yet: nothing)")
	inviter.level_id = &"level_toa_c_f3"
	check_eq(MeetWiring.place_of(MeetRules.HERE, inviter, floor_2), up, "An inviter on floor 3: from floor 2, the stair up")
	inviter.level_id = &""
	check_eq(MeetWiring.place_of(MeetRules.HERE, inviter, campus), inviter, "An inviter on the campus: from the campus, the inviter")
	check_eq(MeetWiring.place_of(MeetRules.HERE, inviter, floor_2), down, "from floor 2, the way out")
	check(MeetWiring.is_destination(MeetRules.HERE, inviter) and not MeetWiring.is_destination(MeetRules.HERE, down), "The inviter is the place, a door is not")
	inviter.level_id = &"level_elsewhere"
	check(MeetWiring.place_of(MeetRules.HERE, inviter, campus) == null, "No campus door leads to the inviter's level: no pointer rather than any door")
	inviter.free()
	campus.net_lobby.free()
	world.free()


## The pointer follows an accepted meeting: down the stair from floor 2, then on the campus to the court, and stops
## there; a newer meeting replaces it.
func _test_guide_across_levels() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var campus := _facade(world, QuestObjective.CAMPUS)
	var court := _spot(world, &"court_basketball_1", Vector2(300, 0))
	campus.play_spots = [court] as Array[Interactable]
	var floor_2 := _facade(world, FLOOR_2)
	var down := _door(world, &"stair_toa_c_a", &"level_toa_c_f1", [QuestObjective.CAMPUS])
	down.position = Vector2(-200, 0)
	floor_2.exits = [down] as Array[LevelExit]
	var net := NetClient.new()
	root.add_child(net)
	var card := (load(MINI_CARD) as PackedScene).instantiate() as MiniCard
	var invite := (load(INVITE_CARD) as PackedScene).instantiate() as InviteCard
	var toast := (load(TOAST) as PackedScene).instantiate() as Toast
	var pointer := (load(POINTER) as PackedScene).instantiate() as ObjectivePointer
	for view in [card, invite, toast, pointer]:
		cell.add_child(view)
	await ticks(1)
	var player := Node2D.new()
	world.add_child(player)
	var level: Array[LevelFacade] = [floor_2]
	var guidance := GuidanceWiring.new(QuestTracker.new(GameState.new(), [] as Array[QuestDefinition]), null, null, pointer, null, null)
	var wiring := MeetWiring.new(net, card, invite, toast, func() -> LevelFacade: return level[0],
			func() -> GuidanceWiring: return guidance, func() -> bool: return true, func() -> Node2D: return player)

	invite.meet_answered.emit(4, "court_basketball_1", true)
	check(pointer.target == down and toast.current() == MeetWiring.GUIDE_TEXT, "Asked to the court on floor 2: the pointer shows the stair down")
	player.position = down.position
	check(wiring.guide_step() and pointer.target == down, "Standing at the stair is not being there")
	level[0] = campus
	wiring.level_loaded(campus)
	check(pointer.target == court, "On the campus, the pointer shows the court")
	player.position = court.position
	check(not wiring.guide_step() and pointer.target == null, "At the court the guidance ends")
	player.position = Vector2(-500, 0)
	invite.meet_answered.emit(4, "court_basketball_1", true)
	check(pointer.target == court, "Asked again from afar: the court")
	invite.meet_answered.emit(4, "pitch_football", true)
	check(pointer.target == court, "A newer meeting to a place the campus lacks leaves the one being guided")
	invite.meet_answered.emit(4, "court_basketball_1", false)
	check(pointer.target == court, "and so does a no")
	level[0] = floor_2
	wiring.level_loaded(floor_2)
	check(pointer.target == down, "Back on floor 2 it points down again")
	# End the guidance before the views go, so the checks still queued on the timer find nothing to do.
	level[0] = campus
	player.position = court.position
	check(not wiring.guide_step(), "and ends at the court")
	net.free()
	cell.free()
	world.free()


func _facade(parent: Node, level_id: StringName) -> LevelFacade:
	var facade := LevelFacade.new()
	facade.level_id = level_id
	parent.add_child(facade)
	return facade


func _spot(parent: Node, subject: StringName, at: Vector2) -> Interactable:
	var spot := Interactable.new()
	spot.subject_id = subject
	spot.position = at
	parent.add_child(spot)
	return spot


func _door(parent: Node, subject: StringName, target: StringName, leads_to: Array) -> LevelExit:
	var door := LevelExit.new()
	door.subject_id = subject
	door.target_level = target
	door.leads_to.assign(leads_to)
	parent.add_child(door)
	return door


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)


func _later(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	await _wait(func() -> bool: return Time.get_ticks_msec() >= until)
