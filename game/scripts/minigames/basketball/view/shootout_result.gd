class_name ShootoutResult
extends Control
## 08 · Kết quả bóng rổ (G6, Figma 59:146, half scale) under "Hết giờ!". Left, the round: the points, "Kỷ lục mới!",
## makes over attempts, accuracy, the longest streak, the streak bonus, Bóng sạch and Hoàn hảo, the progress towards
## the Băng đô (20 makes in one round, or "Đã mở khóa Băng đô!"), Chơi lại and Rời sân. Right, the leaderboard (G6b):
## Tuần này / Mọi lúc, the top five with the player's own row lit (and its rank below when outside the five), and a
## status line while the server saves and loads, or when the round was not saved. Offline it says scores are not saved.
## With no answer after VersusResult.CONFIRM_SECONDS "Đang lưu…" becomes "Chưa xác nhận lưu" (UI-06); a later answer
## still counts.
## Online, once saved: the points the server saved (its own count of the throws, SEC-H2), "Lượt trước 5/12" beside the
## makes (the player's round before, from the server's answer), and one line for today's Ném bóng challenge (PD-070)
## after this round: "Thử thách: 4/5 quả", or "Xong thử thách" when this round finished it (show_challenge, from the
## daily list the server sends after the round).
## Under the card, when one spot went badly (ShootoutRules.weak_spot()): "Góc phải 3 điểm: vào 1/4" and Tập góc này, which
## opens Luyện tập there; Chơi lại stays the main button.
## With the player's look (show_player; character sync S7b) their portrait heads the card, the ball shrunk beside it.

signal replay_requested
signal leave_requested
## Tập góc này: Luyện tập at the weak spot.
signal practice_requested

const HEADBAND_MAKES := ShootoutRules.HEADBAND_MAKES
const MAKES_FORMAT := "%d / %d quả"
const POINTS_FORMAT := "%d điểm"
const PERCENT_FORMAT := "%d%%"
const STREAK_FORMAT := "%d quả"
const BONUS_FORMAT := "+%d điểm"
const HEADBAND_FORMAT := "Mở khóa Băng đô · %d/%d quả"
const HEADBAND_OWNED := "Đã mở khóa Băng đô!"
const PREVIOUS_FORMAT := "Lượt trước %d/%d"
const CHALLENGE_FORMAT := "Thử thách: %d/%d %s"
const CHALLENGE_DONE := "Xong thử thách"
const CHALLENGE_DONE_FORMAT := CHALLENGE_DONE + " · %d/%d %s"
## A challenge's unit by its metric (DailyChallenge.metric); others show the bare numbers.
const CHALLENGE_UNITS := {&"makes": "quả", &"best_streak": "quả liên tiếp", &"rounds": "lượt"}
const SPOT_FORMAT := "%s: vào %d/%d"
const SAVING := "Đang lưu…"
const UNCONFIRMED := "Chưa xác nhận lưu"
const LOADING := "Đang tải…"
const OFFLINE := "Ngoại tuyến · điểm không lưu"
const EMPTY := "Chưa có ai trên bảng"
const YOU := "Bạn"
## Why the server did not save the round (ServerScores.Refusal), short.
const REFUSED := {ServerScores.Refusal.NOT_LOGGED_IN: "Không lưu: chưa đăng nhập",
		ServerScores.Refusal.NOT_AT_COURT: "Không lưu: bạn không đứng ở sân",
		ServerScores.Refusal.NO_ROUND: "Không lưu: mất kết nối giữa lượt",
		ServerScores.Refusal.NOT_SAVED: "Không lưu: máy chủ bị lỗi"}
const REFUSED_OTHER := "Không lưu: lượt không hợp lệ"
## The ball beside the portrait.
const SMALL_BALL := Vector2(16, 16)

var _board: Dictionary = {}
## Why this round was not saved; "" when it was. The leaderboard that follows keeps it on the status line.
var _refused: String = ""
var _touch_enabled: bool = false
var _spot_row_top: float = 312.0
var _spot_row_bottom: float = 345.0


