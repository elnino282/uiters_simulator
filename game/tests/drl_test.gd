extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/drl_test.gd
## G12a (PD-075): điểm rèn luyện. DrlRules: points, the friend bonus rounded up, the minigame cap, school years at
## 199/200/799/800, the badge, the return rule. AccountStore schema 5: the ledger keeps one row per (player, source,
## ref) and the cached total, sums by day and source, a schema 4 file migrates with its data. With a real server and
## two clients: nothing is awarded outside a room; entering one sends the state; a saved match against the computer
## gives +2 (+1 for a win) up to the day's cap; the daily challenges, an online match with a friend (+20%), lessons
## (two a day, milestones, a friend), the first quest and first visits (also from progress saved before G12), last week's
## Thủ khoa and the return after three days each count once. DrlWiring: the "+N ĐRL · điểm danh" notice. The day's goal
## is within an ordinary day, and every source has the name its notice shows (PX-22).

const TOAST_SCENE := "res://scenes/ui/toast.tscn"
const V4_DB := "user://test_drl_v4.db"
const COURT := &"loc_basketball_court_1"
const COURT_AT := Vector2(478, -1886)
## Monday 2026-11-16 00:00 in Vietnam (UTC+7).
const MONDAY := 1794762000


func run_tests() -> void:
	_test_rules()
	_test_store()
	_test_migration()
	await _test_wiring()
	await _test_server()


func _test_rules() -> void:
	check_eq(DrlRules.boosted(10, true), 12, "+20% with a friend")
	check_eq(DrlRules.boosted(2, true), 3, "rounded up (2.4 → 3)")
	check_eq(DrlRules.boosted(3, true), 4, "(3.6 → 4)")
	check_eq(DrlRules.boosted(5, false), 5, "no friend, no bonus")
	check_eq(DrlRules.boosted(2, false, 1.5), 3, "a seasonal ×1.5, rounded up")
	check_eq(DrlRules.minigame_points(false, false), 2, "A minigame round gives 2")
	check_eq(DrlRules.minigame_points(true, false), 3, "a record or a win 3")
	check_eq(DrlRules.class_points(15, false), 8, "A jackpot gives 5 + 3")
	check_eq(DrlRules.class_points(10, false), 5, "below it 5")
	check(DrlRules.class_points(14, false) == 5 and DrlRules.class_points(5, false) == 3 and DrlRules.class_points(4, false) == 0,
			"3 from step 5, nothing before it")
	# PX-22: the goal is within reach of a day without the one-time sources, even one without a lesson.
	check_eq(DrlRules.ordinary_day_max(), 59, "An ordinary day alone gives at most 59: 3 + 3 × 5 + 5 + 20 + 2 × 8")
	check(DrlRules.DAY_TARGET <= DrlRules.ordinary_day_max() - DrlRules.CLASS_PER_DAY * DrlRules.class_points(15, false),
			"The day's goal is not above it, nor above a day without lessons")
	for source: String in DrlRules.POINTS:
		check(not DrlRules.reason_text([source]).is_empty(), "The source %s has a name for its notice" % source)
	check_eq(DrlRules.reason_text([DrlRules.CHECKIN, DrlRules.CHECKIN_CARD]), "điểm danh, đủ 5 dấu", "Several sources are listed")
	check_eq(DrlRules.capped_minigame(3, 18), 2, "The minigame cap cuts the last award")
	check_eq(DrlRules.capped_minigame(3, 20), 0, "and stops at 20")
	for pair: Array in [[0, 1], [199, 1], [200, 2], [399, 2], [400, 3], [799, 4], [800, 4], [1500, 4]]:
		check_eq(DrlRules.year_of(pair[0]), pair[1], "%d ĐRL is year %d" % pair)
	check(not DrlRules.graduated(799) and DrlRules.graduated(800), "Graduation at 800")
	check(DrlRules.badge_of(799) == 4 and DrlRules.badge_of(800) == 5, "The badge shows 4, then 5 once graduated")
	check(DrlRules.next_year_at(150) == 200 and DrlRules.next_year_at(600) == 800 and DrlRules.next_year_at(800) == -1,
			"The next year starts at the next multiple of 200; none after graduation")
	check(not DrlRules.is_return(0, MONDAY), "A first login is no return")
	check(not DrlRules.is_return(MONDAY, MONDAY + 2 * 86400 + 3600), "Two days away is not enough")
	check(DrlRules.is_return(MONDAY + 23 * 3600, MONDAY + 3 * 86400), "Three Vietnam days away is a return")


