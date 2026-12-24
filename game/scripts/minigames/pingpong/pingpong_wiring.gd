class_name PingpongWiring
extends RefCounted
## PD-104, PD-114. Open from a table or the friends menu. Only computer matches use
## the local score flow. The server owns private lobbies, games, results and rematches.

signal match_finished(court_id: StringName, summary: Dictionary)
signal closed
signal notice(text: String)
var lobbies: MatchLobbyWiring
## Cài đặt in a match screen's pause (VersusPause): the shell opens the page over the match (MENU-02).
signal settings_requested

const A = NetMatchLobby.Action
const SCENE_DIR := "res://scenes/minigames/pingpong/"
const MODE_MENU := SCENE_DIR + "pingpong_mode_menu.tscn"
const HOW_TO := SCENE_DIR + "pingpong_how_to.tscn"
const MATCH := SCENE_DIR + "pingpong_match.tscn"
const DRILL := SCENE_DIR + "pingpong_drill.tscn"
const RESULT := SCENE_DIR + "pingpong_result.tscn"
const SETTINGS_SECTION := "pingpong"

var modes: ModeController
var host: Control
var screen: Control = null
var court_id: StringName = &""
var difficulty: StringName = &"normal"
## The seed of the next match (tests set it); 0 takes the clock.
var next_seed: int = 0
## The player's look now: () -> AvatarLook. The player's head in the HUD wears it.
var player_look: Callable
## This device's settings (the shell gives them), or null.
var settings: LocalSettings:
	set(value):
		settings = value
		if screen is PingpongScreen:
			(screen as PingpongScreen).touch_enabled = TouchSettings.is_enabled(settings)
		elif screen != null and screen.has_method(&"set_touch_enabled"):
			screen.call(&"set_touch_enabled", TouchSettings.is_enabled(settings))
var _net: NetClient
var _wire: NetMatchLobby
var _client: PingpongMatchClient
var _online_result := false
var _pending_start: Dictionary = {}
## What the match just played brought, for its result.
var report := GameReport.new(PingpongScoreGame.GAME)


func _init(mode_controller: ModeController, minigame_host: Control) -> void:
	modes = mode_controller
	host = minigame_host


## Online, each match is reported to the server (ServerScores, PingpongScoreGame).
func bind_net(net: NetClient) -> void:
	_net = net
	report.bind_net(net)
	net.room_joined.connect(_bind)
	net.disconnected.connect(_lost)
	modes.mode_changed.connect(func(_mode: ModeController.Mode) -> void:
		_resume())


func is_open() -> bool:
	return screen != null


func open(court: StringName) -> bool:
	if not _take_controls(court):
		return false
	_show_modes()
	return true


func _take_controls(court: StringName) -> bool:
	if is_open() or not modes.is_exploring() or not modes.request(ModeController.Mode.MINIGAME):
		return false
	court_id = court
	return true


func close() -> void:
	if not is_open():
		return
	if _client != null and _available():
		_wire.request(A.LEAVE)
	_online_result = false
	_client = null
	_pending_start.clear()
	_swap(null)
	modes.release(ModeController.Mode.MINIGAME)
	closed.emit()


func _show_modes() -> void:
	var menu := _show(MODE_MENU) as VersusModeMenu
	menu.show_levels(settings, SETTINGS_SECTION, report)
	_show_people(menu)
	menu.connect(&"mode_chosen", _on_mode_chosen)
	menu.matches_requested.connect(_open_people.bind(false))
	menu.connect(&"back_requested", close)
	menu.connect(&"tutorial_chosen", _read_how_to)
	menu.connect(&"drill_chosen", _start_drill)
	if MatchEntry.is_new_to_drill(settings, SETTINGS_SECTION):
		menu.suggest_drill("Mới chơi? Tập 5 quả, chưa tới 40 giây")
	menu.call(&"focus_default")


func _show_people(menu: VersusModeMenu) -> void:
	menu.set_online_enabled(_available(), _net.others_in_room() if _available() else 0, lobbies != null)


## Cách chơi from its card: the page to read, with only the way back.
func _read_how_to() -> void:
	var page := _show(HOW_TO)
	page.connect(&"back_requested", _show_modes)


func _on_mode_chosen(chosen: StringName) -> void:
	if chosen == &"friend_1v1":
		_open_people(true)
	elif chosen == &"npc_1v1":
		_play((screen as VersusModeMenu).level())


func _open_people(local: bool) -> void:
	if not _available() or lobbies == null:
		return
	close()
	lobbies.open(NetMatchLobby.PP, court_id, "", local)


## A match against the computer at `level`, which this device remembers.
func _play(level: StringName) -> void:
	difficulty = level
	MatchEntry.remember(settings, SETTINGS_SECTION, level)
	_start_match()


## Huy's play offer: straight into a match at Dễ at `court`, with nothing to choose (PX-09).
func play_first(court: StringName) -> bool:
	if not _take_controls(court):
		return false
	_play(&"easy")
	return true


## A match or drill screen on show, with this device's settings and the player's look.
func _open_court(path: String) -> PingpongScreen:
	var game := (load(path) as PackedScene).instantiate() as PingpongScreen
	game.touch_enabled = TouchSettings.is_enabled(settings)
	game.settings = settings
	game.my_look = player_look.call() as AvatarLook if player_look.is_valid() else null
	_swap(game)
	return game


## Tập 5 quả: nothing is sent to the server and no result follows.
func _start_drill() -> void:
	var drill := _open_court(DRILL) as PingpongDrillScreen
	drill.drilled.connect(MatchEntry.keep_drilled.bind(settings, SETTINGS_SECTION))
	drill.match_requested.connect(_play.bind(&"easy"))
	drill.leave_requested.connect(_show_modes)
	drill.begin_drill()


