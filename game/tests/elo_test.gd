extends SceneTreeTest
## godot --headless --path game --script res://tests/elo_test.gd
## G9, PD-055/056: Elo and the schema 4 store. EloRules: equal players move 16 points, a favourite wins little and
## loses much, changes of a 1v1 mirror each other, 2v2 uses the team means and gives teammates the same change, a
## player who left loses even on the winning side. AccountStore schema 4: a schema 3 file keeps its accounts and
## scores and gains the new tables; a rated match updates ratings, wins and losses in one transaction; an unrated one
## only keeps history; a failed transaction (or COMMIT) leaves nothing; the rating leaderboard and ranks.

const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")
const GAME := EloRules.GAME_ID
const V3_DB := "user://test_elo_v3.db"


func run_tests() -> void:
	_test_rules()
	_test_store()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(V3_DB))


func _test_rules() -> void:
	check(PARAMS.elo_k == 32 and PARAMS.elo_start == 1200, "K is 32 and ratings start at 1200")
	check(is_equal_approx(EloRules.expected(1200, 1200), 0.5), "Equal players expect half")
	check(EloRules.expected(1600, 1200) > 0.9 and is_equal_approx(EloRules.expected(1600, 1200) + EloRules.expected(1200, 1600), 1.0), "A 400-point favourite expects over 90 %; expectations add up to 1")
	check(EloRules.delta(1200, 1200, 1.0, 32) == 16 and EloRules.delta(1200, 1200, 0.0, 32) == -16, "Equal players win and lose 16")
	check(EloRules.delta(1600, 1200, 1.0, 32) < 5 and EloRules.delta(1600, 1200, 0.0, 32) < -25, "A favourite wins little and loses much")
	var single: Array = EloRules.team_deltas([1300], [1200], 1, [false], [false], 32)
	check(single[0][0] < 0 and single[1][0] > 0 and single[0][0] == -single[1][0], "In 1v1 the winner gains what the loser loses (%s)" % [single])
	var draw := EloRules.team_deltas([1400], [1200], -1, [false], [false], 32)
	check(draw[0][0] < 0 and draw[0][0] == -draw[1][0], "The underdog gains for a draw")
	var teams: Array = EloRules.team_deltas([1400, 1000], [1200, 1200], 0, [false, false], [false, false], 32)
	check(teams[0] == [16, 16] and teams[1] == [-16, -16], "2v2 uses the team means: teammates get the same change (%s)" % [teams])
	var left: Array = EloRules.team_deltas([1200, 1200], [1200, 1200], 0, [false, true], [false, false], 32)
	check(left[0] == [16, -16] and left[1] == [-16, -16], "A player who left loses even when its team wins (%s)" % [left])
	check(is_equal_approx(EloRules.mean([1000, 1400]), 1200.0), "The mean of a team")
	# SEC-L5: K halves for each rated match against the same opponents in the last day.
	check_eq([0, 1, 2, 3, 5, 6, 40].map(func(n: int) -> int: return EloRules.repeat_k(32, n)), [32, 16, 8, 4, 1, 0, 0],
			"Repeated opponents: K is 32, then 16, 8, 4… and 0 from the seventh match of the day")
	check(EloRules.repeat_k(32, -1) == 32, "No earlier match keeps K")
	check(EloRules.team_deltas([1200], [1200], 0, [false], [false], EloRules.repeat_k(32, 2))[0] == [4],
			"The third match of the day between two equal players moves 4 points instead of 16")