func _test_store() -> void:
	var store := AccountStore.new()
	check(store.open(AccountStore.MEMORY) and store.schema_version() == AccountStore.SCHEMA_VERSION, "A new database is at the current schema (5 or later)")
	var lan := int(store.find_or_create("dev:lan", "Lan").id)
	var day := DailyRules.day_of(MONDAY)
	check(store.add_drl_event(lan, DrlRules.QUEST, "q", 30, day, MONDAY), "An award is written")
	check(not store.add_drl_event(lan, DrlRules.QUEST, "q", 30, day, MONDAY + 5), "the same (source, ref) never twice")
	check(not store.add_drl_event(lan, DrlRules.MINIGAME, "zero", 0, day, MONDAY), "nothing for 0")
	store.add_drl_event(lan, DrlRules.MINIGAME, "round:1", 3, day, MONDAY + 10)
	store.add_drl_event(lan, DrlRules.MINIGAME, "round:2", 2, day + 1, MONDAY + 86400)
	check_eq(store.drl_total(lan), 35, "The cached total")
	check_eq(store.drl_sum(lan), 35, "matches the ledger")
	check_eq(store.drl_on_day(lan, day), 33, "Today's ĐRL")
	check_eq(store.drl_on_day(lan, day, [DrlRules.MINIGAME]), 3, "today's from minigames")
	check_eq(store.drl_count(lan, DrlRules.MINIGAME, day, day + 1), 2, "Awards of a source over days")
	check(store.drl_days(lan, DrlRules.MINIGAME, day, day + 6) == [day, day + 1], "and the days they fall on")
	check_eq(store.touch_login(lan, 100), 0, "A first login has no previous one")
	check_eq(store.touch_login(lan, 200), 100, "the next returns the one before")
	check(store.add_score(lan, "basketball_shootout", 5, 0.5, "{}", MONDAY) > 0, "add_score returns the row's ID")
	store.close()


func _test_migration() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(V4_DB))
	var db: Object = ClassDB.instantiate(&"SQLite")
	db.set(&"path", ProjectSettings.globalize_path(V4_DB))
	db.set(&"verbosity_level", 0)
	db.call(&"open_db")
	db.call(&"query", "CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)")
	db.call(&"query", "INSERT INTO meta (key, value) VALUES ('schema_version', '4')")
	db.call(&"query", "CREATE TABLE players (id INTEGER PRIMARY KEY AUTOINCREMENT, google_sub TEXT NOT NULL UNIQUE, name TEXT NOT NULL DEFAULT '', major TEXT NOT NULL DEFAULT '', avatar_json TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL, progress_json TEXT NOT NULL DEFAULT '')")
	db.call(&"query", "CREATE TABLE scores (id INTEGER PRIMARY KEY AUTOINCREMENT, player_id INTEGER NOT NULL REFERENCES players(id), game TEXT NOT NULL, song_id TEXT NOT NULL DEFAULT '', score INTEGER NOT NULL, accuracy REAL NOT NULL DEFAULT 0, detail_json TEXT NOT NULL DEFAULT '', created_at INTEGER NOT NULL)")
	db.call(&"query", "INSERT INTO players (google_sub, name, avatar_json, created_at, progress_json) VALUES ('google:4', 'Cũ', '{\"top\":\"tee\"}', '2026-11-20T01:02:03', '{\"items\":[\"item_student_card\"]}')")
	db.call(&"query", "INSERT INTO scores (player_id, game, score, created_at) VALUES (1, 'basketball_shootout', 24, 100)")
	db.call(&"close_db")
	var old := AccountStore.new()
	check(old.open(V4_DB) and old.schema_version() == AccountStore.SCHEMA_VERSION, "A schema 4 file opens migrated to the current schema")
	var row := old.player(1)
	check(str(row.name) == "Cũ" and str(row.avatar_json) == "{\"top\":\"tee\"}" and str(row.progress_json).contains("student_card"),
			"Its account keeps its name, look and progress")
	check(old.best_score(1, "basketball_shootout") == 24, "and its scores")
	check(str(row.mssv) == "" and int(row.drl_total) == 0 and int(row.last_login) == 0, "The new columns start empty")
	check(old.add_drl_event(1, DrlRules.QUEST, "q", 30, 1, 100) and old.drl_total(1) == 30, "and the ledger works")
	old.close()
	var again := AccountStore.new()
	check(again.open(V4_DB) and again.drl_total(1) == 30, "Opening it again keeps the ledger")
	again.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(V4_DB))


