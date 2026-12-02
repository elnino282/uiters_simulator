extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/friends_test.gd
## G10, PD-058: the friends system, with the server as the only writer. FriendRules: every refusal of a request.
## AccountStore: one row per pair in either direction, accepted only by the one who was asked, lists by direction.
## A real server and real clients: a request goes to a member of the room by name, arrives with a notice, cannot be
## sent twice or crossed, is taken back, accepted (both lists, with where the friend is) or declined (the asker
## waits before asking again); the limits of 50 friends and 10 waiting requests in each direction; the rate limit;
## online, offline and the room without a private room's code; removing a friend; inviting a friend in the same
## room to play: a plain notice (rate-limited) without a lobby, the lobby's invitation with the court from one.

const COURT := &"loc_basketball_court_1"
const COURT_AT := Vector2(478, -1886)

var server: NetServer
var clients: Dictionary[String, Dictionary] = {}
## Per client key: what its NetFriends told it.
var lists: Dictionary[String, Array] = {}
var refusals: Dictionary[String, Array] = {}
var events: Dictionary[String, Array] = {}
var uptime := [1000.0]


func run_tests() -> void:
	_test_rules()
	_test_store()
	server = NetTestSupport.start_server(self)
	server.friends.uptime = func() -> float: return uptime[0]
	server.matches.uptime = func() -> float: return uptime[0]
	for person: Array in [["A", "Minh Khoa"], ["B", "Bao Ngoc"], ["C", "Gia Huy"]]:
		check(await _connect(person[0], person[1]), "%s is in the room" % person[1])
	await _test_request_and_duplicates()
	await _test_take_back_and_accept()
	await _test_decline_and_cooldown()
	await _test_rate_limit()
	await _test_limits()
	await _test_presence()
	await _test_invite()
	await _test_remove()
	NetTestSupport.cleanup(server, clients.values())
	await ticks(2)


func _test_rules() -> void:
	var none := -1
	check_eq(FriendRules.check_request(false, none, 0, 0, 0, 0), FriendRules.Refusal.NONE, "a first request is allowed")
	check_eq(FriendRules.check_request(true, none, 0, 0, 0, 0), FriendRules.Refusal.SELF, "nobody befriends itself")
	check_eq(FriendRules.check_request(false, AccountStore.FRIEND_ACCEPTED, 0, 0, 0, 0), FriendRules.Refusal.ALREADY_FRIENDS, "friends are not asked again")
	check_eq(FriendRules.check_request(false, AccountStore.FRIEND_PENDING, 0, 0, 0, 0), FriendRules.Refusal.ALREADY_ASKED, "a waiting request is not doubled")
	check_eq(FriendRules.check_request(false, none, 49, 49, 9, 9), FriendRules.Refusal.NONE, "one below every limit is allowed")
	check_eq(FriendRules.check_request(false, none, 50, 0, 0, 0), FriendRules.Refusal.FULL, "50 friends is the limit")
	check_eq(FriendRules.check_request(false, none, 0, 50, 0, 0), FriendRules.Refusal.THEIR_FULL, "the other's 50 friends too")
	check_eq(FriendRules.check_request(false, none, 0, 0, 10, 0), FriendRules.Refusal.TOO_MANY_PENDING, "10 requests sent and waiting is the limit")
	check_eq(FriendRules.check_request(false, none, 0, 0, 0, 10), FriendRules.Refusal.THEIR_PENDING_FULL, "10 requests waiting at the other too")
	for reason: int in FriendRules.Refusal.values():
		if reason != FriendRules.Refusal.NONE:
			check(FriendRules.TEXT.has(reason), "refusal %d has a text" % reason)
	check_eq(FriendRules.refusal_text(999), "Không thực hiện được", "an unknown refusal has a fallback text")


