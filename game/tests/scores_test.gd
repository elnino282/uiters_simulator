extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/scores_test.gd
## G6b, PD-047/048: Ném bóng scores live on the server. The Vietnam week (Monday 00:00, UTC+7); AccountStore schema 3
## (scores, migrated from a schema 2 file): best scores, one leaderboard row per player, ranks, the week filter.
## A round the database cannot write is answered as not saved, with no signal, item or ĐRL, and the result screens keep
## saying so over their leaderboard.
## ServerScores with real clients: no round, a round opened away from the court, a summary sent too early, one without
## its throws and Luyện tập are refused; an accepted round is saved with its record and rank; the leaderboard (top, own
## row, "Đang xem"); 20 makes give the headband once, and the headband may then be worn. SEC-H2: the server scores a
## round by replaying its throws, so the audit's forged numbers (51/51, 1503 points) on a real round's throws are saved
## as the replay counts them, with nothing the numbers would have earned. The shell online: the court menu shows the
## record, the week's leader and the watchers; a round played through the screen is sent with its throws and saved as
## the screen counted it, the result shows the leaderboard (both tabs) and the headband, with its notice; it says when the round finished today's Ném bóng challenge,
## and the next round shows "Lượt trước" (the previous saved round, from the save answer). An answer (or daily list) that
## comes once the next round's result is open changes nothing there. With no answer at all, "Đang lưu…" becomes
## "Chưa xác nhận lưu" after a few seconds, and a late answer still counts (UI-06).
## PERF-01 (audit 2026-12-11): the leaderboard of 5,000 rounds gives the rows of the old one-subquery-per-row query,
## fast; a peer's leaderboard requests are rate limited (RateLimit, fake clock): one over the limit gets the last board
## sent for it (or an empty board), and the bucket and those boards are forgotten when the peer goes.
## NET-06: an open round outlives its connection for ServerScores.RESUME_SECONDS: the same account logged in again on a
## new connection finishes it and it is saved; later, the summary is refused as NO_ROUND, which the results call a lost
## connection.

const GAME_SCENE := "res://scenes/main/game.tscn"
const V2_DB := "user://test_scores_v2.db"
const TEST_SETTINGS := "user://test_scores_settings.cfg"
const GAME := ShootoutRules.GAME_ID
const SHOOTOUT: ShootoutParams = preload("res://data/minigames/basketball/shootout.tres")
const COURT := &"loc_basketball_court_1"
const COURT_AT := Vector2(478, -1886)
## Monday 2026-11-16 00:00 in Vietnam (UTC+7).
const MONDAY := 1794762000
const WEEK := 7 * 86400


## A connection that is always open and only counts what is sent; the test gives the server's answers.
class FakeNet extends NetClient:
	var results_sent: int = 0

	func is_online() -> bool:
		return true

	func open_round(_game: String, _court: StringName, _variant: String = "") -> void:
		pass

	func finish_round(_game: String, _summary: Dictionary) -> void:
		results_sent += 1

	func request_board(_game: String, _court: StringName, _variant: String = "") -> void:
		pass


func run_tests() -> void:
	_test_week()
	_test_store()
	_test_board_scale()
	await _test_rival_line()
	await _test_refused_line()
	await _test_unconfirmed()
	await _test_server()
	await _test_round_survives_drop()
	await _test_failed_insert()
	await _test_shell()
	await _test_late_answer()
	for path in [V2_DB, TEST_SETTINGS]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_week() -> void:
	check_eq(ServerScores.week_start(MONDAY), MONDAY, "Monday 00:00 starts its own week")
	check_eq(ServerScores.week_start(MONDAY + WEEK - 1), MONDAY, "Sunday 23:59:59 is still that week")
	check_eq(ServerScores.week_start(MONDAY - 1), MONDAY - WEEK, "Sunday 23:59:59 before belongs to the week before")
	check_eq(ServerScores.week_start(MONDAY + 3 * 3600), MONDAY, "03:00 Monday in Vietnam is Sunday in UTC, but the same week")


## The result screens say how far the friend just ahead is, inside their board panel.
func _test_rival_line() -> void:
	var rows: Array = []
	for rank in 5:
		rows.append({"rank": rank + 1, "name": "Người chơi %d" % rank, "score": 90 - rank, "mine": false})
	var period := {"top": rows, "own": {"rank": 9, "score": 40}}
	var board := {"week": period, "all": period, "best": 40, "rival": {"name": "Nguyễn Thị Bảo Ngọc", "score": 52}}
	var line := BoardRival.FORMAT % [12, "Nguyễn Thị Bảo Ngọc"]
	check_eq(BoardRival.text(board), line, "The line counts from the player's best to the friend's")
	check_eq(BoardRival.text({"best": -1, "rival": {"name": "An", "score": 7}}), BoardRival.FORMAT % [7, "An"], "Before a first round it counts from zero")
	for path: String in ["res://scenes/minigames/basketball/shootout_result.tscn", "res://scenes/minigames/piano/piano_result.tscn"]:
		var view := (load(path) as PackedScene).instantiate() as Control
		root.add_child(view)
		await ticks(2)
		view.call(&"show_board", board)
		await ticks(3)
		var status := view.find_child("Status", true, false) as Label
		check(status.visible and status.text == line, "%s shows the line under its rows" % view.name)
		check(Rect2(Vector2.ZERO, Vector2(640, 360)).encloses(status.get_global_rect())
				and (status.get_parent_control().get_global_rect().grow(1.0)).encloses(status.get_global_rect()),
				"%s keeps it inside its board (%s)" % [view.name, status.get_global_rect()])
		board.erase("rival")
		view.call(&"show_board", board)
		check(not status.visible, "%s hides it when no friend is ahead" % view.name)
		board["rival"] = {"name": "Nguyễn Thị Bảo Ngọc", "score": 52}
		view.queue_free()
		await ticks(1)