func _test_wiring() -> void:
	var net := NetClient.new()
	var toast := (load(TOAST_SCENE) as PackedScene).instantiate() as Toast
	root.add_child(toast)
	var wiring := DrlWiring.new(net, toast)
	var changes := record(wiring.changed)
	net.drl_received.emit({"drl": 120, "badge": 1, "gained": 0})
	check(wiring.drl() == 120 and wiring.badge() == 1 and changes.size() == 1, "The state from the server is kept")
	check(toast.current().is_empty(), "nothing gained, no notice")
	net.drl_received.emit({"drl": 123, "badge": 1, "gained": 3, "reasons": ["checkin"]})
	check_eq(toast.current(), "+3 ĐRL · điểm danh", "What was gained shows in a notice with its source")
	toast._process(10.0)
	net.drl_received.emit({"drl": 30, "badge": 1, "gained": 30, "reasons": ["quest"]})
	check_eq(toast.current(), "+30 điểm rèn luyện (ĐRL) · nhiệm vụ đầu tiên", "An account's first ĐRL is written out")
	toast._process(10.0)
	wiring.told_elsewhere = func() -> bool: return true
	net.drl_received.emit({"drl": 126, "badge": 1, "gained": 3, "reasons": ["minigame"]})
	check(wiring.drl() == 126 and toast.current().is_empty(), "but not when a minigame's result says it (PX-21)")
	wiring.told_elsewhere = Callable()
	var rewards := record(wiring.reward_received)
	net.drl_received.emit({"drl": 0, "badge": 1, "gained": 0, "items": ["item_uit_helmet", "item_uit_backpack_red"], "first": true})
	check(rewards.is_empty(), "Items on entering a room come without the reward box (G12b)")
	toast._process(10.0)
	await ticks(1)
	net.drl_received.emit({"drl": 205, "badge": 2, "gained": 5, "reasons": ["daily"], "items": ["item_club_shirt"], "year_up": true, "first": false})
	check(rewards.size() == 1 and int(rewards[0][0].badge) == 2 and int(rewards[0][0].milestone) == 200, "a milestone reached in play opens it, with the new year")
	wiring.clear()
	check(wiring.drl() == 0 and wiring.badge() == 0, "Leaving the room clears it")
	toast.queue_free()
	net.free()
	await ticks(1)


