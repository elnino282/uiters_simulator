class_name CourtMenu
extends Control
## 11 · Chọn trò ở sân (G6, Figma 61:49, half scale): the two basketball games of a court. Ném bóng plays an Arcade
## round of 60 seconds or a free Luyện tập session; Đối kháng (G8) opens the versus flow, and its chip shows the
## player's Elo once online matches exist (G9). Esc (or Quay lại) goes back to the campus. A view only:
## BasketballWiring listens to its signals.

## Ném bóng was chosen: Arcade, or Luyện tập when `practice`.
signal shootout_chosen(practice: bool)
## Cú ném hôm nay was chosen (PX-37).
signal daily_chosen
## Chơi ngay of Đối kháng: a match against the computer at once.
signal versus_now_chosen
## The rest of Đối kháng: the levels, matches with people, the lessons.
signal versus_chosen
signal back_requested

const DAILY := "Cú ném hôm nay"
const DAILY_BEST := "Cú ném hôm nay %d/%d"
const PLAY_NOW := "Chơi ngay · máy %s"
const ELO_FORMAT := "Điểm xếp hạng (Elo): %d"
const NO_ELO := "Điểm xếp hạng (Elo): —"
const RECORD_FORMAT := "Kỷ lục: %d điểm"
const NO_RECORD := "Kỷ lục: —"
const TOP_FORMAT := "Top tuần: %s · %d điểm"
const NO_TOP := "Top tuần: —"
const WATCHING_FORMAT := "Đang xem: %d người"
const OFFLINE := "Ngoại tuyến · điểm không lưu"


func _ready() -> void:
	(%PlayShootout as Button).pressed.connect(shootout_chosen.emit.bind(false))
	(%PlayPractice as Button).pressed.connect(shootout_chosen.emit.bind(true))
	(%PlayDaily as Button).pressed.connect(daily_chosen.emit)
	(%Back as Button).pressed.connect(back_requested.emit)
	(%PlayNow as Button).pressed.connect(versus_now_chosen.emit)
	(%PlayVersus as Button).pressed.connect(versus_chosen.emit)
	show_elo(-1)


## Adapts the top-left Back button and card buttons (>= 44 px tall) for touch screens (Figma A32 style) while keeping desktop Esc keycap.
func set_touch_enabled(on: bool) -> void:
	TouchUi.apply_back_panel(get_node_or_null("BackPanel") as Control, get_node_or_null("BackPanel/Row/EscKey") as Control,
			get_node_or_null("BackPanel/Row/BackLabel") as Label, on)
	for path: String in ["%PlayShootout", "%PlayPractice", "%PlayDaily", "%PlayNow", "%PlayVersus"]:
		TouchUi.apply_min_height(get_node_or_null(path) as Control, on)


## Keyboard focus on Arcade (the wiring calls it when the menu opens in the game).
func focus_default() -> void:
	(%PlayShootout as Button).grab_focus()


## The level Chơi ngay of Đối kháng plays at.
func show_level(level: StringName) -> void:
	(%PlayNow as Button).text = PLAY_NOW % MatchEntry.LEVEL_NAMES[level]


## The best try at today's set (fewer than 0: none yet).
func show_daily(best_makes: int) -> void:
	(%PlayDaily as Button).text = DAILY_BEST % [best_makes, DailyShot.SHOTS] if best_makes >= 0 else DAILY


## The player's versus rating (fewer than 0: none yet, or offline).
func show_elo(rating: int) -> void:
	(%VersusChip as Label).text = ELO_FORMAT % rating if rating >= 0 else NO_ELO


## The player's best Ném bóng score (fewer than 0: none yet).
func show_record(best_points: int) -> void:
	(%RecordChip as Label).text = RECORD_FORMAT % best_points if best_points >= 0 else NO_RECORD


## Online the leaderboard lines wait for the server; offline they say scores are not saved.
func show_online(online: bool) -> void:
	(%TopWeek as Label).text = NO_TOP if online else OFFLINE
	(%Watching as Label).visible = online


## The server's leaderboard (G6b): this week's leader and how many people watch at this court.
func show_board(board: Dictionary) -> void:
	var top: Array = (board.get("week", {}) as Dictionary).get("top", [])
	(%TopWeek as Label).text = TOP_FORMAT % [str(top[0].name), int(top[0].score)] if not top.is_empty() else NO_TOP
	(%Watching as Label).text = WATCHING_FORMAT % int(board.get("watching", 0))


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
