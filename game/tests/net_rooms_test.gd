extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/net_rooms_test.gd
## G2b rooms (PD-047): RoomRules, then a real server and five clients in one process: the shared room "UIT", a
## private room created and joined by its code, wrong codes and names, a full room, rooms that do not see each other,
## member counts, a private room freed when its last member leaves, a second player with the same name placed in the
## next shared room (SEC-04), a repeated room_ready that spawns nothing (NET-02) and a short drop that goes back to the
## same shared room (NET-12), a room change that keeps the player's place, and private rooms that come back after a
## server restart (OpenRooms).

var server: NetServer
var clients: Array = []


func run_tests() -> void:
	_test_rules()
	await _test_rooms()
	await _test_overflow()
	await _test_same_name()
	await _test_room_ready_twice()
	await _test_shared_room_hold()
	await _test_change_keeps_place()
	await _test_restart_keeps_private_rooms()


func _test_rules() -> void:
	var code := RoomRules.new_code({})
	check(code.length() == 6 and RoomRules.is_private_code(code), "A new code has 6 allowed characters (%s)" % code)
	for c in "IO01":
		check(not RoomRules.CODE_ALPHABET.contains(c), "Codes never use %s" % c)
	check(RoomRules.new_code({code: true}) != code, "A new code is not one already taken")
	var seen := {}
	var letters := {}
	for i in 200:
		var each := RoomRules.new_code({})
		seen[each] = true
		for c in each:
			letters[c] = true
	check(seen.size() == 200, "200 new codes from the cryptographic source are all different (SEC-L4)")
	check(letters.size() >= 30, "They use nearly every letter of the alphabet (%d of 32)" % letters.size())
	check_eq(RoomRules.normalize_code(" k7f 2q-a "), "K7F2QA", "Typed codes are upper-cased, spaces and dashes dropped")
	check_eq(RoomRules.filter_code("k7f2qa9x"), "K7F2QA", "The code boxes keep 6 allowed characters")
	check_eq(RoomRules.filter_code("io01"), "", "Confusable characters are not typed")
	check(not RoomRules.is_private_code("UIT") and not RoomRules.is_private_code("K7F2Q"), "UIT and 5-character codes are not private codes")
	check_eq(RoomRules.clean_name("  Nguyễn   Văn  A "), "Nguyễn Văn A", "Names are trimmed and spaces collapsed")
	for good in ["Nguyễn Văn A", "Lan", "Đỗ 2026", "Thu Trang"]:
		check(RoomRules.is_valid_name(good), "Valid name: " + good)
	for bad in ["A", "", "   ", "Tên này dài quá mười sáu", "lan!", "<b>x</b>"]:
		check(not RoomRules.is_valid_name(bad), "Invalid name: '%s'" % bad)
	# SEC-M11: the Hangul fillers are letters that draw nothing; a name with one, or with another hidden character, is refused.
	for hidden in ["\u3164\u3164\u3164", "\u3164 \u3164", "Lan\u3164", "\u115f\u1160", "\uffa0\uffa0", "La\u00adn", "L\u2067an"]:
		check(not RoomRules.is_valid_name(hidden), "A name with a hidden character is invalid: " + hidden.c_escape())
	for script in ["김민준", "さくら", "王小明", "สมชาย"]:
		check(RoomRules.is_valid_name(script), "A name in a script without case is valid: " + script)
	check_eq(RoomRules.check_join("x", true, 0), RoomRules.Refusal.BAD_NAME, "A bad name is refused first")
	check_eq(RoomRules.check_join("Lan", false, 0), RoomRules.Refusal.NO_SUCH_ROOM, "An unknown room is refused")
	check_eq(RoomRules.check_join("Lan", true, 20), RoomRules.Refusal.FULL, "The 21st player is refused")
	check_eq(RoomRules.check_join("Lan", true, 19), RoomRules.Refusal.NONE, "The 20th player gets in")
	# SEC-04: no blocked word and no "Hệ thống" written another way (folded as the chat filter does).
	var words := ChatRules.load_words()
	for posing in ["Hệ thống", "He thong", "hệ  THỐNG", "Hethong", "Нệ thống", "Нe тhong", "Hê thông"]:
		check(not RoomRules.is_allowed_name(posing, words), "Posing as the system is refused: " + posing)
	for rude in ["Lan vcl", "Đm Lan", "Lan v.l", "fuсk you", "Lồn"]:
		check(not RoomRules.is_allowed_name(rude, words), "A blocked word is refused: " + rude)
	for fine in ["Nguyễn Văn A", "Lan", "Thống Nhất", "Hệ Lan", "Lon Bia", "Đinh Mạnh", "Иван"]:
		check(RoomRules.is_allowed_name(fine, words), "An ordinary name is allowed: " + fine)
	# Latin letters mixed with look-alike Cyrillic or Greek ones are refused; a name wholly in another script is not.
	for mixed in ["\u0397uy", "L\u0430n", "Nguy\u0435n V\u0103n", "Anh \u0418\u0432\u0430\u043d"]:
		check(RoomRules.is_mixed_script(mixed) and not RoomRules.is_allowed_name(mixed, words), "A mixed-script name is refused: " + mixed.c_escape())
	for whole in ["Иван", "Ηλίας", "さくら", "Nguyễn Văn A", "Đỗ 2026"]:
		check(not RoomRules.is_mixed_script(whole) and RoomRules.is_allowed_name(whole, words), "A name in one script is allowed: " + whole)
	# Two members of a room may not share a name after folding (no case, look-alikes as Latin, stretched letters).
	var room := PackedStringArray(["Lan", "Gia Huy", "Hà"])
	for same in ["lan", "LAN", "Laan", "GIA HUY", "Gia  Huy", "L\u0430n"]:
		check(RoomRules.is_taken(RoomRules.clean_name(same), room), "A name folding to a member's is taken: " + same.c_escape())
	for other in ["Lam", "Hạ", "Ha", "Huy", "Gia Huy 2"]:
		check(not RoomRules.is_taken(other, room), "A different name is free: " + other)
	# SEC-M11: names without case are not all one name.
	var caseless := PackedStringArray(["김민준", "さくら"])
	for other in ["이서연", "はな", "王小明", "Lan"]:
		check(not RoomRules.is_taken(other, caseless), "A different name without case is free: " + other)
	for same in ["김민준", "さくら"]:
		check(RoomRules.is_taken(same, caseless), "The same name without case is taken: " + same)
	check_eq(RoomRules.name_refusal_text("He thong"), RoomRules.NOT_ALLOWED_TEXT, "A well-formed refused name says why")
	check_eq(RoomRules.name_refusal_text("\u0397uy"), RoomRules.MIXED_TEXT, "a mixed-script one says it mixes scripts")
	check_eq(RoomRules.refusal_text(RoomRules.Refusal.NAME_TAKEN), "Tên đã có người dùng trong phòng", "A taken name says it is taken")
	check_eq(RoomRules.name_refusal_text("x"), RoomRules.refusal_text(RoomRules.Refusal.BAD_NAME), "and a badly formed one gives the form")
	for reason in [RoomRules.Refusal.BAD_NAME, RoomRules.Refusal.BAD_CODE, RoomRules.Refusal.NO_SUCH_ROOM, RoomRules.Refusal.FULL]:
		check(not RoomRules.refusal_text(reason).is_empty(), "Every refusal has a message")
	# The shared room and its overflow rooms.
	check_eq([RoomRules.public_code(1), RoomRules.public_code(2), RoomRules.public_code(11)], ["UIT", "UIT2", "UIT11"], "Shared rooms are UIT, UIT2, UIT3…")
	check_eq(["UIT", "UIT2", "UIT11"].map(RoomRules.public_number), [1, 2, 11], "and their numbers read back")
	for other: String in ["", "UIT1", "UIT0", "UIT02", "UITX", "UIT2A", "uit2", "ABCDEF", "UIT234"]:
		check(RoomRules.public_number(other) == (234 if other == "UIT234" else 0), "'%s' is %sa shared room" % [other, "" if other == "UIT234" else "not "])
	check(not RoomRules.is_private_code("UIT234") and not RoomRules.is_private_code("UIT2"), "No private code can be a shared room's (no letter I)")