## A round that was not saved says why, also once the leaderboard is in; the piano takes back its unlocked headphones.
func _test_refused_line() -> void:
	var rows: Array = []
	for rank in 5:
		rows.append({"rank": rank + 1, "name": "Người chơi %d" % rank, "score": 90 - rank, "mine": false})
	var period := {"top": rows, "own": {"rank": 9, "score": 40}}
	var full := {"week": period, "all": period, "best": 40, "rival": {"name": "Bảo Ngọc", "score": 52}}
	var none := {"top": [], "own": {"rank": 0, "score": -1}}
	for path: String in ["res://scenes/minigames/basketball/shootout_result.tscn", "res://scenes/minigames/piano/piano_result.tscn"]:
		var view := (load(path) as PackedScene).instantiate() as Control
		root.add_child(view)
		await ticks(2)
		if view is PianoResult:
			(view as PianoResult).show_summary("Ode to Joy", "Dễ", {"letter": "S", "score": 900, "accuracy": 1.0, "max_combo": 9,
					"perfect": 9, "good": 0, "miss": 0}, false, false, true)
		view.call(&"show_saved", {"saved": false, "reason": ServerScores.Refusal.NOT_SAVED})
		var status := view.find_child("Status", true, false) as Label
		for board: Dictionary in [{}, full, {"week": none, "all": none, "best": -1}]:
			view.call(&"show_board", board)
			await ticks(2)
			check(status.visible and status.text == "Không lưu: máy chủ bị lỗi", "%s says the round was not saved (%s)" % [view.name, status.text])
			check((status.get_parent_control().get_global_rect().grow(1.0)).encloses(status.get_global_rect()), "%s keeps it inside its board" % view.name)
		view.call(&"show_saved", {"saved": false, "reason": ServerScores.Refusal.NO_ROUND})
		view.call(&"show_board", full)
		await ticks(2)
		check_eq(status.text, "Không lưu: mất kết nối giữa lượt", "%s says a round without an open round lost its connection" % view.name)
		if view is PianoResult:
			check_eq((view.get_node("%Unlock") as Label).text, PianoResult.LOCKED, "The headphones did not come")
		view.queue_free()
		await ticks(1)


## UI-06: a round the server does not answer stops saying it is being saved.
func _test_unconfirmed() -> void:
	var view := (load("res://scenes/minigames/basketball/shootout_result.tscn") as PackedScene).instantiate() as ShootoutResult
	root.add_child(view)
	await ticks(2)
	var status := view.get_node("%Status") as Label
	view.show_online(true)
	check_eq(status.text, ShootoutResult.SAVING, "Online the result says Đang lưu…")
	await ticks(int(VersusResult.CONFIRM_SECONDS * 60.0) + 5)
	check_eq(status.text, "Chưa xác nhận lưu", "With no answer after %d seconds it says Chưa xác nhận lưu" % VersusResult.CONFIRM_SECONDS)
	view.show_saved({"saved": true, "items": []})
	check_eq(status.text, ShootoutResult.LOADING, "A late answer still counts")
	view.show_online(false)
	await ticks(int(VersusResult.CONFIRM_SECONDS * 60.0) + 5)
	check_eq(status.text, ShootoutResult.OFFLINE, "Offline it keeps saying scores are not saved")
	view.queue_free()
	await ticks(1)


func _test_store() -> void:
	var store := AccountStore.new()
	check(store.open(AccountStore.MEMORY) and store.schema_version() == AccountStore.SCHEMA_VERSION, "A new database is at the current schema")
	var lan: int = store.find_or_create("dev:lan", "Lan").id
	var huy: int = store.find_or_create("dev:huy", "Huy").id
	var an: int = store.find_or_create("dev:an", "An").id
	check_eq(store.best_score(lan, GAME), -1, "No score yet")
	store.add_score(lan, GAME, 30, 0.5, "{}", MONDAY + 10)
	store.add_score(lan, GAME, 45, 0.6, "{}", MONDAY + 20)
	store.add_score(huy, GAME, 52, 0.7, "{}", MONDAY - 100)
	store.add_score(an, GAME, 45, 0.6, "{}", MONDAY + 30)
	store.add_score(an, "other_game", 99, 1.0, "{}", MONDAY + 30)
	check_eq(store.best_score(lan, GAME), 45, "The best of all time")
	check_eq(store.best_score(huy, GAME, MONDAY), -1, "Last week's score is not this week's")
	var week := store.board(GAME, MONDAY, 5)
	check_eq(week.map(func(row: Dictionary) -> String: return "%s %d" % [row.name, row.score]), ["Lan 45", "An 45"], "This week: one row each, best first, the earlier one first on a tie")
	var all := store.board(GAME, 0, 5)
	check_eq(all.map(func(row: Dictionary) -> String: return row.name), ["Huy", "Lan", "An"], "All time includes last week")
	check_eq(store.board(GAME, 0, 1).size(), 1, "The board stops at its limit")
	check(store.rank_of(huy, GAME, 0) == 1 and store.rank_of(lan, GAME, 0) == 2 and store.rank_of(huy, GAME, MONDAY) == 0, "Ranks")
	# The friend just ahead (the result screens' "N điểm để vượt").
	check(store.friend_ahead(lan, GAME, 45).is_empty(), "Without friends nobody is ahead")
	store.add_friend_request(lan, huy, MONDAY)
	check(store.friend_ahead(lan, GAME, 45).is_empty(), "A pending request is not a friend")
	store.accept_friend(lan, huy)
	store.add_friend_request(an, lan, MONDAY)
	store.accept_friend(an, lan)
	check_eq(store.friend_ahead(lan, GAME, 45), {"name": "Huy", "score": 52}, "Huy's best is above Lan's; An's equal score is not ahead")
	store.add_score(an, GAME, 48, 0.6, "{}", MONDAY + 40)
	check_eq(store.friend_ahead(lan, GAME, 45), {"name": "An", "score": 48}, "The nearest friend ahead is named, in either direction of the friendship")
	check_eq(store.friend_ahead(lan, GAME, -1), {"name": "An", "score": 48}, "Before a first round every friend with a score is ahead")
	check(store.friend_ahead(lan, GAME, 52).is_empty() and store.friend_ahead(lan, "other_game", 99).is_empty(), "Nobody is ahead of the best; other games do not count")
	# The round before (the result's "Lượt trước").
	check_eq(store.last_detail(huy, "other_game"), {}, "No round before: no details")
	store.add_score(huy, GAME, 10, 0.5, '{"makes":5,"attempts":12}', MONDAY + 50)
	store.add_score(huy, GAME, 8, 0.4, '{"makes":4,"attempts":10}', MONDAY + 50)
	store.add_score(huy, GAME, 9, 0.4, '{"makes":9,"attempts":9}', MONDAY + 50, "a_song")
	check_eq(store.last_detail(huy, GAME), {"makes": 4.0, "attempts": 10.0}, "The last round's details, the later row on a tie, its own song only")
	store.close()

	# A schema 2 file from G5 keeps its accounts and gains the scores table.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(V2_DB))
	var db: Object = ClassDB.instantiate(&"SQLite")
	db.set(&"path", ProjectSettings.globalize_path(V2_DB))
	db.set(&"verbosity_level", 0)
	db.call(&"open_db")
	db.call(&"query", "CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)")
	db.call(&"query", "INSERT INTO meta (key, value) VALUES ('schema_version', '2')")
	db.call(&"query", "CREATE TABLE players (id INTEGER PRIMARY KEY AUTOINCREMENT, google_sub TEXT NOT NULL UNIQUE, name TEXT NOT NULL DEFAULT '', major TEXT NOT NULL DEFAULT '', avatar_json TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL, progress_json TEXT NOT NULL DEFAULT '')")
	db.call(&"query", "INSERT INTO players (google_sub, name, created_at, progress_json) VALUES ('google:2', 'Cũ', '2026-11-15', '{\"items\":[]}')")
	db.call(&"close_db")
	var old := AccountStore.new()
	check(old.open(V2_DB) and old.schema_version() == AccountStore.SCHEMA_VERSION, "A schema 2 file opens at the current schema")
	var row := old.find_or_create("google:2", "")
	check(not row.is_new and str(old.player(row.id).progress_json) == '{"items":[]}', "Its account and progress are kept")
	old.add_score(row.id, GAME, 12, 0.4, "{}", MONDAY)
	check_eq(old.best_score(row.id, GAME), 12, "and scores can be saved")
	old.close()