func _test_server() -> void:
	var server := NetTestSupport.start_server(self)
	var now := [MONDAY + 3 * 86400 + 3600]
	var clock := func() -> int: return now[0]
	server.scores.clock = clock
	server.daily.clock = clock
	server.drl.clock = clock
	var a: Dictionary = NetTestSupport.make_client(self, "A")
	var b: Dictionary = NetTestSupport.make_client(self, "B")
	var net_a := a.net as NetClient
	var net_b := b.net as NetClient
	for net: NetClient in [net_a, net_b]:
		net.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_a.is_online() and net_b.is_online()), "Two clients connect")
	check(await NetTestSupport.login(self, a, "Minh Khoa") and await NetTestSupport.login(self, b, "Bao Ngoc"), "and log in")
	var a_id := net_a.api.get_unique_id()
	var b_id := net_b.api.get_unique_id()
	var account := server.login.account_of(a_id)
	var other := server.login.account_of(b_id)
	var day := DailyRules.day_of(now[0])
	check_eq(server.drl.add(a_id, DrlRules.SECRET, "s1", 10), 0, "Nothing is awarded outside a room")

	# Progress saved before G12 (the first quest done, two places seen) and a return after days away count on entry.
	var state := server.progress.state_of(a_id)
	state.quest_status[ServerDrl.FIRST_QUEST] = GameState.QuestStatus.COMPLETED
	var places: Array[StringName] = []
	for place: StringName in server.progress.places.names.keys():
		if places.size() < 2:
			places.append(place)
	state.visited.append_array(places)
	server.login._previous_login[a_id] = now[0] - 4 * 86400
	var states := record(net_a.drl_received)
	net_a.join("Minh Khoa", RoomRules.PUBLIC_CODE)
	net_b.join("Bao Ngoc", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return states.size() >= 1), "Entering the room sends the ĐRL")
	var entry: Dictionary = states[0][0]
	check_eq(int(entry.drl), 30 + 3 * places.size() + 5, "the first quest, each place seen and the return, from saved progress")
	check_eq(int(entry.gained), int(entry.drl), "all of it just gained")
	check_eq(entry.reasons, [DrlRules.QUEST, DrlRules.EXPLORE, DrlRules.RETURN], "with each source once")
	check(int(entry.awards.quest) == 1 and int(entry.awards.explore) == places.size() and int(entry.awards.checkin) == 0,
			"and how many awards of each limited source it has")
	check(int(entry.year) == 1 and int(entry.today_cap) == DrlRules.DAY_TARGET, "Year 1, and the day's target")
	server.drl.on_room_ready(a_id)
	check_eq(server.accounts.drl_total(account), int(entry.drl), "Entering again awards none of it twice")

	# A match against the computer: +2, +1 for a win; the day's cap.
	_stand(server, a, a_id, COURT_AT)
	await ticks(5)
	# A best of 50 from before, so these rounds are no personal record.
	server.accounts.add_score(account, NpcMatchScoreGame.BASKETBALL, 50, 1.0, "{}", now[0] - 86400 * 10, "normal")
	var minigames := func() -> int: return server.accounts.drl_on_day(account, day, [DrlRules.MINIGAME])
	var sent := states.size()
	await _play(server, net_a, now, _match(9, 27))
	check(await NetTestSupport.wait_until(self, func() -> bool: return states.size() > sent) and minigames.call() == 2,
			"A lost match gives +2, and the state is sent")
	check(int(states.back()[0].gained) >= 2 and int(states.back()[0].minigame_today) == 2, "with what was gained")
	check(states.back()[0].reasons.has(DrlRules.MINIGAME) and not states.back()[0].reasons.has(DrlRules.QUEST),
			"and from where, without the sources told before")
	await _play(server, net_a, now, _match(30, 9))
	check(await NetTestSupport.wait_until(self, func() -> bool: return minigames.call() == 5), "a won match +3")
	server.accounts.add_drl_event(account, DrlRules.MINIGAME, "filler", 14, day, now[0])
	await _play(server, net_a, now, _match(30, 9))
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return server.accounts.drl_on_day(account, day, [DrlRules.MINIGAME]) == DrlRules.MINIGAME_DAY_CAP),
			"The round that reaches the cap gives only what is left")
	var capped := server.accounts.drl_total(account)
	await _play(server, net_a, now, _match(30, 9))
	await ticks(10)
	check_eq(server.accounts.drl_total(account), capped, "After the cap a round gives nothing")

	# The daily challenges: each finished one +5, all three +5 more, once.
	for challenge in DailyRules.pick(server.daily.pool.challenges, day):
		_finish(server.accounts, account, challenge, now[0])
	server.drl.on_round(a_id, NpcMatchScoreGame.BASKETBALL, {"row_id": 0})
	var dailies := server.accounts.drl_on_day(account, day, [DrlRules.DAILY, DrlRules.DAILY_ALL])
	check_eq(dailies, 20, "Three challenges +5 each and the full day +5")
	server.drl.on_round(a_id, NpcMatchScoreGame.BASKETBALL, {"row_id": 0})
	check_eq(server.accounts.drl_on_day(account, day, [DrlRules.DAILY, DrlRules.DAILY_ALL]), 20, "never twice")

	# An online match, then lessons, with and without a friend.
	now[0] += 86400  # a fresh day, under the caps
	var a_before := server.accounts.drl_total(account)
	var b_before := server.accounts.drl_total(other)
	var pair: Array = [{"peer_id": a_id, "account_id": account, "won": true}, {"peer_id": b_id, "account_id": other, "won": false}]
	server.drl.on_match(11, pair)
	check(server.accounts.drl_total(account) == a_before + 3 and server.accounts.drl_total(other) == b_before + 2,
			"An online match: the winner +3, the other +2")
	server.accounts.add_friend_request(account, other, now[0])
	server.accounts.accept_friend(account, other)
	server.drl.on_match(12, pair)
	check(server.accounts.drl_total(account) == a_before + 3 + 4 and server.accounts.drl_total(other) == b_before + 2 + 3,
			"with a friend +20%, rounded up")
	server.drl.on_match(12, pair)
	check_eq(server.accounts.drl_total(account), a_before + 7, "A match counts once")
	var lessons := server.accounts.drl_total(account)
	server.drl.on_lesson(a_id, 501, 15, [b_id])
	check_eq(server.accounts.drl_total(account), lessons + 10, "A jackpot with a friend: 8 × 1.2 rounded up")
	server.drl.on_lesson(a_id, 502, 10, [])
	check_eq(server.accounts.drl_total(account), lessons + 15, "a second lesson alone: 5")
	server.drl.on_lesson(a_id, 503, 15, [])
	check_eq(server.accounts.drl_total(account), lessons + 15, "a third lesson that day gives nothing")

	# Last week's Thủ khoa: +10 once a week.
	server.daily.extra_title = func(_player: int, _at: int) -> String: return "Thủ khoa Mạng"
	var champion := server.accounts.drl_total(account)
	server.drl.on_room_ready(a_id)
	server.drl.on_room_ready(a_id)
	check_eq(server.accounts.drl_total(account), champion + 10, "Thủ khoa gives +10 once a week; the return bonus once a login")
	check_eq(server.accounts.drl_total(account), server.accounts.drl_sum(account), "The cached total matches the ledger")
	NetTestSupport.cleanup(server, [a, b])
	await ticks(2)