func _test_rooms() -> void:
	server = NetTestSupport.start_server(self, 3)
	check(server.api != null and server.lobby.room(RoomRules.PUBLIC_CODE) != null, "The server opens the shared room")
	for branch in ["A", "B", "C", "D", "E"]:
		var client: Dictionary = NetTestSupport.make_client(self, "Client" + branch)
		clients.append(client)
		(client.net as NetClient).connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return clients.all(func(c: Dictionary) -> bool: return (c.net as NetClient).is_online())), "Five clients connect")
	var a: Dictionary = clients[0]
	var b: Dictionary = clients[1]
	var c: Dictionary = clients[2]
	var d: Dictionary = clients[3]
	var e: Dictionary = clients[4]
	var net_a := a.net as NetClient
	var net_b := b.net as NetClient
	var net_c := c.net as NetClient
	var net_d := d.net as NetClient
	var net_e := e.net as NetClient
	for i in clients.size():
		check(await NetTestSupport.login(self, clients[i], "Khach " + "ABCDE"[i]), "Client %d logs in (G3)" % i)

	# The shared room.
	var info := record(net_a.room_info)
	net_a.request_rooms()
	check(await _wait(func() -> bool: return info.size() == 1), "The room screen gets the shared room's info")
	check_eq(info[0][0] if not info.is_empty() else -1, 0, "Nobody is in UIT yet")
	var a_counts := record(net_a.member_count_changed)
	net_a.join("Lan", "uit")
	check(await _wait(func() -> bool: return net_a.room_code == RoomRules.PUBLIC_CODE), "A joins UIT (any case)")
	check(await _wait(func() -> bool: return net_a.room.players.get_child_count() == 1), "A sees its own node only")
	check(not a_counts.is_empty() and a_counts[-1][0] == 1, "A's room has 1 player")

	# A private room: B creates it, C joins with the code typed loosely.
	net_b.create_room("Bình", false)
	check(await _wait(func() -> bool: return not net_b.room_code.is_empty()), "B creates a private room")
	var code := net_b.room_code
	check(RoomRules.is_private_code(code), "The private room has a 6-character code (%s)" % code)
	check(server.lobby.room(code) != null, "The server holds the new room")
	net_c.join("Chi", " " + code.to_lower().insert(3, " "))
	check(await _wait(func() -> bool: return net_c.room_code == code), "C joins by the code")
	check(await _wait(func() -> bool: return net_b.room.players.get_child_count() == 2 and net_c.room.players.get_child_count() == 2), "B and C see each other")
	# PERF-04: the server's players do not animate; the clients' still do.
	var b_id := net_b.api.get_unique_id()
	var b_on_server := server.lobby.room(code).player_node(b_id)
	check(not b_on_server.paperdoll().can_process() and not b_on_server.overhead().can_process(), "The server's node of B draws nothing")
	check(net_c.room.player_node(b_id).paperdoll().can_process() and net_c.room.player_node(b_id).overhead().can_process(), "C's node of B animates")

	# Rooms do not see each other.
	await ticks(10)
	check_eq(net_a.room.players.get_child_count(), 1, "A in UIT does not see B or C")
	check((a.lobby as NetLobby).room(code) == null, "A's client never gets the private room")
	check((b.lobby as NetLobby).room(RoomRules.PUBLIC_CODE) == null, "B's client has no UIT room")
	check_eq(server.lobby.room(code).players.get_child_count(), 2, "The private room has B and C on the server")
	var c_info := record(net_c.room_info)
	net_c.request_rooms()
	check(await _wait(func() -> bool: return c_info.size() == 1), "Room info can be asked from inside a room")
	check(not c_info.is_empty() and c_info[0][0] == 1 and Array(c_info[0][1]) == ["Lan"], "UIT has 1 player, Lan")

	# Wrong codes and names.
	var refusals := record(net_d.join_refused)
	net_d.join("Dũng", "ZZZZZZ")
	check(await _wait(func() -> bool: return refusals.size() == 1), "An unknown code is refused")
	check_eq(refusals[0][0] if refusals.size() > 0 else -1, RoomRules.Refusal.NO_SUCH_ROOM, "with 'no such room'")
	net_d.join("Dũng", "AB")
	check(await _wait(func() -> bool: return refusals.size() == 2), "A short code is refused")
	check_eq(refusals[1][0] if refusals.size() > 1 else -1, RoomRules.Refusal.BAD_CODE, "with 'bad code'")
	net_d.join("x", code)
	check(await _wait(func() -> bool: return refusals.size() == 3), "A one-letter name is refused")
	check_eq(refusals[2][0] if refusals.size() > 2 else -1, RoomRules.Refusal.BAD_NAME, "with 'bad name'")
	net_d.join("Нệ Thống", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return refusals.size() == 4), "A name posing as Hệ thống (Cyrillic Н) is refused")
	check_eq(refusals[3][0] if refusals.size() > 3 else -1, RoomRules.Refusal.BAD_NAME, "with 'bad name'")
	net_d.join("Dũng vcl", code)
	check(await _wait(func() -> bool: return refusals.size() == 5), "A name with a blocked word is refused")
	check_eq(refusals[4][0] if refusals.size() > 4 else -1, RoomRules.Refusal.BAD_NAME, "with 'bad name'")
	check(net_d.room == null, "D is in no room after refusals")
	# SEC-04: a name a member of a private room has, after folding, is refused as taken; a mixed-script name as a bad
	# name. (The shared room places a taken name in the next shared room: _test_same_name.)
	net_d.join("chi", code)
	check(await _wait(func() -> bool: return refusals.size() == 6), "C's name is refused in C's private room")
	check_eq(refusals[5][0] if refusals.size() > 5 else -1, RoomRules.Refusal.NAME_TAKEN, "with 'name taken', not 'bad name'")
	net_d.join("\u0397uy", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return refusals.size() == 7), "A mixed-script name (Greek Η) is refused")
	check_eq(refusals[6][0] if refusals.size() > 6 else -1, RoomRules.Refusal.BAD_NAME, "with 'bad name'")
	check(net_d.room == null, "D is still in no room")

	# A full room (max_players = 3 in this test).
	var b_counts := record(net_b.member_count_changed)
	net_d.join("Dũng", code)
	check(await _wait(func() -> bool: return net_d.room_code == code), "D joins as the third player")
	check(await _wait(func() -> bool: return not b_counts.is_empty() and b_counts[-1][0] == 3), "B's member count becomes 3")
	var e_refusals := record(net_e.join_refused)
	net_e.join("Em", code)
	check(await _wait(func() -> bool: return e_refusals.size() == 1), "The fourth player is refused")
	check_eq(e_refusals[0][0] if not e_refusals.is_empty() else -1, RoomRules.Refusal.FULL, "with 'room full'")

	# The last member leaving frees a private room (after its grace: here the connections end); UIT stays.
	# One at a time: a peer that closes while the server still sends to it makes the engine log a send error.
	server.empty_room_grace = 0.2
	for client: Dictionary in [b, c, d]:
		var before := server.members(code).size()
		(client.net as NetClient).disconnect_from_server()
		await _wait(func() -> bool: return server.members(code).size() < before)
	check(await _wait(func() -> bool: return server.lobby.room(code) == null), "The empty private room is freed")
	net_a.disconnect_from_server()
	check(await _wait(func() -> bool: return server.members(RoomRules.PUBLIC_CODE).is_empty()), "A leaves UIT")
	check(server.lobby.room(RoomRules.PUBLIC_CODE) != null, "UIT stays open when empty")
	# PERF-05: no name is kept for a connection that ended.
	check(await _wait(func() -> bool: return server._names.is_empty()), "The server forgets the names of the four who left (%s)" % server._names)
	NetTestSupport.cleanup(server, clients)


