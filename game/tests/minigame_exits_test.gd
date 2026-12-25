extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/minigame_exits_test.gd
## Every way out of a minigame while it is played, for every minigame, with a real server and real clients: Rời trận, a
## connection lost for longer than the seat is held, both connections lost, one of them back in time, the account taken
## over by a second device, Đổi phòng, Đăng xuất mọi nơi, the account deleted, a ban, and the server stopped.
## Between people: one saved match with the one who went as the loser (or none where the spec cancels it), Elo and ĐRL
## for that result only, told once to the one who stayed, and then nothing is held: no court, table, seat or player; the
## next case starts its match at the same place, so a stuck one fails there too. Rounds sent by a client, the duet and
## the classroom follow with their own rules.
## Rules: BASKETBALL.md (Rớt mạng), HEAD_FOOTBALL.md, BADMINTON.md, POOL.md (Rớt mạng), PINGPONG.md 1, PIANO.md (Chơi cùng
## bạn), CLASSROOM.md 5, PROGRESSION.md 2.1. The time of a hold is run in server ticks, not waited for (minigame_driver.gd).

const Driver := preload("res://tests/support/minigame_driver.gd")
const Rounds := preload("res://tests/support/minigame_rounds.gd")
const Database := preload("res://tests/support/minigame_database.gd")
const CLASSROOM := &"level_toa_c_classroom"
const PLACES: ClassroomPlaces = preload("res://data/minigames/classroom/classroom_places.tres")
## Monday 2026-11-16 12:00 in Vietnam.
const MONDAY_NOON := 1794762000 + 12 * 3600
const DB := "user://minigame_exits_test.db"
const EXITS: Array[String] = ["leave", "drop", "both", "one_back", "takeover", "room", "logout", "deletion", "ban"]
## Sport and how its match is started: the flow the game's own button uses gets every exit; the other one, whose table is
## kept by the shared lobby instead of the court, those that take another path through the server.
const MATCHES := [
	["basketball", "court", EXITS], ["badminton", "court", EXITS], ["pool", "court", EXITS],
	["football", "local", EXITS], ["pingpong", "local", EXITS],
	["basketball", "private", EXITS], ["badminton", "ranked", ["leave", "drop", "both", "takeover"]],
	["pool", "ranked", ["leave", "drop", "both", "takeover"]],
	["football", "ranked", ["leave", "drop", "both"]], ["pingpong", "ranked", ["leave", "drop", "both"]],
]

## Runs only _leave_a_closing_room, in the process _test_closing_room starts.
const CLOSING_ROOM := "--closing-room"

var driver: Driver


func run_tests() -> void:
	if CLOSING_ROOM in OS.get_cmdline_user_args():
		await _leave_a_closing_room()
		return
	driver = Driver.new(self, MONDAY_NOON)
	var a := await driver.enter("Minh Khoa")
	var b := await driver.enter("Bảo Ngọc")
	if failures > 0:
		driver.close()
		return
	var turn := 0
	for row: Array in MATCHES:
		for exit: String in row[2]:
			# The one who goes is the host in one case and the guest in the next.
			await _test_match(row[0], row[1], exit, a, b, turn % 2)
			turn += 1
	await _test_banned_stays_out(a)
	await _test_rounds(a)
	await _test_duet(a, b)
	await _test_classroom(a, b)
	driver.close()
	await ticks(2)
	await _test_server_stop()
	_test_closing_room()


func _check_database(what: String) -> void:
	check_eq(Database.problems(driver.server.accounts), PackedStringArray(), "%s: the database is consistent" % what)


## The ĐRL of minigames alone: coming back on another day pays as well.
func _paid(since: int, account: int) -> Array:
	return driver.paid_after(since, account).filter(func(row: Array) -> bool: return row[0] == DrlRules.MINIGAME)


# --- matches between people ---

