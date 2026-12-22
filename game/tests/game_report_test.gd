extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/game_report_test.gd
## GameReport and RewardStrip (PX-21): what a minigame's result says it brought, only from what the server sent; which
## answer belongs to the game on show; the saving that failed and Thử lại.

const STRIP := preload("res://scenes/minigames/shared/reward_strip.tscn")
const GAME := NpcMatchScoreGame.BASKETBALL
const WON := {"winner": 0, "my_team": 0, "difficulty": "easy"}
const SETTINGS := "user://test_game_report_settings.cfg"
const FINE := {"winner": 0, "my_team": 0, "difficulty": "easy", "stats": {"blocks": 1}}

var net: OnlineNet
var report: GameReport
var strip: RewardStrip


## A NetClient that is always online and only keeps what was sent.
class OnlineNet extends NetClient:
	var online: bool = true
	var sent: Array[Dictionary] = []

	func is_online() -> bool:
		return online

	func finish_round(_game: String, summary: Dictionary) -> void:
		sent.append(summary)


func run_tests() -> void:
	_test_lines()
	_test_marks()
	_test_record()
	_test_challenges()
	_test_drl()
	await _test_saving()
	_test_order()
	_test_online_game()
	_test_layout()


func _open(game_id: String = GAME, tells_record: bool = true) -> void:
	if strip != null:
		strip.free()
		net.free()
	net = OnlineNet.new()
	report = GameReport.new(game_id)
	report.bind_net(net)
	strip = STRIP.instantiate() as RewardStrip
	strip.tells_record = tells_record
	root.add_child(strip)
	report.begin(StarRules.ALL)  # every star is held already: these games bring no star unless a test says so


func _answer(extra: Dictionary = {}) -> void:
	net.round_result.emit({"game": report.game, "saved": true, "score": 21, "new_record": false, "previous": {}}.merged(extra, true))


func _drl(gained: int, extra: Dictionary = {}) -> void:
	net.drl_received.emit({"drl": 55, "gained": gained, "next_milestone": 100, "next_label": "Danh hiệu “Qua môn”",
			"minigame_today": 3, "minigame_cap": 15}.merged(extra, true))


func _daily(rows: Array) -> void:
	net.daily_received.emit({"challenges": rows.map(func(row: Array) -> Dictionary:
		return {"id": row[0], "progress": row[1], "target": row[2], "done": row[1] >= row[2]})})


func _test_lines() -> void:
	_open()
	_daily([["daily_versus_points", 4, 20], ["daily_piano_play", 0, 2], ["daily_shootout_makes", 0, 5]])
	report.send(WON)
	strip.follow(report)
	check_eq(strip.text(), "Đang lưu…", "Sent, the strip waits for the server")
	check(net.sent.size() == 1 and net.sent[0] == WON, "and the summary went once")
	_answer({"new_record": true, "previous": {"score": 12}})
	_drl(3)
	_daily([["daily_versus_points", 25, 20], ["daily_piano_play", 0, 2], ["daily_shootout_makes", 0, 5]])
	check_eq(strip.text(), "Kỷ lục mới ở mức Dễ: 21 điểm\nXong thử thách · 1/3 hôm nay\n+3 ĐRL · còn 45 nữa: “Qua môn”",
			"A record, the challenge and the ĐRL, in this order")
	check(not strip.text().contains("Máy chủ"), "A result that is saved says nothing about the saving")
	for label: Label in [strip.get_node("%Line1"), strip.get_node("%Line2"), strip.get_node("%Line3")]:
		check_eq(label.theme_type_variation, &"OnlineGoodTitle", "What was just gained stands out")
	_open(GAME, false)
	report.send(WON)
	strip.follow(report)
	_answer({"new_record": true, "previous": {"score": 12}})
	check_eq(strip.text(), "", "A screen with its own record chip does not say it twice")