## The shared room overflows (audit 2026-12-01, R2): with 2 places a room and 2 shared rooms, the third player lands
## in UIT2 instead of being refused, the fifth is refused, and an empty overflow room is closed.
func _test_overflow() -> void:
	clients.clear()
	server = NetTestSupport.start_server(self, 2)
	server.max_public_rooms = 2
	var nets: Array[NetClient] = []
	for index in 5:
		var client: Dictionary = NetTestSupport.make_client(self, "Over%d" % index)
		clients.append(client)
		nets.append(client.net as NetClient)
		nets[index].connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return nets.all(func(net: NetClient) -> bool: return net.is_online())), "Five clients connect")
	for index in 5:
		check(await NetTestSupport.login(self, clients[index], "Khach " + "VWXYZ"[index]), "Client %d logs in" % index)
	for index in 2:
		nets[index].join("Nguoi %d" % index, RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return nets[0].room_code == "UIT" and nets[1].room_code == "UIT"), "The first two players fill UIT")
	check(server.lobby.room("UIT2") == null, "No overflow room while UIT has a place")
	var info := record(nets[2].room_info)
	nets[2].request_rooms()
	check(await _wait(func() -> bool: return info.size() == 1) and info[0][0] == 0, "The room screen shows the shared room the player would join: an empty one")
	nets[2].join("Nguoi 2", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return nets[2].room_code == "UIT2"), "The third player asks for the shared room and lands in UIT2")
	check(await _wait(func() -> bool: return nets[2].room != null and nets[2].room.players.get_child_count() == 1), "alone there: it does not see the players of UIT")
	check_eq(server.members("UIT").size(), 2, "UIT keeps its two players")
	var info_d := record(nets[3].room_info)
	nets[3].request_rooms()
	check(await _wait(func() -> bool: return info_d.size() >= 1) and info_d[-1][0] == 1 and Array(info_d[-1][1]) == ["Nguoi 2"], "The next player is shown UIT2 and who is in it")
	nets[3].join("Nguoi 3", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return nets[3].room_code == "UIT2" and nets[3].room.players.get_child_count() == 2), "and joins UIT2 with the third")
	var refusals := record(nets[4].join_refused)
	nets[4].join("Nguoi 4", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return refusals.size() == 1) and refusals[0][0] == RoomRules.Refusal.FULL, "With every shared room full the player is refused")
	nets[4].join("Nguoi 4", "UIT2")
	check(await _wait(func() -> bool: return refusals.size() == 2) and refusals[1][0] == RoomRules.Refusal.BAD_CODE, "An overflow room cannot be asked for by its code")
	# The panel names the overflow room and offers no code to copy.
	var panel := (load("res://scenes/ui/room_panel.tscn") as PackedScene).instantiate() as RoomPanel
	root.add_child(panel)
	panel.show_room("UIT2", 2)
	check_eq((panel.get_node("%RoomTitle") as Label).text, RoomPanel.PUBLIC_TITLE + " 2", "The room panel says which shared room this is")
	check(not (panel.get_node("%CopyCode") as Control).visible, "and offers no code to copy")
	panel.show_room("UIT", 2)
	check_eq((panel.get_node("%RoomTitle") as Label).text, RoomPanel.PUBLIC_TITLE, "UIT keeps its plain title")
	# PX-26: a private room offers its link where the game has a page, else its code.
	panel.show_room("K7F2QA")
	var copy := panel.get_node("%CopyCode") as Button
	check(copy.visible and copy.text == RoomPanel.COPY_CODE and panel.link().is_empty(), "Without a page the code is copied")
	panel.share_base = WebShare.page("wss://game.example/ws")
	panel.show_room("K7F2QA")
	check_eq([copy.text, panel.link()], [RoomPanel.COPY_LINK, "https://game.example/#room=K7F2QA"], "A private room has a link")
	check_eq(WebShare.code_from("#room=k7f2qa", WebShare.ROOM), "K7F2QA", "which names the room")
	check(WebShare.code_from("#match=K7F2QA", WebShare.ROOM).is_empty() and WebShare.code_from("#room=UIT", WebShare.ROOM).is_empty(), "Nothing else does")
	panel.queue_free()
	# A place frees in UIT: the next player goes there; an empty overflow room is closed.
	nets[0].disconnect_from_server()
	check(await _wait(func() -> bool: return server.members("UIT").size() == 1), "A player leaves UIT")
	nets[4].join("Nguoi 4", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return nets[4].room_code == "UIT"), "The next player fills UIT before the overflow room")
	for index in [2, 3]:
		var before := server.members("UIT2").size()
		nets[index].disconnect_from_server()
		await _wait(func() -> bool: return server.members("UIT2").size() < before)
	check(await _wait(func() -> bool: return server.lobby.room("UIT2") == null), "The empty overflow room is closed")
	check(server.lobby.room("UIT") != null, "UIT stays")
	NetTestSupport.cleanup(server, clients)
	await ticks(2)