func _play(server: NetServer, net: NetClient, now: Array, summary: Dictionary) -> void:
	var answers := record(net.round_result)
	net.open_round(NpcMatchScoreGame.BASKETBALL, COURT, "normal")
	await ticks(10)
	now[0] += 61
	net.finish_round(NpcMatchScoreGame.BASKETBALL, summary)
	await NetTestSupport.wait_until(self, func() -> bool: return answers.size() >= 1)


func _match(mine: int, theirs: int) -> Dictionary:
	var winner := -1 if mine == theirs else (0 if mine > theirs else 1)
	return {"winner": winner, "my_team": 0, "score": [mine, theirs], "mode": "npc_1v1", "difficulty": "normal",
			"seconds": 61, "stats": {"shots": 9, "makes": 4}, "opponent_stats": {"shots": 12}, "opponent": "Máy", "rated": false}


func _stand(server: NetServer, client: Dictionary, peer: int, where: Vector2) -> void:
	(client.player as Node2D).position = where
	server.lobby.room(RoomRules.PUBLIC_CODE).player_node(peer).net_position = where


## Saves a round that finishes `challenge` at Unix time `at`.
func _finish(store: AccountStore, player_id: int, challenge: DailyChallenge, at: int) -> void:
	var score := challenge.target if challenge.metric == &"score" else 1
	var accuracy := challenge.target / 100.0 if challenge.metric == &"accuracy" else 0.0
	var detail := {} if challenge.metric in [&"rounds", &"score", &"accuracy"] else {String(challenge.metric): challenge.target}
	store.add_score(player_id, challenge.game, score, accuracy, JSON.stringify(detail), at)