## PERF-01: the board's rows, as the query before the fix gave them (a MAX subquery per row).
func _old_board(store: AccountStore, game: String, since: int, limit: int, song_id: String = "") -> Array:
	return store._select("""SELECT s.player_id AS player_id, p.name AS name, MAX(s.score) AS score, MIN(s.created_at) AS first
		FROM scores s JOIN players p ON p.id = s.player_id
		WHERE s.game = ? AND s.song_id = ? AND s.created_at >= ? AND s.score = (SELECT MAX(score) FROM scores
			WHERE player_id = s.player_id AND game = s.game AND song_id = s.song_id AND created_at >= ?)
		GROUP BY s.player_id ORDER BY score DESC, first ASC, s.player_id ASC LIMIT ?""", [game, song_id, since, since, limit]).map(
			func(row: Dictionary) -> Dictionary: return {"player_id": int(row.player_id), "name": str(row.name), "score": int(row.score)})


## PERF-01: 5,000 rounds of 250 players in one game over two weeks, with ties: the board matches the old query and a
## reference built here, an equal best reached earlier ranks first, `since` keeps this week only, and it is fast.
func _test_board_scale() -> void:
	var store := AccountStore.new()
	check(store.open(AccountStore.MEMORY), "A memory database for the board")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var ids: Array[int] = []
	for index in 250:
		ids.append(int(store.find_or_create("dev:p%d" % index, "P%d" % index).id))
	# Reference: player → [best, earliest time of that best] for all time and for this week.
	var best_all := {}
	var best_week := {}
	store._exec("BEGIN")
	for round_index in 5000:
		var player: int = ids[rng.randi_range(0, ids.size() - 1)]
		var score := rng.randi_range(0, 60)
		var at := MONDAY - WEEK + rng.randi_range(0, 2 * WEEK - 1)
		store.add_score(player, GAME, score, 0.5, "{}", at)
		for pair: Array in [[best_all, true], [best_week, at >= MONDAY]]:
			var table: Dictionary = pair[0]
			if not pair[1]:
				continue
			var held: Array = table.get(player, [-1, 0])
			if score > held[0] or (score == held[0] and at < held[1]):
				table[player] = [score, at]
	store.add_score(ids[0], "other_game", 999, 1.0, "{}", MONDAY)
	store._exec("COMMIT")
	var expected := func(table: Dictionary, limit: int) -> Array:
		var keys := table.keys()
		keys.sort_custom(func(x: int, y: int) -> bool:
			if table[x][0] != table[y][0]:
				return table[x][0] > table[y][0]
			if table[x][1] != table[y][1]:
				return table[x][1] < table[y][1]
			return x < y)
		return keys.slice(0, limit).map(func(id: int) -> Dictionary: return {"player_id": id, "name": "P%d" % ids.find(id), "score": int(table[id][0])})
	for limit in [5, 50, 250]:
		var started := Time.get_ticks_usec()
		var rows := store.board(GAME, 0, limit)
		var spent_ms := (Time.get_ticks_usec() - started) / 1000.0
		check_eq(Array(rows), expected.call(best_all, limit), "All time, top %d: each player's best, the earlier first on a tie" % limit)
		check_eq(Array(rows), _old_board(store, GAME, 0, limit), "and the same rows as the old query")
		check(spent_ms < 200.0, "in %.1f ms over 5,000 rounds" % spent_ms)
	var week := store.board(GAME, MONDAY, 50)
	check_eq(Array(week), expected.call(best_week, 50), "This week (since): only this week's rounds count")
	check_eq(Array(week), _old_board(store, GAME, MONDAY, 50), "and the same rows as the old query")
	var ties := 0
	for index in range(1, week.size()):
		if week[index].score == week[index - 1].score:
			ties += 1
	check(ties > 0, "The data has equal bests to order (%d)" % ties)
	check(store.board("other_game", 0, 5).size() == 1 and store.board(GAME, 0, 5, "a_song").is_empty(), "Other games and songs keep boards of their own")
	store.close()


## A real Arcade summary as a client sends it, with real throws (ShootoutThrows; SEC-H2: the server replays them):
## `makes` makes spread evenly over `attempts` throws, the first ones Hoàn hảo, then a Bóng sạch, the rest lăn vành, so
## that it scores `points`.
func _summary(makes: int, attempts: int, points: int, mode: String = "arcade") -> Dictionary:
	var summary := _play(makes, attempts, points - int(_play(makes, attempts, 0).points))
	check_eq(int(summary.points), points, "(test data: %d of %d can score %d)" % [makes, attempts, points])
	summary.mode = mode
	return summary


