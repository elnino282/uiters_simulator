class_name NewsWiring
extends RefCounted
## What the campus notice boards say (PX-31), split from the shell. Reading any of them opens one page of true news:
## who leads Ném bóng and Ghế nóng this week and the player's own place (the leaderboards the server already gives,
## ServerScores.board), today's Cú ném hôm nay, and the event that runs. Nothing is made up: a week without a record says
## so, and without a server the page says that the records need one.

## Game → [the leaderboard's variant, its heading].
const BOARDS := {
	ShootoutRules.GAME_ID: ["", "Ném bóng tuần này"],
	ClassRules.GAME_ID: [ClassRules.VARIANT, "Ghế nóng tuần này"],
}
const LEADER := "%s dẫn đầu · %s điểm"
const YOU_LEAD := "Bạn đang dẫn đầu · %s điểm"
const YOUR_PLACE := " · Bạn hạng %d"
const EMPTY := "Chưa ai lập kỷ lục. Bảng đang chờ tên bạn."
const WAITING := "Đang xem…"
const OFFLINE := ["Kỷ lục tuần này", "Vào phòng online để xem."]
const DAILY_SHOT := ["Cú ném hôm nay", "%s · Ai cũng ném cùng đề ở sân bóng rổ."]
const EVENT_TEXT := "Đang diễn ra, đến %s."

## Unix time (tests replace it).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
var daily: DailyWiring
var _net: NetClient
var _view: NewsView
var _gameplay: GameplayRoot
## Game → its leaderboard, asked for anew at each reading.
var _boards: Dictionary[String, Dictionary] = {}


func _init(net: NetClient, view: NewsView, gameplay: GameplayRoot) -> void:
	_net = net
	_view = view
	_gameplay = gameplay
	LevelLinks.hold_while_open(view.opened, view.closed, ModeController.Mode.MENU, gameplay.modes)
	net.board_received.connect(_on_board)


func bind_level(facade: LevelFacade) -> void:
	for board in facade.news_boards:
		if not board.read_requested.is_connected(_on_read):
			board.read_requested.connect(_on_read)


func _on_read(_closeup: Texture2D) -> void:
	if not _gameplay.modes.is_exploring():
		return
	_boards.clear()
	_view.set_touch_enabled(_gameplay.touch_enabled)
	_view.show_news(lines())
	for game: String in BOARDS:
		_net.request_board(game, &"", BOARDS[game][0])


func _on_board(board: Dictionary) -> void:
	var game := str(board.get("game", ""))
	if _view.visible and BOARDS.has(game) and str(board.get("variant", "")) == BOARDS[game][0]:
		_boards[game] = board
		_view.show_news(lines())


func lines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _net.is_online():
		for game: String in BOARDS:
			out.append({"title": BOARDS[game][1], "text": week_text(_boards[game]) if _boards.has(game) else WAITING})
	else:
		out.append({"title": OFFLINE[0], "text": OFFLINE[1]})
	out.append({"title": DAILY_SHOT[0], "text": DAILY_SHOT[1] % DailyShot.twist_name(DailyRules.day_of(int(clock.call())))})
	if daily != null and not daily.event_name.is_empty() and not daily.event_until.is_empty():
		out.append({"title": daily.event_name, "text": EVENT_TEXT % daily.event_until})
	return out


## This week's first place of `board` (ServerScores.board) and the player's own.
static func week_text(board: Dictionary) -> String:
	var week: Dictionary = board.get("week", {})
	var top: Array = week.get("top", [])
	if top.is_empty():
		return EMPTY
	if bool(top[0].get("mine", false)):
		return YOU_LEAD % ClassRules.dotted(int(top[0].score))
	var rank := int((week.get("own", {}) as Dictionary).get("rank", 0))
	return LEADER % [str(top[0].name), ClassRules.dotted(int(top[0].score))] + (YOUR_PLACE % rank if rank > 0 else "")