func _ready() -> void:
	var spot_row := %SpotRow as Control
	_spot_row_top = spot_row.offset_top
	_spot_row_bottom = spot_row.offset_bottom
	(%Replay as Button).pressed.connect(replay_requested.emit)
	(%Leave as Button).pressed.connect(leave_requested.emit)
	(%PracticeSpot as Button).pressed.connect(practice_requested.emit)
	var tabs := ButtonGroup.new()
	for tab_button: Button in [%ThisWeek, %AllTime]:
		tab_button.button_group = tabs
		tab_button.toggled.connect(func(_on: bool) -> void: _show_rows())
	var icon := %BallIcon as Control
	icon.draw.connect(func() -> void:
		var centre := icon.size / 2.0
		var radius := minf(icon.size.x, icon.size.y) / 2.0
		icon.draw_circle(centre, radius, Color("222034"))
		icon.draw_circle(centre, radius - 2.0, Color("c46c56")))


## Keyboard focus on Chơi lại (the wiring calls it when the result opens in the game).
func focus_default() -> void:
	(%Replay as Button).grab_focus()


## Enlarges Replay, Leave, and Tập góc này to >= 44 px tall on touch while keeping SpotRow clear of Card inside 360 px.
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	for path: String in ["%Replay", "%Leave", "%PracticeSpot"]:
		TouchUi.apply_min_height(get_node_or_null(path) as Control, on)
	var spot_row := get_node_or_null("%SpotRow") as Control
	if spot_row != null:
		spot_row.offset_top = 310.0 if on else _spot_row_top
		spot_row.offset_bottom = 354.0 if on else _spot_row_bottom


## Shows a ShootoutRules.summary(); `new_record` when the round beat the best (offline: the session's), and
## `has_headband` when the player owns the headband already.
func show_summary(summary: Dictionary, new_record: bool = false, has_headband: bool = false) -> void:
	var makes := int(summary.makes)
	(%MakesValue as Label).text = MAKES_FORMAT % [makes, int(summary.attempts)]
	(%PointsLabel as Label).text = POINTS_FORMAT % int(summary.points)
	(%AccuracyValue as Label).text = PERCENT_FORMAT % roundi(float(summary.accuracy) * 100.0)
	(%StreakValue as Label).text = STREAK_FORMAT % int(summary.best_streak)
	(%BonusValue as Label).text = BONUS_FORMAT % int(summary.bonus_points)
	(%CleanValue as Label).text = str(int(summary.clean_makes))
	(%PerfectValue as Label).text = str(int(summary.get("perfect_makes", 0)))
	(%NewRecord as Control).visible = new_record
	_show_headband(mini(makes, HEADBAND_MAKES), has_headband)


## The player's portrait (LookPortrait) before the ball, which shrinks and sits at its foot.
func show_player(look: AvatarLook) -> void:
	var portrait := %Portrait as LookPortrait
	portrait.show_look(look)
	portrait.show()
	var ball := %BallIcon as Control
	ball.custom_minimum_size = SMALL_BALL
	ball.size_flags_vertical = Control.SIZE_SHRINK_END
	ball.queue_redraw()


## The spot worth practising, by name, with its makes and throws this round.
func show_weak_spot(spot_name: String, makes: int, tries: int) -> void:
	(%SpotLabel as Label).text = SPOT_FORMAT % [spot_name, makes, tries]
	(%SpotRow as Control).show()


## Online the board waits for the server ("Đang lưu…"); offline it says scores are not saved.
func show_online(online: bool) -> void:
	(%Status as Label).text = SAVING if online else OFFLINE
	(%Tabs as Control).visible = online
	if online and is_inside_tree():
		get_tree().create_timer(VersusResult.CONFIRM_SECONDS).timeout.connect(give_up_waiting)


## No answer yet: the status line stops saying it is saving.
func give_up_waiting() -> void:
	if (%Status as Label).text == SAVING:
		(%Status as Label).text = UNCONFIRMED


## The server's answer for this round (ServerScores.finish_round). The points are the ones it saved: its replay of the
## throws (SEC-H2), which only differs from the round's own count in a rare case.
func show_saved(answer: Dictionary) -> void:
	if not bool(answer.get("saved", false)):
		_refused = REFUSED.get(int(answer.get("reason", -1)), REFUSED_OTHER)
		(%Status as Label).text = _refused
		return
	(%NewRecord as Control).visible = bool(answer.get("new_record", false))
	if answer.has("score"):
		(%PointsLabel as Label).text = POINTS_FORMAT % int(answer.score)
	(%Status as Label).text = LOADING
	if (answer.get("items", []) as Array).has(String(ShootoutRules.HEADBAND_ITEM)):
		_show_headband(HEADBAND_MAKES, true)
	var previous: Variant = answer.get("previous", {})
	var before := %PreviousLabel as Label
	before.visible = previous is Dictionary and previous.has("makes") and previous.has("attempts")
	if before.visible:
		before.text = PREVIOUS_FORMAT % [int(previous.makes), int(previous.attempts)]


