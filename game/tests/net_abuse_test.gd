extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/net_abuse_test.gd
## The server's limits against abusive clients (security audit 2026-12-12), with a real server and clients in one process
## and the server's clock in the test's hands: RateLimit's check without spending and its full buckets aging out; huge
## chat lines, whispers, names and profiles refused before any work (SEC-H1); no relay between clients (SEC-M1); the
## chat rate kept by account across a room change, accepted joins, all joins asked for, database requests, logins per connection and a
## repeated block (SEC-M6); the room info only after login and the connection closed without one (SEC-L1); one login at
## a time and keys that cannot be fetched not hanging a login (SEC-L2).

## Far longer than any message or name (the audit's 60 KB line).
const HUGE := 60000
## Server work a refused huge text may take, in microseconds (cleaning one took about 350 ms).
const QUICK_USEC := 1000

var server: NetServer
var clients: Array = []
## The server's uptime (NetServer.uptime).
var clock := [1000.0]


func run_tests() -> void:
	_test_rate_limit()
	await _test_server()


func _test_rate_limit() -> void:
	var rate := RateLimit.new(1.0, 3.0)
	check(rate.has_token(1, 0.0), "A new key has a token")
	for i in 3:
		rate.allow(1, 0.0)
	check(not rate.has_token(1, 0.0) and not rate.allow(1, 0.0), "Three spent at once leave none: the fourth is refused")
	var other := RateLimit.new(1.0, 1.0)
	check(other.has_token(1, 0.0) and other.has_token(1, 0.0) and other.allow(1, 0.0), "Looking spends nothing")
	check(rate.has_token(1, 1.0), "A second later there is one again")
	rate.allow(2, 0.0)
	rate.allow(1, 10.0)
	check(not rate._buckets.has(2) and rate._buckets.size() == 1, "A key whose bucket filled up again is dropped (keys age out)")


func _test_server() -> void:
	server = NetTestSupport.start_server(self)
	server.uptime = func() -> float: return clock[0]
	check(not server.api.server_relay, "The server relays nothing between clients (SEC-M1)")
	for branch in ["A", "B", "C", "D", "E"]:
		clients.append(NetTestSupport.make_client(self, "Abuse" + branch))
	var net_a := clients[0].net as NetClient
	var net_b := clients[1].net as NetClient
	for net: NetClient in [net_a, net_b]:
		net.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return net_a.is_online() and net_b.is_online()), "Two clients connect")
	await ticks(10)
	check_eq(Array(net_a.api.get_peers()), [1], "A client knows only the server, not the other client")

	# SEC-L1: who is in the shared room is told to logged-in players only.
	var b_info := record(net_b.room_info)
	net_b.request_rooms()
	await ticks(20)
	check(b_info.is_empty(), "A connection that has not logged in is not told who is in the shared room (SEC-L1)")
	check(await NetTestSupport.login(self, clients[0], "Khach A"), "A logs in")
	check(await NetTestSupport.login(self, clients[1], "Khach B"), "B logs in")
	net_b.request_rooms()
	check(await _wait(func() -> bool: return b_info.size() == 1), "once logged in, it is")

	await _test_huge_texts(net_a, net_b)
	await _test_limits(net_a, net_b)
	await _test_logins()
	NetTestSupport.cleanup(server, clients)


## SEC-H1: a huge chat line, whisper, room name or profile name is refused before it is cleaned.
func _test_huge_texts(net_a: NetClient, net_b: NetClient) -> void:
	var a_refused := record(net_a.join_refused)
	var refused_join := record(net_b.join_refused)
	net_b.join("Binh", "AB")
	check(await _wait(func() -> bool: return refused_join.size() == 1), "A refused join (a bad code)")
	net_a.join("An", RoomRules.PUBLIC_CODE)
	net_b.join("Binh", RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return net_a.room_code == "UIT" and net_b.room_code == "UIT"), "A and B join UIT")
	var peer_a := net_a.api.get_unique_id()
	var huge := "x".repeat(HUGE)
	var a_system := record(net_a.system_message)
	var too_long := ChatRules.refusal_text(ChatRules.Refusal.TOO_LONG)
	var started := Time.get_ticks_usec()
	var reason := server.chat.submit("UIT", server.members("UIT"), peer_a, "An", huge, RemotePlayer.now())
	var spent := Time.get_ticks_usec() - started
	check_eq(reason, ChatRules.Refusal.TOO_LONG, "A 60 000-character chat line is refused as too long")
	check(spent < QUICK_USEC, "before any cleaning: %d µs of server work" % spent)
	check(await _wait(func() -> bool: return a_system.any(func(line: Array) -> bool: return line[0] == too_long)), "and its sender reads why")
	started = Time.get_ticks_usec()
	var screened := server.chat.screen(peer_a, huge, RemotePlayer.now())
	spent = Time.get_ticks_usec() - started
	check(screened.get("refusal") == too_long and spent < QUICK_USEC, "A huge whisper too (%d µs)" % spent)
	var whispers := record(net_a.friends.whisper_received)
	net_a.friends.whisper(server.login.account_of(net_b.api.get_unique_id()), "x".repeat(30000), 5)
	check(await _wait(func() -> bool: return whispers.size() == 1), "A huge whisper over the network is answered")
	check(not whispers.is_empty() and whispers[0][0] == NetFriends.WHISPER_REFUSED and whispers[0][3] == too_long,
			"refused as too long before the friendship is looked up")
	started = Time.get_ticks_usec()
	server._on_join_requested(peer_a, huge, RoomRules.PUBLIC_CODE, false, false)
	spent = Time.get_ticks_usec() - started
	check(spent < QUICK_USEC, "A join with a 60 000-character name takes %d µs" % spent)
	check(await _wait(func() -> bool: return a_refused.size() == 1), "and is refused")
	check_eq(a_refused[0][0] if not a_refused.is_empty() else -1, RoomRules.Refusal.BAD_NAME, "as a bad name; A stays in UIT")
	started = Time.get_ticks_usec()
	var profile := server.login.save_profile(peer_a, huge, "major_se", "")
	spent = Time.get_ticks_usec() - started
	check(profile == LoginRules.Refusal.BAD_NAME and spent < QUICK_USEC, "A profile with a huge name is refused (%d µs)" % spent)
	check_eq(server.login.save_profile(peer_a, "An", "major_se", "x".repeat(ServerLogin.LOOK_MAX + 1)), LoginRules.Refusal.BAD_LOOK,
			"and a huge look")
	var lines := a_system.size()
	net_a.send_chat("x".repeat(30000))
	check(await _wait(func() -> bool: return a_system.size() == lines + 1 and a_system[-1][0] == too_long), "A huge line over the network is refused too")
	check_eq(net_a.room_code, "UIT", "A is still in UIT")


