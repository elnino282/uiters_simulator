extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/classroom_scores_test.gd
const GAME := ClassRules.GAME_ID
## Monday 2026-11-16 00:00 in Vietnam (UTC+7), and the Wednesday of that week at 10:00 (Mạng máy tính).
const MONDAY := 1794762000
const WEDNESDAY := MONDAY + 2 * 86400 + 10 * 3600
const WEEK := 7 * 86400
func run_tests() -> void:
	_test_store()


func _test_store() -> void:
	var store := AccountStore.new()
	check(store.open(AccountStore.MEMORY), "A database opens")
	var lan: int = store.find_or_create("dev:lan", "Lan").id
	var huy: int = store.find_or_create("dev:huy", "Huy").id
	var an: int = store.find_or_create("dev:an", "An").id
	store.add_score(lan, GAME, 3000, 0.6, "{}", MONDAY + 10, "net")
	store.add_score(lan, GAME, 2500, 0.4, "{}", MONDAY + 20, "net")
	store.add_score(huy, GAME, 5000, 1.0, "{}", MONDAY + 30, "net")
	store.add_score(an, GAME, 5500, 0.8, "{}", MONDAY + 40, "net")
	store.add_score(an, GAME, 9000, 1.0, "{}", MONDAY + 50, "db")
	store.add_score(huy, GAME, 9000, 1.0, "{}", MONDAY - 100, "net")
	var week := store.sum_board(GAME, MONDAY, MONDAY + WEEK, 5, "net")
	check_eq(week.map(func(row: Dictionary) -> String: return "%s %d" % [row.name, row.score]), ["Lan 5500", "An 5500", "Huy 5000"],
			"The week adds up each player's lessons of the subject; on a tie whoever got there first leads")
	check_eq(store.sum_board(GAME, MONDAY, MONDAY + WEEK, 1, "net").size(), 1, "The board stops at its limit")
	check_eq(store.sum_board(GAME, MONDAY - WEEK, MONDAY, 5, "net").map(func(row: Dictionary) -> String: return row.name), ["Huy"],
			"The week before holds only its own lessons")
	check_eq(store.sum_place(an, GAME, MONDAY, MONDAY + WEEK, "net"), {"rank": 2, "score": 5500}, "A player's place and sum")
	check_eq(store.sum_place(an, GAME, MONDAY - WEEK, MONDAY, "net"), {"rank": 0, "score": -1}, "No lesson: no place")
	check_eq(store.board(GAME, 0, 5, "net").map(func(row: Dictionary) -> String: return "%s %d" % [row.name, row.score]),
			["Huy 9000", "An 5500", "Lan 3000"], "All time is still each player's best lesson")
	check_eq(store.passed_count(lan, GAME, "net", 0.5), 1, "The grade book counts lessons at or above the pass share")
	check_eq(store.passed_count(huy, GAME, "net", 0.5), 2, "over all time")
	check_eq(store.passed_count(an, GAME, "os", 0.5), 0, "and per subject")
	store.add_score(lan, GAME, 100, 0.5, "{}", MONDAY + 60, "net")
	check_eq(store.passed_count(lan, GAME, "net", 0.5), 2, "Exactly the pass share counts")
	var rules := ClassroomScoreGame.new()
	check(not rules.is_possible({}, ClassRules.VARIANT), "No client submission")
	for row: Array in [[lan, 3], [huy, 1], [an, 1]]:
		store.add_score(row[0], GAME, 1000, 0.5, JSON.stringify({"helps": row[1]}), MONDAY + row[0], ClassRules.VARIANT)
	var hot := store.hotseat_board(lan, MONDAY, MONDAY + WEEK, 5)
	check_eq(hot.own.rank, 3, "Less help wins")
	check_eq(hot.top[0].name, "Huy", "Earlier finish wins")
	check_eq(hot.top[2].rank, hot.own.rank, "Same rank")
	check_eq(rules.champion_title(store, huy, MONDAY + WEEK), "Thủ khoa Ghế nóng", "Winner")
	store.close()