## Today's Ném bóng challenge after this round (challenge_line); "" hides the line.
func show_challenge(before: Array, after: Array, challenges: Dictionary) -> void:
	var line := challenge_line(before, after, challenges)
	var label := %ChallengeLabel as Label
	label.text = line
	label.visible = not line.is_empty()
	label.theme_type_variation = &"OnlineGoodTitle" if line.begins_with(CHALLENGE_DONE) else &"OnlineTitle"


## The line for today's challenges `after` this round ({id, progress, target, done}, as the server sends them),
## given the list `before` it and the Ném bóng challenges by ID (`challenges`: id → DailyChallenge): the first one
## this round finished ("Xong thử thách · 5/5 quả"), else the first still open ("Thử thách: 4/5 quả"), else "" (none
## is a Ném bóng challenge, or all were done before).
static func challenge_line(before: Array, after: Array, challenges: Dictionary) -> String:
	var done_before := {}
	for row: Variant in before:
		if row is Dictionary and bool(row.get("done", false)):
			done_before[str(row.get("id", ""))] = true
	var open_line := ""
	for row: Variant in after:
		if not row is Dictionary or not challenges.has(str(row.get("id", ""))):
			continue
		var id := str(row.id)
		var unit: String = CHALLENGE_UNITS.get((challenges[id] as DailyChallenge).metric, "")
		var numbers := [int(row.get("progress", 0)), int(row.get("target", 0)), unit]
		if bool(row.get("done", false)):
			if not done_before.has(id):
				return (CHALLENGE_DONE_FORMAT % numbers).strip_edges()
		elif open_line.is_empty():
			open_line = (CHALLENGE_FORMAT % numbers).strip_edges()
	return open_line


## The server's leaderboard (ServerScores.board).
func show_board(board: Dictionary) -> void:
	_board = board
	_show_rows()


## The leaderboard tab shown now: "week" or "all".
func tab() -> String:
	return "all" if (%AllTime as Button).button_pressed else "week"


func _show_headband(makes: int, owned: bool) -> void:
	(%HeadbandLabel as Label).text = HEADBAND_OWNED if owned else HEADBAND_FORMAT % [makes, HEADBAND_MAKES]
	var bar := %HeadbandBar as ProgressBar
	bar.max_value = HEADBAND_MAKES
	bar.value = HEADBAND_MAKES if owned else makes


func _show_rows() -> void:
	var rows := %BoardRows as VBoxContainer
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	if _board.is_empty():
		return
	var period: Dictionary = _board.get(tab(), {})
	var top: Array = period.get("top", [])
	var status := EMPTY if top.is_empty() else BoardRival.text(_board)
	if not _refused.is_empty():
		status = _refused
	(%Status as Label).text = status
	(%Status as Label).visible = not status.is_empty()
	for entry: Dictionary in top:
		rows.add_child(_row(int(entry.rank), str(entry.name), int(entry.score), bool(entry.get("mine", false))))
	var own: Dictionary = period.get("own", {})
	if int(own.get("rank", 0)) > top.size() and int(own.get("score", -1)) >= 0:
		rows.add_child(_row(int(own.rank), YOU, int(own.score), true))


## One leaderboard line (rank, name, score); the player's own line sits on a lit chip.
func _row(rank: int, display_name: String, score: int, mine: bool) -> Control:
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	for part: Array in [[str(rank), 20.0, false], [display_name, 0.0, true], [str(score), 0.0, false]]:
		var label := Label.new()
		label.text = part[0]
		label.custom_minimum_size.x = part[1]
		label.size_flags_horizontal = SIZE_EXPAND_FILL if part[2] else SIZE_SHRINK_END
		label.clip_text = part[2]
		label.theme_type_variation = &"OnlineTitle" if mine else &""
		line.add_child(label)
	if not mine:
		return line
	var chip := PanelContainer.new()
	chip.theme_type_variation = &"ScoreChip"
	chip.mouse_filter = MOUSE_FILTER_IGNORE
	chip.add_child(line)
	return chip


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		leave_requested.emit()
