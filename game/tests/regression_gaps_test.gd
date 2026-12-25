extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/regression_gaps_test.gd
## Rules that no other suite noticed when they were broken on purpose (tools/mutation_check.py). With a real server: a
## second device of the same account gets no new chat allowance (SEC-M6), a request that waits lets neither side send
## private messages, nobody goes past 50 friends by being accepted, and online matches stop at the day's ĐRL cap.
## Football: the right-hand player's key held through the 3-2-1 does not kick, and a player who keeps dropping the
## connection loses once its time away is used up. Classroom: nobody is sent the answer before it is revealed.

const LESSON := ClassRules.Action
## 2026-11-16 12:00 in Vietnam.
const NOON := 1794805200

var server: NetServer
var clients: Dictionary[String, Dictionary] = {}


func run_tests() -> void:
	_test_football_held_key()
	_test_football_away_budget()
	_test_classroom_keeps_the_answer()
	server = NetTestSupport.start_server(self)
	if server == null:
		check(false, "The server starts")
		return
	for display_name: String in ["An", "Binh", "Chi"]:
		check(await _enter(display_name, display_name), "%s is in the room" % display_name)
	await _test_whisper_before_an_answer()
	await _test_asker_is_full()
	_test_match_cap()
	await _test_chat_rate_of_a_second_device()
	NetTestSupport.cleanup(server, clients.values())
	await ticks(2)


func _test_football_held_key() -> void:
	var game := FootballMatch.new(FootballMatch.VariantMode.HYBRID, FootballMatch.Scenario.MATCH, false, false,
			FootballMatch.PARAMS, true)
	var keys := FootballPlayer.Action.LEFT | FootballPlayer.Action.KICK
	var start := game.players[1].feet
	while game.phase == FootballMatch.Phase.KICKOFF:
		game.step(0, keys)
	game.step(0, keys)
	check(game.players[1].feet.x < start.x, "The right-hand player runs as soon as the 3-2-1 ends")
	check_eq(game.players[1].swing, 0, "but a kick key held through it does not kick")
	game.step(0, FootballPlayer.Action.LEFT)
	game.step(0, keys)
	check(game.players[1].swing > 0, "until it is pressed again")


func _test_football_away_budget() -> void:
	var results: Array[Dictionary] = []
	var game := FootballServerMatch.new(7, func(_peer: int, _kind: StringName, _payload: Array) -> void: pass)
	game.ended.connect(func(result: Dictionary) -> void: results.append(result))
	game.start("loc_football_pitch", [11, 12] as Array[int], [1, 2] as Array[int], ["An", "Binh"] as Array[String],
			["", ""] as Array[String])
	var absence := FootballServerMatch.REJOIN_TICKS - 60
	var peer := 12
	var away := 0
	# Every absence is short enough on its own.
	while away + absence <= FootballServerMatch.AWAY_BUDGET:
		game.peer_left(peer)
		for tick in absence:
			game.tick()
		away += absence
		peer += 1
		check(game.rejoin(peer, 2), "Binh comes back in time (%d ticks away so far)" % away)
	check(results.is_empty(), "and the match goes on")
	game.peer_left(peer)
	for tick in FootballServerMatch.AWAY_BUDGET - away:
		game.tick()
	check(results.is_empty(), "The time away is used up to its last tick")
	game.tick()
	check(results.size() == 1 and results[0].winner == 0 and results[0].forfeit, "One more and Binh has lost: An does not wait for ever")
	check(not game.rejoin(peer + 1, 2), "and there is no match to come back to")


func _test_classroom_keeps_the_answer() -> void:
	var states := {}
	var receive := func(peer: int, kind: StringName, data: Dictionary) -> void:
		if kind == &"state":
			states[peer] = data
	var session := ClassSession.new(ClassParams.new(), QuestionBank.load_bank([&"practice"]), receive,
			func() -> Array: return [1, 2, 3], 5)
	# 1 plays, 2 watches from a seat, 3 stands in the room and only sees the projector.
	session.sit(1, "Lan", 1, 0)
	session.sit(2, "Nam", 2, 0)
	session.act(1, session.run_id, 0, LESSON.JOIN, -1, 0)
	session.tick(session.deadline)
	var told := func() -> Array: return states.keys().filter(func(peer: int) -> bool:
		return states[peer].has("answer") or states[peer].has("why") or (states[peer].screen as Dictionary).has("answer"))
	check(session.phase == ClassSession.Phase.QUESTION and states.size() == 3, "The question is up for the three of them")
	check_eq(told.call(), [], "Nobody is sent its answer")
	session.act(1, session.run_id, 1, LESSON.LOCK, session.current_question().answer, session.deadline - 1)
	check_eq(session.phase, ClassSession.Phase.LOCKED, "Lan locks a choice")
	check_eq(told.call(), [], "Still nobody is, on the projector neither")
	session.tick(session.deadline)
	check_eq(session.phase, ClassSession.Phase.REVEAL, "The reveal")
	check_eq(told.call().size(), 3, "tells everyone")


