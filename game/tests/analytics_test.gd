extends SceneTreeTest
## godot --headless --path game --script res://tests/analytics_test.gd
## The numbers of the admin page (PD-128, docs/ANALYTICS.md): the days an account was online (ServerActivity: midnight,
## a connection that comes back, a database that refuses, a deleted account), schema 12 → 13 with the days filled in, each
## query of AnalyticsStore against numbers counted by hand or the slow way, the anonymous visits, and the server's health
## (samples, lines, alerts that begin and end, grouped errors without anything personal, planned and other starts).

const DB := "user://test_analytics_v12.db"
const DIR := "user://test_health"
## Monday 2026-11-16 09:00 in Vietnam.
const MORNING := 1794794400
const QUEST := "quest_orientation_day"

var _now := MORNING


func run_tests() -> void:
	_test_activity()
	_test_migration()
	_test_windows()
	_test_retention()
	_test_games_and_people()
	_test_journey()
	_test_visits()
	_test_alerts()
	_test_errors()
	_test_health()
	_clear()


func _clear() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DB))
	if DirAccess.dir_exists_absolute(DIR):
		for file in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR.path_join(file))
		DirAccess.remove_absolute(DIR)


func _store() -> AccountStore:
	var store := AccountStore.new()
	store.open(AccountStore.MEMORY)
	return store


## An account created on day `day`.
func _account(store: AccountStore, name: String, day: int) -> int:
	var id := int(store.find_or_create("t:" + name, name).id)
	store._exec("UPDATE players SET created_at = ? WHERE id = ?", [Time.get_datetime_string_from_unix_time(DailyRules.day_start(day) + 3600), id])
	return id


func _online(store: AccountStore, id: int, days: Array) -> void:
	store.add_player_days(days.map(func(day: int) -> Dictionary: return {"player_id": id, "day": day, "visits": 1, "minutes": 10, "last_at": DailyRules.day_start(day) + 600}))


func _days(store: AccountStore, id: int) -> Array:
	return store.read("SELECT day, visits, minutes FROM player_days WHERE player_id = ? ORDER BY day", [id])


func _activity(store: AccountStore) -> ServerActivity:
	var activity := ServerActivity.new(store)
	activity.clock = func() -> int: return _now
	return activity


func _test_activity() -> void:
	var store := _store()
	var a := int(store.find_or_create("t:a", "An").id)
	var b := int(store.find_or_create("t:b", "Ba").id)
	var today := DailyRules.day_of(MORNING)
	_now = MORNING
	var back := [0]
	var activity := _activity(store)
	activity.came_back = func() -> void: back[0] += 1
	activity.opened(1, a)
	check(activity.flush() and _days(store, a) == [{"day": today, "visits": 1, "minutes": 0}], "A login makes today a day of the account")
	_now += 610
	activity.closed(1)
	_now += 60
	activity.opened(2, a)
	_now += 300
	activity.closed(2)
	activity.flush()
	check_eq(_days(store, a), [{"day": today, "visits": 1, "minutes": 15}], "A connection that comes back goes on with the visit; the minute between is not counted")
	check(int(store.last_online(a, today)) % 60 == 0, "Only whole minutes are kept")
	check_eq(back[0], 1, "and is told of as a lost one")
	_now += ServerActivity.GAP_SECONDS
	activity.opened(3, a)
	_now += 50
	activity.closed(3, true)
	_now += 10
	activity.opened(4, a)
	activity.flush()
	check_eq(_days(store, a), [{"day": today, "visits": 2, "minutes": 16}], "After half an hour it is another visit, and what is left of a minute adds up")
	check_eq(back[0], 1, "A connection its client closed itself was not lost")
	for i in 5:
		activity.closed(4)
		activity.opened(4, a)
	check_eq(back[0], 2, "One account whose connection breaks again and again is told of once")
	# A new server that knows nothing yet: the last time comes from the database.
	activity.close_all()
	var next := _activity(store)
	_now += 60
	next.opened(1, a)
	next.flush()
	check_eq(_days(store, a)[0].visits, 2, "A restart of the server does not begin another visit")
	# Midnight, for a player who stays.
	_now = DailyRules.day_start(today + 1) - 100
	next.closed(1)
	next.opened(1, b)
	_now = DailyRules.day_start(today + 1) + 40
	next.flush()
	check_eq(_days(store, b), [{"day": today, "visits": 1, "minutes": 2}, {"day": today + 1, "visits": 0, "minutes": 0}],
			"A stay over midnight is split; its visit belongs to the first day, whose rest is rounded")
	next.flush()
	check_eq(_days(store, b)[0].minutes, 2, "Writing twice at one time adds nothing")
	_now += 20
	next.flush()
	check_eq(_days(store, b)[1].minutes, 1, "The first minute after midnight")
	# The database refuses.
	expect_error("SQL error: test")
	store._exec("CREATE TRIGGER busy BEFORE INSERT ON player_days BEGIN SELECT RAISE(ABORT, 'test'); END")
	_now += 60
	check(not next.flush() and _days(store, b)[1].minutes == 1, "What the database refuses is not lost")
	store._exec("DROP TRIGGER busy")
	_now += 60
	check(next.flush() and _days(store, b)[1].minutes == 3, "but written the next time, once")
	# The clock goes back a little.
	_now -= 30
	next.flush()
	_now += 30
	next.flush()
	check_eq(_days(store, b)[1].minutes, 3, "A clock set back counts nothing twice")
	# A deleted account.
	_now += 60
	next.forget(1)
	store.delete_account(b, _now)
	next.closed(1)
	next.close_all()
	check(_days(store, b).is_empty(), "Deleting the account deletes its days, and nothing is written after it")
	var cleanup := ServerCleanup.new(store)
	cleanup.run(DailyRules.day_start(today + ServerActivity.KEEP_DAYS - 1))
	check_eq(_days(store, a).size(), 1, "A day is kept %d days" % ServerActivity.KEEP_DAYS)
	cleanup.run(DailyRules.day_start(today + ServerActivity.KEEP_DAYS))
	check(_days(store, a).is_empty(), "and no longer")
	store.close()