## The stars on show are the account's in a room and this device's outside one (PX-36).
func _test_marks() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	var settings := LocalSettings.new(SETTINGS)
	_open()
	MatchEntry.keep_marks(settings, "basketball", FINE)
	check_eq(MatchEntry.marks(settings, "basketball", &"easy", report), StarRules.WIN | StarRules.PLAY, "Before the server says, this device's")
	net.daily_received.emit({"challenges": [], "stars": {"versus_npc": {"easy": 3.0, "hard": 1.0}}})
	check_eq([&"easy", &"normal", &"hard"].map(func(level: StringName) -> int: return MatchEntry.marks(settings, "basketball", level, report)),
			[3, 0, 1], "In a room the account's, whatever this device holds")
	net.disconnected.emit()
	check_eq(MatchEntry.marks(settings, "basketball", &"easy", report), StarRules.WIN | StarRules.PLAY, "Out of it this device's again")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func _test_record() -> void:
	_open()
	report.send(WON)
	_answer({"new_record": true})
	check_eq(report.lines(), [], "The first game at a level is no record")
	report.begin(StarRules.WIN | StarRules.SKILL)
	report.send(FINE)
	_answer()
	check_eq(report.lines(), [["Sao mới ở mức Dễ: 3/3 sao", true]], "A star not held before is told")
	report.begin(StarRules.ALL)
	report.send(FINE)
	_answer()
	check_eq(report.lines(), [], "as many are not")
	_open(PoolScoreGame.GAME)
	report.send(WON)
	_answer({"new_record": true, "previous": {"score": 1}})
	check_eq(report.lines(), [], "Pool ends at a fixed score: no record of points")


func _test_challenges() -> void:
	_open()
	_daily([["daily_versus_points", 4, 20]])
	report.send(WON)
	_answer()
	check_eq(report.lines(), [], "Nothing is said of the challenges before the server sends them")
	_daily([["daily_versus_points", 11, 20]])
	check_eq(report.lines(), [["Thử thách: 11/20 điểm", false]], "One still open tells how far it is")
	_daily([["daily_football_play", 0, 1]])
	check_eq(report.lines(), [], "Another minigame's is not told")
	report.begin(StarRules.ALL)
	_daily([["daily_versus_points", 20, 20], ["daily_football_play", 0, 1]])
	report.send(WON)
	_answer()
	_daily([["daily_versus_points", 41, 20], ["daily_football_play", 0, 1]])
	check_eq(report.lines(), [], "nor one done before")
	report.begin(StarRules.ALL)
	_daily([["daily_versus_points", 0, 20], ["daily_versus_play", 0, 1], ["daily_football_play", 0, 1]])
	report.send(WON)
	_answer()
	_daily([["daily_versus_points", 21, 20], ["daily_versus_play", 1, 1], ["daily_football_play", 0, 1]])
	check_eq(report.lines(), [["Xong 2 thử thách · 2/3 hôm nay", true]], "Two finished at once")
	for metric: Array in [["daily_shootout_makes", "Thử thách: 2/5 quả"], ["daily_shootout_streak", "Thử thách: 2/5 quả liên tiếp"]]:
		_open(ShootoutRules.GAME_ID)
		report.send({"points": 9})
		_answer()
		_daily([[metric[0], 2, 5]])
		check_eq(report.lines(), [[metric[1], false]], "The unit of %s" % metric[0])
	for unit: Array in [["pool_npc", "daily_pool_balls", "bi"], ["pingpong_npc", "daily_pingpong_points", "điểm"], ["badminton_npc", "daily_badminton_points", "điểm"]]:
		_open(unit[0])
		report.send(WON)
		_answer()
		_daily([[unit[1], 2, 7]])
		check_eq(report.lines(), [["Thử thách: 2/7 " + unit[2], false]], "The unit of %s" % unit[1])


func _test_drl() -> void:
	_open()
	report.send(WON)
	_answer()
	_drl(0)
	check_eq(report.lines(), [["Còn 45 ĐRL nữa: “Qua môn”", false]], "With nothing gained the nearest milestone is told")
	_drl(0, {"minigame_today": 15})
	check_eq(report.lines(), [["Đủ ĐRL minigame hôm nay", false]], "At the day's cap it says so")
	_drl(2, {"drl": 150, "next_milestone": 200, "next_label": "Lên Năm 2 · áo CLB, áo Đoàn"})
	check_eq(report.lines(), [["+2 ĐRL · còn 50 nữa: Lên Năm 2", true]], "A year's label is told in short")
	_drl(1, {"drl": 800, "next_milestone": -1, "next_label": ""})
	check_eq(report.lines(), [["+3 ĐRL", true]], "Past the last milestone only the gain, all of it")