func _test_store() -> void:
	var store := AccountStore.new()
	check(store.open(AccountStore.MEMORY), "a store in memory opens")
	var a := int(store.find_or_create("t:a", "An").id)
	var b := int(store.find_or_create("t:b", "Binh").id)
	var c := int(store.find_or_create("t:c", "Chi").id)
	check(store.friendship(a, b).is_empty(), "nothing between two new players")
	check(store.add_friend_request(a, b, 10), "a request is saved")
	check(not store.add_friend_request(a, b, 11), "the same request twice is refused")
	check(not store.add_friend_request(b, a, 12), "the crossed request is refused")
	check(not store.add_friend_request(a, a, 13), "a request to oneself is refused")
	# The table itself holds one row per pair, whatever the code above it does.
	var index: Array = store._select("SELECT sql FROM sqlite_master WHERE type = 'index' AND name = 'friendships_pair'")
	check(index.size() == 1 and str(index[0].sql).contains("UNIQUE") and str(index[0].sql).contains("min(user_a, user_b), max(user_a, user_b)"),
			"a unique index covers the pair in either order")
	check_eq(store._select("SELECT COUNT(*) AS n FROM friendships")[0].n, 1, "one row for the pair")
	check_eq(store.friendship(b, a), {"user_a": a, "user_b": b, "status": AccountStore.FRIEND_PENDING}, "the row is found from either side")
	check_eq(store.requests_to(b), [{"player_id": a, "name": "An"}] as Array[Dictionary], "the asked one sees who asked")
	check_eq(store.requests_from(a), [{"player_id": b, "name": "Binh"}] as Array[Dictionary], "the asker sees whom it asked")
	check(store.requests_to(a).is_empty() and store.requests_from(b).is_empty(), "and not the other way round")
	check(store.friends_of(a).is_empty(), "a waiting request is not a friendship")
	check(not store.accept_friend(b, a), "the asker cannot accept its own request")
	check(not store.accept_friend(c, b), "a request that does not exist cannot be accepted")
	check(store.accept_friend(a, b), "the asked one accepts")
	check(not store.accept_friend(a, b), "an accepted request is not accepted twice")
	check_eq(store.friends_of(a), [{"player_id": b, "name": "Binh"}] as Array[Dictionary], "the asker has the friend")
	check_eq(store.friends_of(b), [{"player_id": a, "name": "An"}] as Array[Dictionary], "and so has the asked one")
	check(store.requests_to(b).is_empty() and store.requests_from(a).is_empty(), "no request is left")
	check(store.add_friend_request(c, a, 20) and store.accept_friend(c, a), "a second friend")
	check_eq(store.friends_of(a).map(func(row: Dictionary) -> String: return row.name), ["Binh", "Chi"], "friends come by name")
	check(store.remove_friendship(b, a), "either side removes the friendship")
	check(not store.remove_friendship(a, b), "nothing is left to remove")
	check_eq(store.friends_of(a).size(), 1, "the other friend stays")
	store.close()