func _test_store() -> void:
	# A schema 3 file (G6b) keeps what it has and gains the G9 tables.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(V3_DB))
	var db: Object = ClassDB.instantiate(&"SQLite")
	db.set(&"path", ProjectSettings.globalize_path(V3_DB))
	db.set(&"verbosity_level", 0)
	db.call(&"open_db")
	db.call(&"query", "CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)")
	db.call(&"query", "INSERT INTO meta (key, value) VALUES ('schema_version', '3')")
	db.call(&"query", "CREATE TABLE players (id INTEGER PRIMARY KEY AUTOINCREMENT, google_sub TEXT NOT NULL UNIQUE, name TEXT NOT NULL DEFAULT '', major TEXT NOT NULL DEFAULT '', avatar_json TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL, progress_json TEXT NOT NULL DEFAULT '')")
	db.call(&"query", "CREATE TABLE scores (id INTEGER PRIMARY KEY AUTOINCREMENT, player_id INTEGER NOT NULL REFERENCES players(id), game TEXT NOT NULL, song_id TEXT NOT NULL DEFAULT '', score INTEGER NOT NULL, accuracy REAL NOT NULL DEFAULT 0, detail_json TEXT NOT NULL DEFAULT '', created_at INTEGER NOT NULL)")
	db.call(&"query", "INSERT INTO players (google_sub, name, created_at) VALUES ('google:3', 'Cũ', '2026-11-16')")
	db.call(&"query", "INSERT INTO scores (player_id, game, score, created_at) VALUES (1, 'basketball_shootout', 24, 100)")
	db.call(&"close_db")
	var old := AccountStore.new()
	check(old.open(V3_DB) and old.schema_version() == AccountStore.SCHEMA_VERSION, "A schema 3 file opens at the current schema")
	check(old.count() == 1 and old.best_score(1, "basketball_shootout") == 24, "Its account and its score are kept")
	check(old.rating(1, GAME, 1200) == 1200 and old.match_count() == 0, "and it starts without ratings or matches")
	old.close()

	var store := AccountStore.new()
	check(store.open(AccountStore.MEMORY) and store.schema_version() == AccountStore.SCHEMA_VERSION, "A new database is at the current schema")
	var an := int(store.find_or_create("dev:an", "An").id)
	var binh := int(store.find_or_create("dev:binh", "Bình").id)
	var chi := int(store.find_or_create("dev:chi", "Chi").id)
	check_eq(store.rating_row(an, GAME, 1200), {"rating": 1200, "wins": 0, "losses": 0}, "Before a rated match a player has the start rating")
	check(store.rating_rank(an, GAME) == 0 and store.rating_board(GAME, 5).is_empty(), "and is not on the leaderboard")
	var info := {"game": GAME, "mode": "friend_1v1", "room": "UIT", "court": "loc_basketball_court_1", "score_a": 11, "score_b": 7,
			"winner": 0, "rated": true, "started_at": 1000, "ended_at": 1200}
	var players: Array[Dictionary] = [
		{"player_id": an, "team": 0, "seat": 0, "left": false, "rating_before": 1200, "rating_after": 1216, "won": true},
		{"player_id": binh, "team": 1, "seat": 1, "left": false, "rating_before": 1200, "rating_after": 1184, "won": false}]
	check(store.record_match(info, players) > 0 and store.match_count() == 1, "A rated match is saved")
	check_eq(store.rating_row(an, GAME, 1200), {"rating": 1216, "wins": 1, "losses": 0}, "The winner's rating and wins")
	check_eq(store.rating_row(binh, GAME, 1200), {"rating": 1184, "wins": 0, "losses": 1}, "The loser's rating and losses")
	players[0].rating_before = 1216
	players[0].rating_after = 1201
	players[0].won = false
	players[1].rating_before = 1184
	players[1].rating_after = 1199
	players[1].won = true
	store.record_match(info.merged({"winner": 1, "ended_at": 1500}, true), players)
	check_eq(store.rating_row(an, GAME, 1200), {"rating": 1201, "wins": 1, "losses": 1}, "A second match adds to the wins and losses")
	var binh_only: Array[int] = [binh]
	var chi_only: Array[int] = [chi]
	var nobody: Array[int] = []
	check(store.rated_meetings(an, binh_only, GAME, 0) == 2 and store.rated_meetings(binh, [an] as Array[int], GAME, 0) == 2,
			"Both rated matches of An and Bình count as meetings, from either side (SEC-L5)")
	check(store.rated_meetings(an, binh_only, GAME, 1300) == 1, "Only those that ended since the time asked")
	check(store.rated_meetings(an, chi_only, GAME, 0) == 0 and store.rated_meetings(an, nobody, GAME, 0) == 0,
			"Another opponent, or none, has no meetings")
	check(store.rated_meetings(an, binh_only, "other_game", 0) == 0, "Nor another game")
	var unrated: Array[Dictionary] = [{"player_id": chi, "team": 0, "seat": 0, "left": false, "rating_before": 1200, "rating_after": 1200, "won": true}]
	check(store.record_match(info.merged({"rated": false, "mode": "online_2v2"}, true), unrated) > 0 and store.match_count() == 3, "An unrated match is kept in the history")
	check(store.rating_rank(chi, GAME) == 0 and store.rating(chi, GAME, 1200) == 1200, "but changes no rating")
	var board := store.rating_board(GAME, 5)
	check(board.size() == 2 and int(board[0].player_id) == an and int(board[0].score) == 1201 and str(board[1].name) == "Bình", "The leaderboard lists rated players, highest first")
	check(store.rating_rank(an, GAME) == 1 and store.rating_rank(binh, GAME) == 2, "Ranks")
	var broken: Array[Dictionary] = [{"player_id": an, "team": 0, "seat": 0, "left": false, "rating_before": 1201, "rating_after": 1300, "won": true},
		{"player_id": an, "team": 1, "seat": 1, "left": false, "rating_before": 1201, "rating_after": 1100, "won": false}]
	expect_error("UNIQUE constraint failed: match_players.match_id")
	check(store.record_match(info, broken) == 0, "A match that cannot be saved whole is refused")
	check(store.match_count() == 3 and store.rating(an, GAME, 1200) == 1201, "and leaves nothing behind")
	check(store.transaction(func() -> bool: return true) and not store.transaction(func() -> bool: return false), "A transaction reports whether it was kept")
	# Every write works but the COMMIT fails (a deferred foreign key broken by a trigger, as a full disk would).
	store._exec("PRAGMA foreign_keys = ON")
	store._exec("CREATE TABLE test_child (parent INTEGER REFERENCES players(id) DEFERRABLE INITIALLY DEFERRED)")
	store._exec("CREATE TRIGGER no_match AFTER INSERT ON matches BEGIN INSERT INTO test_child VALUES (-1); END")
	store._exec("CREATE TRIGGER no_drl AFTER INSERT ON drl_events BEGIN INSERT INTO test_child VALUES (-1); END")
	expect_error("FOREIGN KEY constraint failed")
	check(store.record_match(info, players) == 0, "A match whose COMMIT fails is not saved")
	check(store.match_count() == 3 and store.rating(an, GAME, 1200) == 1201, "and leaves nothing behind")
	check(not store.add_drl_event(an, "test", "1", 5, 1, 1000) and store.drl_total(an) == 0 and not store.drl_has(an, "test", "1"), "Nor is an award of ĐRL")
	store._exec("DROP TRIGGER no_match")
	store._exec("DROP TRIGGER no_drl")
	check(store.record_match(info, players) > 0 and store.match_count() == 4, "The next match is saved")
	check(store.add_drl_event(an, "test", "1", 5, 1, 1000) and store.drl_total(an) == 5, "and the next award")
	var unrated_pair: Array[Dictionary] = [{"player_id": an, "team": 0, "seat": 0, "left": false, "rating_before": 1216, "rating_after": 1216, "won": true},
		{"player_id": chi, "team": 1, "seat": 1, "left": false, "rating_before": 1200, "rating_after": 1200, "won": false}]
	store.record_match(info.merged({"rated": false, "mode": "online_2v2"}, true), unrated_pair)
	check(store.rated_meetings(an, chi_only, GAME, 0) == 0, "An unrated match is not a meeting")
	var tied := ServerRatings.save(store, NetMatchLobby.FOOTBALL, {"winner": -1, "rated": true, "score": [2, 2],
			"mode": "friend_1v1", "room": "UIT", "court": "loc_football_pitch", "players": [
			{"account_id": an, "seat": 0, "team": 0, "left": false}, {"account_id": binh, "seat": 1, "team": 1, "left": false}]}, 2000, 2060)
	check(tied.id > 0, "A football draw is saved")
	for account: int in [an, binh]:
		check_eq(store.rating_row(account, NetMatchLobby.FOOTBALL, 1200), {"rating": 1200, "wins": 0, "losses": 0},
				"A draw between equals changes neither the rating nor the win/loss counts")
	store.close()