## SEC-M6: the chat rate outlives a room change; accepted joins, database requests and blocks are limited.
func _test_limits(net_a: NetClient, net_b: NetClient) -> void:
	var peer_a := net_a.api.get_unique_id()
	var peer_b := net_b.api.get_unique_id()
	var at := 5000.0
	for i in 3:
		check_eq(server.chat.submit("UIT", server.members("UIT"), peer_a, "An", "Tin %d" % i, at), ChatRules.Refusal.NONE, "Message %d of a burst passes" % (i + 1))
	# Joins so far: A UIT; B UIT (B's bad code cost nothing). A's second join:
	net_a.create_room("An", false)
	check(await _wait(func() -> bool: return RoomRules.is_private_code(net_a.room_code)), "A moves to a private room")
	var code := net_a.room_code
	check_eq(server.chat.submit(code, server.members(code), peer_a, "An", "Lại đây", at), ChatRules.Refusal.TOO_FAST,
			"The fourth message right after is too fast, though A changed room: the rate is the account's")
	# A's joins up to the burst, then one more at once: held back, with no answer and no room opened.
	var accepted := 2
	while accepted < int(NetServer.JOIN_BURST):
		if accepted % 2 == 0:
			net_a.join("An", RoomRules.PUBLIC_CODE)
			check(await _wait(func() -> bool: return net_a.room_code == "UIT"), "A's join %d in a row is accepted" % (accepted + 1))
		else:
			net_a.create_room("An", false)
			check(await _wait(func() -> bool: return RoomRules.is_private_code(net_a.room_code)), "A's join %d in a row is accepted" % (accepted + 1))
		accepted += 1
	var before := net_a.room_code
	var rooms := server.lobby.get_child_count()
	var a_refused := record(net_a.join_refused)
	if before == "UIT":
		net_a.create_room("An", false)
	else:
		net_a.join("An", RoomRules.PUBLIC_CODE)
	await ticks(30)
	check(net_a.room_code == before and a_refused.is_empty(), "One more join at once is dropped (SEC-M6)")
	check_eq(server.lobby.get_child_count(), rooms, "and opens no room")
	clock[0] += 1.0 / NetServer.JOIN_RATE
	net_a.create_room("An", false)
	check(await _wait(func() -> bool: return RoomRules.is_private_code(net_a.room_code) and net_a.room_code != before), "Two seconds later A may join again")
	code = net_a.room_code
	net_b.join("Binh", code)
	check(await _wait(func() -> bool: return net_b.room_code == code), "B joins A's room")

	# Refused joins cost none of those, but they are not free either: past JOIN_TRY_BURST nothing is even read.
	clock[0] += 10.0
	var b_refused := record(clients[1].lobby.refused)
	for i in int(NetServer.JOIN_TRY_BURST) + 5:
		server._on_join_requested(peer_b, "Binh", "ZZZZZZ", false, false)
	await ticks(30)
	check_eq(b_refused.size(), int(NetServer.JOIN_TRY_BURST), "A flood of joins with a wrong code: the burst is answered, the rest dropped")
	clock[0] += 1.0 / NetServer.JOIN_TRY_RATE
	net_b.join("Binh", "ZZZZZZ")
	check(await _wait(func() -> bool: return b_refused.size() == int(NetServer.JOIN_TRY_BURST) + 1), "A moment later a mistyped code is answered again")

	# One limit of database requests per account: twenty at once, then two a second.
	clock[0] += 10.0
	await ticks(5)
	var a_lists := record(net_a.friends.friends_received)
	for i in int(NetServer.QUERY_BURST) + 3:
		net_a.friends.request_list()
	await ticks(30)
	check_eq(a_lists.size(), int(NetServer.QUERY_BURST), "Three more friend lists than the burst at once: the burst is answered")
	clock[0] += 1.0
	for i in 3:
		net_a.friends.request_list()
	await ticks(30)
	check_eq(a_lists.size(), int(NetServer.QUERY_BURST + NetServer.QUERY_RATE), "a second later two more")

	# A block of a player blocked already changes nothing and sends no list.
	clock[0] += 10.0
	await ticks(5)
	var a_events := record(net_a.friends.event_received)
	var b_lists := record(net_b.friends.friends_received)
	var a_seen := a_lists.size()
	net_a.friends.block(peer_b)
	check(await _wait(func() -> bool: return a_events.size() == 1 and b_lists.size() == 1 and a_lists.size() == a_seen + 1),
			"A blocks B: A is told, both get their lists")
	a_seen = a_lists.size()
	net_a.friends.block(peer_b)
	check(await _wait(func() -> bool: return a_events.size() == 2), "Blocking B again only tells A again")
	await ticks(20)
	check(b_lists.size() == 1 and a_lists.size() == a_seen, "and sends no list to either")


