extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/minigame_outcomes_test.gd
## Every minigame with a real server and real clients, one table of rules for all: a round or match played to its end
## leaves exactly one row (scores, or matches with one match_players row per player), pays exactly the ĐRL of
## PROGRESSION.md 2.1 and 2.2 (with the friend's +20 %), moves the daily challenge of its game and no other, tells each
## player its result once, frees the court or the chair, lets the same players start again, and pays nothing for a
## finish that is sent twice, forged or sent after the end. The points of a match are saved as they were played. After
## every game the whole database is consistent (support/minigame_database.gd, whose rules are each broken once here).
## Games: Ném bóng, the five games against the computer, piano (alone and as a duet) and the classroom; between people
## basketball, badminton, pool, football and table tennis, at the court, ranked and by private code. The last moment of a
## match between people is staged (support/minigame_driver.gd, win); its own rules decide it.

const Driver := preload("res://tests/support/minigame_driver.gd")
const Rounds := preload("res://tests/support/minigame_rounds.gd")
const Database := preload("res://tests/support/minigame_database.gd")
const CLASSROOM := &"level_toa_c_classroom"
const PLACES: ClassroomPlaces = preload("res://data/minigames/classroom/classroom_places.tres")
## Monday 2026-11-16 12:00 in Vietnam; no season's event runs in the weeks after it.
const MONDAY_NOON := 1794762000 + 12 * 3600
const WIN := 3
const LOSS := 2
const DAILY := 5
## The matches between people: sport, how it is started, whether it is rated.
const MATCHES := [
	["basketball", "court", true], ["badminton", "court", false], ["pool", "court", false],
	["football", "local", false], ["pingpong", "local", false],
	["badminton", "ranked", true], ["pool", "ranked", true], ["football", "ranked", true], ["pingpong", "ranked", true],
	["basketball", "private", false],
]

var driver: Driver


func run_tests() -> void:
	_test_database_rules()
	driver = Driver.new(self, MONDAY_NOON)
	var a := await driver.enter("Minh Khoa")
	var b := await driver.enter("Bảo Ngọc")
	if failures > 0:
		driver.close()
		return
	for game: String in Rounds.ROUNDS:
		await _test_round(game, a)
	await _test_classroom(a, b)
	await _test_duet(a, b)
	for row: Array in MATCHES:
		await _test_match(row[0], row[1], row[2], a, b)
	await _test_draw(a, b)
	await _test_friends(a, b)
	driver.close()
	await ticks(2)


# --- the rules themselves ---

## Each rule of minigame_database.gd, broken by hand in a database of its own.
func _test_database_rules() -> void:
	var rules := {
		"orphan in scores": "INSERT INTO scores (player_id, game, score, created_at) VALUES (99, 'x', 1, 1)",
		"has 1 players in 1 seats": "DELETE FROM match_players WHERE player_id = 2",
		"left and won": "UPDATE match_players SET left = 1 WHERE player_id = 1",
		"is unrated but moved": "UPDATE matches SET rated = 0",
		"rating points": "UPDATE match_players SET rating_after = 1300 WHERE player_id = 1",
		"the last rated match says": "UPDATE ratings SET rating = 1300 WHERE player_id = 1",
		"the matches say otherwise": "UPDATE ratings SET wins = 2 WHERE player_id = 1",
		"the ledger adds up": "UPDATE players SET drl_total = 9 WHERE id = 1",
		"minigame ĐRL on day": "UPDATE drl_events SET amount = 23",
		"which it did not play": "UPDATE drl_events SET ref = 'match:7'",
		"deleted player": "UPDATE players SET google_sub = 'deleted:1' WHERE id = 1",
	}
	for line: String in rules:
		var store := AccountStore.new()
		store.open(AccountStore.MEMORY)
		for name: String in ["An", "Bình"]:
			store.find_or_create("dev:" + name, name)
		var players: Array[Dictionary] = []
		for seat in 2:
			players.append({"player_id": seat + 1, "team": seat, "seat": seat, "left": false, "rating_before": 1200,
					"rating_after": 1216 - 32 * seat, "won": seat == 0})
		store.record_match({"game": "pool", "mode": "friend_1v1", "room": "UIT", "court": "x", "score_a": 8, "score_b": 1,
				"winner": 0, "rated": true, "started_at": 1, "ended_at": 2}, players)
		store.add_drl_event(1, DrlRules.MINIGAME, "match:1", 3, 1, 2)
		check_eq(Database.problems(store), PackedStringArray(), "(a good database before \"%s\")" % line)
		store._exec(rules[line])
		check("\n".join(Database.problems(store)).contains(line), "The database check sees: %s (%s)" % [line, Database.problems(store)])
		store.close()


