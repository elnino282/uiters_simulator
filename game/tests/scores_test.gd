extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/scores_test.gd
## G6b, PD-047/048: Ném bóng scores live on the server. The Vietnam week (Monday 00:00, UTC+7); AccountStore schema 3
## (scores, migrated from a schema 2 file): best scores, one leaderboard row per player, ranks, the week filter.
## ServerScores with real clients: no round, a round opened away from the court, a summary sent too early, impossible
## numbers and Luyện tập are refused; an accepted round is saved with its record and rank; the leaderboard (top, own
## row, "Đang xem"); 20 makes give the headband once, and the headband may then be worn. The shell online: the court
## menu shows the record, the week's leader and the watchers; a round sent from the game is saved, the result shows the
## leaderboard (both tabs) and the headband, with its notice.

const GAME_SCENE := "res://scenes/main/game.tscn"
const V2_DB := "user://test_scores_v2.db"
const TEST_SETTINGS := "user://test_scores_settings.cfg"
const GAME := ShootoutRules.GAME_ID
const COURT := &"loc_basketball_court_1"
const COURT_AT := Vector2(478, -1886)
## Monday 2026-11-16 00:00 in Vietnam (UTC+7).
const MONDAY := 1794762000
const WEEK := 7 * 86400


func run_tests() -> void:
	_test_week()
	_test_store()
	await _test_server()
	await _test_shell()
	for path in [V2_DB, TEST_SETTINGS]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_week() -> void:
	check_eq(ServerScores.week_start(MONDAY), MONDAY, "Monday 00:00 starts its own week")
	check_eq(ServerScores.week_start(MONDAY + WEEK - 1), MONDAY, "Sunday 23:59:59 is still that week")
	check_eq(ServerScores.week_start(MONDAY - 1), MONDAY - WEEK, "Sunday 23:59:59 before belongs to the week before")
	check_eq(ServerScores.week_start(MONDAY + 3 * 3600), MONDAY, "03:00 Monday in Vietnam is Sunday in UTC, but the same week")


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


## A valid Arcade summary with `makes` makes of `attempts` and `points` points.
func _summary(makes: int, attempts: int, points: int, mode: String = "arcade") -> Dictionary:
	return {"mode": mode, "makes": makes, "attempts": attempts, "points": points,
			"accuracy": float(makes) / attempts if attempts > 0 else 0.0, "best_streak": mini(makes, 3),
			"bonus_points": 0, "clean_makes": 0, "perfect_makes": 0}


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
	net_a.finish_round(GAME, _summary(5, 10, 999))
	check(await answered.call(4) and reason.call() == ServerScores.Refusal.IMPOSSIBLE, "Impossible numbers are refused")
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
	net_a.finish_round(GAME, _summary(12, 20, 30))
	check(await answered.call(6), "A valid round is answered")
	var saved: Dictionary = answers.back()[0]
	check(saved.saved and int(saved.score) == 30 and int(saved.best) == 30 and saved.new_record and int(saved.rank_week) == 1, "and saved as a new record, first this week (%s)" % saved)
	check((saved.items as Array).is_empty(), "12 makes give no headband")
	net_a.request_board(GAME, COURT)
	check(await NetTestSupport.wait_until(self, func() -> bool: return boards.size() >= 1), "The leaderboard comes")
	var board: Dictionary = boards.back()[0]
	var top: Array = board.week.top
	check(top.size() == 1 and top[0].name == "Minh Khoa" and int(top[0].score) == 30 and top[0].mine and int(top[0].rank) == 1, "with A first this week (%s)" % [top])
	check(int(board.week.own.rank) == 1 and int(board.best) == 30, "A's own row and best")
	check_eq(int(board.watching), 1, "Đang xem: B stands at the court")

	net_a.open_round(GAME, COURT)
	await ticks(10)
	now[0] += 62
	net_a.finish_round(GAME, _summary(20, 30, 60))
	check(await answered.call(7), "A round of 20 makes is answered")
	check(answers.back()[0].items == ["item_headband"] and answers.back()[0].new_record, "and gives the headband with the new record")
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
	net_a.finish_round(GAME, _summary(21, 30, 58))
	check(await answered.call(8) and (answers.back()[0].items as Array).is_empty() and not answers.back()[0].new_record, "A second 20-make round gives nothing again and is no record")

	var b_answers := record(net_b.round_result)
	now[0] += WEEK
	net_b.open_round(GAME, COURT)
	await ticks(10)
	now[0] += 62
	net_b.finish_round(GAME, _summary(18, 25, 50))
	check(await NetTestSupport.wait_until(self, func() -> bool: return b_answers.size() == 1) and b_answers[0][0].saved, "B saves a round next week")
	net_a.request_board(GAME, COURT)
	check(await NetTestSupport.wait_until(self, func() -> bool: return boards.size() >= 2), "A asks again")
	board = boards.back()[0]
	check(board.week.top.size() == 1 and board.week.top[0].name == "Bao Ngoc" and int(board.week.own.rank) == 0, "The new week has only B; A is not on it")
	check(board.all.top.map(func(row: Dictionary) -> String: return row.name) == ["Minh Khoa", "Bao Ngoc"], "All time keeps A first")
	NetTestSupport.cleanup(server, [a, b])
	await ticks(2)