func _play(makes: int, attempts: int, extra: int) -> Dictionary:
	var grades: Array = []
	for index in attempts:
		if (index + 1) * makes / attempts == index * makes / attempts:
			grades.append(ShootoutRules.Grade.MISS)
			continue
		var grade := ShootoutRules.Grade.RIM_IN
		if extra >= SHOOTOUT.perfect_bonus:
			grade = ShootoutRules.Grade.PERFECT
			extra -= SHOOTOUT.perfect_bonus
		elif extra >= SHOOTOUT.swish_bonus and extra > 0:
			grade = ShootoutRules.Grade.SWISH
			extra -= SHOOTOUT.swish_bonus
		grades.append(grade)
	return ShootoutThrows.summary_of(SHOOTOUT, grades)


## Puts `peer` at `where` on the server and on its client.
func _stand(server: NetServer, client: Dictionary, peer: int, where: Vector2) -> void:
	(client.player as Node2D).position = where
	server.lobby.room(RoomRules.PUBLIC_CODE).player_node(peer).net_position = where


func _test_server() -> void:
	var server := NetTestSupport.start_server(self)
	var now := [MONDAY + 3600]
	server.scores.clock = func() -> int: return now[0]
	var a: Dictionary = NetTestSupport.make_client(self, "A")
	var b: Dictionary = NetTestSupport.make_client(self, "B")
	var net_a := a.net as NetClient
	var net_b := b.net as NetClient
	for net: NetClient in [net_a, net_b]:
		net.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net_a.is_online() and net_b.is_online()), "Two clients connect")
	check(await NetTestSupport.login(self, a, "Minh Khoa") and await NetTestSupport.login(self, b, "Bao Ngoc"), "and log in")
	net_a.join("Minh Khoa", RoomRules.PUBLIC_CODE)
	net_b.join("Bao Ngoc", RoomRules.PUBLIC_CODE)
	var a_id := net_a.api.get_unique_id()
	var b_id := net_b.api.get_unique_id()
	var room := func() -> NetRoom: return server.lobby.room(RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return room.call().player_node(a_id) != null and room.call().player_node(b_id) != null), "Both are in the room")
	var answers := record(net_a.round_result)
	var boards := record(net_a.board_received)
	var progress := record(net_a.progress_received)
	var answered := func(count: int) -> bool:
		return await NetTestSupport.wait_until(self, func() -> bool: return answers.size() >= count)
	var reason := func() -> int: return int(answers.back()[0].get("reason", -1)) if not answers.is_empty() else -1

	net_a.finish_round(GAME, _summary(5, 10, 12))
	check(await answered.call(1) and reason.call() == ServerScores.Refusal.NO_ROUND, "A summary without an open round is refused")
	net_a.open_round(GAME, COURT)
	check(await answered.call(2) and reason.call() == ServerScores.Refusal.NOT_AT_COURT, "A round opened away from the court is refused")
	_stand(server, a, a_id, COURT_AT)
	_stand(server, b, b_id, COURT_AT + Vector2(20, 10))
	await ticks(5)
	net_a.open_round(GAME, COURT)
	await ticks(10)
	now[0] += 30
	net_a.finish_round(GAME, _summary(5, 10, 12))
	check(await answered.call(3) and reason.call() == ServerScores.Refusal.TOO_EARLY, "A summary after 30 s is too early")
	net_a.open_round(GAME, COURT)
	await ticks(10)
	now[0] += 61
	var no_throws := _summary(5, 10, 12)
	no_throws.erase("throws")
	net_a.finish_round(GAME, no_throws)
	check(await answered.call(4) and reason.call() == ServerScores.Refusal.IMPOSSIBLE, "A summary without its throws is refused")
	net_a.open_round(GAME, COURT)
	await ticks(10)
	now[0] += 61
	net_a.finish_round(GAME, _summary(5, 10, 12, "practice"))
	check(await answered.call(5) and reason.call() == ServerScores.Refusal.IMPOSSIBLE, "A Luyện tập round is refused")
	var a_account := server.login.account_of(a_id)
	check_eq(server.accounts.best_score(a_account, GAME), -1, "and nothing was saved")

	net_a.open_round(GAME, COURT)
	await ticks(10)
	now[0] += 62
	net_a.finish_round(GAME, _summary(12, 20, 36))
	check(await answered.call(6), "A valid round is answered")
	var saved: Dictionary = answers.back()[0]
	check(saved.saved and int(saved.score) == 36 and int(saved.best) == 36 and saved.new_record and int(saved.rank_week) == 1, "and saved as a new record, first this week (%s)" % saved)
	check_eq(saved.get("previous"), {}, "A first saved round has no round before it (refused ones do not count)")
	check((saved.items as Array).is_empty(), "12 makes give no headband")
	net_a.request_board(GAME, COURT)
	check(await NetTestSupport.wait_until(self, func() -> bool: return boards.size() >= 1), "The leaderboard comes")
	var board: Dictionary = boards.back()[0]
	var top: Array = board.week.top
	check(top.size() == 1 and top[0].name == "Minh Khoa" and int(top[0].score) == 36 and top[0].mine and int(top[0].rank) == 1, "with A first this week (%s)" % [top])
	check(int(board.week.own.rank) == 1 and int(board.best) == 36, "A's own row and best")
	check_eq(int(board.watching), 1, "Đang xem: B stands at the court")

	net_a.open_round(GAME, COURT)
	await ticks(10)
	now[0] += 62
	net_a.finish_round(GAME, _summary(20, 30, 90))
	check(await answered.call(7), "A round of 20 makes is answered")
	check(answers.back()[0].items == ["item_headband"] and answers.back()[0].new_record, "and gives the headband with the new record")
	var previous: Dictionary = answers.back()[0].get("previous", {})
	check(int(previous.get("makes", -1)) == 12 and int(previous.get("attempts", -1)) == 20, "and carries the round before it: 12/20 (%s)" % previous)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		var state := GameState.new()
		return not progress.is_empty() and state.apply_progress_json(progress.back()[0]) and state.items.has(&"item_headband")), "The client's progress has the headband")
	check(server.progress.state_of(a_id).items.has(&"item_headband"), "and so has the server's")
	var profiles := record(net_a.profile_saved)
	net_a.save_profile("Minh Khoa", &"major_se", AvatarLook.new().to_json().replace('"accessory":""', '"accessory":"headband"'))
	check(await NetTestSupport.wait_until(self, func() -> bool: return profiles.size() == 1), "The headband may now be worn")
	net_a.open_round(GAME, COURT)
	await ticks(10)
	now[0] += 62
	net_a.finish_round(GAME, _summary(21, 30, 70))
	check(await answered.call(8) and (answers.back()[0].items as Array).is_empty() and not answers.back()[0].new_record, "A second 20-make round gives nothing again and is no record")

	# SEC-02 (audit 2026-12-11): 60 Hoàn hảo of 60 throws, with no throws to replay (SEC-H2).
	var all_in := {"mode": "arcade", "makes": 60, "attempts": 60, "best_streak": 60, "bonus_points": 1770, "clean_makes": 60,
			"perfect_makes": 60, "accuracy": 1.0, "points": 2070}
	net_a.open_round(GAME, COURT)
	await ticks(10)
	now[0] += 62
	net_a.finish_round(GAME, all_in)
	check(await answered.call(9) and reason.call() == ServerScores.Refusal.IMPOSSIBLE, "60/60 with %d points is refused" % int(all_in.points))
	check_eq(server.accounts.best_score(a_account, GAME), 90, "and A's record stays")
	# SEC-H2 (audit 2026-12-12): the PoC's numbers (51/51 Hoàn hảo, 1503 points) on a real round's throws.
	var forged := _summary(5, 10, 12).merged({"makes": 51, "attempts": 51, "points": 1503, "best_streak": 51,
			"bonus_points": 1275, "clean_makes": 51, "perfect_makes": 51, "accuracy": 1.0}, true)
	net_a.open_round(GAME, COURT)
	await ticks(10)
	now[0] += 62
	net_a.finish_round(GAME, forged)
	check(await answered.call(10), "The PoC's numbers with a real round's throws are answered")
	var recounted: Dictionary = answers.back()[0]
	check(recounted.saved and int(recounted.score) == 12 and not recounted.new_record and (recounted.items as Array).is_empty(),
			"and saved as the server's replay counts them: 12 points, no record, no headband (%s)" % recounted)
	check(server.accounts.best_score(a_account, GAME) == 90 and int(server.accounts.last_detail(a_account, GAME, "").get("makes", -1)) == 5,
			"A's record stays and the row keeps the replay's 5 makes")

	var b_answers := record(net_b.round_result)
	now[0] += WEEK
	net_b.open_round(GAME, COURT)
	await ticks(10)
	now[0] += 62
	net_b.finish_round(GAME, _summary(18, 25, 60))
	check(await NetTestSupport.wait_until(self, func() -> bool: return b_answers.size() == 1) and b_answers[0][0].saved, "B saves a round next week")
	net_a.request_board(GAME, COURT)
	check(await NetTestSupport.wait_until(self, func() -> bool: return boards.size() >= 2), "A asks again")
	board = boards.back()[0]
	check(board.week.top.size() == 1 and board.week.top[0].name == "Bao Ngoc" and int(board.week.own.rank) == 0, "The new week has only B; A is not on it")
	check(board.all.top.map(func(row: Dictionary) -> String: return row.name) == ["Minh Khoa", "Bao Ngoc"], "All time keeps A first")
	check(not board.has("rival") and BoardRival.text(board) == "", "A leads its friends: the board names no rival")
	var b_boards := record(net_b.board_received)
	net_b.request_board(GAME, COURT)
	check(await NetTestSupport.wait_until(self, func() -> bool: return b_boards.size() >= 1), "B asks for the board")
	check(not (b_boards.back()[0] as Dictionary).has("rival"), "A is not B's friend yet: no rival")
	server.accounts.add_friend_request(server.login.account_of(a_id), server.login.account_of(b_id), now[0])
	server.accounts.accept_friend(server.login.account_of(a_id), server.login.account_of(b_id))
	net_b.request_board(GAME, COURT)
	check(await NetTestSupport.wait_until(self, func() -> bool: return b_boards.size() >= 2), "and again once they are friends")
	var b_board: Dictionary = b_boards.back()[0]
	check(str(b_board.get("rival", {}).get("name", "")) == "Minh Khoa" and int(b_board.rival.score) > int(b_board.best), "The board names A, the friend ahead of B (%s)" % [b_board.get("rival")])
	check_eq(BoardRival.text(b_board), BoardRival.FORMAT % [int(b_board.rival.score) - int(b_board.best), "Minh Khoa"], "and the line says how many points are left")
	# PERF-01: BOARD_BURST requests at once, then BOARD_PER_SECOND a second; one over the limit is still answered, with
	# the last board sent for that game, variant and place (no query), or an empty board when none was sent.
	var t := [1000.0]
	server.scores.uptime = func() -> float: return t[0]
	var before := b_boards.size()
	for repeat in 5:
		net_b.request_board(GAME, COURT)
	check(await NetTestSupport.wait_until(self, func() -> bool: return b_boards.size() - before == 5), "Five leaderboard requests at once: all five are answered")
	var last_real: Dictionary = b_boards[before + int(ServerScores.BOARD_BURST) - 1][0]
	check(b_boards.slice(before + int(ServerScores.BOARD_BURST)).all(func(args: Array) -> bool: return args[0] == last_real),
			"the two over the limit with the last board sent")
	t[0] += 0.5
	net_b.request_board(GAME, COURT)
	check(await NetTestSupport.wait_until(self, func() -> bool: return b_boards.size() - before == 6), "half a second later, still over the limit, one more answer")
	check_eq(b_boards.back()[0], last_real, "again the last board sent")
	net_b.request_board(GAME, &"loc_other_court")
	check(await NetTestSupport.wait_until(self, func() -> bool: return b_boards.size() - before == 7), "A board never sent before, over the limit, is answered")
	var empty: Dictionary = b_boards.back()[0]
	check(str(empty.game) == GAME and str(empty.variant) == "" and (empty.week.top as Array).is_empty()
			and (empty.all.top as Array).is_empty() and int(empty.best) == -1, "with an empty board of that game (%s)" % [empty])
	check_eq(empty, JSON.parse_string(JSON.stringify(ServerScores.empty_board(GAME, ""))), "(ServerScores.empty_board)")
	t[0] += 1.0
	server.accounts.add_score(server.login.account_of(b_id), GAME, 99, 1.0, "{}", now[0], "")
	net_b.request_board(GAME, COURT)
	check(await NetTestSupport.wait_until(self, func() -> bool: return b_boards.size() - before == 8), "one second later one more")
	check(int(b_boards.back()[0].best) == 99, "is a fresh board, with B's new best")
	var a_boards := boards.size()
	net_a.request_board(GAME, COURT)
	check(await NetTestSupport.wait_until(self, func() -> bool: return boards.size() == a_boards + 1), "Another peer has a bucket of its own")
	check(server.scores._board_limit._buckets.has(b_id), "B's bucket is kept while it is connected")
	net_b.disconnect_from_server()
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.room_of(b_id).is_empty()), "B disconnects")
	check(not server.scores._board_limit._buckets.has(b_id) and not server.scores._boards_sent.has(b_id), "and its bucket and boards are forgotten")
	NetTestSupport.cleanup(server, [a, b])
	await ticks(2)