func _test_migration() -> void:
	_clear()
	var store := AccountStore.new()
	store.open(DB)
	var day := DailyRules.day_of(MORNING)
	var a := _account(store, "a", day - 3)
	var gone := _account(store, "gone", day - 3)
	store.add_score(a, "piano", 1, 1.0, "", DailyRules.day_start(day) - 1, "song")
	store.add_score(a, "piano", 1, 1.0, "", DailyRules.day_start(day), "song")
	store.add_drl_event(a, "checkin", "", 5, day + 2, MORNING)
	store._exec("UPDATE players SET google_sub = 'deleted:%d' WHERE id = %d" % [gone, gone])
	store._exec("DROP TABLE player_days")
	store._exec("DELETE FROM meta WHERE key = 'activity_since'")
	store._exec("UPDATE meta SET value = '12' WHERE key = 'schema_version'")
	store.close()
	check(store.open(DB) and store.schema_version() == AccountStore.SCHEMA_VERSION, "A schema 12 file is migrated")
	check_eq(_days(store, a).map(func(row: Dictionary) -> int: return row.day), [day - 3, day - 1, day, day + 2], "with the days its accounts were created, played and earned ĐRL")
	check_eq(_days(store, a)[0].visits, 0, "whose visits are not known")
	check(_days(store, gone).is_empty(), "A deleted account has none")
	var since := store.meta_get(AccountStore.META_ACTIVITY)
	check_eq(int(since), DailyRules.day_of(int(Time.get_unix_time_from_system())) + 1, "The first whole day the server records itself is kept")
	check_eq(str(store.player(gone).created_at), "", "A deleted account loses the date it was created")
	var fresh := AccountStore.new()
	var path := ProjectSettings.globalize_path(DB) + ".new"
	fresh.open(path)
	check_eq(int(fresh.meta_get(AccountStore.META_ACTIVITY)), int(since) - 1, "A new database is recorded from its first day on")
	fresh.close()
	DirAccess.remove_absolute(path)
	# Back to the old server for a while, then forward again.
	store.meta_set(AccountStore.META_ACTIVITY, "5")
	store.add_score(a, "piano", 1, 1.0, "", DailyRules.day_start(day + 9), "song")
	store._exec("UPDATE meta SET value = '12' WHERE key = 'schema_version'")
	store.close()
	store.open(DB)
	check(_days(store, a).size() == 5 and store.meta_get(AccountStore.META_ACTIVITY) == "5", "After a rollback the days in between are filled in too")
	store.close()