## `a` goes, `b` stays. `seat` is a's.
func _test_match(sport: String, how: String, exit: String, a: Driver.Person, b: Driver.Person, seat: int) -> void:
	var name := "%s (%s), %s" % [sport, how, exit]
	var accounts := driver.server.accounts
	driver.now += 2 * 86400  # its own ĐRL cap and no earlier meeting of the two (SEC-L5)
	for person: Driver.Person in [a, b]:
		await driver.go_to_court(person, sport)
	var pair: Array[Driver.Person] = [a, b]
	if seat == 1:
		pair.reverse()
	var live := await driver.start(sport, pair[0], pair[1], how)
	if live == null:
		return
	await driver.until(func() -> bool: return driver._in_play(live))
	var game: String = Driver.SPORTS[sport].game
	var hold: int = Driver.SPORTS[sport].hold
	var since := driver.last_id("matches")
	var ledger := driver.last_id("drl_events")
	var elo := [accounts.rating(a.account, game, 1200), accounts.rating(b.account, game, 1200)]
	var told := [a.results.size(), b.results.size()]
	var starts := a.starts.size()
	var account := a.account
	var peer := a.peer()
	driver.now += 20

	match exit:
		"leave":
			driver.leave_match(live, a)
			check(await driver.until(live.is_over), "%s: the match ends at once" % name)
		"drop":
			await driver.drop(a)
			await driver.elapse(hold - 2)
			check(not live.is_over() and driver.matches_after(since).is_empty(), "%s: the seat is held for %d seconds" % [name, hold])
			await driver.elapse(4)
			check(live.is_over(), "%s: and no longer" % name)
		"both":
			await driver.drop(a)
			await driver.drop(b)
			await driver.elapse(hold + 2)
			check(live.is_over(), "%s: with nobody back in time the match is over" % name)
		"one_back":
			await driver.drop(a)
			await driver.drop(b)
			await driver.elapse(5)
			var seen := b.starts.size()
			check(await driver.connect_again(b) and await driver.until(func() -> bool: return b.starts.size() == seen + 1)
					and b.starts.back().resumed, "%s: the first one back gets its seat" % name)
			await driver.elapse(hold - 3)
			check(live.is_over(), "%s: and wins when the other's time is up" % name)
		"takeover":
			await driver.connect_again(a)
			check(await driver.until(func() -> bool: return a.starts.size() == starts + 1) and a.starts.back().resumed
					and int(a.starts.back().seat) == seat, "%s: the new device gets the seat and the match as it is" % name)
			check(not live.is_over(), "%s: the match goes on" % name)
			await driver.win(live, seat, 4)
		"room":
			check(await driver.change_room(a), "(%s: in another room)" % name)
		"logout":
			a.net().logout_everywhere()
			await driver.gone(peer)
		"deletion":
			a.net().delete_account()
			await driver.gone(peer)
			check(accounts.is_deleted(account), "%s: the account is deleted" % name)
		"ban":
			check(await driver.ban(a), "%s: the banned player is put out" % name)
	if exit in ["room", "logout", "deletion", "ban"] and not live.is_over():
		await driver.elapse(hold + 1)  # a seat that is held, as for a lost connection
	check(await driver.until(live.is_over), "%s: the match is over" % name)

	# The result: one, with the right loser, or none.
	var winner := seat if exit == "takeover" else 1 - seat
	if exit != "both":
		check(await driver.until(func() -> bool: return b.results.size() > told[1]), "%s: the one who stayed gets the result" % name)
	await ticks(4)
	var saved := driver.matches_after(since)
	if exit == "both":
		check_eq(saved.size(), 0, "%s: a cancelled match is not saved" % name)
		check_eq(_paid(ledger, a.account) + _paid(ledger, b.account), [], "%s: nor paid" % name)
	elif saved.size() != 1:
		check(false, "%s: one match is saved (%d)" % [name, saved.size()])
	else:
		check_eq(int(saved[0].winner), winner, "%s: the right one won" % name)
		check_eq(saved[0].players.map(func(row: Dictionary) -> Array: return [int(row.player_id), int(row.left)]),
				[[pair[0].account if pair[0] != a else account, int(exit != "takeover" and seat == 0)],
				[pair[1].account if pair[1] != a else account, int(exit != "takeover" and seat == 1)]], "%s: both players, the one who went marked" % name)
		var reference := "match:%d" % int(saved[0].id)
		check_eq(_paid(ledger, b.account), [[DrlRules.MINIGAME, reference, 2 if exit == "takeover" else 3]], "%s: ĐRL for the one who stayed" % name)
		check_eq(_paid(ledger, account), [[DrlRules.MINIGAME, reference, 3]] if exit == "takeover" else [], "%s: and for the other only if it was there" % name)
		var result: Dictionary = b.results.back()
		check(b.results.size() == told[1] + 1 and int(result.winner) == winner and int(result.my_team) == 1 - seat and result.saved,
				"%s: told once, with the winner, saved" % name)
	if exit != "deletion":  # its rating is deleted with it
		var moved := [accounts.rating(a.account, game, 1200) - elo[0], accounts.rating(b.account, game, 1200) - elo[1]]
		var sign_of_a := 0 if exit == "both" or not live.rated else 1 if exit == "takeover" else -1
		check_eq(moved.map(func(value: int) -> int: return signi(value)), [sign_of_a, -sign_of_a], "%s: Elo moves for the result (%s)" % [name, moved])
	check_eq(a.results.size(), told[0] + int(exit == "takeover"), "%s: the one who went is not told of a match it left" % name)

	# Everybody back in the room, and nothing kept.
	match exit:
		"drop", "both", "logout", "deletion", "ban":
			if exit == "ban":
				accounts.set_banned_until(account, 0)
			check(await driver.connect_again(a), "%s: it can come back" % name)
			if exit == "both":
				check(await driver.connect_again(b), "%s: so can the other" % name)
		"one_back":
			check(await driver.connect_again(a), "%s: it can come back" % name)
		"room":
			check(await driver.change_room(a, RoomRules.PUBLIC_CODE), "%s: it can come back" % name)
	if sport == "badminton" and how == "court" and exit in ["drop", "one_back"]:
		check(await driver.until(func() -> bool: return a.results.size() > told[0]) and a.results.back().get("missed", false)
				and int(a.results.back().winner) == winner, "%s: badminton tells the late one how it ended" % name)
	else:
		await ticks(4)
		check(a.starts.size() == starts + int(exit == "takeover"), "%s: it is not put back in a match that is over" % name)
	await driver.leave_result(live)
	check_eq(driver.leftovers([a, b]), PackedStringArray(), "%s: no court, table or seat is held" % name)
	check_eq(driver.server.match_hub.playing(), 0, "%s: the server counts no match" % name)
	_check_database(name)


