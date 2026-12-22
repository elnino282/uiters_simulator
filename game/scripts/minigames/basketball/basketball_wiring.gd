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
## Cú ném hôm nay (PX-37, DailyShot): the day's ten throws, played on this device alone: the best try of today's and
## yesterday's set stays in the settings, nothing goes to the server.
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
const DAILY_RESULT := preload("res://scenes/minigames/basketball/daily_shot_result.tscn")
const RESULT := preload("res://scenes/minigames/basketball/shootout_result.tscn")

## Where the best tries of Cú ném hôm nay are kept: {day: makes}, of today and yesterday.
const DAILY_SECTION := "daily_shot"
const DAILY_KEY := "best"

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
## The day now (tests replace it).
var today: Callable = func() -> int: return DailyRules.day_of(int(Time.get_unix_time_from_system()))
## What the round just played brought, for its result.
var report := GameReport.new(ShootoutRules.GAME_ID)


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
	report.bind_net(net)
	net.round_result.connect(_on_round_result)
	net.board_received.connect(_on_board)
	versus.bind_net(net)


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


## Huy's play offer: straight into a Ném bóng round at `court`, with nothing to choose (PX-09).
func play_first(court: StringName) -> bool:
	if is_open() or not modes.is_exploring() or not modes.request(ModeController.Mode.MINIGAME):
		return false
	court_id = court
	_start_shootout()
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
	menu.show_daily(_daily_best(today.call()))
	menu.daily_chosen.connect(func() -> void: _start_daily(today.call()))
	menu.show_level(MatchEntry.last_level(settings, VersusWiring.SETTINGS_SECTION))
	menu.versus_now_chosen.connect(func() -> void: versus.play_now(court_id))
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
	report.begin()
	if not practice and is_online():
		_net.open_round(ShootoutRules.GAME_ID, court_id)


## The set of day `day`, which stays that day's past midnight.
func _start_daily(day: int) -> void:
	var game := SHOOTOUT.instantiate() as ShootoutScreen
	game.settings = settings
	game.params = DailyShot.params_for(game.params, day)
	_swap(game)
	game.round_finished.connect(_show_daily_result.bind(day))
	game.replay_requested.connect(_start_daily.bind(day))
	game.leave_requested.connect(close)
	game.start_daily(_daily_best(day), DailyShot.twist_name(day))
	if player_look.is_valid():
		game.show_player(player_look.call(), str(player_name.call()))


func _show_daily_result(_summary: Dictionary, day: int) -> void:
	var shots: Array[bool] = (screen as ShootoutScreen).rules.shots.duplicate()
	var best := maxi(_daily_best(day), DailyShot.makes_of(shots))
	_keep_daily_best(day, best)
	var is_today: bool = day == int(today.call())
	var result := DAILY_RESULT.instantiate() as DailyShotResult
	_swap(result)
	result.set_touch_enabled(TouchSettings.is_enabled(settings))
	result.show_result(day, is_today, shots, best)
	result.focus_default()
	result.replay_requested.connect(_start_daily.bind(day))
	result.other_day_requested.connect(func() -> void: _start_daily(int(today.call()) - (1 if is_today else 0)))
	result.leave_requested.connect(close)
	result.copy_requested.connect(func() -> void:
		WebShare.copy(DailyShot.share_text(day, shots, WebShare.page(_net.server_url if _net != null else "")))
		result.show_copied())


## The most makes of day `day`'s set on this device (below 0: not played).
func _daily_best(day: int) -> int:
	var kept: Variant = settings.value(DAILY_SECTION, DAILY_KEY, {}) if settings != null else {}
	return int(kept.get(day, -1)) if kept is Dictionary else -1


func _keep_daily_best(day: int, best: int) -> void:
	if settings == null:
		return
	var kept := {day: best}
	for other: int in [int(today.call()), int(today.call()) - 1]:
		if other != day and _daily_best(other) >= 0:
			kept[other] = _daily_best(other)
	settings.set_value(DAILY_SECTION, DAILY_KEY, kept)


func _show_result(summary: Dictionary) -> void:
	var new_record := false
	if not is_online():
		new_record = int(summary.makes) > 0 and int(summary.points) > best_points
		best_points = maxi(best_points, int(summary.points))
	round_finished.emit(court_id, summary)
	report.send(summary)
	var played := screen as ShootoutScreen
	var weak: Dictionary = played.rules.weak_spot() if played != null else {}
	var weak_name := played.params.spot_name(int(weak.spot)) if not weak.is_empty() else ""
	var result := RESULT.instantiate() as ShootoutResult
	_swap(result)
	result.set_touch_enabled(TouchSettings.is_enabled(settings))
	result.show_summary(summary, new_record, has_item.call(ShootoutRules.HEADBAND_ITEM))
	result.show_online(is_online())
	result.follow(report)
	if player_look.is_valid():
		result.show_player(player_look.call())
	result.focus_default()
	result.replay_requested.connect(_start_shootout.bind(false))
	result.leave_requested.connect(close)
	if not weak.is_empty():
		result.show_weak_spot(weak_name, int(weak.makes), int(weak.tries))
		result.practice_requested.connect(_start_shootout.bind(true, int(weak.spot)))


func _request_board() -> void:
	if is_online():
		_net.request_board(ShootoutRules.GAME_ID, court_id)


func _on_round_result(answer: Dictionary) -> void:
	if str(answer.get("game", ShootoutRules.GAME_ID)) != ShootoutRules.GAME_ID:
		return  # another minigame's round (the piano, G7)
	if bool(answer.get("saved", false)):
		best_points = maxi(best_points, int(answer.get("best", -1)))
	var items: Array[StringName] = []
	for item_id: Variant in answer.get("items", []):
		items.append(StringName(str(item_id)))
	if is_same(answer, report.answer) and screen is ShootoutResult:  # an earlier round's is not shown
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


func _swap(next: Control) -> void:
	if screen != null:
		host.remove_child(screen)
		screen.queue_free()
	screen = next
	if next != null:
		host.add_child(next)
		if next.has_signal(&"settings_requested"):
			next.connect(&"settings_requested", settings_requested.emit)