## SEC-M6, SEC-L1, SEC-L2: logins per connection, one login at a time, the deadline to log in.
func _test_logins() -> void:
	var net_c := clients[2].net as NetClient
	var net_d := clients[3].net as NetClient
	net_c.connect_to(NetTestSupport.url(server))
	net_d.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return net_c.is_online() and net_d.is_online()), "C and D connect")
	var peer_c := net_c.api.get_unique_id()
	var c_refused := record(net_c.login_refused)
	for i in NetServer.MAX_LOGIN_REFUSALS - 3:
		(clients[2].lobby as NetLobby).request_login(NetLobby.LOGIN_DEV, "x")
	check(await _wait(func() -> bool: return c_refused.size() == int(NetServer.LOGIN_BURST)), "Seven bad logins at once: five are answered")
	await ticks(20)
	check(c_refused.size() == int(NetServer.LOGIN_BURST) and server.api.get_peers().has(peer_c), "the rest held back by the rate")
	for i in 3:
		(clients[2].lobby as NetLobby).request_login(NetLobby.LOGIN_DEV, "x")
	check(await _wait(func() -> bool: return not server.api.get_peers().has(peer_c)), "A connection with ten refused logins is closed")

	# A Google login waits for the keys: a second login meanwhile is dropped; keys that cannot be fetched end the wait.
	var peer_d := net_d.api.get_unique_id()
	expect_error("Invalid URL scheme")
	server.google_keys.certs_url = "not a url"
	var connected := func() -> bool: return server.api.get_peers().has(peer_d)
	var token := ".".join([GoogleIdToken.base64url_encode(JSON.stringify({"alg": "RS256", "kid": "k1"}).to_utf8_buffer()),
			GoogleIdToken.base64url_encode("{}".to_utf8_buffer()), GoogleIdToken.base64url_encode("sig".to_utf8_buffer())])
	var results := []
	var first := func() -> void: results.append(await server.login.login(peer_d, NetLobby.LOGIN_GOOGLE, token, connected))
	first.call()
	check(results.is_empty() and server.login._pending.has(peer_d), "A Google login waits for Google's keys")
	var second: LoginRules.Refusal = await server.login.login(peer_d, NetLobby.LOGIN_DEV, "Khach D", connected)
	check(second == LoginRules.Refusal.NONE and not server.login.is_logged_in(peer_d), "a second login meanwhile is dropped (SEC-L2)")
	check(await _wait(func() -> bool: return results.size() == 1), "Keys whose request fails at once end the wait: the login does not hang")
	check_eq(results[0] if not results.is_empty() else -1, LoginRules.Refusal.BAD_TOKEN, "it is refused")
	check(not server.login._pending.has(peer_d), "and the connection may log in again")
	check(await NetTestSupport.login(self, clients[3], "Khach D"), "D logs in")

	# SEC-L1: a connection that does not log in within LOGIN_DEADLINE_SECONDS is closed; logged-in players stay.
	var net_e := clients[4].net as NetClient
	net_e.connect_to(NetTestSupport.url(server))
	check(await _wait(func() -> bool: return net_e.is_online()), "E connects and does not log in")
	var peer_e := net_e.api.get_unique_id()
	clock[0] += NetServer.LOGIN_DEADLINE_SECONDS - 5.0
	await ticks(10)
	check(server.api.get_peers().has(peer_e), "40 seconds later E is still connected")
	clock[0] += 6.0
	check(await _wait(func() -> bool: return not server.api.get_peers().has(peer_e)), "after the deadline without a login it is closed")
	check(server.api.get_peers().has(peer_d) and server.login.is_logged_in(peer_d), "a logged-in player stays")


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)