func _test_banned_stays_out(a: Driver.Person) -> void:
	check(await driver.ban(a), "Ban: put out of the room")
	var client := NetTestSupport.make_client(self, "Banned")
	var net := client.net as NetClient
	var refused := record(net.login_refused)
	net.connect_to(NetTestSupport.url(driver.server))
	await driver.until(net.is_online)
	net.login_dev(a.name)
	await driver.until(func() -> bool: return not refused.is_empty())
	check_eq(refused, [[LoginRules.Refusal.BANNED]], "Ban: and refused while it lasts, so no seat can be taken back")
	net.disconnect_from_server()
	driver._clients.append(client)
	driver.server.accounts.set_banned_until(a.account, 0)
	check(await driver.connect_again(a), "Ban: over")


# --- rounds a client plays and sends ---

func _test_rounds(a: Driver.Person) -> void:
	for game: String in Rounds.ROUNDS:
		driver.now += 86400
		var rows := driver.last_id("scores")
		var summary := Rounds.summary(game, true)

		# Given up: gone from the place, another round opened, and the first one's result sent.
		await driver.open_round(a, game)
		check(await driver.change_room(a) and await driver.change_room(a, RoomRules.PUBLIC_CODE), "%s: out of the room and back" % game)
		var other := "versus_npc" if game != "versus_npc" else "badminton_npc"
		check(await driver.open_round(a, other), "%s: a round left open does not stop another" % game)
		await driver.play_round(a, game, true)
		check(not (await driver.finish_round(a, game, summary)).get("saved", true), "%s: a round given up for another cannot be sent" % game)

		# The connection lost for less and for more than the minute a round waits (NET-06), and a second device.
		for exit: String in ["drop", "takeover", "late", "deletion"]:
			var name := "%s, %s" % [game, exit]
			check(await driver.open_round(a, game), "%s: a round opens" % name)
			await driver.play_round(a, game, true)
			var before := driver.last_id("scores")
			var ledger := driver.last_id("drl_events")
			match exit:
				"drop", "late":
					await driver.drop(a)
					driver.now += 50 if exit == "drop" else 70
				"deletion":
					var peer := a.peer()
					a.net().delete_account()
					await driver.gone(peer)
			check(await driver.connect_again(a), "%s: back" % name)
			var row: Dictionary = Rounds.ROUNDS[game]
			await driver.go(a, row.level, row.at)
			var kept := exit in ["drop", "takeover"]
			var answer := await driver.finish_round(a, game, summary)
			check_eq(answer.get("saved"), kept, "%s: the round is %s" % [name, "saved from the new connection" if kept else "over"])
			check_eq(driver.scores_after(before).size(), int(kept), "%s: %d rows" % [name, int(kept)])
			check_eq(_paid(ledger, a.account).size(), int(kept), "%s: paid as often" % name)
			await driver.finish_round(a, game, summary)
			check_eq(driver.scores_after(before).size(), int(kept), "%s: sent again it is not saved again" % name)
		check(driver.scores_after(rows).size() == 0, "%s: the deleted player's rows are gone with it" % game)
		_check_database(game)