## NET-06: A opens a round, its connection ends, and the same account logs in again on a new connection: the round is
## the new connection's and its summary is saved. A round whose account came back after RESUME_SECONDS is gone.
func _test_round_survives_drop() -> void:
	var server := NetTestSupport.start_server(self)
	var now := [MONDAY + 3600]
	server.scores.clock = func() -> int: return now[0]
	var a: Dictionary = NetTestSupport.make_client(self, "A")
	var net_a := a.net as NetClient
	# Connects, logs in as Minh Khoa, joins the shared room at the court; returns the new peer.
	var come_in := func() -> int:
		net_a.connect_to(NetTestSupport.url(server))
		if not await NetTestSupport.wait_until(self, func() -> bool: return net_a.is_online()):
			return 0
		if not await NetTestSupport.login(self, a, "Minh Khoa"):
			return 0
		net_a.join("Minh Khoa", RoomRules.PUBLIC_CODE)
		var peer := net_a.api.get_unique_id()
		if not await NetTestSupport.wait_until(self, func() -> bool:
				return server.lobby.room(RoomRules.PUBLIC_CODE).player_node(peer) != null):
			return 0
		_stand(server, a, peer, COURT_AT)
		await ticks(5)
		return peer
	var drop := func(peer: int) -> bool:
		net_a.disconnect_from_server()
		return await NetTestSupport.wait_until(self, func() -> bool: return not server.login.is_logged_in(peer))
	var answers := record(net_a.round_result)
	var answered := func(count: int) -> bool:
		return await NetTestSupport.wait_until(self, func() -> bool: return answers.size() >= count)

	var first: int = await come_in.call()
	check(first != 0, "A is at the court")
	var account := server.login.account_of(first)
	net_a.open_round(GAME, COURT)
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.scores._rounds.has(account)), "and opens a round")
	check(await drop.call(first), "A's connection ends mid-round")
	check(server.scores._rounds.has(account) and server.scores._round_of(first).is_empty(), "The round waits for the account, no connection's now")
	now[0] += 30
	var second: int = await come_in.call()
	check(second != 0 and second != first and server.login.account_of(second) == account, "The same account logs in again on a new connection")
	check_eq(server.scores.open_place(second, GAME, ""), String(COURT), "The round is the new connection's")
	now[0] += 32
	net_a.finish_round(GAME, _summary(12, 20, 36))
	check(await answered.call(1) and answers.back()[0].saved and int(answers.back()[0].score) == 36, "and its summary is saved (%s)" % [answers.back()[0] if not answers.is_empty() else {}])
	check(not server.scores._rounds.has(account), "The round is closed")

	net_a.open_round(GAME, COURT)
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.scores._rounds.has(account)), "A opens another round")
	check(await drop.call(second), "and loses the connection again")
	now[0] += ServerScores.RESUME_SECONDS + 1
	var third: int = await come_in.call()
	check(third != 0, "A comes back after %d s" % (ServerScores.RESUME_SECONDS + 1))
	check(not server.scores._rounds.has(account), "The round is gone")
	now[0] += 62
	net_a.finish_round(GAME, _summary(12, 20, 36))
	check(await answered.call(2) and int(answers.back()[0].get("reason", -1)) == ServerScores.Refusal.NO_ROUND, "and its summary is refused: no open round")
	NetTestSupport.cleanup(server, [a])
	await ticks(2)