## SEC-04 with the shared room (owner's review of #276): a second player with a name someone in UIT has is not
## refused but placed in UIT2, as the overflow places a player when UIT is full; a third goes to UIT3; each room keeps
## unique names. Only when every shared room has the name is the player refused, as NAME_TAKEN.
func _test_same_name() -> void:
	clients.clear()
	server = NetTestSupport.start_server(self, 3)
	server.max_public_rooms = 3
	var nets: Array[NetClient] = []
	for index in 5:
		var client: Dictionary = NetTestSupport.make_client(self, "Same%d" % index)
		clients.append(client)
		nets.append(client.net as NetClient)
		nets[index].connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return nets.all(func(net: NetClient) -> bool: return net.is_online())), "Five clients connect")
	for index in 5:
		check(await NetTestSupport.login(self, clients[index], "Khach " + "FGHJK"[index]), "Client %d logs in" % index)
	nets[0].join("Huy", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return nets[0].room_code == "UIT"), "The first Huy joins UIT")
	var refusals := record(nets[1].join_refused)
	nets[1].join("HUY", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return nets[1].room_code == "UIT2"), "A second Huy (in capitals) is placed in UIT2, though UIT has places")
	check(refusals.is_empty(), "and is not refused")
	nets[2].join("Lan", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return nets[2].room_code == "UIT"), "Another name still fills UIT first")
	nets[3].join("Huy", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return nets[3].room_code == "UIT3"), "A third Huy goes on to UIT3")
	check(["UIT", "UIT2", "UIT3"].all(func(code: String) -> bool:
			return server.members(code).filter(func(peer: int) -> bool: return server._names[peer].to_lower() == "huy").size() == 1),
			"Each shared room has one Huy")
	check_eq(server._public_room_for(nets[0].api.get_unique_id(), "Huy"), "UIT", "The first Huy's own name does not count against it")
	var last := record(nets[4].join_refused)
	nets[4].join("huy", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return last.size() == 1), "With Huy in every shared room a fourth Huy is refused")
	check_eq(last[0][0] if not last.is_empty() else -1, RoomRules.Refusal.NAME_TAKEN, "with 'name taken', which says why")
	NetTestSupport.cleanup(server, clients)
	await ticks(2)