## The rolling week and month against counting everybody for every day.
func _test_windows() -> void:
	var store := _store()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var first := 1000
	var last := 1040
	var online: Array = []
	for i in 40:
		var id := _account(store, "p%d" % i, first - 60)
		var days: Array = []
		for day in range(first - 40, last + 3):
			if rng.randf() < 0.02 + 0.01 * i:
				days.append(day)
		_online(store, id, days)
		online.append(days)
	var numbers := AnalyticsStore.new(store)
	var gaps: Array = numbers.gaps(first, last)
	for window: int in [1, 7, 30]:
		var wanted: Array[int] = []
		for day in range(first, last + 1):
			wanted.append(online.filter(func(days: Array) -> bool:
				return days.any(func(one: int) -> bool: return one <= day and one > day - window)).size())
		check_eq(AnalyticsStore.within(gaps, first, last, window), wanted, "People online within %d days, for each day" % window)
	var by_day := {}
	for row: Dictionary in numbers.days(first, last):
		by_day[int(row.day)] = [row.active, row.visits, row.minutes]
	var here: int = online.filter(func(days: Array) -> bool: return days.has(first)).size()
	check_eq(by_day.get(first), [here, here, here * 10], "A day's people, visits and time")
	var each: Array = numbers.days_each(first, last)
	check_eq(each.reduce(func(sum: int, row: Dictionary) -> int: return sum + row.days * row.people, 0),
			online.reduce(func(sum: int, days: Array) -> int: return sum + days.filter(func(day: int) -> bool: return day >= first and day <= last).size(), 0),
			"How many people came on how many days adds up")
	var time: Array = numbers.playtime(first, first)
	check_eq(time, [{"upto": 15, "people": here}], "Ten minutes belong to the group under 15")
	store.close()


func _test_retention() -> void:
	var store := _store()
	var a := _account(store, "a", 100)
	var b := _account(store, "b", 100)
	var c := _account(store, "c", 101)
	var gone := _account(store, "gone", 100)
	_online(store, a, [100, 101, 107, 130, 131])
	_online(store, b, [100, 102])
	_online(store, c, [101, 102])
	_online(store, gone, [100, 101])
	store.delete_account(gone, 1)
	var numbers := AnalyticsStore.new(store)
	check_eq(numbers.born(100, 101), [{"day": 100, "count": 2}, {"day": 101, "count": 1}, {"day": null, "count": 3}], "The accounts created on each day and in all, without a deleted one")
	var kept := {}
	for row: Dictionary in numbers.kept(100, 101):
		kept["%d+%d" % [row.born, row.after]] = row.count
	check_eq(kept, {"100+0": 2, "100+1": 1, "100+2": 1, "100+7": 1, "100+30": 1, "101+0": 1, "101+1": 1},
			"Who came back exactly so many days after the first, up to 30")
	check_eq(numbers.born(300, 301), [{"day": null, "count": 3}], "Days without a new account have no row")
	store.close()
	check_eq(numbers.born(100, 101), null, "A closed database answers null, not zero")


func _match(store: AccountStore, players: Array, left: Array, at: int, game: String = "pool") -> void:
	var seats: Array[Dictionary] = []
	for i in players.size():
		seats.append({"player_id": players[i], "team": i, "seat": 0, "left": left.has(players[i]), "rating_before": 0, "rating_after": 0})
	store.record_match({"game": game, "mode": "1v1", "room": "ABC234", "court": 0, "score_a": 1, "score_b": 0, "winner": 0, "rated": false,
			"started_at": at - 60, "ended_at": at}, seats)