func _test_request_and_duplicates() -> void:
	var a := _account("A")
	var b := _account("B")
	# A connected peer that never logged in.
	var guest: Dictionary = NetTestSupport.make_client(self, "Guest")
	clients["G"] = guest
	(guest.net as NetClient).connect_to(NetTestSupport.url(server))
	await _wait(func() -> bool: return (guest.net as NetClient).is_online())
	_listen("G")
	_friends("G").send_request("Minh Khoa")
	check(await _refused("G", 1), "a peer that is not logged in is refused")
	check_eq(refusals["G"][-1][0], FriendRules.Refusal.NOT_LOGGED_IN, "with the reason")
	_friends("G").request_list()
	_friends("A").request_list()
	check(await _listed("A", 1), "a logged-in player gets its list")
	check_eq(lists["G"].size(), 0, "the guest gets none")
	check_eq(lists["A"][-1][0], {"friends": [], "incoming": [], "outgoing": [], "blocked": []}, "and it is empty at first")

	_friends("A").send_request("Nobody Here")
	check(await _refused("A", 1), "an unknown name is refused")
	check_eq(refusals["A"][-1][0], FriendRules.Refusal.UNKNOWN_PLAYER, "as an unknown player")
	_friends("A").send_request("minh khoa")
	check(await _refused("A", 2), "one's own name is refused")
	check_eq(refusals["A"][-1][0], FriendRules.Refusal.SELF, "as oneself")

	var seen := [lists["A"].size(), lists["B"].size()]
	_friends("A").send_request("  bao NGOC ")
	check(await _listed("A", seen[0] + 1) and await _listed("B", seen[1] + 1), "a request by name (any case) reaches both lists")
	check_eq(lists["A"][-1][0].outgoing, [{"id": float(b), "name": "Bao Ngoc"}], "the asker has it under sent")
	check_eq(lists["B"][-1][0].incoming, [{"id": float(a), "name": "Minh Khoa"}], "the asked one under requests")
	check(await _wait(func() -> bool: return events["B"].size() == 1), "the asked one gets a notice")
	check_eq(events["B"][-1], ["asked", "Minh Khoa"], "with the asker's name")
	check_eq(events["A"].size(), 0, "the asker gets none")
	check_eq(server.accounts.friendship(a, b).get("status"), AccountStore.FRIEND_PENDING, "the server saved it as waiting")

	_friends("A").send_request("Bao Ngoc")
	check(await _refused("A", 3), "the same request again is refused")
	check_eq(refusals["A"][-1][0], FriendRules.Refusal.ALREADY_ASKED, "as already asked")
	_friends("B").send_request("Minh Khoa")
	check(await _refused("B", 1), "the crossed request is refused")
	check_eq(refusals["B"][-1][0], FriendRules.Refusal.ALREADY_ASKED, "as already asked too")
	check_eq(server.accounts._select("SELECT COUNT(*) AS n FROM friendships")[0].n, 1, "one row for the pair")
	check_eq(events["B"].size(), 1, "no second notice")


func _test_take_back_and_accept() -> void:
	var a := _account("A")
	var b := _account("B")
	# The asker cannot answer its own request, and the asked one cannot "remove" what it has to answer.
	_friends("A").answer(b, true)
	check(await _refused("A", 4), "the asker cannot accept its own request")
	check_eq(refusals["A"][-1][0], FriendRules.Refusal.NO_REQUEST, "there is no request to it")
	_friends("B").remove(a)
	check(await _refused("B", 2), "the asked one answers a request, it does not remove it")
	check_eq(server.accounts.friendship(a, b).get("status"), AccountStore.FRIEND_PENDING, "the request still waits")

	var seen := [lists["A"].size(), lists["B"].size()]
	_friends("A").remove(b)
	check(await _listed("A", seen[0] + 1) and await _listed("B", seen[1] + 1), "taking a request back updates both lists")
	check(lists["A"][-1][0].outgoing.is_empty() and lists["B"][-1][0].incoming.is_empty(), "and it is gone on both sides")
	check(server.accounts.friendship(a, b).is_empty(), "and from the database")
	_friends("B").answer(a, true)
	check(await _refused("B", 3), "a request taken back cannot be accepted")
	check_eq(refusals["B"][-1][0], FriendRules.Refusal.NO_REQUEST, "it is no longer there")

	seen = [lists["A"].size(), lists["B"].size()]
	_friends("A").send_request("Bao Ngoc")
	await _listed("B", seen[1] + 1)
	_friends("B").answer(a, true)
	check(await _listed("A", seen[0] + 2) and await _listed("B", seen[1] + 2), "accepting updates both lists")
	check_eq(lists["A"][-1][0].friends, [{"id": float(b), "name": "Bao Ngoc", "online": true, "room": "Phòng UIT", "here": true, "peer": float(_peer("B"))}],
			"the asker has the friend, online in the same room, with its peer")
	check_eq(lists["B"][-1][0].friends, [{"id": float(a), "name": "Minh Khoa", "online": true, "room": "Phòng UIT", "here": true, "peer": float(_peer("A"))}],
			"and the asked one too")
	check(lists["A"][-1][0].outgoing.is_empty() and lists["B"][-1][0].incoming.is_empty(), "no request is left")
	check(await _wait(func() -> bool: return events["A"].size() == 1), "the asker gets a notice")
	check_eq(events["A"][-1], ["accepted", "Bao Ngoc"], "that the other accepted")
	var count := refusals["A"].size()
	_friends("A").send_request("Bao Ngoc")
	check(await _refused("A", count + 1), "a friend is not asked again")
	check_eq(refusals["A"][-1][0], FriendRules.Refusal.ALREADY_FRIENDS, "they are friends already")
	count = refusals["B"].size()
	_friends("B").answer(a, true)
	check(await _refused("B", count + 1), "an accepted request is not accepted twice")