## `_room_ready` is any_peer (audit 2026-12-11, NET-02): a client that sends it again, or a modified one that sends
## it repeatedly, keeps one node in its room and one "joined" line; once it leaves no node of it is left; a room
## change still spawns it in the new room.
func _test_room_ready_twice() -> void:
	clients.clear()
	server = NetTestSupport.start_server(self, 3)
	var nets: Array[NetClient] = []
	for index in 2:
		var client: Dictionary = NetTestSupport.make_client(self, "Ready%d" % index)
		clients.append(client)
		nets.append(client.net as NetClient)
		nets[index].connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return nets.all(func(net: NetClient) -> bool: return net.is_online())), "Two clients connect")
	for index in 2:
		check(await NetTestSupport.login(self, clients[index], "Khach " + "RS"[index]), "Client %d logs in" % index)
	nets[1].join("Bình", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return nets[1].room != null and nets[1].room.players.get_child_count() == 1), "B is in UIT")
	var b_lines := record(nets[1].system_message)
	var joined := ChatRules.JOINED_FORMAT % "Lan"
	nets[0].join("Lan", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return nets[0].room != null and nets[0].room.players.get_child_count() == 2), "A joins UIT and sees B")
	var peer_a := nets[0].api.get_unique_id()
	var players := server.lobby.room(RoomRules.PUBLIC_CODE).players
	var nodes_of := func(peer_id: int) -> int:
		return players.get_children().filter(func(node: Node) -> bool: return (node as RemotePlayer).peer_id == peer_id).size()
	check(await _wait(func() -> bool: return b_lines.any(func(line: Array) -> bool: return line[0] == joined)), "B is told A joined")
	var lobby_a := clients[0].lobby as NetLobby
	for repeat in 3:
		lobby_a._room_ready.rpc_id(1, RoomRules.PUBLIC_CODE)
	await ticks(20)
	check_eq(nodes_of.call(peer_a), 1, "room_ready sent three more times: the server keeps one node of A")
	check_eq(players.get_child_count(), 2, "and the room has two players")
	check_eq(b_lines.filter(func(line: Array) -> bool: return line[0] == joined).size(), 1, "B is told only once that A joined")
	check_eq(nets[0].room.players.get_child_count(), 2, "A's client still sees two players")
	# A room change: the node leaves UIT and A spawns once in the new room.
	nets[0].create_room("Lan", false)
	check(await _wait(func() -> bool: return RoomRules.is_private_code(nets[0].room_code)), "A moves to a private room")
	var code := nets[0].room_code
	check(await _wait(func() -> bool: return server.lobby.room(code).player_node(peer_a) != null), "A's room_ready spawns it in the new room")
	check_eq(nodes_of.call(peer_a), 0, "No node of A is left in UIT")
	lobby_a._room_ready.rpc_id(1, code)
	await ticks(20)
	check_eq(server.lobby.room(code).players.get_child_count(), 1, "A repeated room_ready in the new room spawns nothing")
	server.empty_room_grace = 0.2
	nets[0].disconnect_from_server()
	check(await _wait(func() -> bool: return server.room_of(peer_a).is_empty()), "A disconnects")
	check(await _wait(func() -> bool: return server.lobby.room(code) == null), "A's private room is freed")
	check_eq(nodes_of.call(peer_a), 0, "No node of A is left anywhere")
	NetTestSupport.cleanup(server, clients)
	await ticks(2)


