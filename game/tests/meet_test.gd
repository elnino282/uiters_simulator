extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/meet_test.gd
## Meeting invitations (PD-085, PD-098): MeetRules (places, the invitation's lines, what two players share); a real
## server and three clients: an invitation and each of its states reach both players, several wait side by side, one
## that lapsed, was answered or whose inviter left cannot be taken, a wrong place, oneself or a block is refused, the
## profile card carries `common`, and the invited member sees which level the inviter is in (and, on the same floor,
## their stand-in); then the client: the mini card's Rủ gặp row and common line, the MeetInbox, the invite card's
## countdown and answers, the places of a level, the doors and stairs that lead to a place in another level, what the
## wiring shows for each state, and the pointer that follows a meeting from one level to the next.

const MINI_CARD := "res://scenes/ui/mini_card.tscn"
const INVITE_CARD := "res://scenes/ui/invite_card.tscn"
const POINTER := "res://scenes/ui/objective_pointer.tscn"
const TOAST := "res://scenes/ui/toast.tscn"
const FLOOR_2 := &"level_toa_c_f2"

var server: NetServer
var clients: Array = []


func run_tests() -> void:
	_test_rules()
	_test_inbox()
	await _test_server()
	await _test_cards()
	await _test_wiring_states()
	await _test_places_and_pointer()
	await _test_places_across_levels()
	await _test_guide_across_levels()


func _test_rules() -> void:
	check(MeetRules.is_spot(MeetRules.HERE) and MeetRules.is_spot("court_basketball_1") and not MeetRules.is_spot("x"), "Known places only")
	check_eq(MeetRules.invite_text("Lan", MeetRules.PIANO), "Lan rủ bạn\nPiano · Sảnh Tòa A", "The invitation says who, then what and where")
	check_eq(MeetRules.place_text(MeetRules.HERE, "Minh Anh"), "Gặp Minh Anh", "The inviter's own spot is the inviter")
	check_eq(MeetRules.place_text(MeetRules.HERE, "Minh Anh", "Tòa C tầng 2"), "Gặp Minh Anh · Tòa C tầng 2", "with their level when it is another one")
	for spot in ["pitch_football", "court_badminton_1"]:
		check(not MeetRules.place_text(spot, "Lan").contains("Đấu"), "%s is against the computer: no match with a friend is promised" % spot)
	check_eq(MeetRules.invite_text("Lan", "x"), "", "An unknown place has no line")
	check_eq([MeetRules.spot_of("piano_toa_a"), MeetRules.spot_of("pitch_football"), MeetRules.spot_of("x")], [MeetRules.PIANO, "pitch_football", ""], "The piano in the lobby stands for Piano")
	check_eq(MeetRules.common("cntt", "cntt", 2024, 2024), PackedStringArray(["Cùng ngành", "Cùng khóa 2024"]), "Same major and cohort")
	check(MeetRules.common("", "", 0, 0).is_empty() and MeetRules.common("ktpm", "cntt", 2023, 2024).is_empty(), "Nothing shared, nothing said")
	for spot: String in MeetRules.SPOTS:
		check(not MeetRules.label(spot).is_empty() and text_width(MeetRules.label(spot)) <= 60.0, "Place %s has a short label" % spot)


