extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/minigame_parallel_test.gd
## Eight matches at once on one real server, sixteen players in two rooms: all five sports, the same sport twice at two
## courts of a room, and the same court in both rooms. Nothing may cross: every snapshot a player gets is of its own
## match (each match carries a score of its own), inputs move only their own match, one who only watches sees the match
## it asked for, people standing by get nothing, and when all matches end in the same moment every result, row, Elo change
## and ĐRL belongs to its own two players. Then all of them start again at once.

const Driver := preload("res://tests/support/minigame_driver.gd")
const Database := preload("res://tests/support/minigame_database.gd")
## Monday 2026-11-16 12:00 in Vietnam.
const MONDAY_NOON := 1794762000 + 12 * 3600
## [first room or second, sport, how, court]
const MATCHES := [
	[0, "basketball", "court", 0], [0, "basketball", "court", 1], [0, "pool", "court", 0], [0, "football", "local", 0], [0, "badminton", "court", 0],
	[1, "basketball", "court", 0], [1, "pool", "ranked", 0], [1, "pingpong", "ranked", 0],
]

var driver: Driver
var lives: Array[Driver.Live] = []
var people: Array[Driver.Person] = []
var standing: Array[Driver.Person] = []
var watcher: Driver.Person


func run_tests() -> void:
	driver = Driver.new(self, MONDAY_NOON)
	await _start_all()
	if failures == 0:
		await _test_snapshots()
		await _test_inputs()
		await _test_results()
	driver.close()
	await ticks(2)


func _start_all() -> void:
	var letters := "ABCDEFGHIJKLMNOPQRS"
	var codes: Array[String] = [RoomRules.PUBLIC_CODE, ""]
	for index in 2:
		# One in each room stands at the basketball court, where a match is played.
		standing.append(await driver.enter("Khách %s" % letters[index], codes[index]))
		codes[index] = driver.server.room_of(standing[index].peer())
		await driver.go_to_court(standing[index], "basketball")
	watcher = await driver.enter("Người xem", codes[0])
	await driver.go_to_court(watcher, "basketball")
	for row: Array in MATCHES:
		var pair: Array[Driver.Person] = []
		for seat in 2:
			pair.append(await driver.enter("Bạn %s" % letters[people.size() + seat], codes[row[0]]))
			await driver.go_to_court(pair[seat], row[1], row[3])
		people.append_array(pair)
		lives.append(await driver.start(row[1], pair[0], pair[1], row[2], row[3]))
	check_eq(driver.server.match_hub.playing(), MATCHES.size(), "All matches are played at once")
	watcher.net().room.match.spectate(Driver.SPORTS.basketball.courts[1][0], true)
	check(await driver.until(func() -> bool: return watcher.starts.size() == 1), "The one who watches gets the match it asked for")
	for live in lives:
		check(await driver.until(func() -> bool: return driver._in_play(live)), "%s at %s is in play" % [live.sport, live.court])


# --- no snapshot crosses ---

## Gives match `index` a state no other has.
func _mark(index: int) -> void:
	var live := lives[index]
	var score := [1 + index % 3, 1 + index / 3]
	match live.sport:
		"basketball":
			live.play.sim.rules.score = PackedInt32Array(score)
		"badminton":
			live.play.sim.score = PackedInt32Array(score)
		"football", "pingpong":
			var own: Variant = live.play.sim.score if live.sport == "football" else live.play.game.score
			own[0] = score[0]
			own[1] = score[1]
		"pool":
			live.play.game.sim.potted[1 + index] = 1


## [the wire, the mark] of a snapshot a client got.
func _read(snapshot: Array) -> Array:
	var wire: String = snapshot[0]
	match wire:
		"match":
			var sim := MatchSim.new(preload("res://data/minigames/basketball/match.tres"), 1, 1)
			sim.restore(snapshot[1])
			return [wire, Array(sim.rules.score)]
		"badminton":
			var shuttle := BadmintonMatch.new()
			shuttle.restore(snapshot[1])
			return [wire, Array(shuttle.score)]
		"pool":
			var table := PoolMatch.new()
			table.restore(snapshot[1])
			return [wire, Array(table.sim.potted).find(1)]
		"football":
			var pitch := FootballMatch.new(FootballMatch.VariantMode.WOW, FootballMatch.Scenario.MATCH, false, true)
			FootballSnapshot.apply(pitch, snapshot[1])
			return [wire, Array(pitch.score)]
	return [wire, Array(snapshot[1].state[1])]


func _expected(index: int) -> Array:
	var live := lives[index]
	return [Driver.SPORTS[live.sport].wire, 1 + index if live.sport == "pool" else [1 + index % 3, 1 + index / 3]]


func _test_snapshots() -> void:
	for index in lives.size():
		_mark(index)
	await ticks(12)  # the snapshots from before the marks are in
	var all: Array[Driver.Person] = people + standing + ([watcher] as Array[Driver.Person])
	for person in all:
		person.snapshots.clear()
	await driver.until(func() -> bool: return (people + [watcher]).all(func(person: Driver.Person) -> bool: return person.snapshots.size() >= 10))
	for index in lives.size():
		for person in lives[index].people:
			var seen := {}
			for snapshot in person.snapshots:
				seen[_read(snapshot)] = true
			check(person.snapshots.size() >= 10 and seen.keys() == [_expected(index)], "%s at %s in %s: %s sees its own match alone (%s of %s)" % [
					lives[index].sport, lives[index].court, lives[index].room, person.name, seen.keys(), _expected(index)])
	var watched := {}
	for snapshot in watcher.snapshots:
		watched[_read(snapshot)] = true
	check_eq(watched.keys(), [_expected(1)], "The one who watches sees the second court's match alone")
	for person in standing:
		check(person.snapshots.is_empty() and person.starts.is_empty(), "%s stands by and gets nothing" % person.name)