## NET-12: a player whose connection ends in UIT2 and who asks for the shared room within ROOM_HOLD_SECONDS goes back
## to UIT2, though UIT has a place meanwhile; later it goes where anyone would.
func _test_shared_room_hold() -> void:
	clients.clear()
	server = NetTestSupport.start_server(self, 2)
	server.max_public_rooms = 2
	var nets: Array[NetClient] = []
	for index in 3:
		var client: Dictionary = NetTestSupport.make_client(self, "Hold%d" % index)
		clients.append(client)
		nets.append(client.net as NetClient)
		nets[index].connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return nets.all(func(net: NetClient) -> bool: return net.is_online())), "Three clients connect")
	for index in 3:
		check(await NetTestSupport.login(self, clients[index], "Khach " + "LMN"[index]), "Client %d logs in" % index)
		nets[index].join("Nguoi %d" % index, RoomRules.PUBLIC_CODE)
		check(await _wait(func() -> bool: return nets[index].room != null), "and joins a shared room")
	check(nets[2].room_code == "UIT2", "The third lands in UIT2")
	var account := server.login.account_of(nets[2].api.get_unique_id())
	nets[0].disconnect_from_server()
	check(await _wait(func() -> bool: return server.members("UIT").size() == 1), "A place frees in UIT")
	for attempt in 2:
		var gone := nets[2].api.get_unique_id()
		server.api.multiplayer_peer.disconnect_peer(gone)
		check(await _wait(func() -> bool: return server.room_of(gone).is_empty() and not server.login.is_logged_in(gone)), "The UIT2 player's connection drops")
		check(server._room_holds.has(account) and str(server._room_holds[account].code) == "UIT2", "its account is held for UIT2")
		if attempt == 1:
			server._room_holds[account].until = 0.0
		var client: Dictionary = NetTestSupport.make_client(self, "Back%d" % attempt)
		clients.append(client)
		nets[2] = client.net as NetClient
		nets[2].connect_to(NetTestSupport.url(server))
		check(await _wait(func() -> bool: return nets[2].is_online()) and await NetTestSupport.login(self, client, "Khach N"), "It connects and logs in again")
		nets[2].join("Nguoi 2", RoomRules.PUBLIC_CODE)
		if attempt == 0:
			check(await _wait(func() -> bool: return nets[2].room_code == "UIT2"), "Asking for the shared room in time brings it back to UIT2, though UIT has a place")
			check(not server._room_holds.has(account), "and the hold is used up")
		else:
			check(await _wait(func() -> bool: return nets[2].room_code == "UIT"), "Too late it goes to the first shared room with a place, as anyone")
	NetTestSupport.cleanup(server, clients)
	await ticks(2)