# --- the duet (PIANO.md: whoever leaves or loses the connection, the piano plays its part on) ---

func _test_duet(a: Driver.Person, b: Driver.Person) -> void:
	var duet := driver.server.piano_duet
	var saved := "SELECT (SELECT COUNT(*) FROM scores) + (SELECT COUNT(*) FROM matches) AS n, (SELECT COUNT(*) FROM drl_events WHERE source = 'minigame') AS paid"
	var before := driver.server.accounts._select(saved)
	for waiting: bool in [true, false]:
		for exit: String in ["leave", "level", "drop", "takeover", "room", "logout", "deletion", "ban"]:
			var name := "duet %s, %s" % ["waiting" if waiting else "playing", exit]
			for person: Driver.Person in [a, b]:
				await driver.go(person, &"level_toa_a", Rounds.AT_PIANO)
			var told := record(b.net().piano_duet_received)
			a.net().send_piano_duet(PianoDuet.Ask.OPEN, Rounds.KEY)
			check(await driver.until(func() -> bool: return not told.is_empty()) and told[0][0] == PianoDuet.Tell.OFFER, "%s: the other hears of it" % name)
			if not waiting:
				b.net().send_piano_duet(PianoDuet.Ask.JOIN)
				await driver.until(func() -> bool: return told.any(func(call: Array) -> bool: return call[0] == PianoDuet.Tell.SECOND))
				check_eq(duet.partner_of(b.peer()), a.peer(), "%s: they play" % name)
			var peer := a.peer()
			match exit:
				"leave":
					a.net().send_piano_duet(PianoDuet.Ask.LEAVE)
				"level":
					await driver.go(a, &"level_toa_a_f2", Vector2(272, 604))
				"drop":
					await driver.drop(a)
				"takeover":
					await driver.connect_again(a)
				"room":
					await driver.change_room(a)
				"logout":
					a.net().logout_everywhere()
				"deletion":
					a.net().delete_account()
				"ban":
					await driver.ban(a)
			var last := PianoDuet.Tell.CLOSED if waiting else PianoDuet.Tell.LEFT
			check(await driver.until(func() -> bool: return told.back()[0] == last) and int(told.back()[1]) == peer, "%s: and that it is over (%s)" % [name, told])
			check(duet.partner_of(b.peer()) == 0 and duet._waiting.is_empty() and not duet._partners.has(peer), "%s: the one who went neither waits nor plays" % name)
			if exit in ["drop", "logout", "deletion", "ban"]:
				await driver.gone(peer)
				driver.server.accounts.set_banned_until(a.account, 0)
				check(await driver.connect_again(a), "%s: back" % name)
			elif exit == "room":
				await driver.change_room(a, RoomRules.PUBLIC_CODE)
			b.net().send_piano_duet(PianoDuet.Ask.LEAVE)
			await driver.until(func() -> bool: return driver.leftovers([a, b]).is_empty())
			check_eq(driver.leftovers([a, b]), PackedStringArray(), "%s: the piano is free" % name)
	check_eq(driver.server.accounts._select(saved), before, "duet: nothing is saved or paid")