# --- inputs ---

## The hosts of the three basketball matches: one runs right, one left, one stands. Both others try the first match.
func _test_inputs() -> void:
	var courts: Array[Driver.Live] = [lives[0], lives[1], lives[5]]
	await driver.until(func() -> bool: return courts.all(func(live: Driver.Live) -> bool: return live.play.sim.rules.phase == MatchRules.Phase.LIVE))
	var place := func(live: Driver.Live) -> float: return live.play.sim.athletes[0].pos.x
	var before := courts.map(place)
	var ways: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT]
	for step in 40:
		for index in 2:
			driver.wire(courts[index].people[0], "basketball").send_input(1 + step, courts[index].play.sim.tick, PackedInt32Array([Intent.make(ways[index]).encode()]))
		for person: Driver.Person in [standing[0], watcher, lives[2].people[0]]:
			driver.wire(person, "basketball").send_input(1 + step, 0, PackedInt32Array([Intent.make(Vector2.LEFT).encode()]))
		await ticks(1)
	var after := courts.map(place)
	check(after[0] > before[0] + 5.0, "The first host runs right (%.1f → %.1f)" % [before[0], after[0]])
	check(after[1] < before[1] - 5.0, "The second court's host runs left (%.1f → %.1f)" % [before[1], after[1]])
	check(absf(after[2] - before[2]) < 1.0, "The same court's host in the other room stands (%.1f → %.1f)" % [before[2], after[2]])
	var pool := lives[2].play.game as PoolMatch
	var other := lives[6].play.game as PoolMatch
	pool.sim.potted[1] = 0
	driver.wire(lives[2].people[0], "pool").send_input(1, 0, PoolWire.shoot(1, 0, PoolShot.make(Vector2.RIGHT, 0.3, Vector2.ZERO)))
	check(await driver.until(func() -> bool: return pool.shot_no == 1), "A shot is played at its table")
	check_eq(other.shot_no, 0, "And not at the same table of the other room")


# --- results ---

func _test_results() -> void:
	var elo := {}
	for live in lives:
		for person in live.people:
			elo[person.account] = driver.server.accounts.rating(person.account, Driver.SPORTS[live.sport].game, 1200)
	await driver.until(func() -> bool: return lives[2].play.game.phase != PoolMatch.Phase.MOVING)
	driver.now += 90
	for index in lives.size():
		await driver.win(lives[index], index % 2, 2)
	check(await driver.until(func() -> bool: return people.all(func(person: Driver.Person) -> bool: return not person.results.is_empty())), "Every player gets a result")
	await ticks(6)
	var saved := driver.matches_after(0)
	check_eq(saved.size(), lives.size(), "One saved match for each")
	var of_two := {}
	for row in saved:
		of_two[row.players.map(func(player: Dictionary) -> int: return int(player.player_id))] = row
	for index in lives.size():
		var live := lives[index]
		var name := "%s at %s in %s" % [live.sport, live.court, live.room]
		var row: Dictionary = of_two.get([live.people[0].account, live.people[1].account], {})
		check(not row.is_empty() and str(row.game) == Driver.SPORTS[live.sport].game and str(row.room) == live.room and str(row.court) == String(live.court)
				and int(row.winner) == index % 2 and bool(row.rated) == live.rated, "%s: its row has its own two players, place and winner (%s)" % [name, row])
		if row.is_empty():
			continue
		for seat in 2:
			var person := live.people[seat]
			var won := seat == index % 2
			check(person.results.size() == 1 and str(person.results[0].wire) == Driver.SPORTS[live.sport].wire and int(person.results[0].winner) == index % 2
					and int(person.results[0].my_team) == seat, "%s: %s hears its own result, once" % [name, person.name])
			check_eq(driver.paid_after(0, person.account), [[DrlRules.MINIGAME, "match:%d" % int(row.id), 3 if won else 2]], "%s: %s is paid for it" % [name, person.name])
			var ratings := driver.server.accounts._select("SELECT game, rating FROM ratings WHERE player_id = ?", [person.account])
			check_eq(ratings, [{"game": Driver.SPORTS[live.sport].game, "rating": elo[person.account] + (16 if won else -16)}] if live.rated else [],
					"%s: %s's Elo" % [name, person.name])
	for person in standing + ([watcher] as Array[Driver.Person]):
		check(driver.paid_after(0, person.account).is_empty() and person.results.size() == int(person == watcher), "%s played nothing and is paid nothing" % person.name)
	check(int(watcher.results[0].my_team) == -1 and int(watcher.results[0].winner) == 1, "The one who watched hears how the second court ended")
	check_eq(Database.problems(driver.server.accounts), PackedStringArray(), "The database is consistent")
	for live in lives:
		await driver.leave_result(live)
	check_eq(driver.leftovers(people + standing + ([watcher] as Array[Driver.Person])), PackedStringArray(), "Every court, table and seat is free")
	for index in lives.size():
		var live := lives[index]
		lives[index] = await driver.start(live.sport, live.people[0], live.people[1], MATCHES[index][2], MATCHES[index][3])
	check_eq(driver.server.match_hub.playing(), MATCHES.size(), "All of them play again")