## The INSERT fails (a trigger aborts it, as a full or locked disk would): nothing says the round was saved.
func _test_failed_insert() -> void:
	var server := NetTestSupport.start_server(self)
	var now := [MONDAY + 3600]
	server.scores.clock = func() -> int: return now[0]
	var a: Dictionary = NetTestSupport.make_client(self, "A")
	var net := a.net as NetClient
	net.connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return net.is_online()) and await NetTestSupport.login(self, a, "Minh Khoa"), "A client logs in")
	net.join("Minh Khoa", RoomRules.PUBLIC_CODE)
	var peer := net.api.get_unique_id()
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return server.lobby.room(RoomRules.PUBLIC_CODE) != null and server.lobby.room(RoomRules.PUBLIC_CODE).player_node(peer) != null), "and is in the room")
	_stand(server, a, peer, COURT_AT)
	await ticks(5)
	var account := server.login.account_of(peer)
	var drl := server.accounts.drl_total(account)
	var answers := record(net.round_result)
	var saved := record(server.scores.round_saved)
	var recorded := record(server.scores.round_recorded)
	var lessons := record(server.classroom.lesson_saved)
	var lesson := {"subject": "net", "score": 3000, "correct": 5, "total": 5, "rank": 1, "count": 12, "passed": true}
	check(server.accounts._exec("CREATE TRIGGER no_scores BEFORE INSERT ON scores BEGIN SELECT RAISE(ABORT, 'test'); END"), "The database refuses new scores")
	check_eq(server.accounts.add_score(account, GAME, 1, 0.5, "{}", now[0]), 0, "add_score answers 0")

	# 20 makes would earn the headband.
	net.open_round(GAME, COURT)
	await ticks(10)
	now[0] += 62
	net.finish_round(GAME, _summary(20, 30, 60))
	check(await NetTestSupport.wait_until(self, func() -> bool: return answers.size() >= 1), "The round is answered")
	check_eq(answers[0][0] if not answers.is_empty() else {}, {"game": GAME, "saved": false, "reason": float(ServerScores.Refusal.NOT_SAVED)}, "as not saved, with the reason")
	check_eq(server.classroom._save_lesson(peer, lesson), {"saved": false}, "A lesson is not saved either")
	check(saved.is_empty() and recorded.is_empty() and lessons.is_empty(), "Nothing says a round was saved")
	check(not server.progress.state_of(peer).items.has(&"item_headband"), "No headband")
	check_eq(server.accounts.drl_total(account), drl, "No ĐRL")
	check_eq(server.accounts.best_score(account, GAME), -1, "No row")

	# The database is back: the next round is saved as usual.
	server.accounts._exec("DROP TRIGGER no_scores")
	net.open_round(GAME, COURT)
	await ticks(10)
	now[0] += 62
	net.finish_round(GAME, _summary(20, 30, 60))
	check(await NetTestSupport.wait_until(self, func() -> bool: return answers.size() >= 2) and answers[1][0].saved
			and answers[1][0].items == ["item_headband"], "The next round is saved, with the headband")
	check(bool(server.classroom._save_lesson(peer, lesson).saved), "and so is a lesson")
	check(saved.size() == 2 and recorded.size() == 1 and lessons.size() == 1 and server.accounts.drl_total(account) > drl, "with their signals and ĐRL")
	NetTestSupport.cleanup(server, [a])
	await ticks(2)


