class_name BasketballWiring
extends RefCounted
## The basketball minigame flow (G6, PD-044/045), created by the shell. E at a court opens the court menu (Figma 61:49)
## while the player explores; Ném bóng (Figma 17:38) plays an Arcade round of 60 seconds, whose result (Figma 59:146)
## offers Chơi lại, Rời sân or (after a round with a weak spot) Tập góc này, or a Luyện tập session left through its
## pause (Chơi Arcade, Rời sân). The flow holds the MINIGAME mode from the menu to the exit, so the player stands still on the court (still seen by the room). The
## screens live in the shell's MinigameHost; this object only switches them.
## Scores (G6b): online (bind_net) an Arcade round is opened on the server when it starts and its summary sent when it
## ends; the server's answer (saved, best, record, items) and the leaderboard (this week, all time, "Đang xem") fill
## the menu and the result. Offline nothing is saved and the record is the session's best. The daily list the server
## sends after a saved round (PD-070) gives the result its line for today's Ném bóng challenge.
## Đối kháng (G8): the court menu hands over to VersusWiring, which shows its screens in the same host while this
## object keeps holding the mode; Quay lại there comes back to the court menu, Rời sân closes everything.

## An Arcade round ended.
signal round_finished(court_id: StringName, summary: Dictionary)
## The server gave items for a round (the headband); the shell shows them.
signal items_received(item_ids: Array[StringName])
## A versus match ended (VersusScreen's summary).
signal match_finished(court_id: StringName, summary: Dictionary)
## The flow closed and gave the controls back.
signal closed
## Cài đặt in a match screen's pause (VersusPause): the shell opens the page over the match (MENU-02).
signal settings_requested

const MENU := preload("res://scenes/minigames/basketball/court_menu.tscn")
const SHOOTOUT := preload("res://scenes/minigames/basketball/shootout.tscn")
const RESULT := preload("res://scenes/minigames/basketball/shootout_result.tscn")
const DAILY_POOL := preload("res://data/daily/daily_challenges.tres")
const EVENTS := preload("res://data/events/events.tres")

var modes: ModeController
var host: Control
## The open screen, or null.
var screen: Control = null
var court_id: StringName = &""
## Whether the player owns an item (the shell's inventory); the result shows the headband as unlocked.
var has_item: Callable = func(_item_id: StringName) -> bool: return false
## The best Arcade score: the server's all-time best online, the session's best offline (below 0: none).
var best_points: int = -1
var settings: LocalSettings
var versus: VersusWiring
## The player's look now and their name: () -> AvatarLook, () -> String (the shell gives them; unset: no picture).
var player_look: Callable
var player_name: Callable = func() -> String: return "Bạn"
var _net: NetClient
## The Ném bóng daily challenges, pool and seasonal events: challenge ID → DailyChallenge.
var _challenges: Dictionary = shootout_challenges()
## Today's challenges as the server last sent them ({id, progress, target, done}).
var _daily: Array = []
## The list before the round whose result waits for the next list; null when none waits.
var _daily_before: Variant = null
## Results sent on this connection and not answered yet. The server answers them in the order they were sent, so only
## the last answer awaited (and the daily list after it) is about the result on show.
var _unanswered: int = 0


func _init(mode_controller: ModeController, minigame_host: Control) -> void:
	modes = mode_controller
	host = minigame_host
	versus = VersusWiring.new(_swap)
	versus.back_requested.connect(_show_menu)
	versus.leave_requested.connect(close)
	versus.match_finished.connect(match_finished.emit)
	versus.ensure_open = _open_for_match
	versus.rating_received.connect(func(rating: int) -> void:
		if screen is CourtMenu:
			(screen as CourtMenu).show_elo(rating))


## Sends Arcade rounds to the server through `net` and fills records and leaderboards from it (G6b).
func bind_net(net: NetClient) -> void:
	_net = net
	net.round_result.connect(_on_round_result)
	net.board_received.connect(_on_board)
	net.daily_received.connect(_on_daily)
	net.connected.connect(func() -> void: _unanswered = 0)
	versus.bind_net(net)


## The daily challenges of Ném bóng (the pool's and the seasonal events'), by ID.
static func shootout_challenges() -> Dictionary:
	var out := {}
	var all: Array[DailyChallenge] = DAILY_POOL.challenges.duplicate()
	for event: SeasonalEvent in EVENTS.events:
		if event.challenge != null:
			all.append(event.challenge)
	for challenge in all:
		if challenge.game == ShootoutRules.GAME_ID:
			out[String(challenge.challenge_id)] = challenge
	return out


func is_online() -> bool:
	return _net != null and _net.is_online()


func is_open() -> bool:
	return screen != null


## Opens the court menu at `court`. False if another overlay holds the controls.
func open(court: StringName) -> bool:
	if is_open() or not modes.is_exploring() or not modes.request(ModeController.Mode.MINIGAME):
		return false
	court_id = court
	_show_menu()
	return true