func _test_decline_and_cooldown() -> void:
	var a := _account("A")
	var c := _account("C")
	uptime[0] += 100.0
	var seen := [lists["A"].size(), lists["C"].size()]
	_friends("C").send_request("Minh Khoa")
	await _listed("A", seen[0] + 1)
	var notices := events["C"].size()
	_friends("A").answer(c, false)
	check(await _listed("A", seen[0] + 2) and await _listed("C", seen[1] + 2), "declining updates both lists")
	check(lists["A"][-1][0].incoming.is_empty() and lists["C"][-1][0].outgoing.is_empty(), "the request is gone on both sides")
	check(server.accounts.friendship(a, c).is_empty(), "and from the database")
	await ticks(10)
	check_eq(events["C"].size(), notices, "a decline sends no notice")

	var count := refusals["C"].size()
	uptime[0] += FriendRules.DECLINE_COOLDOWN - 1.0
	_friends("C").send_request("Minh Khoa")
	check(await _refused("C", count + 1), "the declined asker cannot ask again at once")
	check_eq(refusals["C"][-1][0], FriendRules.Refusal.DECLINED_RECENTLY, "it has to wait")
	check(server.accounts.friendship(a, c).is_empty(), "nothing was saved")
	uptime[0] += 2.0
	seen = [lists["A"].size(), lists["C"].size()]
	_friends("C").send_request("Minh Khoa")
	check(await _listed("A", seen[0] + 1), "after the wait the request goes through")
	_friends("A").answer(c, false)
	await _listed("C", seen[1] + 2)
	# The one who declined may ask the other way round straight away.
	seen = [lists["A"].size(), lists["C"].size()]
	_friends("A").send_request("Gia Huy")
	check(await _listed("C", seen[1] + 1), "the one who declined may ask at once")
	check_eq(lists["C"][-1][0].incoming, [{"id": float(a), "name": "Minh Khoa"}], "and the request arrives")
	_friends("A").remove(c)
	await _listed("C", seen[1] + 2)


func _test_rate_limit() -> void:
	var c := _account("C")
	uptime[0] += 100.0  # a full bucket: three at once
	for i in 3:
		var seen := lists["A"].size()
		_friends("A").send_request("Gia Huy")
		check(await _listed("A", seen + 1), "request %d of a burst goes through" % (i + 1))
		_friends("A").remove(c)
		await _listed("A", seen + 2)
	var count := refusals["A"].size()
	var notices := events["C"].size()
	_friends("A").send_request("Gia Huy")
	check(await _refused("A", count + 1), "the fourth in a row is refused")
	check_eq(refusals["A"][-1][0], FriendRules.Refusal.TOO_FAST, "as too fast")
	check(server.accounts.friendship(_account("A"), c).is_empty(), "and not saved")
	await ticks(10)
	check_eq(events["C"].size(), notices, "the other gets no notice for it")
	# Refused requests cost nothing: only a request that would be saved spends the allowance.
	uptime[0] += 3.0
	var seen_c := lists["C"].size()
	_friends("A").send_request("Gia Huy")
	check(await _listed("C", seen_c + 1), "three seconds later one more goes through")
	_friends("A").remove(c)
	await _listed("C", seen_c + 2)