## A player at the basketball court changes room: the server holds it there at once, not at the gate, and the court is
## open to it. Changing rooms is no way to move: somewhere else is walked to.
func _test_change_keeps_place() -> void:
	clients.clear()
	server = NetTestSupport.start_server(self)
	var client: Dictionary = NetTestSupport.make_client(self, "Mover")
	clients.append(client)
	var net := client.net as NetClient
	var player := client.player as Node2D
	net.connect_to(NetTestSupport.url(server))
	check(await _wait(net.is_online) and await NetTestSupport.login(self, client, "Khach P"), "A client logs in")
	net.join("Phong", RoomRules.PUBLIC_CODE)
	var peer := net.api.get_unique_id()
	var court := Vector2(478, -1886)
	player.position = court
	check(await NetTestSupport.walk_on_server(self, server, peer, court), "It stands at the basketball court")
	net.create_room("Phong", false)
	check(await _wait(func() -> bool: return net.room_code != RoomRules.PUBLIC_CODE and server.lobby.room(net.room_code).player_node(peer) != null),
			"It moves to a private room")
	var node := server.lobby.room(net.room_code).player_node(peer)
	check_eq(node.net_position, court, "and stands at the court there from the start")
	net.room.match.open(&"loc_basketball_court_1", &"friend_1v1")
	check(await _wait(func() -> bool: return server.match_hub.basketball.match_of(peer) != null), "where it opens a match")
	await ticks(20)
	check(node.net_position.distance_to(court) < 1.0, "Its first report leaves it there")
	net.set_process(false)  # only the position below
	net.join("Phong", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return server.lobby.room(RoomRules.PUBLIC_CODE).player_node(peer) != null and net.room != null), "Back in UIT")
	node = server.lobby.room(RoomRules.PUBLIC_CODE).player_node(peer)
	for far: Vector2 in [court + Vector2(0, 150), NetServer.SPAWN]:
		server._on_position_submitted(peer, far, RemotePlayer.now(), RoomRules.PUBLIC_CODE)
	check(node.net_position.distance_to(court) <= NetMovementRules.MAX_BUDGET, "A first report elsewhere, the gate included, is only walked towards (%.0f px)"
			% node.net_position.distance_to(court))
	NetTestSupport.cleanup(server, clients)
	await ticks(2)