func _check_database(what: String) -> void:
	check_eq(Database.problems(driver.server.accounts), PackedStringArray(), "%s: the database is consistent" % what)


# --- rounds against the computer, Ném bóng, piano ---

## Noon of the next day whose challenges have one of `game` (`with`), or none of it.
func _next_day(game: String, with: bool) -> DailyChallenge:
	for ahead in 40:
		driver.now += 86400
		var day := driver.now
		var found: DailyChallenge = null
		for challenge in driver.server.daily.picked(DailyRules.day_of(day), driver.server.daily.active_event(day)):
			if challenge.game == game:
				found = challenge
		if with == (found != null):
			return found
	check(false, "A day %s a challenge of %s comes" % ["with" if with else "without", game])
	return null


func _test_round(game: String, a: Driver.Person) -> void:
	var server := driver.server
	var challenge := _next_day(game, true)
	var rows := driver.last_id("scores")
	var ledger := driver.last_id("drl_events")
	var day := DailyRules.day_of(driver.now)

	# A win (or a record) on a day that asks for it.
	check(await driver.open_round(a, game), "%s: a round opens at its place" % game)
	await driver.play_round(a, game, true)
	var sent := Rounds.summary(game, true)
	var answer := await driver.finish_round(a, game, sent)
	check(answer.get("saved", false) and str(answer.get("game")) == game and answer.get("new_record", false),
			"%s: the first round is saved and a record (%s)" % [game, answer])
	var saved := driver.scores_after(rows)
	check_eq(saved.size(), 1, "%s: one row" % game)
	if saved.is_empty():
		return
	check(int(saved[0].player_id) == a.account and str(saved[0].game) == game and int(saved[0].score) == Rounds.score_of(game, sent)
			and str(saved[0].song_id) == str(Rounds.ROUNDS[game].variant), "%s: of the player, with the score sent (%s)" % [game, saved[0]])
	check_eq(driver.paid_after(ledger, a.account), [[DrlRules.MINIGAME, "round:%d" % int(saved[0].id), WIN],
			[DrlRules.DAILY, "%d:%s" % [day, challenge.challenge_id], DAILY]], "%s: +%d for the round and the day's challenge" % [game, WIN])
	var state := server.daily.state(a.account, driver.now)
	check_eq(int(state.done), 1, "%s: only its own challenge is done" % game)

	# The same finish again, a better one without a round, and a round of another game: nothing more.
	var again := await driver.finish_round(a, game, sent)
	check_eq(again, answer, "%s: the same summary sent again gets the same answer" % game)
	var forged := sent.duplicate(true)
	forged["stats"] = {"forged": 1}
	forged["seconds"] = 62
	var refused := await driver.finish_round(a, game, forged)
	check(not refused.get("saved", true) and int(refused.get("reason", -1)) == ServerScores.Refusal.NO_ROUND,
			"%s: another summary without a round is refused" % game)
	check(driver.scores_after(rows).size() == 1 and driver.paid_after(ledger, a.account).size() == 2, "%s: neither is saved or paid" % game)

	# Another day, whose challenges do not ask for this game: a poor round.
	_next_day(game, false)
	ledger = driver.last_id("drl_events")
	check(await driver.open_round(a, game), "%s: the same player starts again" % game)
	await driver.play_round(a, game, false)
	answer = await driver.finish_round(a, game, Rounds.summary(game, false))
	check(answer.get("saved", false) and not answer.get("new_record", true), "%s: a poor round is saved, no record (%s)" % [game, answer])
	saved = driver.scores_after(rows)
	check_eq(saved.size(), 2, "%s: one more row" % game)
	check_eq(driver.paid_after(ledger, a.account), [[DrlRules.MINIGAME, "round:%d" % int(saved.back().id), LOSS]],
			"%s: +%d and no challenge" % [game, LOSS])
	check_eq(int(server.daily.state(a.account, driver.now).done), 0, "%s: no challenge of another game moved" % game)

	# The best score once more is no record: +3 only where the round is also a match won. Its seconds tell this summary from
	# the first one, which would only get its old answer back.
	ledger = driver.last_id("drl_events")
	check(await driver.open_round(a, game), "%s: a round for the best score once more" % game)
	await driver.play_round(a, game, true)
	answer = await driver.finish_round(a, game, sent.merged({"seconds": 63}, true))
	check(answer.get("saved", false) and not answer.get("new_record", true), "%s: the best score again is saved, no record (%s)" % [game, answer])
	saved = driver.scores_after(rows)
	check_eq(driver.paid_after(ledger, a.account), [[DrlRules.MINIGAME, "round:%d" % int(saved.back().id), WIN if Rounds.ROUNDS[game].has("good") else LOSS]],
			"%s: and pays no record" % game)

	# A summary the rules refuse ends its round: a good one after it is too late.
	var before := [driver.last_id("scores"), driver.last_id("drl_events")]
	check(await driver.open_round(a, game), "%s: a round for a refused summary" % game)
	await driver.play_round(a, game, true)
	refused = await driver.finish_round(a, game, {"score": "x"})
	check(not refused.get("saved", true) and int(refused.get("reason", -1)) == ServerScores.Refusal.IMPOSSIBLE, "%s: an impossible summary is refused (%s)" % [game, refused])
	refused = await driver.finish_round(a, game, sent.merged({"seconds": 64}, true))
	check(not refused.get("saved", true) and int(refused.get("reason", -1)) == ServerScores.Refusal.NO_ROUND, "%s: and ends the round (%s)" % [game, refused])
	check_eq([driver.last_id("scores"), driver.last_id("drl_events")], before, "%s: neither of the two is saved or paid" % game)
	check_eq(driver.leftovers([a]), PackedStringArray(), "%s: nothing is kept" % game)
	_check_database(game)