func _test_limits() -> void:
	var a := _account("A")
	var b := _account("B")
	var c := _account("C")
	uptime[0] += FriendRules.DECLINE_COOLDOWN + 1.0  # A declined C in the test before
	# C asks A while A still has room; A fills up before answering.
	var seen := lists["A"].size()
	_friends("C").send_request("Minh Khoa")
	check(await _listed("A", seen + 1), "C's request waits at A")
	var extras: Array[int] = []
	for i in FriendRules.MAX_FRIENDS - 1:  # A has B already
		var id := int(server.accounts.find_or_create("t:friend%d" % i, "Friend %02d" % i).id)
		extras.append(id)
		server.accounts.add_friend_request(id, a, 1)
		server.accounts.accept_friend(id, a)
	check_eq(server.accounts.friends_of(a).size(), FriendRules.MAX_FRIENDS, "A has 50 friends")
	var count := refusals["A"].size()
	_friends("A").answer(c, true)
	check(await _refused("A", count + 1), "the 51st friend cannot be accepted")
	check_eq(refusals["A"][-1][0], FriendRules.Refusal.FULL, "the list is full")
	check_eq(server.accounts.friendship(a, c).get("status"), AccountStore.FRIEND_PENDING, "the request keeps waiting")
	_friends("A").answer(c, false)
	await _wait(func() -> bool: return server.accounts.friendship(a, c).is_empty())
	uptime[0] += FriendRules.DECLINE_COOLDOWN + 1.0
	count = refusals["C"].size()
	_friends("C").send_request("Minh Khoa")
	check(await _refused("C", count + 1), "nobody can ask a player with 50 friends")
	check_eq(refusals["C"][-1][0], FriendRules.Refusal.THEIR_FULL, "the other's list is full")
	count = refusals["A"].size()
	_friends("A").send_request("Gia Huy")
	check(await _refused("A", count + 1), "a player with 50 friends cannot ask")
	check_eq(refusals["A"][-1][0], FriendRules.Refusal.FULL, "its own list is full")
	_friends("A").request_list()
	seen = lists["A"].size()
	await _listed("A", seen + 1)
	check_eq(lists["A"][-1][0].friends.size(), FriendRules.MAX_FRIENDS, "the list carries all 50")
	check_eq(lists["A"][-1][0].friends.filter(func(row: Dictionary) -> bool: return row.online).size(), 1, "only the one online is online")
	for id in extras:
		server.accounts.remove_friendship(id, a)

	# Ten requests wait at C: an eleventh is refused. Ten requests of B wait: B cannot send an eleventh.
	for i in FriendRules.MAX_PENDING:
		server.accounts.add_friend_request(extras[i], c, 1)
		server.accounts.add_friend_request(b, extras[i + FriendRules.MAX_PENDING], 1)
	count = refusals["A"].size()
	_friends("A").send_request("Gia Huy")
	check(await _refused("A", count + 1), "an eleventh request to the same player is refused")
	check_eq(refusals["A"][-1][0], FriendRules.Refusal.THEIR_PENDING_FULL, "too many wait there")
	count = refusals["B"].size()
	_friends("B").send_request("Gia Huy")
	check(await _refused("B", count + 1), "a player with ten requests waiting cannot send another")
	check_eq(refusals["B"][-1][0], FriendRules.Refusal.TOO_MANY_PENDING, "too many of its own wait")
	_friends("C").request_list()
	seen = lists["C"].size()
	await _listed("C", seen + 1)
	check_eq(lists["C"][-1][0].incoming.size(), FriendRules.MAX_PENDING, "the ten waiting requests are listed")
	for i in FriendRules.MAX_PENDING:
		server.accounts.remove_friendship(extras[i], c)
		server.accounts.remove_friendship(b, extras[i + FriendRules.MAX_PENDING])
	check(server.accounts.friendship(a, c).is_empty() and server.accounts.friendship(b, c).is_empty(), "none of the refused requests was saved")