func _test_shell() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var server := NetTestSupport.start_server(self)
	var now := [MONDAY + 7200]
	server.scores.clock = func() -> int: return now[0]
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
	var basketball := game.basketball
	check(basketball.open(COURT), "The court menu opens")
	var menu := basketball.screen as CourtMenu
	check(await NetTestSupport.wait_until(self, func() -> bool: return (menu.get_node("%Watching") as Label).text == "Đang xem: 0 người"), "Online the menu shows the watchers")
	check_eq((menu.get_node("%TopWeek") as Label).text, "Top tuần: —", "and no leader yet")
	(menu.get_node("%PlayShootout") as Button).pressed.emit()
	await ticks(10)
	check(server.scores._rounds.has(peer), "Arcade opens a round on the server")
	now[0] += 62
	var toast := game.toast
	basketball._show_result(_summary(20, 28, 64))
	var result := basketball.screen as ShootoutResult
	check_eq((result.get_node("%Status") as Label).text, "Đang lưu…", "The result waits for the server")
	check(await NetTestSupport.wait_until(self, func() -> bool: return (result.get_node("%BoardRows") as Control).get_child_count() > 0), "then shows the leaderboard")
	check(not (result.get_node("%Status") as Control).visible and (result.get_node("%NewRecord") as Control).visible, "with the new record")
	check_eq((result.get_node("%HeadbandLabel") as Label).text, "Đã mở khóa Băng đô!", "and the headband unlocked")
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.gameplay.inventory.has_item(&"item_headband")), "The headband reaches the inventory")
	check(toast.current() == "Nhận: Băng đô" or toast._queue.has("Nhận: Băng đô"), "with its notice")
	check_eq(basketball.best_points, 64, "The record is the server's")
	(result.get_node("%AllTime") as Button).button_pressed = true
	check(result.tab() == "all" and (result.get_node("%BoardRows") as Control).get_child_count() == 1, "Mọi lúc shows the all-time board")
	(result.get_node("%Leave") as Button).pressed.emit()
	await ticks(2)
	check(basketball.open(COURT), "The menu opens again")
	menu = basketball.screen as CourtMenu
	check(await NetTestSupport.wait_until(self, func() -> bool: return (menu.get_node("%TopWeek") as Label).text == "Top tuần: Thanh Tam · 64 điểm"), "with the week's leader")
	check_eq((menu.get_node("%RecordChip") as Label).text, "Kỷ lục: 64 điểm", "and the record")
	basketball.close()
	game.net.disconnect_from_server()
	game.queue_free()
	server.stop()
	server.queue_free()
	await ticks(2)