func _test_games_and_people() -> void:
	var store := _store()
	var a := _account(store, "a", 100)
	var b := _account(store, "b", 100)
	var c := _account(store, "c", 100)
	for id: int in [a, b, c]:
		_online(store, id, [100, 101])
	var noon := DailyRules.day_start(100) + 12 * 3600
	store.add_score(a, "football_npc", 3, 0.0, JSON.stringify({"won": 1}), noon, "easy")
	store.add_score(a, "football_npc", 1, 0.0, JSON.stringify({"won": 0}), DailyRules.day_start(101), "easy")
	store.add_score(b, "football_npc", 2, 0.0, "not json", noon, "hard")
	store.add_score(b, "football_npc", 2, 0.0, "", DailyRules.day_start(102), "hard")
	_match(store, [a, b], [], noon)
	_match(store, [a, c], [c], noon)
	_match(store, [a], [], noon)  # the other seat was the computer's
	store.add_friend_request(b, a, noon)
	store.accept_friend(b, a)
	store.add_friend_request(c, a, noon)
	store.add_drl_event(a, "checkin", "", 5, 100, noon)
	var numbers := AnalyticsStore.new(store)
	var rounds: Array = numbers.rounds(100, 101)
	rounds.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.day < y.day)
	check_eq(rounds, [{"game": "football_npc", "day": 100, "count": 2}, {"game": "football_npc", "day": 101, "count": 1}], "Rounds by game and Vietnam day; the day after is left out")
	check_eq(numbers.round_people(100, 101), [{"game": "football_npc", "people": 2}], "by how many people")
	check_eq(numbers.matches(100, 101), [{"game": "pool", "day": 100, "count": 2, "quit": 1}], "Matches, and how many somebody left")
	check_eq(numbers.match_people(100, 101), [{"game": "pool", "people": 3}], "A person in two matches is one person")
	var levels: Array = numbers.variants("football_npc", 100, 101)
	check(levels[0].variant == "easy" and levels[0].count == 2 and levels[0].people == 1 and levels[0].won == 1 and levels[0].score == 2.0, "A level's rounds, people, wins and mean score")
	check(levels[1].won == 0 and levels[1].count == 1, "Details that cannot be read count as no win")
	var people: Array = numbers.players_of("football_npc", 100, 101)
	check(people.has({"day": 100, "people": 2, "again": 0}) and people.has({"day": null, "people": 2, "again": 1}), "Who played it each day, in all, and on more than one day")
	check(numbers.players_of("pool", 100, 101).has({"day": null, "people": 3, "again": 0}), "also for an online game")
	var together: Dictionary = (numbers.together(100, 101)[0] as Dictionary).merged(numbers.between_people(100, 101)[0])
	check_eq(together, {"active": 3, "with_friend": 2, "online_players": 3, "matches": 2, "friend_matches": 1, "reports": 0, "blocks": 0},
			"People with a friend, in matches, and matches between friends; a request not accepted is no friendship")
	check_eq(numbers.friends(100, 101), [{"day": 100, "count": 1}], "Friendships by day")
	check_eq(numbers.earned(100, 101), [{"source": "checkin", "count": 1, "people": 1}], "ĐRL by source")
	for rows: Variant in [rounds, levels, people, together]:
		check(not JSON.stringify(rows).contains("ABC234") and not JSON.stringify(rows).contains("t:"), "No room code and no account in an answer")
	store.close()


func _test_journey() -> void:
	var store := _store()
	var numbers := AnalyticsStore.new(store)
	check_eq(numbers.journey(100, 101, QUEST, 105)[0].created, 0, "No accounts: a row of zeros")
	var ids: Array = range(5).map(func(i: int) -> int: return _account(store, "p%d" % i, 100 if i < 4 else 105))
	for i in 5:
		_online(store, ids[i], [100 if i < 4 else 105] + ([101] if i < 2 else []))
	store.set_profile(ids[0], "An", "cs", "{}")
	store.set_progress(ids[0], JSON.stringify({"quest_status": {QUEST: 2}, "quest_step": {QUEST: 4}}))
	store.set_progress(ids[1], JSON.stringify({"quest_status": {QUEST: 1}, "quest_step": {QUEST: 2}}))
	store.set_progress(ids[2], "broken")
	store.add_score(ids[0], "piano", 1, 1.0, "", DailyRules.day_start(100), "song")
	_match(store, [ids[1], ids[4]], [], DailyRules.day_start(105))
	check_eq(numbers.journey(100, 105, QUEST, 105)[0], {"created": 5, "look": 1, "step1": 2, "step2": 2, "step3": 1, "step4": 1, "played": 3,
			"friend": 0, "until_today": 4, "back": 2}, "What the new accounts did; an account of today has had no next day")
	store.close()