func _test_presence() -> void:
	var b := _account("B")
	# B drops: A's list comes again with B offline.
	var seen := lists["A"].size()
	_net("B").disconnect_from_server()
	check(await _listed("A", seen + 1), "a friend going offline sends the list again")
	check_eq(lists["A"][-1][0].friends, [{"id": float(b), "name": "Bao Ngoc", "online": false, "room": "", "here": false, "peer": 0.0}], "offline, in no room")
	check_eq(server.login.peer_of(b), 0, "the server knows no peer for the account")
	# B comes back into a private room: online, but the room's code is not told.
	seen = lists["A"].size()
	(clients["B"].holder as Node).free()
	clients.erase("B")
	check(await _connect("B", "Bao Ngoc", true), "the friend comes back in a private room")
	check_eq(_account("B"), b, "with the same account")
	check(await _listed("A", seen + 1), "a friend coming online sends the list again")
	var row: Dictionary = lists["A"][-1][0].friends[0]
	check(row.online and not row.here and int(row.peer) == 0, "online, somewhere else, without its peer")
	check_eq(row.room, "Phòng riêng", "in a private room")
	check(not JSON.stringify(lists["A"][-1][0]).contains(_net("B").room_code), "whose code is not in the list")
	_friends("B").request_list()
	seen = lists["B"].size()
	await _listed("B", seen + 1)
	check_eq(lists["B"][-1][0].friends[0].room, "Phòng UIT", "B sees A in the shared room")
	check(not lists["B"][-1][0].friends[0].here, "which is not B's room")
	# A request needs the other in the same room.
	var count := refusals["C"].size()
	_friends("C").send_request("Bao Ngoc")
	check(await _refused("C", count + 1), "a player in another room cannot be asked by name")
	check_eq(refusals["C"][-1][0], FriendRules.Refusal.UNKNOWN_PLAYER, "it is not in this room")


func _test_invite() -> void:
	var b := _account("B")
	var c := _account("C")
	uptime[0] += 100.0
	var seen := lists["A"].size()
	_friends("C").send_request("Minh Khoa")
	await _listed("A", seen + 1)
	_friends("A").answer(c, true)
	await _listed("A", seen + 2)
	var invited := record(_net("C").room.match.invited)
	var count := refusals["A"].size()
	var notices := events["C"].size()
	# Without a lobby the friend gets a plain notice; two at once, then the sender has to wait.
	_friends("A").invite(c)
	check(await _wait(func() -> bool: return events["C"].size() == notices + 1), "a friend in the room gets the invitation to play")
	check_eq(events["C"][-1], ["play", "Minh Khoa"], "with who invites")
	_friends("A").invite(c)
	await _wait(func() -> bool: return events["C"].size() == notices + 2)
	_friends("A").invite(c)
	check(await _refused("A", count + 1), "a third invitation in a row is refused")
	check_eq(refusals["A"][-1][0], FriendRules.Refusal.TOO_FAST, "as too fast")
	check_eq(events["C"].size(), notices + 2, "and does not reach the friend")
	uptime[0] += 100.0
	_friends("A").invite(b)
	check(await _refused("A", count + 2), "a friend in another room cannot be invited")
	check_eq(refusals["A"][-1][0], FriendRules.Refusal.NOT_HERE, "it is not here")
	_friends("A").invite(int(server.accounts.find_or_create("t:friend0", "").id))
	check(await _refused("A", count + 3), "nor someone who is not a friend")
	_friends("B").invite(c)
	check(await _refused("B", refusals["B"].size() + 1), "nor a room member who is not a friend")
	check_eq(events["C"].size(), notices + 2, "none of these reached anybody")
	# From a match lobby the friend gets the lobby's invitation, with the court and the kind.
	_net("A").room.match.open(COURT, &"friend_1v1")
	check(await _wait(func() -> bool: return server.matches.match_at("UIT", COURT) != null), "A opens a lobby at the court")
	check_eq(invited.size(), 0, "nobody was invited into a lobby so far")
	_friends("A").invite(c)
	check(await _wait(func() -> bool: return invited.size() == 1), "from a lobby the friend gets the lobby's invitation")
	check_eq(invited[-1], ["Minh Khoa", String(COURT), "friend_1v1"], "with who invites, the court and the kind")
	check_eq(events["C"].size(), notices + 2, "and no second notice")
	check_eq(refusals["A"].size(), count + 3, "and no refusal")
	_net("A").room.match.leave()
	await _wait(func() -> bool: return server.matches.match_at("UIT", COURT) == null)