# --- the classroom (CLASSROOM.md 5: the seat is held for 30 seconds, the clock runs on) ---

func _sit(person: Driver.Person, seat: int) -> bool:
	await driver.go(person, CLASSROOM, PLACES.seats[seat] + PLACES.stand_offset)
	person.net().room.classroom.sit(seat)
	return await driver.until(func() -> bool: return _lesson().seat_of(person.peer()) == seat)


func _lesson() -> ClassSession:
	return driver.server.classroom.session(RoomRules.PUBLIC_CODE)


func _is_lesson(paid: Array) -> bool:
	return paid[0] == DrlRules.CLASS


## `a` sits on the hot seat and has answered `answered` questions; the next one is asked.
func _play_to(a: Driver.Person, answered: int) -> void:
	var lesson := _lesson()
	var wire := a.net().room.classroom
	wire.act(lesson.run_id, lesson.number, ClassRules.Action.JOIN, 0)
	await driver.until(func() -> bool: return lesson.phase == ClassSession.Phase.INTRO)
	for number in range(1, answered + 2):
		driver.class_ms = lesson.deadline
		await driver.until(func() -> bool: return lesson.phase == ClassSession.Phase.QUESTION and lesson.number == number)
		if number > answered:
			return
		wire.act(lesson.run_id, number, ClassRules.Action.LOCK, lesson.current_question().answer)
		await driver.until(func() -> bool: return lesson.phase == ClassSession.Phase.LOCKED)
		driver.class_ms = lesson.deadline
		await driver.until(func() -> bool: return lesson.phase == ClassSession.Phase.REVEAL)