# --- the classroom ---

func _sit(person: Driver.Person, seat: int) -> bool:
	await driver.go(person, CLASSROOM, PLACES.seats[seat] + PLACES.stand_offset)
	person.net().room.classroom.sit(seat)
	return await driver.until(func() -> bool:
		var classroom := driver.server.classroom.session(RoomRules.PUBLIC_CODE)
		return classroom != null and classroom.seat_of(person.peer()) == seat)


## `person` takes the hot seat and answers all fifteen right.
func _win_lesson(person: Driver.Person) -> bool:
	var classroom := driver.server.classroom.session(RoomRules.PUBLIC_CODE)
	var wire := person.net().room.classroom
	wire.act(classroom.run_id, classroom.number, ClassRules.Action.JOIN, 0)
	if not await driver.until(func() -> bool: return classroom.phase == ClassSession.Phase.INTRO):
		return false
	for number in range(1, 16):
		driver.class_ms = classroom.deadline
		if not await driver.until(func() -> bool: return classroom.phase == ClassSession.Phase.QUESTION and classroom.number == number):
			return false
		wire.act(classroom.run_id, number, ClassRules.Action.LOCK, classroom.current_question().answer)
		if not await driver.until(func() -> bool: return classroom.phase == ClassSession.Phase.LOCKED):
			return false
		driver.class_ms = classroom.deadline
		if not await driver.until(func() -> bool: return classroom.phase == ClassSession.Phase.REVEAL):
			return false
	driver.class_ms = classroom.deadline
	return await driver.until(func() -> bool: return classroom.phase == ClassSession.Phase.RESULT)