func _test_remove() -> void:
	var a := _account("A")
	var b := _account("B")
	var c := _account("C")
	var seen := [lists["A"].size(), lists["B"].size()]
	_friends("B").remove(a)
	check(await _listed("A", seen[0] + 1) and await _listed("B", seen[1] + 1), "removing a friend updates both lists")
	check_eq(lists["A"][-1][0].friends.map(func(row: Dictionary) -> String: return row.name), ["Gia Huy"], "the other friend stays")
	check(lists["B"][-1][0].friends.is_empty(), "the one who removed has none left")
	check(server.accounts.friendship(a, b).is_empty(), "the row is gone")
	var count := refusals["B"].size()
	_friends("B").remove(a)
	check(await _refused("B", count + 1), "removing twice is refused")
	check_eq(refusals["B"][-1][0], FriendRules.Refusal.NO_REQUEST, "nothing is left")
	check_eq(server.accounts.friendship(a, c).get("status"), AccountStore.FRIEND_ACCEPTED, "the other friendship is untouched")
	# Friendships outlive the connection: they are in the database, not in the session.
	seen = [lists["C"].size()]
	_net("A").disconnect_from_server()
	check(await _listed("C", seen[0] + 1), "C hears that A went offline")
	check_eq(lists["C"][-1][0].friends, [{"id": float(a), "name": "Minh Khoa", "online": false, "room": "", "here": false, "peer": 0.0}], "and still has the friend")


# --- helpers ---

func _net(key: String) -> NetClient:
	return clients[key].net as NetClient


func _friends(key: String) -> NetFriends:
	return (clients[key].lobby as NetLobby).get_node("Friends") as NetFriends


func _peer(key: String) -> int:
	return _net(key).api.get_unique_id()


func _account(key: String) -> int:
	return server.login.account_of(_peer(key))


func _listen(key: String) -> void:
	lists[key] = record(_friends(key).friends_received)
	refusals[key] = record(_friends(key).refused)
	events[key] = record(_friends(key).event_received)


## A client logged in as `display_name` and in the shared room (at the court), or in a private room of its own.
func _connect(key: String, display_name: String, private_room: bool = false) -> bool:
	var client: Dictionary = NetTestSupport.make_client(self, "%s%d" % [key, Time.get_ticks_usec()])
	clients[key] = client
	var net := client.net as NetClient
	net.connect_to(NetTestSupport.url(server))
	if not await _wait(func() -> bool: return net.is_online()):
		return false
	if not await NetTestSupport.login(self, client, display_name):
		return false
	_listen(key)
	if private_room:
		net.create_room(display_name, false)
	else:
		net.join(display_name, RoomRules.PUBLIC_CODE)
	var peer := net.api.get_unique_id()
	if not await _wait(func() -> bool: return net.room != null and server.lobby.room(net.room_code).player_node(peer) != null):
		return false
	(client.player as Node2D).position = COURT_AT
	server.lobby.room(net.room_code).player_node(peer).net_position = COURT_AT
	return true


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)


func _listed(key: String, count: int) -> bool:
	return await _wait(func() -> bool: return lists[key].size() >= count)


func _refused(key: String, count: int) -> bool:
	return await _wait(func() -> bool: return refusals[key].size() >= count)
