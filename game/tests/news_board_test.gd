extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/news_board_test.gd
## The campus notice boards (PX-31): each of the five can be reached on foot from its front and read with E; the page says
## only what is true (no server: the records need a room; a week without a record says so; the leader and the player's own
## place from the server's leaderboard), holds the player like a sign, fits the screen and closes with E or Esc.

const BOARDS: Array[StringName] = [&"sign_news_toa_b", &"sign_news_toa_e", &"sign_news_toa_c", &"sign_news_toa_d", &"sign_news_street"]
const TEST_SETTINGS := "user://test_news_settings.cfg"

var game: GameShell
var view: NewsView


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	game = (load("res://scenes/main/game.tscn") as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	current_scene = game
	await ticks(3)
	view = game.news_view
	game.news.clock = func() -> int: return DailyRules.day_start(20446) + 3600
	await _test_boards()
	_test_texts()
	await _test_page()
	check(true, "Ran to the end")
	game.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _test_boards() -> void:
	var boards := game.level_host.facade().news_boards
	check_eq(boards.map(func(board: ReadableSign) -> StringName: return board.subject_id), BOARDS, "The five notice boards of the campus")
	var player := game.gameplay.player
	for board in boards:
		var stand := board.global_position + Vector2(0, 40)
		player.global_position = stand
		await ticks(3)
		check(not player.test_move(player.global_transform, Vector2.ZERO), "%s: there is room in front of it" % board.subject_id)
		Input.action_press(&"move_up")
		for i in 90:
			await ticks(1)
			if game.gameplay.detector.focus == board:
				break
		Input.action_release(&"move_up")
		await ticks(1)
		check_eq(game.gameplay.detector.focus, board, "%s: walking up to it reaches it" % board.subject_id)
		check(game.gameplay.prompt.visible and game.gameplay.prompt.text.contains("Đọc bảng tin"), "%s: the prompt offers to read" % board.subject_id)
		await tap_action(&"interact")
		check(view.visible and not player.controls_enabled, "%s: E opens the news and holds the player" % board.subject_id)
		await tap_action(&"interact")
		check(not view.visible and player.controls_enabled, "%s: E closes it" % board.subject_id)


func _board(top: Array, rank: int = 0) -> Dictionary:
	return {"week": {"top": top, "own": {"rank": rank, "score": 12 if rank > 0 else -1}}}


func _test_texts() -> void:
	check_eq(NewsWiring.week_text(_board([])), "Chưa ai lập kỷ lục. Bảng đang chờ tên bạn.", "An empty week says so")
	check_eq(NewsWiring.week_text(ServerScores.empty_board("basketball_shootout", "")), NewsWiring.EMPTY, "and so does the server's empty board")
	var vy := {"rank": 1, "name": "Vy", "score": 31, "mine": false}
	check_eq(NewsWiring.week_text(_board([vy])), "Vy dẫn đầu · 31 điểm", "The leader")
	check_eq(NewsWiring.week_text(_board([vy], 14)), "Vy dẫn đầu · 31 điểm · Bạn hạng 14", "with the player's own place")
	check(NewsWiring.week_text(_board([{"rank": 1, "name": "An", "score": 1000000, "mine": false}])).contains("1.000.000 điểm"), "Large scores read as the hot seat shows them")
	check_eq(NewsWiring.week_text(_board([{"rank": 1, "name": "Mình", "score": 40, "mine": true}], 1)), "Bạn đang dẫn đầu · 40 điểm", "The player leads")
	var lines := game.news.lines()
	check_eq(lines.map(func(line: Dictionary) -> String: return line.title), ["Kỷ lục tuần này", "Cú ném hôm nay"], "Without a server: no records, no event")
	check(str(lines[1].text).begins_with("Gió nhẹ sang phải"), "Today's twist (%s)" % lines[1].text)
	game.daily.event_name = "Giáng sinh"
	game.daily.event_until = "31/12"
	check_eq(game.news.lines()[-1], {"title": "Giáng sinh", "text": "Đang diễn ra, đến 31/12."}, "The event that runs")


func _test_page() -> void:
	var long := {"rank": 1, "name": "Nguyễn Hoàng Bảo Trân", "score": 12345, "mine": false}
	var lines: Array[Dictionary] = []
	for title: String in ["Ném bóng tuần này", "Ghế nóng tuần này"]:
		lines.append({"title": title, "text": NewsWiring.week_text(_board([long], 1234))})
	lines.append_array(game.news.lines())
	var opened := record(view.opened)
	view.show_news(lines)
	view.show_news(lines)
	await ticks(2)
	check(opened.size() == 1, "News that comes while it is open does not open it again")
	check_eq(view.get_node("%Rows").get_child_count(), lines.size() * 2, "Each line has its heading and its text")
	var card := (view.get_node("%Card") as Control).get_global_rect()
	check(Rect2(8, 8, 624, 316).encloses(card), "The page fits above the hint (%s)" % card)
	for label: Label in view.get_node("%Rows").get_children():
		check(label.get_line_count() * label.get_line_height() <= label.size.y + 1.0, "Text is not cut: %s" % label.text)
	view.set_touch_enabled(true)
	check((view.get_node("%TouchClose") as Control).size.y >= 44.0 and not (view.get_node("%Hint") as Control).visible, "Touch has a button to close")
	await tap_action(&"pause")
	check(not view.visible and not (game.get_node("HUD/PauseMenu") as PauseMenu).is_open(), "Esc closes it without pausing")
	check(game.gameplay.modes.is_exploring(), "and gives the controls back")