func _test_classroom(a: Driver.Person, b: Driver.Person) -> void:
	var game := ClassRules.GAME_ID
	var challenge := _next_day(game, true)
	check(await _sit(a, 9) and await _sit(b, 10), "classroom: two players sit down")
	var rows := driver.last_id("scores")
	var ledger := driver.last_id("drl_events")
	var heard_a := record(a.net().room.classroom.received)
	var heard_b := record(b.net().room.classroom.received)
	check(await _win_lesson(a), "classroom: fifteen right answers reach the result")
	await ticks(5)
	var saved := driver.scores_after(rows)
	check(saved.size() == 1 and int(saved[0].player_id) == a.account and int(saved[0].score) == 1000000
			and str(saved[0].song_id) == ClassRules.VARIANT, "classroom: one row, the contestant's million (%s)" % [saved])
	if saved.is_empty():
		return
	check_eq(driver.paid_after(ledger, a.account), [[DrlRules.CLASS, "lesson:%d" % int(saved[0].id), 8],
			[DrlRules.DAILY, "%d:%s" % [DailyRules.day_of(driver.now), challenge.challenge_id], DAILY]], "classroom: +8 for step 15 and the day's challenge")
	check_eq(driver.paid_after(ledger, b.account), [], "classroom: the audience gets nothing")
	var results := func(heard: Array) -> Array: return heard.filter(func(call: Array) -> bool:
		return call[0] == &"state" and call[1].phase == "result").map(func(call: Array) -> Dictionary: return call[1].result)
	var told_a: Array = results.call(heard_a)
	var told_b: Array = results.call(heard_b)
	check(told_a.size() == 1 and told_a[0].saved and int(told_a[0].score) == 1000000, "classroom: the contestant hears the result once, saved")
	check(told_b.size() == 1 and int(told_b[0].score) == 1000000 and not told_b[0].has("saved"), "classroom: the audience hears the score once, not the record")

	# A forged answer after the end, and a finish for a game only the server scores.
	var classroom := driver.server.classroom.session(RoomRules.PUBLIC_CODE)
	a.net().room.classroom.act(classroom.run_id, 15, ClassRules.Action.LOCK, 0)
	a.net().room.classroom.act(classroom.run_id, 15, ClassRules.Action.STOP, 0)
	var refused := await driver.finish_round(a, game, {"score": 1000000, "correct": 15})
	check(not refused.get("saved", true), "classroom: a client cannot send a lesson's result")
	check(driver.scores_after(rows).size() == 1 and driver.paid_after(ledger, a.account).size() == 2, "classroom: nothing more is saved or paid")

	# The next contestant, then the chairs are free again.
	b.net().room.classroom.act(classroom.run_id, 15, ClassRules.Action.JOIN, 0)
	await driver.until(func() -> bool: return classroom._queue.has(b.peer()))
	driver.class_ms = classroom.deadline
	await driver.until(func() -> bool: return classroom.phase == ClassSession.Phase.LOBBY)
	check(await _win_lesson(b), "classroom: the one who waited plays next")
	check(driver.scores_after(rows).size() == 2 and int(driver.scores_after(rows)[1].player_id) == b.account, "classroom: with a row of its own")
	for person: Driver.Person in [a, b]:
		person.net().room.classroom.stand()
	await driver.until(func() -> bool: return driver.leftovers([a, b]).is_empty())
	check_eq(driver.leftovers([a, b]), PackedStringArray(), "classroom: both chairs are free")
	check_eq(classroom.phase, ClassSession.Phase.LOBBY, "classroom: and the hot seat")
	_check_database(game)