## Invitations side by side, what lapses, and one being sent.
func _test_inbox() -> void:
	var now := [0.0]
	var inbox := MeetInbox.new()
	inbox.clock = func() -> float: return now[0]
	inbox.receive(1, 4, "Lan", MeetRules.HERE, 120.0)
	inbox.receive(2, 5, "Huy", MeetRules.PIANO, 120.0)
	check_eq(inbox.waiting().map(func(invite: MeetInbox.Invite) -> int: return invite.id), [1, 2], "Two invitations wait side by side")
	check_eq(inbox.next_card().id, 1, "The older one has the card first")
	inbox.fold(1)
	check(inbox.next_card().id == 2 and inbox.waiting().size() == 2, "Folded, it gives the card to the next and still waits")
	inbox.receive_match(4, "Lan mời bạn đấu", &"court", &"friend_1v1", 60.0)
	inbox.receive_match(4, "Lan mời bạn đấu", &"court", &"friend_1v1", 120.0)
	check_eq(inbox.waiting().size(), 3, "The same match invitation twice is one")
	inbox.receive_match(6, "Nam mời bạn đấu", &"court", &"friend_1v1", 120.0)
	inbox.revoke_match(6)
	check(inbox.waiting().size() == 3 and inbox.waiting().all(func(invite: MeetInbox.Invite) -> bool: return invite.peer != 6),
			"A block takes back that player's match invitation only")
	inbox.send(7, "Chi", MeetRules.PIANO)
	check(inbox.sent().size() == 1 and inbox.sent()[0].sending and inbox.waiting().size() == 3, "One being sent is not one to answer")
	inbox.confirm(9, 7, "Chi", MeetRules.PIANO, 120.0)
	check(inbox.sent().size() == 1 and inbox.sent()[0].id == 9 and not inbox.sent()[0].sending, "The server's confirmation takes its place")
	inbox.send(8, "Nam", MeetRules.HERE)
	check(inbox.refuse(8, MeetRules.HERE) == "Nam" and inbox.sent().size() == 1, "A refused one goes")
	check(inbox.take(1).name == "Lan" and inbox.take(1) == null, "An invitation is answered once")
	now[0] = 121.0
	inbox.tick()
	check_eq(inbox.waiting().map(func(invite: MeetInbox.Invite) -> bool: return invite.is_match()), [false], "A match invitation lapses here; a meeting waits a moment for the server to say so")
	now[0] = 130.0
	inbox.tick()
	check(inbox.is_empty(), "and lapses too when it does not")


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

	var now := [1000.0]
	server.meets.uptime = func() -> float: return now[0]
	var told := {}
	for entry: Array in [["a", net_a], ["b", net_b], ["c", net_c]]:
		told[entry[0]] = record((entry[1] as NetClient).friends.meet_changed)
	# The last state told to a client: [id, state, mine, other player's name, place].
	var last := func(who: String) -> Array:
		var data: Dictionary = told[who].back()[0] if not told[who].is_empty() else {}
		return [int(data.get("id", -1)), int(data.get("state", -1)), bool(data.get("mine", false)), str(data.get("name", "")), str(data.get("spot", ""))]
	var sees := func(who: String, id: int, state: MeetRules.State) -> bool:
		return await _wait(func() -> bool: return told[who].any(func(entry: Array) -> bool: return int(entry[0].id) == id and int(entry[0].state) == state))
	net_a.friends.meet(peer_b, "court_basketball_1")
	check(await sees.call("b", 1, MeetRules.State.WAITING) and await sees.call("a", 1, MeetRules.State.WAITING), "A asks B to the basketball court: both are told it waits")
	check_eq([last.call("b"), last.call("a")], [[1, MeetRules.State.WAITING, false, "An", "court_basketball_1"], [1, MeetRules.State.WAITING, true, "Binh", "court_basketball_1"]],
			"B reads who and where, A that it was sent")
	check_eq(int(told["b"][0][0].left), 120, "with two minutes to answer")
	net_c.friends.meet(peer_b, MeetRules.PIANO)
	check(await sees.call("b", 2, MeetRules.State.WAITING), "C asks B too")
	check_eq(told["b"].size(), 2, "and A's invitation still stands: one does not replace the other")
	net_b.friends.meet_answer(1, MeetRules.Answer.YES)
	check(await sees.call("a", 1, MeetRules.State.ACCEPTED) and await sees.call("b", 1, MeetRules.State.ACCEPTED), "B takes the first: both are told")
	net_b.friends.meet_answer(1, MeetRules.Answer.YES)
	net_b.friends.meet_answer(2, MeetRules.Answer.YES)
	check(await sees.call("c", 2, MeetRules.State.ACCEPTED), "B takes the second as well")
	check(await sees.call("a", 1, MeetRules.State.STOPPED), "so A reads that B is not coming any more")
	check_eq(told["a"].filter(func(entry: Array) -> bool: return int(entry[0].state) == MeetRules.State.ACCEPTED).size(), 1, "An answer counts once")
	net_b.friends.meet_answer(2, MeetRules.Answer.ARRIVED)
	check(await sees.call("c", 2, MeetRules.State.ARRIVED), "B gets there: C is told")
	net_a.friends.meet(peer_b, "nowhere")
	check(await sees.call("a", 0, MeetRules.State.REFUSED), "An unknown place is refused")
	net_a.friends.meet(peer_a, MeetRules.HERE)
	check(await _wait(func() -> bool: return int(told["a"].back()[0].get("peer", 0)) == peer_a), "and so is oneself")
	check_eq(int(told["a"].back()[0].get("reason", -1)), FriendRules.Refusal.NOT_HERE, "as not here")

	now[0] += 100.0
	net_a.friends.meet(peer_c, MeetRules.HERE)
	check(await sees.call("c", 3, MeetRules.State.WAITING), "A asks C to come over")
	net_b.friends.meet_answer(3, MeetRules.Answer.YES)
	check(await sees.call("b", 3, MeetRules.State.GONE), "B cannot take an invitation meant for C")
	net_c.friends.meet_answer(3, MeetRules.Answer.NO)
	check(await sees.call("a", 3, MeetRules.State.DECLINED), "C says no: A reads it")
	net_a.friends.meet(peer_c, MeetRules.PIANO)
	check(await sees.call("c", 4, MeetRules.State.WAITING), "A asks C again")
	now[0] += MeetRules.WAIT_SECONDS + 1.0
	check(await sees.call("a", 4, MeetRules.State.EXPIRED) and await sees.call("c", 4, MeetRules.State.EXPIRED), "Nobody answers for two minutes: both are told it lapsed")
	net_c.friends.meet_answer(4, MeetRules.Answer.YES)
	check(await sees.call("c", 4, MeetRules.State.GONE), "and it cannot be taken any more")
	net_a.friends.meet(peer_c, MeetRules.PIANO)
	check(await sees.call("c", 5, MeetRules.State.WAITING), "A asks C to the piano")
	net_a.friends.meet(peer_c, MeetRules.HERE)
	check(await sees.call("c", 5, MeetRules.State.REPLACED) and await sees.call("c", 6, MeetRules.State.WAITING), "then somewhere else: only the newer one waits")
	net_a.friends.meet(peer_c, MeetRules.PIANO)
	check(await _wait(func() -> bool: return int(told["a"].back()[0].get("reason", -1)) == FriendRules.Refusal.TOO_FAST), "A third in a row is too fast")

	# The inviter leaves the room: the invitations it sent end at once, the one being walked to included.
	now[0] += 10.0
	net_b.friends.meet(peer_c, MeetRules.PIANO)
	check(await sees.call("c", 7, MeetRules.State.WAITING), "B asks C")
	net_c.friends.meet_answer(7, MeetRules.Answer.YES)
	check(await sees.call("b", 7, MeetRules.State.ACCEPTED), "and C is on the way")
	net_b.create_room("Binh", false)
	check(await sees.call("c", 7, MeetRules.State.LEFT), "B goes to another room: C is told at once")
	await _wait(func() -> bool: return net_b.room_code != RoomRules.PUBLIC_CODE and net_b.room != null)
	net_b.join("Binh", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return net_b.room_code == RoomRules.PUBLIC_CODE and net_b.room != null), "B comes back")
	check(await _wait(func() -> bool: return net_b.room.player_node(peer_a) != null and net_b.room.player_node(peer_c) != null), "and sees the members who stayed")

	net_c.friends.block(peer_a)
	check(await _wait(func() -> bool: return server.accounts.blocks(server.login.account_of(peer_c), server.login.account_of(peer_a))), "C blocks A")
	now[0] += 100.0
	var c_heard: int = told["c"].size()
	net_a.friends.meet(peer_c, MeetRules.HERE)
	check(await _wait(func() -> bool: return int(told["a"].back()[0].get("reason", -1)) == FriendRules.Refusal.BLOCKED), "No invitation crosses a block")
	check_eq(told["c"].size(), c_heard, "C gets nothing")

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
	check(row.visible and row.find_child("Spot_court_basketball_1", true, false) != null, "Rủ gặp lists the places")
	check(MiniCard.SAFE.encloses(card.get_global_rect()) and card.size.x <= width, "and all six fit: the card keeps its width, on screen (%s)" % card.get_global_rect())
	(row.find_child("Spot_court_basketball_1", true, false) as Button).pressed.emit()
	check(asked == [[9, "Chi", "court_basketball_1"]] and not card.visible, "A place sends the invitation and closes the card")
	card.show_profile({"peer": 9, "name": "Chi", "friend": "none"}, Vector2(200, 180))
	check(not common.visible and not row.visible, "No common line when nothing is shared; the row starts closed")

	var invite := (load(INVITE_CARD) as PackedScene).instantiate() as InviteCard
	cell.add_child(invite)
	await ticks(1)
	var answers := record(invite.answered)
	var folded := record(invite.folded)
	var closed := record(invite.arrival_closed)
	invite.show_invite(4, "Lan rủ bạn\nPiano · Sảnh Tòa A")
	await ticks(2)
	var bar := invite.get_node("%Countdown") as Control
	var accept := invite.get_node("%Accept") as Button
	var decline := invite.get_node("%Decline") as Button
	check(invite.visible and invite.time_left() > 0.9 and bar.size.x > 200.0, "A meeting invitation shows with a full bar")
	await ticks(int(InviteCard.SECONDS * 30.0))
	check(invite.time_left() < 0.6 and bar.size.x < 150.0, "that shrinks with the time left (%s)" % bar.size.x)
	invite.show_invite(4, "Lan rủ bạn\nPiano · Sảnh Tòa A")
	check(invite.time_left() < 0.6, "Showing the same one again keeps its time")
	accept.pressed.emit()
	check(answers == [[4, true]] and not invite.visible, "Đồng ý answers yes")
	invite.show_invite(5, "Lan rủ bạn\nGặp Lan")
	decline.pressed.emit()
	check_eq(answers.back(), [5, false], "Bỏ qua answers no")
	invite.show_invite(6, "Lan rủ bạn\nGặp Lan")
	await ticks(int(InviteCard.SECONDS * 60.0) + 2)
	check(not invite.visible and answers.size() == 2 and folded == [[6]], "An invitation whose time is up folds into the list, unanswered")
	var tall := invite.size.y
	invite.show_guide("Gặp Minh Anh · Tòa C tầng 2", "Đi theo mũi tên")
	await ticks(2)
	check(invite.visible and not accept.visible and decline.text == InviteCard.CANCEL_GUIDE and not bar.visible and invite.size.y <= tall,
			"A walk shows where it leads, with Hủy chỉ đường")
	invite.show_arrived("Đã tới sân bóng rổ", "Vào trận")
	check(accept.visible and accept.text == "Vào trận" and decline.text == InviteCard.CLOSE, "The court offers Vào trận")
	accept.pressed.emit()
	invite.show_arrived("Đã tới · Nghe Lan đàn nhé", "")
	check(not accept.visible, "The piano has nothing to enter")
	decline.pressed.emit()
	check_eq(closed, [[true], [false]], "The action and Đóng report")
	cell.free()