func _test_saving() -> void:
	_open()
	net.online = false
	report.send(WON)
	strip.follow(report)
	check(strip.text() == "Ngoại tuyến · kết quả không lưu" and net.sent.is_empty(), "Offline it says so and sends nothing")
	check(not report.tells_gains() or not report.is_waiting(), "and waits for nothing")
	net.online = true
	report.send(WON)
	await ticks(int(GameReport.CONFIRM_SECONDS * 60.0) + 5)
	var retry := strip.get_node("%Retry") as Button
	check(strip.text() == "Chưa xác nhận lưu" and retry.visible, "With no answer it says so, with Thử lại (%s)" % strip.text())
	retry.pressed.emit()
	check(net.sent.size() == 2 and net.sent[1] == WON and strip.text() == "Đang lưu…" and not retry.visible, "Thử lại sends the same summary")
	_answer()
	check(report.saving == GameReport.Saving.SAVED and strip.text().is_empty(), "Its answer ends it")
	net.round_result.emit({"game": GAME, "saved": false, "reason": ServerScores.Refusal.NO_ROUND})
	check_eq(report.saving, GameReport.Saving.SAVED, "A second answer to the summary sent twice changes nothing")
	report.send(WON)
	net.round_result.emit({"game": GAME, "saved": false, "reason": ServerScores.Refusal.NOT_SAVED})
	check(strip.text() == "Chưa lưu được: máy chủ bị lỗi" and retry.visible, "A server that could not write may be asked again")
	report.send(WON)
	net.round_result.emit({"game": GAME, "saved": false, "reason": ServerScores.Refusal.IMPOSSIBLE})
	check(strip.text() == "Không lưu: lượt không hợp lệ" and not retry.visible, "A round that does not count may not")
	report.send(WON, "Không tính")
	check(strip.text() == "Không tính" and not retry.visible, "A reason known beforehand is told at once")
	net.round_result.emit({"game": GAME, "saved": false, "reason": ServerScores.Refusal.IMPOSSIBLE})
	check_eq(strip.text(), "Không tính", "and stays")


## An answer belongs to the summary it was sent for.
func _test_order() -> void:
	_open()
	report.send(WON)
	report.begin(StarRules.ALL)
	report.send(WON)
	net.round_result.emit({"game": NpcMatchScoreGame.FOOTBALL, "saved": true})
	check(report.is_waiting() and report.saving == GameReport.Saving.WAITING, "Another minigame's answer is not this one's")
	_answer()
	_drl(5)
	check(report.saving == GameReport.Saving.WAITING and not report.tells_gains(), "The earlier game's answer is not either; its ĐRL goes to the notice")
	_answer()
	check(report.saving == GameReport.Saving.SAVED and report.tells_gains(), "The second answer is")
	_drl(2)
	check_eq(report.lines(), [["+2 ĐRL · còn 45 nữa: “Qua môn”", true]], "with only its own ĐRL")
	report.send(WON)
	net.round_result.emit({"game": GAME, "saved": false, "reason": ServerScores.Refusal.NOT_AT_COURT})
	check(report.is_waiting(), "A refused start does not use up the answer")
	net.connected.emit()
	check(not report.is_waiting(), "Answers lost with the connection are not waited for")
	report.begin(StarRules.ALL)
	check(not report.tells_gains(), "In the next game the notice speaks again")
	net.round_result.emit({"game": GAME, "saved": false, "reason": ServerScores.Refusal.NOT_AT_COURT})
	report.send(WON)
	net.round_result.emit({"game": GAME, "saved": false, "reason": ServerScores.Refusal.NO_ROUND})
	check(report.problem() == GameReport.REFUSED_AWAY and not report.can_retry(), "A game started away from the court says why it is not saved")


## A game the server runs: what it brings may come before its result.
func _test_online_game() -> void:
	_open()
	report.begin_online()
	check(report.tells_gains(), "The result will tell what comes")
	_drl(4)
	report.ended(true)
	check_eq(report.lines(), [["+4 ĐRL · còn 45 nữa: “Qua môn”", true]], "What came before the result is told")
	report.begin_online()
	report.ended(false)
	check(report.problem() == GameReport.UNSAVED and not report.can_retry(), "One the server could not save says so")


func _test_layout() -> void:
	_open()
	report.send(WON)
	strip.follow(report)
	check_eq(strip.custom_minimum_size.y, RewardStrip.LINE_HEIGHT * 3, "The room for three lines is kept from the start")
	_answer({"new_record": true, "previous": {"score": 12}})
	_drl(3, {"next_label": "Danh hiệu “Đạt chuẩn đầu ra ngoại ngữ”"})
	_daily([["daily_versus_points", 25, 20]])
	check(strip.get_combined_minimum_size().y <= RewardStrip.LINE_HEIGHT * 3 + 0.5, "Three lines take no more")
	check(strip.get_combined_minimum_size().x < 100.0, "A long line does not widen the card")
	for on: bool in [true, false]:
		strip.set_touch_enabled(on)
		check_eq((strip.get_node("%Retry") as Control).custom_minimum_size.y, 44.0 if on else 33.0, "Thử lại's height (touch %s)" % on)
	strip.free()
	strip = null
	net.free()