# --- the duet, which is not scored (PIANO.md) ---

func _test_duet(a: Driver.Person, b: Driver.Person) -> void:
	for person: Driver.Person in [a, b]:
		await driver.go(person, &"level_toa_a", Rounds.AT_PIANO)
	var before := [driver.last_id("scores"), driver.last_id("matches"), driver.last_id("drl_events")]
	var duet := driver.server.piano_duet
	for again in 2:
		var told_a := record(a.net().piano_duet_received)
		var told_b := record(b.net().piano_duet_received)
		a.net().send_piano_duet(PianoDuet.Ask.OPEN, Rounds.KEY)
		check(await driver.until(func() -> bool: return duet.is_waiting(a.peer())), "duet %d: one waits at the piano" % again)
		b.net().send_piano_duet(PianoDuet.Ask.JOIN)
		check(await driver.until(func() -> bool: return duet.partner_of(a.peer()) == b.peer()), "duet %d: the other joins" % again)
		await driver.until(func() -> bool: return not _told(told_a).is_empty() and not _told(told_b).is_empty())
		check(_told(told_a) == [PianoDuet.Tell.FIRST] and _told(told_b) == [PianoDuet.Tell.SECOND],
				"duet %d: each is told its part (%s, %s)" % [again, _told(told_a), _told(told_b)])
		for person: Driver.Person in [a, b]:
			person.net().send_piano_duet(PianoDuet.Ask.DONE)
		check(await driver.until(func() -> bool: return driver.leftovers([a, b]).is_empty()), "duet %d: both parts over, nothing is kept (%s)" % [again, driver.leftovers([a, b])])
	var refused := await driver.finish_round(a, PianoRules.GAME_ID, Rounds.summary(PianoRules.GAME_ID, true))
	check(not refused.get("saved", true), "duet: it cannot be sent as a scored play")
	check_eq([driver.last_id("scores"), driver.last_id("matches"), driver.last_id("drl_events")], before, "duet: no row and no ĐRL")
	_check_database("duet")


## The parts told in `heard`, without the offers and waits around them.
func _told(heard: Array) -> Array:
	return heard.map(func(call: Array) -> int: return call[0]).filter(func(what: int) -> bool:
		return what in [PianoDuet.Tell.FIRST, PianoDuet.Tell.SECOND])


# --- matches between people ---