func _start_match() -> void:
	var game := _open_court(MATCH)
	game.match_finished.connect(_show_result)
	game.leave_requested.connect(close)
	var rng_seed := next_seed if next_seed != 0 else int(Time.get_ticks_usec() % 1_000_000) + 1
	next_seed = 0
	game.begin(difficulty, rng_seed)
	var paddle := game.game.paddles[0].position
	MatchEntry.coach(game, settings, SETTINGS_SECTION, [
		["Di chuột: vợt đi theo con trỏ", "Kéo ngón tay: vợt nằm phía trên ngón tay",
				func() -> bool: return game.game.paddles[0].position.distance_to(paddle) > 0.1],
		["Quẹt vợt qua bóng về phía lưới để đánh", "Quẹt vợt qua bóng về phía lưới để đánh",
				func() -> bool: return float(game.readout.stroke_speed) > 0.0],
	])
	report.begin(MatchEntry.marks(settings, SETTINGS_SECTION, difficulty, report))
	if _net != null:
		_net.open_round(PingpongScoreGame.GAME, court_id, String(difficulty))


func _show_result(summary: Dictionary) -> void:
	match_finished.emit(court_id, summary)
	MatchEntry.keep_marks(settings, SETTINGS_SECTION, summary)
	report.send(summary)
	var looks: Array = (screen as PingpongScreen).team_looks if screen is PingpongScreen else []
	var result := _show(RESULT) as VersusResult
	result.show_result(summary)
	result.follow(report)
	result.show_faces(looks)
	result.rematch_requested.connect(_start_match)
	result.leave_requested.connect(close)
	MatchEntry.offer_next(result, SETTINGS_SECTION, summary, report, _play, _start_drill, "Tập 5 quả")
	result.call(&"focus_default")


func _show(path: String) -> Control:
	var next := (load(path) as PackedScene).instantiate() as Control
	if next.has_method(&"set_touch_enabled"):
		next.call(&"set_touch_enabled", TouchSettings.is_enabled(settings))
	_swap(next)
	return next


func _swap(next: Control) -> void:
	if screen != null:
		host.remove_child(screen)
		screen.queue_free()
	screen = next
	if next != null:
		host.add_child(next)
		if next.has_signal(&"settings_requested"):
			next.connect(&"settings_requested", settings_requested.emit)


func _available() -> bool:
	return _wire != null and _net.is_online() and _net.room != null


func is_online_match() -> bool:
	return _client != null


func _bind(_room: String) -> void:
	_wire = _net.lobby.get_node("Matches") as NetMatchLobby
	if not _wire.received.is_connected(_receive):
		_wire.received.connect(_receive)
	if screen is VersusModeMenu:
		_show_people(screen as VersusModeMenu)
	if _client != null:
		var waiting := _client
		host.get_tree().create_timer(5.0).timeout.connect(func() -> void:
			if _client == waiting and _available():
				went_offline())


func _lost() -> void:
	_wire = null
	_pending_start.clear()
	if _client != null:
		_client.send_input = Callable()
		_client.stalled = true
	elif _online_result:
		went_offline()
	elif screen is VersusModeMenu:
		_show_people(screen as VersusModeMenu)


func went_offline() -> void:
	if _client != null or _online_result:
		close()
		notice.emit("Trận bóng bàn đã đóng")


func _receive(kind: StringName, data: Dictionary) -> void:
	match kind:
		&"start":
			if not lobbies.accept_start(data):
				return
			_pending_start = data
			_resume()
		&"snapshot":
			if not _pending_start.is_empty():
				_pending_start.snapshot = data
			elif _client != null:
				_client.snapshot(data)
		&"end":
			_pending_start = {}
			if _client != null:
				_finish_online(data)


func _resume() -> void:
	if _pending_start.is_empty():
		return
	if not is_open():
		if not modes.is_exploring():
			return
		var held := _pending_start
		_pending_start = {}
		if not modes.request(ModeController.Mode.MINIGAME):
			_pending_start = held
			return
		_pending_start = held
	var info := _pending_start
	_pending_start = {}
	_online_result = false
	court_id = info.court
	_client = PingpongMatchClient.new(info.seat, info.snapshot)
	_client.send_input = _wire.move
	report.begin_online()
	var view := (load(MATCH) as PackedScene).instantiate() as PingpongScreen
	view.touch_enabled = TouchSettings.is_enabled(settings)
	view.settings = settings
	_swap(view)
	view.leave_requested.connect(close)
	view.begin_online(_client, info)


func _finish_online(data: Dictionary) -> void:
	var view := screen as PingpongScreen
	var me := _client.seat
	_client = null
	_online_result = true
	report.ended(data.saved)
	view.finish_online(data.winner)
	var summary := {"winner": 0 if data.winner == me else 1, "my_team": 0, "mode": "friend_1v1",
			"score": [data.score[me], data.score[1 - me]], "stats": data.stats[me], "opponent_stats": data.stats[1 - me],
			"opponent": view.names[1 - me], "seconds": data.seconds, "rated": data.rated}
	var looks := [view.team_looks[me], view.team_looks[1 - me]]
	match_finished.emit(court_id, summary)
	await host.get_tree().create_timer(0.7).timeout
	while screen == view and view.feel.holds_result():
		await host.get_tree().process_frame
	if screen != view:
		return
	var page := _show(RESULT) as VersusResult
	page.show_result(summary)
	page.show_faces(looks)
	page.follow(report)
	(page.get_node("Center/Card/Columns/Left/ScoreRow/GreenChip") as Label).text = "ĐỐI THỦ"
	lobbies.result(page, data)
	if not str(data.reason).is_empty():
		notice.emit(data.reason)
	page.leave_requested.connect(close)