## What the wiring shows: one card after another, nothing while busy, the badge's count, the list's rows, the inviter's
## notices.
func _test_wiring_states() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var net := NetClient.new()
	root.add_child(net)
	var card := (load(MINI_CARD) as PackedScene).instantiate() as MiniCard
	var invite := (load(INVITE_CARD) as PackedScene).instantiate() as InviteCard
	var toast := (load(TOAST) as PackedScene).instantiate() as Toast
	for view in [card, invite, toast]:
		cell.add_child(view)
	await ticks(1)
	toast.seconds = 0.0
	var free := [true]
	var wiring := MeetWiring.new(net, card, invite, toast, func() -> LevelFacade: return null,
			func() -> GuidanceWiring: return null, func() -> bool: return free[0], func() -> Node2D: return null)
	var counts := record(wiring.waiting_changed)
	free[0] = false
	wiring._on_state(_state(1, MeetRules.State.WAITING, MeetRules.PIANO))
	wiring.receive_match(5, "Huy mời bạn đấu 1v1 ở sân bóng rổ", &"loc_basketball_court_1", &"friend_1v1")
	check(not invite.visible and counts.back() == [2], "Busy: no card, only how many wait")
	check_eq(wiring.rows().map(func(row: Dictionary) -> String: return row.text), ["Lan rủ bạn\nPiano · Sảnh Tòa A", "Huy mời bạn đấu 1v1 ở sân bóng rổ"], "Both are in the list, to answer")
	free[0] = true
	wiring.refresh()
	check(invite.visible and invite.text() == "Lan rủ bạn\nPiano · Sảnh Tòa A", "Back to walking: the first invitation has the card")
	invite.folded.emit(1)
	check(invite.text().begins_with("Huy") and counts.back() == [2], "Its time up, the next one shows, and both still wait")
	var wanted := record(wiring.versus_requested)
	(invite.get_node("%Accept") as Button).pressed.emit()
	check(wanted == [[&"loc_basketball_court_1", &"friend_1v1"]] and counts.back() == [1], "Đồng ý on the match opens it")
	wiring._on_state(_state(1, MeetRules.State.EXPIRED, MeetRules.PIANO))
	check(counts.back() == [0] and wiring.rows().is_empty(), "A lapsed invitation leaves the list")
	# The inviter's side.
	wiring.inbox.send(4, "Lan", MeetRules.PIANO)
	check(counts.back() == [0] and wiring.rows()[0].status == MeetWiring.STATUS_SENDING, "One the player sends is being sent, and is not a badge")
	wiring._on_state(_state(2, MeetRules.State.WAITING, MeetRules.PIANO, true))
	check_eq(wiring.rows().map(func(row: Dictionary) -> Array: return [row.text, row.status]), [["Đã rủ Lan · Piano", MeetWiring.STATUS_WAITING]], "then sent")
	wiring._on_state(_state(2, MeetRules.State.ACCEPTED, MeetRules.PIANO, true))
	check(wiring.rows()[0].status == MeetWiring.STATUS_COMING and not wiring.is_guiding(), "then Lan is on the way; the inviter is led nowhere")
	for state in [MeetRules.State.DECLINED, MeetRules.State.EXPIRED, MeetRules.State.LEFT, MeetRules.State.STOPPED, MeetRules.State.ARRIVED]:
		check(not str(MeetWiring.SENT_STATES.get(state, "")).is_empty(), "The inviter reads why it ended (%s)" % MeetRules.State.keys()[state])
	wiring._on_state(_state(2, MeetRules.State.LEFT, MeetRules.PIANO, true))
	check(wiring.rows().is_empty(), "and it leaves the list")
	net.free()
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
	var piano := _spot(world, &"piano_toa_a", Vector2.ZERO)
	var lobby := LevelFacade.new()
	world.add_child(lobby)
	lobby.play_spots = [piano] as Array[Interactable]
	check_eq(MeetWiring.spots_of(lobby).back(), [MeetRules.PIANO, "Piano"], "In the Tòa A lobby the piano can be chosen")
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
	check(MeetWiring.is_destination("door_toa_a", piano) and not MeetWiring.is_destination("door_toa_a", toa_a), "and it is the place: the campus door is only on the way")
	var lobby_c := _facade(world, &"level_toa_c_f1")
	var clc := _door(world, &"door_toa_c_classroom", &"level_toa_c_classroom", [])
	lobby_c.play_spots = [clc] as Array[Interactable]
	campus.play_spots = [court, toa_c] as Array[Interactable]
	check_eq(MeetWiring.place_of("door_toa_c_classroom", null, campus), toa_c, "Lớp học: from the campus, the Tòa C door")
	check_eq(MeetWiring.place_of("door_toa_c_classroom", null, lobby_c), clc, "in the lobby, the CLC door")
	check(not MeetWiring.is_destination("door_toa_c_classroom", toa_c) and not MeetWiring.is_destination("door_toa_c_classroom", clc), "Neither door is the classroom: both are on the way")
	check_eq(MeetRules.level_of("door_toa_c_classroom"), &"level_toa_c_classroom", "The place is the classroom level")
	check_eq(MeetRules.level_of("court_basketball_1"), &"", "A court is a spot, not a level")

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
	var court := MinigameEntry.new()
	court.subject_id = &"court_basketball_1"
	court.court_id = &"loc_basketball_court_1"
	court.position = Vector2(300, 0)
	world.add_child(court)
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

	invite.answered.emit(1, true)
	check(not wiring.is_guiding() and toast.current() == MeetWiring.GONE_TEXT, "An invitation that is not there any more leads nowhere")
	wiring._on_state(_state(1, MeetRules.State.WAITING, "court_basketball_1"))
	invite.answered.emit(1, true)
	check(not wiring.is_guiding() and pointer.target == null, "A yes alone does not start the walk")
	wiring._on_state(_state(1, MeetRules.State.ACCEPTED, "court_basketball_1"))
	check(wiring.is_guiding() and pointer.target == down, "The server's word does: on floor 2 the pointer shows the stair down")
	check(invite.mode == InviteCard.Mode.GUIDE and invite.text() == "Đấu bóng rổ · Sân bóng rổ\n" + MeetWiring.GUIDE_TEXT, "and the card where it leads")
	player.position = down.position
	check(wiring.guide_step() and pointer.target == down, "Standing at the stair is not being there")
	level[0] = campus
	wiring.level_loaded(campus)
	check(pointer.target == court, "On the campus, the pointer shows the court")
	var wanted := record(wiring.versus_requested)
	player.position = court.position
	check(not wiring.guide_step() and pointer.target == null, "At the court the guidance ends")
	check(invite.mode == InviteCard.Mode.ARRIVED and invite.text() == MeetWiring.PLAY_TEXT, "and the card offers the match")
	(invite.get_node("%Accept") as Button).pressed.emit()
	check_eq(wanted, [[&"loc_basketball_court_1", &"friend_1v1"]], "Vào trận opens it at that court")
	check(not invite.visible, "and the card is gone")
	player.position = Vector2(-500, 0)
	wiring._on_state(_state(2, MeetRules.State.ACCEPTED, "court_basketball_1"))
	check(pointer.target == court, "Asked again from afar: the court")
	wiring._on_state(_state(3, MeetRules.State.LEFT, MeetRules.HERE))
	check(wiring.is_guiding(), "Another inviter leaving changes nothing")
	wiring._on_state(_state(2, MeetRules.State.LEFT, "court_basketball_1"))
	check(not wiring.is_guiding() and pointer.target == null and not invite.visible, "The inviter leaving ends the walk at once")
	wiring._on_state(_state(4, MeetRules.State.ACCEPTED, MeetRules.HERE))
	check(wiring.is_guiding() and invite.text().ends_with(MeetWiring.SEARCHING_TEXT), "A place not found yet says the way is being updated")
	(invite.get_node("%Decline") as Button).pressed.emit()
	check(not wiring.is_guiding() and not invite.visible, "Hủy chỉ đường ends the walk")
	wiring._on_state(_state(5, MeetRules.State.ACCEPTED, "court_basketball_1"))
	level[0] = floor_2
	wiring.level_loaded(floor_2)
	check(pointer.target == down, "Back on floor 2 it points down again")
	# End the guidance before the views go, so the checks still queued on the timer find nothing to do.
	level[0] = campus
	player.position = court.position
	check(not wiring.guide_step(), "and ends at the court")

	# Lớp học is the classroom itself: the campus door and the lobby's CLC door (same id) are steps on the way.
	var toa_c := _door(world, &"door_toa_c_classroom", &"level_toa_c_f1", [&"level_toa_c_classroom"])
	toa_c.position = Vector2(600, 0)
	campus.play_spots = [court, toa_c] as Array[Interactable]
	var lobby_c := _facade(world, &"level_toa_c_f1")
	var clc := _door(world, &"door_toa_c_classroom", &"level_toa_c_classroom", [])
	clc.position = Vector2(900, 0)
	lobby_c.play_spots = [clc] as Array[Interactable]
	var classroom := _facade(world, &"level_toa_c_classroom")
	toast.seconds = 0.0
	for i in 600:
		if toast.current().is_empty():
			break
		await ticks(1)
	toast.seconds = 2.5
	player.position = toa_c.position
	wiring._on_state(_state(6, MeetRules.State.ACCEPTED, "door_toa_c_classroom"))
	check(wiring.is_guiding() and pointer.target == toa_c, "Lớp học: standing at the Tòa C door outside is not being there")
	level[0] = lobby_c
	wiring.level_loaded(lobby_c)
	player.position = clc.position
	check(wiring.guide_step() and pointer.target == clc, "nor is standing at the CLC door in the lobby")
	check(toast.current() != MeetWiring.ARRIVED_TEXT, "and nothing says the player arrived")
	level[0] = classroom
	wiring.level_loaded(classroom)
	check(not wiring.is_guiding() and pointer.target == null, "In the classroom the guidance ends")
	check_eq(toast.current(), MeetWiring.ARRIVED_TEXT, "and the player is told they arrived")
	net.free()
	cell.free()
	world.free()


## An invitation's state as the server tells it to the invited player.
func _state(id: int, state: MeetRules.State, spot: String, mine: bool = false, display_name: String = "Lan") -> Dictionary:
	return {"id": id, "state": state, "mine": mine, "peer": 4, "name": display_name, "spot": spot, "left": 120.0}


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