func _test_classroom(a: Driver.Person, b: Driver.Person) -> void:
	for person: Driver.Person in [a, b]:
		await driver.go(person, CLASSROOM, PLACES.seats[9])
		person.net().room.classroom.request_state()
	check(await driver.until(func() -> bool: return _lesson() != null), "classroom: open")
	for exit: String in ["stand", "level", "room", "logout", "deletion", "back", "takeover", "drop"]:
		var name := "classroom, %s" % exit
		driver.now += 86400
		check(await _sit(a, 9) and await _sit(b, 10), "%s: both sit down" % name)
		await _play_to(a, 6)
		var lesson := _lesson()
		check(lesson.host == a.peer() and lesson.number == 7, "%s: the seventh question is asked" % name)
		b.net().room.classroom.act(lesson.run_id, lesson.number, ClassRules.Action.JOIN, 0)
		await driver.until(func() -> bool: return lesson._queue.has(b.peer()))
		var rows := driver.last_id("scores")
		var ledger := driver.last_id("drl_events")
		var peer := a.peer()
		var account := a.account
		match exit:
			"stand":
				a.net().room.classroom.stand()
			"level":
				await driver.go(a, &"level_toa_a", Rounds.AT_PIANO)
			"room":
				await driver.change_room(a)
			"logout":
				a.net().logout_everywhere()
			"deletion":
				a.net().delete_account()
			"back", "takeover":
				if exit == "back":
					await driver.drop(a)
					driver.class_ms += 5000
				await driver.connect_again(a)
				await driver.go(a, CLASSROOM, PLACES.seats[9] + PLACES.stand_offset)
				a.net().room.classroom.request_state()
				check(await driver.until(func() -> bool: return lesson.host == a.peer()), "%s: the hot seat is given back" % name)
				check(lesson.phase == ClassSession.Phase.QUESTION and lesson.number == 7, "%s: at the same question" % name)
				a.net().room.classroom.act(lesson.run_id, 7, ClassRules.Action.STOP, 0)
				await driver.until(func() -> bool: return lesson.phase == ClassSession.Phase.RESULT)
			"drop":
				await driver.drop(a)
				check(lesson.host == peer, "%s: the seat is held" % name)
				driver.class_ms = lesson.deadline  # 20 seconds: the question runs out, the lesson ends as for anyone
				await driver.until(func() -> bool: return lesson.phase == ClassSession.Phase.REVEAL)
				driver.class_ms = lesson.deadline
				await driver.until(func() -> bool: return lesson.phase == ClassSession.Phase.RESULT)
		if exit in ["back", "takeover", "drop"]:
			var saved := driver.scores_after(rows)
			check(saved.size() == 1 and int(saved[0].player_id) == account, "%s: the lesson that ended is saved once, for its player (%s)" % [name, saved])
			driver.class_ms = maxi(lesson.deadline, driver.class_ms + 30000)
			await driver.until(func() -> bool: return lesson.phase == ClassSession.Phase.LOBBY)
		else:
			check(await driver.until(func() -> bool: return lesson.phase == ClassSession.Phase.LOBBY), "%s: the lesson is over" % name)
			check(driver.scores_after(rows).is_empty() and driver.paid_after(ledger, a.account).filter(_is_lesson).is_empty(), "%s: a lesson given up is not saved or paid" % name)
		check(await driver.until(func() -> bool: return lesson.seat_of(peer) < 0 or a.peer() == peer or exit == "takeover"), "%s: its chair is free" % name)
		# The one who waited is next.
		check(lesson.host == 0 and lesson._queue == ([b.peer()] as Array[int]), "%s: the one who waited is next" % name)
		b.net().room.classroom.act(lesson.run_id, lesson.number, ClassRules.Action.JOIN, 0)
		check(await driver.until(func() -> bool: return lesson.host == b.peer()), "%s: and plays" % name)
		if exit in ["logout", "deletion", "drop"]:
			await driver.gone(peer)
			check(await driver.connect_again(a), "%s: back" % name)
		elif exit == "room":
			await driver.change_room(a, RoomRules.PUBLIC_CODE)
		for person: Driver.Person in [a, b]:
			person.net().room.classroom.stand()
		await driver.until(func() -> bool: return driver.leftovers([a, b]).is_empty())
		check_eq(driver.leftovers([a, b]), PackedStringArray(), "%s: no chair is held" % name)
		_check_database(name)


# --- the server stops while all five sports are played (a restart; the spec names no loser for it) ---