func close() -> void:
	if not is_open():
		return
	_swap(null)
	versus.closed()
	modes.release(ModeController.Mode.MINIGAME)
	closed.emit()


## Opens the flow for a match the server put the player into (a return after dropping out). True if it is open.
func _open_for_match(court: StringName) -> bool:
	if not is_open():
		if not modes.is_exploring() or not modes.request(ModeController.Mode.MINIGAME):
			return false
		court_id = court
	return true


func _show_menu() -> void:
	var menu := MENU.instantiate() as CourtMenu
	_swap(menu)
	menu.set_touch_enabled(TouchSettings.is_enabled(settings))
	menu.show_record(best_points)
	menu.show_online(is_online())
	menu.focus_default()
	menu.shootout_chosen.connect(_start_shootout)
	menu.versus_chosen.connect(func() -> void: versus.open(court_id))
	menu.back_requested.connect(close)
	_request_board()
	versus.request_rating()


func _start_shootout(practice: bool = false, spot: int = 0) -> void:
	var game := SHOOTOUT.instantiate() as ShootoutScreen
	game.settings = settings
	_swap(game)
	game.round_finished.connect(_show_result)
	game.replay_requested.connect(_start_shootout.bind(practice))
	game.arcade_requested.connect(_start_shootout.bind(false))
	game.leave_requested.connect(close)
	game.start(best_points, practice, spot)
	if player_look.is_valid():
		game.show_player(player_look.call(), str(player_name.call()))
	if not practice and is_online():
		_net.open_round(ShootoutRules.GAME_ID, court_id)


func _show_result(summary: Dictionary) -> void:
	var new_record := false
	if not is_online():
		new_record = int(summary.makes) > 0 and int(summary.points) > best_points
		best_points = maxi(best_points, int(summary.points))
	round_finished.emit(court_id, summary)
	var played := screen as ShootoutScreen
	var weak: Dictionary = played.rules.weak_spot() if played != null else {}
	var weak_name := played.params.spot_name(int(weak.spot)) if not weak.is_empty() else ""
	var result := RESULT.instantiate() as ShootoutResult
	_swap(result)
	result.set_touch_enabled(TouchSettings.is_enabled(settings))
	result.show_summary(summary, new_record, has_item.call(ShootoutRules.HEADBAND_ITEM))
	result.show_online(is_online())
	if player_look.is_valid():
		result.show_player(player_look.call())
	result.focus_default()
	result.replay_requested.connect(_start_shootout.bind(false))
	result.leave_requested.connect(close)
	if not weak.is_empty():
		result.show_weak_spot(weak_name, int(weak.makes), int(weak.tries))
		result.practice_requested.connect(_start_shootout.bind(true, int(weak.spot)))
	if is_online():
		_daily_before = _daily.duplicate(true)
		_unanswered += 1
		_net.finish_round(ShootoutRules.GAME_ID, summary)


func _request_board() -> void:
	if is_online():
		_net.request_board(ShootoutRules.GAME_ID, court_id)


func _on_round_result(answer: Dictionary) -> void:
	if str(answer.get("game", ShootoutRules.GAME_ID)) != ShootoutRules.GAME_ID:
		return  # another minigame's round (the piano, G7)
	if int(answer.get("reason", -1)) in ServerScores.OPENING_REFUSALS:
		return
	_unanswered = maxi(_unanswered - 1, 0)
	if bool(answer.get("saved", false)):
		best_points = maxi(best_points, int(answer.get("best", -1)))
	elif _unanswered == 0:
		_daily_before = null  # no daily list follows a refused round
	var items: Array[StringName] = []
	for item_id: Variant in answer.get("items", []):
		items.append(StringName(str(item_id)))
	if _unanswered == 0 and screen is ShootoutResult:
		(screen as ShootoutResult).show_saved(answer)
		_request_board()
	if not items.is_empty():
		items_received.emit(items)


func _on_board(board: Dictionary) -> void:
	if str(board.get("game", ShootoutRules.GAME_ID)) != ShootoutRules.GAME_ID:
		return
	best_points = maxi(best_points, int(board.get("best", -1)))
	if screen is CourtMenu:
		(screen as CourtMenu).show_record(best_points)
		(screen as CourtMenu).show_board(board)
	elif screen is ShootoutResult:
		(screen as ShootoutResult).show_board(board)


func _on_daily(state: Dictionary) -> void:
	var list: Variant = state.get("challenges", [])
	_daily = list if list is Array else []
	if _unanswered > 0:
		# An earlier round's: the one on show starts from here.
		_daily_before = _daily.duplicate(true)
		return
	if _daily_before is Array and screen is ShootoutResult:
		(screen as ShootoutResult).show_challenge(_daily_before, _daily, _challenges)
	_daily_before = null


func _swap(next: Control) -> void:
	if screen != null:
		host.remove_child(screen)
		screen.queue_free()
	screen = next
	if next != null:
		host.add_child(next)
		if next.has_signal(&"settings_requested"):
			next.connect(&"settings_requested", settings_requested.emit)