func _test_visits() -> void:
	var visits: Array[Dictionary] = [
		{"day": 1, "p": "x", "load": 4000, "asked": 5, "login": 6, "campus": 10, "from": 0, "steps": {"1": 30, "2": 70}, "first_play": 90,
			"plays": {"piano": [2, 1], "online": [1, 1]}, "len": 300, "fps": 60, "ping": 40},
		{"day": 1, "p": "x", "asked": 1, "campus": 3, "from": 2, "steps": {"3": 20}, "plays": {"piano": [0, 2]}, "len": 100, "fps": 30, "ping": 60},
		{"day": 2, "p": "x", "asked": 1, "campus": 3, "from": 3, "len": 200},
		{"day": 2, "p": "", "load": 9000},
		{"day": 2, "p": ""},
		{"day": 2, "p": "y", "load": 0, "from": 0, "plays": "bad", "steps": []},
	]
	var out := MeasureReport.fold(visits)
	check_eq(out.reached, {"opened": 4, "asked": 2, "campus": 2, "first_play": 1, "finished": 1}, "One person on two days is two; a client that came back is nobody")
	check_eq(out.games, [{"game": "piano", "started": 2, "finished": 2, "people": 1}], "A game finished after coming back is finished once; games told of when saved are left out")
	check(out.new == 2 and out.steps[0].started == 2 and out.steps[0].done == 1 and out.steps[0].seconds == 20.0 and out.steps[1].seconds == 40.0
			and out.steps[2].done == 1 and out.steps[2].seconds == null and out.steps[3].started == 1, "The first quest step by step, with the time from the step before")
	check(out.load.value == 6500.0 and out.load.people == 2 and out.fps.value == 45.0 and out.fps.people == 1 and out.len.value == 200.0 and out.len.people == 2, "Medians, with how many people they are of")
	check(MeasureReport.fold([] as Array[Dictionary]).fps == {"value": null, "people": 0}, "Nothing measured is null, not zero")
	_clear()
	for visit: Dictionary in visits:
		DayFiles.append(DIR, visit.day, visit)
	check_eq(JSON.stringify(MeasureReport.of(DIR, 1, 2)), JSON.stringify(out), "Read from the files a day at a time, the answer is the same")
	check_eq(DayFiles.read(DIR, 1, 2, 1).size(), 2, "and no more lines of a day are read than asked for")
	check(not JSON.stringify(out).contains("\"x\""), "No person's ID in the answer")