## A deploy: the private room two friends were in is open again on the new server, for them and nobody who only guesses;
## one that nobody comes back to closes and is forgotten.
func _test_restart_keeps_private_rooms() -> void:
	clients.clear()
	var dir := OS.get_user_data_dir().path_join("test_open_rooms")
	DirAccess.make_dir_recursive_absolute(dir)
	DirAccess.remove_absolute(dir.path_join(OpenRooms.FILE_NAME))
	server = NetTestSupport.start_server(self)
	server.maintenance_dir = dir
	for index in 3:
		clients.append(NetTestSupport.make_client(self, "Deploy%d" % index))
	check(await _enter(0, "An", ""), "An makes a private room")
	var code: String = clients[0].net.room_code
	check(await _enter(1, "Binh", code), "Bình joins it")
	check(await _enter(2, "Chi", ""), "Chi makes another")
	var lonely: String = clients[2].net.room_code
	check(await _enter(2, "Chi", ""), "and one more, which closes the one it was alone in")
	check_eq(OpenRooms.read(dir), PackedStringArray([code, clients[2].net.room_code]), "The file holds the two open rooms")
	lonely = clients[2].net.room_code
	var port := server.port
	server.stop()
	server.free()
	for client: Dictionary in clients:
		client.net.disconnect_from_server()
	server = (load(NetTestSupport.SERVER_SCENE) as PackedScene).instantiate() as NetServer
	server.start_on_ready = false
	server.dev_login = true
	server.port = port
	server.maintenance_dir = dir
	server.empty_room_grace = 60.0
	root.add_child(server)
	check_eq(server.start(), OK, "The server starts again")
	check(await _enter(0, "An", code), "An is back in the same room")
	server._closing[lonely].timeout.emit()  # its grace is over
	check(await _enter(1, "Binh", code), "and so is Bình")
	check(server.members(code).size() == 2 and not server._closing.has(code), "The room is theirs again, not about to close")
	var refused := record(clients[2].net.join_refused)
	for gone: String in [lonely, "ZZZZZZ"]:
		check(not await _enter(2, "Chi", gone), "Nobody gets into %s" % ("a room nobody came back to" if gone == lonely else "a code that was never open"))
	check_eq(refused, [[RoomRules.Refusal.NO_SUCH_ROOM], [RoomRules.Refusal.NO_SUCH_ROOM]], "with the same answer")
	check_eq(OpenRooms.read(dir), PackedStringArray([code]), "The closed room is forgotten")
	NetTestSupport.cleanup(server, clients)
	for damaged: String in ["", "[\"ABC", "{}", "[1, \"UIT\", \"abc\", null]"]:
		var file := FileAccess.open(dir.path_join(OpenRooms.FILE_NAME), FileAccess.WRITE)
		file.store_string(damaged)
		file.close()
		check(OpenRooms.read(dir).is_empty(), "A damaged file opens no room: '%s'" % damaged)
	DirAccess.remove_absolute(dir.path_join(OpenRooms.FILE_NAME))
	check(OpenRooms.read(dir).is_empty() and OpenRooms.read("").is_empty(), "nor does a missing one")
	DirAccess.remove_absolute(dir)
	await ticks(2)


## Client `index`, connected and logged in when it is not yet, asks for room `code` ("": a new private one); whether it
## got in.
func _enter(index: int, display_name: String, code: String) -> bool:
	var net := clients[index].net as NetClient
	if not net.is_online():
		net.connect_to(NetTestSupport.url(server))
		if not await _wait(net.is_online) or not await NetTestSupport.login(self, clients[index], "Khach " + display_name):
			return false
	var answers := [0]
	net.room_joined.connect(func(_code: String) -> void: answers[0] = 1, CONNECT_ONE_SHOT)
	net.join_refused.connect(func(_reason: RoomRules.Refusal) -> void: answers[0] = 2, CONNECT_ONE_SHOT)
	if code.is_empty():
		net.create_room(display_name, false)
	else:
		net.join(display_name, code)
	await _wait(func() -> bool: return answers[0] != 0)
	return answers[0] == 1 and (code.is_empty() or net.room_code == code)


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)