## A waiting request is no friendship: neither side writes to the other in private.
func _test_whisper_before_an_answer() -> void:
	var an := _account("An")
	var binh := _account("Binh")
	check(server.accounts.add_friend_request(an, binh, 1), "An has asked Binh, who has not answered")
	var heard: Dictionary[String, Array] = {}
	for key: String in ["An", "Binh"]:
		heard[key] = record(_net(key).friends.whisper_received)
	for pair: Array in [["An", "Binh"], ["Binh", "An"]]:
		var mine := heard[pair[0]]
		var before := mine.size()
		_net(pair[0]).friends.whisper(_account(pair[1]), "chào", 21)
		check(await _wait(func() -> bool: return mine.size() > before), "%s writes to %s and gets an answer" % pair)
		check_eq(mine.back(), [NetFriends.WHISPER_REFUSED, _account(pair[1]), "", ServerFriends.WHISPER_NOT_FRIENDS, 21],
				"a refusal: they are not friends")
	check(heard.values().all(func(lines: Array) -> bool:
		return lines.all(func(line: Array) -> bool: return line[0] == NetFriends.WHISPER_REFUSED)), "Neither read a line of the other")
	check(server.accounts.remove_friendship(an, binh), "The request goes")


## Chi asked while she had room, then filled her list: accepting her now would give her a 51st friend.
func _test_asker_is_full() -> void:
	var an := _account("An")
	var chi := _account("Chi")
	server.accounts.add_friend_request(chi, an, 1)
	var last := 0
	for index in FriendRules.MAX_FRIENDS:
		last = int(server.accounts.find_or_create("t:friend%d" % index, "Friend %02d" % index).id)
		server.accounts.add_friend_request(last, chi, 1)
		server.accounts.accept_friend(last, chi)
	check_eq(server.accounts.friends_of(chi).size(), FriendRules.MAX_FRIENDS, "Chi has 50 friends")
	var refusals := record(_net("An").friends.refused)
	_net("An").friends.answer(chi, true)
	check(await _wait(func() -> bool: return not refusals.is_empty()), "An accepts Chi's request and is answered")
	check_eq(refusals.back() if not refusals.is_empty() else [], [FriendRules.Refusal.FULL], "The list is full")
	check_eq(server.accounts.friends_of(chi).size(), FriendRules.MAX_FRIENDS, "Chi still has 50")
	check_eq(server.accounts.friendship(an, chi).get("status"), AccountStore.FRIEND_PENDING, "and her request waits")
	server.accounts.remove_friendship(last, chi)
	_net("An").friends.answer(chi, true)
	check(await _wait(func() -> bool: return server.accounts.friendship(an, chi).get("status") == AccountStore.FRIEND_ACCEPTED),
			"With a place free again An can accept it")


## Matches between players share the day's cap with the rounds against the computer.
func _test_match_cap() -> void:
	var binh := _account("Binh")
	server.drl.clock = func() -> int: return NOON  # midnight must not come between the two matches
	var day := DailyRules.day_of(NOON)
	var earned := func() -> int: return server.accounts.drl_on_day(binh, day, [DrlRules.MINIGAME])
	server.accounts.add_drl_event(binh, DrlRules.MINIGAME, "filler", DrlRules.MINIGAME_DAY_CAP - 1, day, 1)
	var players: Array = [{"peer_id": _peer("Binh"), "account_id": binh, "won": true}]
	check(DrlRules.minigame_points(true, false) > 1, "A won match is worth more than what is left today")
	server.drl.on_match(901, players)
	check_eq(earned.call(), DrlRules.MINIGAME_DAY_CAP, "The match that reaches the cap gives only what is left")
	server.drl.on_match(902, players)
	check_eq(earned.call(), DrlRules.MINIGAME_DAY_CAP, "and the next one nothing")


## A spammer who logs in again (or on a second device) is the same account, with the allowance it has left.
func _test_chat_rate_of_a_second_device() -> void:
	var at := 5000.0
	var first := _peer("An")
	for index in int(ChatRules.BURST):
		check_eq(_say(first, "Tin %d" % index, at), ChatRules.Refusal.NONE, "Message %d of a burst passes" % (index + 1))
	check(await _enter("An again", "An"), "An logs in on a second device")
	var second := _peer("An again")
	check(second != first and server.login.account_of(second) != 0 and server.login.account_of(first) == 0,
			"which takes the session over as a new connection")
	check_eq(_say(second, "Lại đây", at), ChatRules.Refusal.TOO_FAST, "Its next message at that moment is too fast: the rate is the account's")
	check_eq(_say(second, "Lại đây", at + 1.0 / ChatRules.RATE_PER_SECOND), ChatRules.Refusal.NONE, "One second later it passes")


func _say(peer: int, text: String, at: float) -> ChatRules.Refusal:
	return server.chat.submit(RoomRules.PUBLIC_CODE, server.members(RoomRules.PUBLIC_CODE), peer, "An", text, at)


## Connects client `key`, logs it in as `display_name` and joins the shared room; true once its player is there.
func _enter(key: String, display_name: String) -> bool:
	clients[key] = NetTestSupport.make_client(self, "Gap" + key.replace(" ", ""))
	_net(key).connect_to(NetTestSupport.url(server))
	if not await _wait(func() -> bool: return _net(key).is_online()) \
			or not await NetTestSupport.login(self, clients[key], display_name):
		return false
	_net(key).join(display_name, RoomRules.PUBLIC_CODE)
	return await _wait(func() -> bool:
		var room := server.lobby.room(RoomRules.PUBLIC_CODE)
		return _net(key).room != null and room != null and room.player_node(_peer(key)) != null)


func _net(key: String) -> NetClient:
	return clients[key].net


func _peer(key: String) -> int:
	return _net(key).api.get_unique_id()


func _account(key: String) -> int:
	return server.login.account_of(_peer(key))


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)