func _samples(count: int, more: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in count:
		out.append({"at": MORNING + i * 60, "online": 20, "late": 0, "logins": 2, "refused": 0, "back": 0, "errors": 0}.merged(more, true))
	return out


func _test_alerts() -> void:
	check(HealthRules.bad([] as Array[Dictionary]).is_empty() and HealthRules.bad(_samples(60, {})).is_empty(), "A quiet server has no alert")
	check(HealthRules.bad(_samples(2, {"late": 100})).is_empty() and HealthRules.bad(_samples(3, {"late": 100})) == {"lag": 100}, "Lag needs three minutes")
	check_eq(HealthRules.bad(_samples(10, {"back": 1})), {"drops": 10}, "Many lost connections")
	check(HealthRules.bad(_samples(10, {"back": 1, "online": 200})).is_empty(), "are few among many players")
	check(HealthRules.bad(_samples(4, {"back": 1, "online": 1})).is_empty(), "and four are never many")
	check(HealthRules.bad(_samples(10, {"refused": 3})) == {"refused": 30} and HealthRules.bad(_samples(10, {"refused": 3, "logins": 9})).is_empty(), "Refused logins count when they outnumber the others")
	check(HealthRules.bad(_samples(9, {"refused": 1, "logins": 0})).is_empty() and HealthRules.bad(_samples(10, {"refused": 1, "logins": 0})) == {"refused": 10}, "from ten connections on")
	check(HealthRules.bad(_samples(5, {"mem": 700, "disk": 100, "db_down": true, "errors": 1})).keys() == ["database", "memory", "disk", "errors"], "Database, memory, disk and errors")
	var running := {}
	check(HealthRules.step(running, {"lag": 40}, 100) == [{"key": "lag", "on": true, "value": 40}] and HealthRules.step(running, {"lag": 50}, 160).is_empty(), "An alert begins once")
	var ended: Array = []
	for i in HealthRules.CLEAR_SAMPLES:
		check(ended.is_empty(), "and ends only after enough good minutes")
		ended = HealthRules.step(running, {}, 200 + i)
	check(ended == [{"key": "lag", "on": false, "value": 50}] and running.is_empty(), "then once")
	for key: String in HealthRules.TEXTS:
		check(HealthRules.post_text(key, true, 7).begins_with("⚠️ ") and not HealthRules.post_text(key, true, 7).contains("%"), "The post about '%s' reads well" % key)


func _test_errors() -> void:
	var errors := ErrorLog.new()
	errors.add("", "NetServer: account 12 was not deleted", false, 100)
	errors.add("", "NetServer: account 345 was not deleted", false, 200)
	errors.add("a.gd:5", "Cannot open 'user://An/x' of \"Binh\" with 9f8e7d6c5b4a3921", true, 150)
	var groups := errors.groups()
	check(groups.size() == 2 and groups[0].count == 2 and groups[0].first == 100 and groups[0].last == 200 and groups[0].text == "NetServer: account … was not deleted",
			"The same error about two accounts is one group, without the accounts")
	check_eq(groups[1].text, "Cannot open … of … with …", "Quoted words and keys are blanked")
	check(errors.take_count() == 2 and errors.take_count() == 0, "Warnings are not counted as errors, and each error is counted once")
	var sent := ErrorLog.new()
	sent._log_error("f", "modules/multiplayer/scene_rpc_interface.cpp", 7, "", "Failed to get path from RPC: hello admin.", false, 0, [])
	sent._log_error("f", "modules/websocket/wsl_peer.cpp", 8, "", "Missing header", false, 0, [])
	check(sent.groups().size() == 2 and sent.take_count() == 0 and not JSON.stringify(sent.groups()).contains("hello"), "What a client sends is listed without its words, and raises no alert")
	for i in ErrorLog.MAX_GROUPS + 5:
		errors.add("b.gd:%d" % i, "x", false, 300 + i)
	check(errors.groups().size() == ErrorLog.MAX_GROUPS and errors.groups()[0].place == "b.gd:%d" % (ErrorLog.MAX_GROUPS + 4), "The oldest groups make room")
	errors.add("", "x".repeat(5000) + "\nsecond line", false, 900)
	check(errors.groups()[0].text.length() <= ErrorLog.MAX_TEXT, "A long message is cut")
	# What Godot reports.
	var caught := ErrorLog.new()
	OS.add_logger(caught)
	push_warning("ErrorLog test 77")
	OS.remove_logger(caught)
	check(caught.groups().size() == 1 and caught.groups()[0].text == "ErrorLog test …" and caught.groups()[0].warning and caught.groups()[0].place == "", "A push_warning is caught with its text")


func _health() -> ServerHealth:
	var health := ServerHealth.new(DIR)
	health.clock = func() -> int: return _now
	health.look = func() -> Dictionary: return {"online": 3, "matches": 1, "lessons": 0}
	return health


func _test_health() -> void:
	_clear()
	_now = MORNING
	var today := DailyRules.day_of(MORNING)
	var health := _health()
	var posts: Array[String] = []
	health.post = func(text: String) -> void: posts.append(text)
	health.start()
	check(posts.is_empty(), "The very first start is no alert")
	health.tick(1_000_000)
	health.tick(5_990_000)
	health.tick(6_000_000)
	health.tick(6_016_000)
	health.tick(6_100_000)
	health.count("logins")
	health.errors.add("", "x", false, _now)
	_now += 60
	health.tick(7_500_000)
	var one := health.samples[0]
	check(one.late == 2 and one.gap == 1400 and one.online == 3 and one.logins == 1 and one.errors == 1 and one.refused == 0, "A minute's sample: late frames, the longest wait, counts; the first seconds of a start are no lag")
	health.count("logins")
	for i in 4:
		_now += 60
		health.sample(_now)
	var lines := DayFiles.read(DIR, today, today).filter(func(line: Dictionary) -> bool: return line.has("minutes"))
	check(lines.size() == 1 and lines[0].minutes == 5 and lines[0].logins == 2 and lines[0].late == 2 and lines[0].online == 3 and lines[0].online_sum == 15, "Five of them are one line")
	var hour := ServerHealth.line_of([lines[0], lines[0]] as Array[Dictionary])
	check(hour.minutes == 10 and hour.online_sum == 30 and hour.online == 3 and hour.logins == 4, "and lines add up to longer ones")
	health.database_answers = func() -> bool: return false
	for i in 3:
		_now += 60
		health.sample(_now)
	check(health.alerts.has("database") and posts.size() == 1, "An alert is posted when it begins")
	health.database_answers = func() -> bool: return true
	for i in HealthRules.CLEAR_SAMPLES:
		_now += 60
		health.sample(_now)
	check(health.alerts.is_empty() and posts.size() == 2, "and when it ends")
	health.database_answers = func() -> bool: return false
	for i in 3:
		_now += 60
		health.sample(_now)
	health.database_answers = func() -> bool: return true
	for i in HealthRules.CLEAR_SAMPLES:
		_now += 60
		health.sample(_now)
	check_eq(posts.size(), 2, "The same one within the hour is not posted again, nor is its end")
	health.database_answers = func() -> bool: return false
	for i in 60:
		_now += 60
		health.sample(_now)
	check(posts.size() == 3 and posts[2].begins_with("⚠️"), "One that still runs when the hour is over is posted then, once")
	health.database_answers = func() -> bool: return true
	for i in HealthRules.CLEAR_SAMPLES:
		_now += 60
		health.sample(_now)
	check(posts.size() == 4 and posts[3].begins_with("✅"), "and so is its end")
	posts.resize(2)
	health.stop()
	# The next run.
	_now += 30
	var next := _health()
	next.post = func(text: String) -> void: posts.append(text)
	next.start()
	check(posts.size() == 2 and next.errors.groups().size() == 1, "A start after a proper stop is no alert, and the errors are still known")
	next.stop()
	DayFiles.append(DIR, today, {"at": _now, "minutes": 5})
	FileAccess.open(DIR.path_join(ServerMaintenance.RESTART_FILE), FileAccess.WRITE).store_string("%d\n" % (_now - 100))
	var after_deploy := _health()
	after_deploy.post = next.post
	after_deploy.start(ServerMaintenance.take_restart(DIR))
	OS.remove_logger(after_deploy.errors)
	check_eq(posts.size(), 2, "A server a deploy killed is no alert")
	var crashed := _health()
	crashed.post = next.post
	crashed.start(ServerMaintenance.take_restart(DIR))
	crashed.stop()
	check(posts.size() == 3 and posts[2].contains("ngoài kế hoạch"), "One that goes down after it is, however soon")
	for wait: int in [15, 15, HealthRules.POST_SECONDS]:
		_now += wait
		DayFiles.append(DIR, today, {"at": _now, "minutes": 5})
		var again := _health()
		again.post = next.post
		again.start()
		OS.remove_logger(again.errors)
		check_eq(posts.size(), 3 if wait == 15 else 4, "A server that goes down again and again posts once an hour (%d s)" % wait)
	var starts := DayFiles.read(DIR, today, today).filter(func(line: Dictionary) -> bool: return line.has("start"))
	check_eq(starts.map(func(line: Dictionary) -> bool: return line.planned), [true, true, true, false, false, false, false], "Every start is in the file")
	var week := ServerHealth.report(DIR, 7, today)
	check(week.lines.size() <= 5 and week.history.any(func(line: Dictionary) -> bool: return line.get("alert") == "restart"), "A week is told by the hour, with the alerts and starts")
	var before := posts.size()
	_now += 3 * DailyRules.DAY
	var late := _health()
	late.post = next.post
	late.start()
	OS.remove_logger(late.errors)
	check_eq(posts.size(), before + 1, "A server that was down for days did not stop well either")
	_now -= 3 * DailyRules.DAY
	health.prune(DailyRules.day_start(today + ServerHealth.KEEP_DAYS))
	check(DayFiles.read(DIR, today, today).is_empty(), "The files go after %d days" % ServerHealth.KEEP_DAYS)
	check(ServerHealth.resident_mb("50000 25600 100 1 0 1 0") == 100 and ServerHealth.resident_mb("") == 0, "Linux's page count reads as megabytes")
	var file := FileAccess.open(DIR.path_join(DayFiles.date_of(today) + ".jsonl"), FileAccess.WRITE)
	file.store_string('{"at": 1}\n{"at": 2, "bro')
	file.close()
	check_eq(DayFiles.read(DIR, today, today).size(), 1, "A line cut off by a crash is left out")