func _test_match(sport: String, how: String, rated: bool, a: Driver.Person, b: Driver.Person) -> void:
	var name := "%s (%s)" % [sport, how]
	var server := driver.server
	driver.now += 2 * 86400  # its own ĐRL cap and no earlier meeting of the two (SEC-L5)
	for person: Driver.Person in [a, b]:
		await driver.go_to_court(person, sport)
	for seat in 2:
		# Seat 0 wins, then the same two again and seat 1 wins.
		var since := driver.last_id("matches")
		var ledger := driver.last_id("drl_events")
		var told := [a.results.size(), b.results.size()]
		var game: String = Driver.SPORTS[sport].game
		var elo := [server.accounts.rating(a.account, game, 1200), server.accounts.rating(b.account, game, 1200)]
		var live := await driver.start(sport, a, b, how)
		if live == null:
			return
		driver.now += 90
		var loser := 3 + seat
		await driver.win(live, seat, loser)
		check(await driver.until(func() -> bool: return a.results.size() > told[0] and b.results.size() > told[1]), "%s: both get the result" % name)
		_check_match(name, driver.matches_after(since), live, seat, elo, loser)
		for index in 2:
			var person: Driver.Person = [a, b][index]
			var saved := driver.matches_after(since)
			var points := WIN if index == seat else LOSS
			check_eq(driver.paid_after(ledger, person.account), [[DrlRules.MINIGAME, "match:%d" % int(saved[0].id), points]] if not saved.is_empty() else [],
					"%s: seat %d gets +%d, once" % [name, index, points])
			if person.results.size() > told[index]:
				var result: Dictionary = person.results.back()
				check(int(result.winner) == seat and int(result.my_team) == index and result.saved and bool(result.get("rated", false)) == rated
						and str(result.wire) == Driver.SPORTS[sport].wire, "%s: seat %d hears who won, that it is saved, and whether it counts for Elo" % [name, index])
				if not saved.is_empty():
					check_eq([int(result.score[0]), int(result.score[1])], [int(saved[0].score_a), int(saved[0].score_b)], "%s: seat %d hears the score that is saved" % [name, index])
				if rated:
					check(int(result.elo_before) == elo[index] and int(result.elo_after) == server.accounts.rating(person.account, game, 1200),
							"%s: seat %d hears its Elo before and after" % [name, index])
		# What a client may still send for a match that is over.
		await _send_after_the_end(sport, a, b)
		check(a.results.size() == told[0] + 1 and b.results.size() == told[1] + 1, "%s: the result came once" % name)
		check(driver.matches_after(since).size() == 1 and driver.last_id("drl_events") == ledger + 2, "%s: no message after the end saves or pays again" % name)
		await driver.leave_result(live)
		check_eq(driver.leftovers([a, b]), PackedStringArray(), "%s: the court and both seats are free" % name)
	_check_database(name)


## One match row of the two people, its winner, score, room and court, and the Elo of a rated one. `loser` is the score
## that was staged for the other side (Driver.win).
func _check_match(name: String, saved: Array[Dictionary], live: Driver.Live, winner: int, elo: Array, loser: int) -> void:
	check_eq(saved.size(), 1, "%s: one match is saved" % name)
	if saved.size() != 1:
		return
	var row := saved[0]
	check(str(row.game) == Driver.SPORTS[live.sport].game and str(row.mode) == "friend_1v1" and str(row.room) == live.room
			and str(row.court) == String(live.court) and int(row.winner) == winner and bool(row.rated) == live.rated
			and int(row.ended_at) - int(row.started_at) == 90, "%s: with its game, room, court, winner and time (%s)" % [name, row])
	var score := [int(row.score_a), int(row.score_b)]
	if live.sport == "pool":  # its score comes from the balls potted, so only what both are told says what it should be
		check(score[winner] > score[1 - winner], "%s: the winner has more points" % name)
	else:
		var played := [loser, loser]
		played[winner] = loser + 1 if live.sport == "football" else 11
		check_eq(score, played, "%s: with the points that were played" % name)
	check_eq(row.players.map(func(player: Dictionary) -> Array: return [int(player.player_id), int(player.team), int(player.left)]),
			[[live.people[0].account, 0, 0], [live.people[1].account, 1, 0]], "%s: one row per player, nobody left" % name)
	for player: Dictionary in row.players:
		var seat := int(player.seat)
		check_eq(int(player.rating_before), elo[seat] if live.rated or live.table != null or live.sport == "basketball" else 0, "%s: seat %d's rating before" % [name, seat])
		var moved := int(player.rating_after) - int(player.rating_before)
		check(moved > 0 if live.rated and seat == winner else moved < 0 if live.rated else moved == 0, "%s: seat %d's Elo moves by %d" % [name, seat, moved])


func _send_after_the_end(sport: String, a: Driver.Person, b: Driver.Person) -> void:
	for person: Driver.Person in [a, b]:
		if sport != "pingpong":
			var wire := driver.wire(person, sport)
			wire.start()
			wire.send_input(1, 0, PackedInt32Array([1]))
			if sport != "football":
				wire.leave()
		person.lobby().request(NetMatchLobby.Action.START)
		person.lobby().move(1, 1, 1, 0)
		var refused := await driver.finish_round(person, Driver.SPORTS[sport].game, {"winner": 0, "my_team": 0, "score": [11, 0]})
		check(not refused.get("saved", true), "%s: %s cannot send the match's result itself" % [sport, person.name])