func _test_shell() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var server := NetTestSupport.start_server(self)
	var now := [MONDAY + 7200]
	server.scores.clock = func() -> int: return now[0]
	server.daily.clock = server.scores.clock
	# Today's only challenge: 5 makes in one Ném bóng round.
	var pool := DailyChallengeList.new()
	pool.challenges.append(BasketballWiring.shootout_challenges()["daily_shootout_makes"])
	server.daily.pool = pool
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	check(await NetTestSupport.login_shell(self, game, "Thanh Tam"), "The shell logs in")
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.chat_panel.visible), "and joins UIT")
	var peer := game.net.api.get_unique_id()
	var node := func() -> RemotePlayer: return server.lobby.room(RoomRules.PUBLIC_CODE).player_node(peer)
	check(await NetTestSupport.wait_until(self, func() -> bool: return node.call() != null), "The server spawns the player")
	game.gameplay.player.global_position = COURT_AT
	(node.call() as RemotePlayer).net_position = COURT_AT
	await ticks(5)
	var basketball := game.minigames.basketball
	check(basketball.open(COURT), "The court menu opens")
	var menu := basketball.screen as CourtMenu
	check(await NetTestSupport.wait_until(self, func() -> bool: return (menu.get_node("%Watching") as Label).text == "Đang xem: 0 người"), "Online the menu shows the watchers")
	check_eq((menu.get_node("%TopWeek") as Label).text, "Top tuần: —", "and no leader yet")
	(menu.get_node("%PlayShootout") as Button).pressed.emit()
	await ticks(10)
	var account := server.login.account_of(peer)
	check(str(server.scores._round_of(peer).get("game", "")) == GAME and server.scores._rounds.has(account), "Arcade opens a round on the server, for the account")
	now[0] += 62
	var toast := game.toast
	var answers := record(game.net.round_result)
	# SEC-H2: a whole round played through the screen; the server replays its throws.
	var played := await _play_fastest(basketball.screen as ShootoutScreen)
	var points := int(played.get("points", -1))
	check(int(played.get("makes", 0)) >= ShootoutRules.HEADBAND_MAKES and (played.get("throws", []) as PackedFloat32Array).size() == int(played.attempts) * ShootoutRules.THROW_SIZE,
			"A round played through the screen: %d/%d, %d points, every throw recorded" % [int(played.get("makes", 0)), int(played.get("attempts", 0)), points])
	var result := basketball.screen as ShootoutResult
	check(await NetTestSupport.wait_until(self, func() -> bool: return (result.get_node("%BoardRows") as Control).get_child_count() > 0), "The result shows the leaderboard")
	check(not answers.is_empty() and answers[0][0].saved and int(answers[0][0].score) == points, "The server saved the round as the screen counted it (%s)" % [answers[0][0] if not answers.is_empty() else {}])
	check(server.accounts.best_score(account, GAME) == points and int(server.accounts.last_detail(account, GAME, "").get("makes", -1)) == int(played.makes),
			"its replay's points and makes are in the database")
	check_eq((result.get_node("%PointsLabel") as Label).text, ShootoutResult.POINTS_FORMAT % points, "The result shows the saved points")
	check(not (result.get_node("%Status") as Control).visible and (result.get_node("%NewRecord") as Control).visible, "with the new record")
	check_eq((result.get_node("%HeadbandLabel") as Label).text, "Đã mở khóa Băng đô!", "and the headband unlocked")
	check(not (result.get_node("%PreviousLabel") as Control).visible, "A first round has no Lượt trước")
	var challenge := result.get_node("%ChallengeLabel") as Label
	check(await NetTestSupport.wait_until(self, func() -> bool: return challenge.visible), "The daily list after the round shows the challenge line")
	check(challenge.text == "Xong thử thách · 5/5 quả" and challenge.theme_type_variation == &"OnlineGoodTitle", "This round finished today's challenge (%s)" % challenge.text)
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.gameplay.inventory.has_item(&"item_headband")), "The headband reaches the inventory")
	check(toast.current() == "Nhận: Băng đô" or toast._queue.has("Nhận: Băng đô"), "with its notice")
	check_eq(basketball.best_points, points, "The record is the server's")
	(result.get_node("%AllTime") as Button).button_pressed = true
	check(result.tab() == "all" and (result.get_node("%BoardRows") as Control).get_child_count() == 1, "Mọi lúc shows the all-time board")
	(result.get_node("%Leave") as Button).pressed.emit()
	await ticks(2)
	check(basketball.open(COURT), "The menu opens again")
	menu = basketball.screen as CourtMenu
	check(await NetTestSupport.wait_until(self, func() -> bool: return (menu.get_node("%TopWeek") as Label).text == "Top tuần: Thanh Tam · %d điểm" % points), "with the week's leader")
	check_eq((menu.get_node("%RecordChip") as Label).text, "Kỷ lục: %d điểm" % points, "and the record")
	(menu.get_node("%PlayShootout") as Button).pressed.emit()
	await ticks(10)
	now[0] += 62
	basketball._show_result(_summary(3, 9, 6))
	result = basketball.screen as ShootoutResult
	var previous := result.get_node("%PreviousLabel") as Label
	check(await NetTestSupport.wait_until(self, func() -> bool: return previous.visible), "The next round shows the round before")
	check_eq(previous.text, "Lượt trước %d/%d" % [int(played.makes), int(played.attempts)], "with its makes and attempts")
	check_eq((result.get_node("%MakesValue") as Label).text, "3 / 9 quả", "beside this round's")
	await ticks(20)
	check(not (result.get_node("%ChallengeLabel") as Control).visible, "A challenge done before this round shows no line")
	basketball.close()
	server.scores._rounds.erase(account)
	basketball.open(COURT)
	(basketball.screen.get_node("%PlayPractice") as Button).pressed.emit()
	await ticks(10)
	basketball._start_shootout(true, 5)
	await ticks(10)
	check((basketball.screen as ShootoutScreen).practice and not server.scores._rounds.has(account), "Luyện tập and Tập góc này open no round on the server")
	basketball.close()
	game.net.disconnect_from_server()
	game.queue_free()
	server.stop()
	server.queue_free()
	await ticks(2)