func _test_server_stop() -> void:
	_remove_db()
	driver = Driver.new(self, MONDAY_NOON, DB)
	var people: Array[Driver.Person] = []
	var lives: Array[Driver.Live] = []
	if not await _start_all(people, lives):
		driver.close()  # start() has said which one failed
		return
	# One of them is over before the stop: its result has to outlive it.
	await driver.win(lives[0], 1, 3)
	await driver.until(func() -> bool: return people[0].results.size() == 1 and people[1].results.size() == 1)
	var saved := driver.matches_after(0)
	var elo := driver.server.accounts.rating(people[1].account, EloRules.GAME_ID, 1200)
	check(saved.size() == 1 and elo > 1200 and driver.server.match_hub.playing() == 4, "Stop: one match is over, four are played")
	driver.server.stop()
	driver.close()
	await ticks(4)

	driver = Driver.new(self, MONDAY_NOON + 60, DB)
	_check_database("Stop")
	check_eq(driver.matches_after(0), saved, "Stop: the finished match is there, whole")
	check_eq(driver.server.accounts.rating(people[1].account, EloRules.GAME_ID, 1200), elo, "Stop: and its Elo")
	var accounts := people.map(func(person: Driver.Person) -> int: return person.account)
	people.clear()
	lives.clear()
	check(await _start_all(people, lives), "Stop: after the restart the same people play again at the same places")
	check_eq(people.map(func(person: Driver.Person) -> int: return person.account), accounts, "Stop: with the same accounts")
	driver.close()
	await ticks(2)
	_remove_db()


## Two people for each sport, playing.
func _start_all(people: Array[Driver.Person], lives: Array[Driver.Live]) -> bool:
	var letters := "ABCDEFGHIJ"
	for sport: String in Driver.SPORTS:
		var pair: Array[Driver.Person] = []
		for seat in 2:
			pair.append(await driver.enter("Bạn %s" % letters[people.size() + seat]))
			await driver.go_to_court(pair[seat], sport)
		people.append_array(pair)
		lives.append(await driver.start(sport, pair[0], pair[1], "local" if sport in Driver.LOBBY_ONLY else "court"))
	return not lives.has(null)


func _remove_db() -> void:
	for suffix: String in ["", "-wal", "-shm"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DB + suffix))


# --- the last one leaves a private room ---

## The room closes at once; what the client sent to it in the meantime (its position, up to twenty times a second) must not be
## an error of the server. A script error of this process would fail the suite, so another one shows it.
func _test_closing_room() -> void:
	var output: Array = []
	OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script",
			(get_script() as Script).resource_path, "--", CLOSING_ROOM], output, true)
	var said := "".join(output)
	check(said.contains("The room is closed"), "Closing room: the other process got there (%s)" % said.right(300))
	# The other process prints one FAIL line for each error nobody declared. TB-16 excuses its own and no other.
	var failed := Array(said.split("\n")).filter(func(line: String) -> bool: return line.contains("FAIL: "))
	var others := failed.filter(func(line: String) -> bool: return not line.contains("'is_server' on a null value. (net_room.gd:"))
	check(others.is_empty() and said.contains(suite_name() + ": "), "Closing room: the other process ran to its end without another failure (%s)" % [
			"\n".join(others) if not others.is_empty() else said.right(300)])
	known_bug("TB-16", failed.size() == others.size(), "a position sent to a private room that closes is a script error of the server (NetRoom._submit_position)")


func _leave_a_closing_room() -> void:
	driver = Driver.new(self, MONDAY_NOON)
	var a := await driver.enter("Minh Khoa", "")
	var code := a.net().room_code
	# One position is in before, as in any room a player stood in.
	a.client.player.position += Vector2(4, 0)
	var stood := driver.node_of(a).net_position
	await driver.until(func() -> bool: return driver.node_of(a).net_position != stood)
	a.net().join(a.name, RoomRules.PUBLIC_CODE)
	a.net().room.send_position(Vector2(10, 10), RemotePlayer.now())
	if await driver.until(func() -> bool: return driver.server.lobby.room(code) == null and a.net().room_code == RoomRules.PUBLIC_CODE):
		print("The room is closed")
	driver.close()
	await ticks(2)