## HEAD_FOOTBALL.md: a ranked draw is half a win for each side in the formula, and neither a win nor a loss.
func _test_draw(a: Driver.Person, b: Driver.Person) -> void:
	driver.now += 2 * 86400
	for person: Driver.Person in [a, b]:
		await driver.go_to_court(person, "football")
	var accounts := driver.server.accounts
	var before := [accounts.rating_row(a.account, "football", 1200), accounts.rating_row(b.account, "football", 1200)]
	var since := driver.last_id("matches")
	var ledger := driver.last_id("drl_events")
	var live := await driver.start("football", a, b, "ranked")
	if live == null:
		return
	await driver.until(func() -> bool: return driver._in_play(live))
	live.play.sim.score[0] = 2
	live.play.sim.score[1] = 2
	live.play.sim.ticks_left = 1
	check(await driver.until(func() -> bool: return driver.matches_after(since).size() == 1), "football: a draw is saved")
	var drawn := driver.matches_after(since)[0]
	check_eq([int(drawn.winner), int(drawn.score_a), int(drawn.score_b)], [-1, 2, 2], "football: with no winner, 2:2")
	for index in 2:
		var person: Driver.Person = [a, b][index]
		var after := accounts.rating_row(person.account, "football", 1200)
		check(int(after.wins) == int(before[index].wins) and int(after.losses) == int(before[index].losses), "football: a draw is neither a win nor a loss")
		check_eq(int(after.rating) - int(before[index].rating), EloRules.delta(before[index].rating, before[1 - index].rating, 0.5, 32), "football: and half a win in the formula")
		check_eq(driver.paid_after(ledger, person.account).map(func(row: Array) -> int: return row[2]), [LOSS], "football: +%d each" % LOSS)
	await driver.leave_result(live)
	_check_database("football draw")


## PROGRESSION.md 2.1: +20 %, rounded up, for a match with a friend; and the day's cap of 20.
func _test_friends(a: Driver.Person, b: Driver.Person) -> void:
	driver.now += 2 * 86400
	var accounts := driver.server.accounts
	for person: Driver.Person in [a, b]:
		await driver.go_to_court(person, "badminton")
	var amounts := func(person: Driver.Person, ledger: int) -> Array:
		return driver.paid_after(ledger, person.account).map(func(row: Array) -> int: return row[2])

	accounts.add_friend_request(a.account, b.account, driver.now)
	var ledger := driver.last_id("drl_events")
	if not await _play_badminton(a, b):
		return
	check_eq([amounts.call(a, ledger), amounts.call(b, ledger)], [[WIN], [LOSS]], "Friends: a request that is not accepted yet gives no bonus")

	accounts.accept_friend(a.account, b.account)
	driver.now += 86400  # a cap of its own
	ledger = driver.last_id("drl_events")
	for game in 6:
		if not await _play_badminton(a, b):
			return
	check_eq(amounts.call(a, ledger), [4, 4, 4, 4, 4], "Friends: the winner gets 3 × 1.2 rounded up until the day's 20, then nothing")
	check_eq(amounts.call(b, ledger), [3, 3, 3, 3, 3, 3], "Friends: the loser 2 × 1.2 rounded up")
	check_eq(driver.matches_after(0).back().players.size(), 2, "Friends: a match past the cap is saved all the same")
	_check_database("friends")


## `a` beats `b` at the court; false when the match did not start.
func _play_badminton(a: Driver.Person, b: Driver.Person) -> bool:
	var since := driver.last_id("matches")
	var live := await driver.start("badminton", a, b)
	if live == null:
		return false
	await driver.win(live, 0)
	await driver.until(func() -> bool: return driver.matches_after(since).size() == 1)
	return true