## Plays `screen`'s Arcade round as fast as the screen allows (shootout_test's fastest round): every throw a swipe at the
## rim the moment the ball can be aimed. Returns the round's summary.
func _play_fastest(screen: ShootoutScreen) -> Dictionary:
	var finishes := record(screen.round_finished)
	var at := Vector2(500, 200)
	for frame in 5400:
		if not finishes.is_empty():
			break
		if screen._can_press_aim() and not screen.aiming:
			var drag := screen.camera.swipe_for_rim(screen.params.spot_point(screen.rules.spot_index))
			for step in 3:
				var event: InputEvent
				if step == 1:
					var motion := InputEventMouseMotion.new()
					motion.position = at + drag
					motion.button_mask = MOUSE_BUTTON_MASK_LEFT
					event = motion
				else:
					var button := InputEventMouseButton.new()
					button.button_index = MOUSE_BUTTON_LEFT
					button.pressed = step == 0
					button.position = at if step == 0 else at + drag
					event = button
				root.push_input(event, true)
		await ticks(1)
	return finishes[0][0] if not finishes.is_empty() else {}


## Round A's answer comes while round B's result is open: B's page follows B's answer only.
func _test_late_answer() -> void:
	var host := Control.new()
	root.add_child(host)
	var net := FakeNet.new()
	var basketball := BasketballWiring.new(ModeController.new(), host)
	basketball.bind_net(net)
	var challenge := func(progress: int) -> Dictionary:
		return {"challenges": [{"id": "daily_shootout_makes", "progress": progress, "target": 9, "done": progress >= 9}]}
	net.daily_received.emit(challenge.call(0))
	# Plays rounds A and B; returns B's result, with both answers missing.
	var two_rounds := func() -> ShootoutResult:
		for round_number in 2:
			basketball._start_shootout()
			basketball._show_result(_summary(3, 9, 6))
		return basketball.screen as ShootoutResult
	var saved := func(record: bool, items: Array, makes: int) -> Dictionary:
		return {"game": GAME, "saved": true, "score": 6, "best": 60, "new_record": record, "items": items, "previous": {"makes": makes, "attempts": 10}}
	var refused := func(reason: int) -> Dictionary: return {"game": GAME, "saved": false, "reason": reason}

	var result: ShootoutResult = two_rounds.call()
	var status := result.get_node("%Status") as Label
	var items := record(basketball.items_received)
	check_eq(net.results_sent, 2, "Each round is sent once")
	net.round_result.emit(saved.call(true, ["item_headband"], 1))
	net.daily_received.emit(challenge.call(3))
	check(status.text == ShootoutResult.SAVING and not (result.get_node("%NewRecord") as Control).visible
			and not (result.get_node("%PreviousLabel") as Control).visible, "A's answer does not say B was saved (%s)" % status.text)
	check(not (result.get_node("%ChallengeLabel") as Control).visible, "nor does A's daily list give B its line")
	check(items.size() == 1 and basketball.best_points == 60, "What A earned is kept all the same")
	check(not (result.get_node("%Replay") as Button).disabled, "Chơi lại stays open")
	net.round_result.emit(saved.call(false, [], 2))
	net.daily_received.emit(challenge.call(6))
	check(status.text != ShootoutResult.SAVING and (result.get_node("%PreviousLabel") as Label).text == ShootoutResult.PREVIOUS_FORMAT % [2, 10], "B's answer changes B's page")
	check((result.get_node("%ChallengeLabel") as Label).visible and (result.get_node("%ChallengeLabel") as Label).text.contains("6/9"), "and B's daily list gives its line")

	result = two_rounds.call()
	status = result.get_node("%Status") as Label
	net.round_result.emit(refused.call(ServerScores.Refusal.NOT_SAVED))
	check_eq(status.text, ShootoutResult.SAVING, "A's refusal is not B's")
	net.round_result.emit(saved.call(false, [], 4))
	net.daily_received.emit(challenge.call(7))
	check((result.get_node("%PreviousLabel") as Control).visible and (result.get_node("%ChallengeLabel") as Control).visible, "B is saved, with its challenge line")

	# A's round was refused when it opened: that answer is not the one for a result.
	net.round_result.emit(refused.call(ServerScores.Refusal.NOT_AT_COURT))
	result = two_rounds.call()
	status = result.get_node("%Status") as Label
	net.round_result.emit(refused.call(ServerScores.Refusal.NOT_AT_COURT))
	net.round_result.emit(refused.call(ServerScores.Refusal.NO_ROUND))
	check_eq(status.text, ShootoutResult.SAVING, "A round refused when it opened does not use up B's answer")
	net.round_result.emit(saved.call(false, [], 4))
	check(status.text != ShootoutResult.SAVING, "B's own does")

	# The connection was lost with an answer on the way: the new one starts afresh.
	result = two_rounds.call()
	net.connected.emit()
	basketball._start_shootout()
	basketball._show_result(_summary(3, 9, 6))
	result = basketball.screen as ShootoutResult
	net.round_result.emit(saved.call(false, [], 5))
	check((result.get_node("%PreviousLabel") as Control).visible, "After a lost connection the next answer counts again")
	basketball._swap(null)
	host.queue_free()
	net.free()
	await ticks(1)
