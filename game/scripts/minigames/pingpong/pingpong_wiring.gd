class_name PingpongWiring
extends RefCounted
## PD-104, PD-114. Open from a table or the friends menu. Only computer matches use
## the local score flow. The server owns private lobbies, games, results and rematches.

signal match_finished(court_id: StringName, summary: Dictionary)
signal closed
signal notice(text: String)
signal invitation(data: Dictionary)
signal revoked(code: String)
## Cài đặt in a match screen's pause (VersusPause): the shell opens the page over the match (MENU-02).
signal settings_requested

const A = NetPingpong.Action
const SCENE_DIR := "res://scenes/minigames/pingpong/"
const MODE_MENU := SCENE_DIR + "pingpong_mode_menu.tscn"
const DIFFICULTY := SCENE_DIR + "pingpong_difficulty.tscn"
const HOW_TO := SCENE_DIR + "pingpong_how_to.tscn"
const MATCH := SCENE_DIR + "pingpong_match.tscn"
const RESULT := SCENE_DIR + "pingpong_result.tscn"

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
var _wire: NetPingpong
var _client: PingpongMatchClient
var _joined := false
var _reported_busy := false
var _online_result := false
var _pending_start: Dictionary = {}
var _from_menu := false
var _can_rematch := false
## Results sent on this connection and not answered yet. The server answers them in the order they were sent, so only
## the last answer awaited is about the result on show.
var _unanswered: int = 0


func _init(mode_controller: ModeController, minigame_host: Control) -> void:
	modes = mode_controller
	host = minigame_host


## Online, each match is reported to the server (ServerScores, PingpongScoreGame).
func bind_net(net: NetClient) -> void:
	_net = net
	net.round_result.connect(_on_round_result)
	net.connected.connect(func() -> void: _unanswered = 0)
	net.room_joined.connect(_bind)
	net.disconnected.connect(_lost)
	modes.mode_changed.connect(func(_mode: ModeController.Mode) -> void:
		_resume()
		_report_busy.call_deferred())


func is_open() -> bool:
	return screen != null


func open(court: StringName) -> bool:
	if is_open() or not modes.is_exploring() or not modes.request(ModeController.Mode.MINIGAME):
		return false
	court_id = court
	_from_menu = false
	_show_modes()
	return true


func close() -> void:
	if not is_open():
		return
	if _joined:
		_request(A.LEAVE)
	_joined = false
	_online_result = false
	_client = null
	_pending_start.clear()
	_swap(null)
	modes.release(ModeController.Mode.MINIGAME)
	closed.emit()


func _show_modes() -> void:
	var menu := _show(MODE_MENU) as VersusModeMenu
	menu.set_online_enabled(_available())
	menu.connect(&"mode_chosen", _on_mode_chosen)
	menu.connect(&"back_requested", close)
	menu.connect(&"tutorial_chosen", _read_how_to)
	menu.call(&"focus_default")


## Cách chơi from its card: the page to read, with only the way back.
func _read_how_to() -> void:
	var page := _show(HOW_TO)
	page.call(&"setup", false)
	page.connect(&"back_requested", _show_modes)


func _on_mode_chosen(chosen: StringName) -> void:
	if chosen == &"friend_1v1" and _available():
		_entry()
		return
	if chosen != &"npc_1v1":
		return
	var page := _show(DIFFICULTY)
	page.connect(&"difficulty_chosen", _on_difficulty_chosen)
	page.connect(&"back_requested", _show_modes)
	page.call(&"focus_default")


func _on_difficulty_chosen(level: StringName) -> void:
	difficulty = level
	var page := _show(HOW_TO)
	page.call(&"setup", true)
	(page.get_node("%Tutorial") as Button).hide()
	page.connect(&"start_requested", _start_match)
	page.connect(&"back_requested", _on_mode_chosen.bind(&"npc_1v1"))
	page.call(&"focus_default")


func _start_match() -> void:
	var game := (load(MATCH) as PackedScene).instantiate() as PingpongScreen
	game.touch_enabled = TouchSettings.is_enabled(settings)
	game.settings = settings
	game.my_look = player_look.call() as AvatarLook if player_look.is_valid() else null
	_swap(game)
	game.match_finished.connect(_show_result)
	game.leave_requested.connect(close)
	var rng_seed := next_seed if next_seed != 0 else int(Time.get_ticks_usec() % 1_000_000) + 1
	next_seed = 0
	game.begin(difficulty, rng_seed)
	if _net != null:
		_net.open_round(PingpongScoreGame.GAME, court_id, String(difficulty))


func _show_result(summary: Dictionary) -> void:
	match_finished.emit(court_id, summary)
	var online := _net != null and _net.is_online()
	if online:
		_unanswered += 1
		_net.finish_round(PingpongScoreGame.GAME, summary)
	var looks: Array = (screen as PingpongScreen).team_looks if screen is PingpongScreen else []
	var result := _show(RESULT) as BadmintonResult
	result.show_result(summary)
	result.show_sent(online)
	result.show_faces(looks)
	result.rematch_requested.connect(_start_match)
	result.leave_requested.connect(close)
	result.call(&"focus_default")


## The server's answer to a round. Another minigame's, an earlier match's, or one that comes once the result is closed
## is not shown.
func _on_round_result(answer: Dictionary) -> void:
	if str(answer.get("game", "")) != PingpongScoreGame.GAME or int(answer.get("reason", -1)) in ServerScores.OPENING_REFUSALS:
		return
	_unanswered = maxi(_unanswered - 1, 0)
	if _unanswered == 0 and not _online_result and screen is BadmintonResult:
		(screen as BadmintonResult).show_saved(answer)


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
	_report_busy.call_deferred()
	if next != null:
		host.add_child(next)
		if next.has_signal(&"settings_requested"):
			next.connect(&"settings_requested", settings_requested.emit)


func _available() -> bool:
	return _wire != null and _net.is_online() and _net.room != null


func is_online_match() -> bool:
	return _client != null


func decline(code: String) -> void:
	_request(A.DECLINE, code)


func _report_busy() -> void:
	if not _available():
		return
	var busy := modes.current() == ModeController.Mode.MINIGAME and not screen is PingpongLobby
	if busy != _reported_busy:
		_reported_busy = busy
		_request(A.BUSY, "", int(busy))


func _bind(_room: String) -> void:
	_reported_busy = false
	_report_busy.call_deferred()
	_wire = _net.lobby.get_node("Pingpong") as NetPingpong
	if not _wire.received.is_connected(_receive):
		_wire.received.connect(_receive)
	if not _net.friends.friends_received.is_connected(_friends):
		_net.friends.friends_received.connect(_friends)
	if screen is VersusModeMenu:
		(screen as VersusModeMenu).set_online_enabled(true)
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
	elif screen is PingpongLobby or _online_result:
		went_offline()
	elif screen is VersusModeMenu:
		(screen as VersusModeMenu).set_online_enabled(false)


func went_offline() -> void:
	if _client != null or screen is PingpongLobby or _online_result:
		_joined = false
		close()
		notice.emit("Trận bóng bàn đã đóng")


func _request(action: A, value: String = "", target: int = 0) -> void:
	if _available():
		_wire.request(action, value, target)


func join_from_menu(code: String = "", suggested: String = "") -> void:
	if not _available() or is_open() or not modes.is_exploring() or not modes.request(ModeController.Mode.MINIGAME):
		notice.emit("Hãy vào phòng online để chơi bóng bàn")
		return
	_from_menu = true
	court_id = &""
	_entry(suggested)
	if not code.is_empty():
		_request(A.ACCEPT, code)


func _entry(suggested: String = "") -> void:
	var page := PingpongLobby.new()
	page.suggested = suggested
	if OS.has_feature("web"):
		page.share_base = str(JavaScriptBridge.eval("location.origin + location.pathname", true))
	elif _net.server_url.begins_with("wss://") and _net.server_url.ends_with(NetConfig.SAME_ORIGIN_PATH):
		page.share_base = "https://" + _net.server_url.trim_prefix("wss://").trim_suffix(NetConfig.SAME_ORIGIN_PATH) + "/"
	page.court = court_id
	page.set_touch_enabled(TouchSettings.is_enabled(settings))
	page.requested.connect(_request)
	page.back_requested.connect(_back)
	page.friends_requested.connect(_net.friends.request_list)
	_swap(page)


func _back() -> void:
	if _joined:
		_request(A.LEAVE)
	_joined = false
	if _from_menu:
		close()
	else:
		_show_modes()


func _friends(data: Dictionary) -> void:
	if screen is PingpongLobby:
		(screen as PingpongLobby).show_friends(data)


func _receive(kind: StringName, data: Dictionary) -> void:
	match kind:
		&"invite":
			invitation.emit(data)
		&"revoke":
			revoked.emit(data.code)
		&"invite_status":
			if screen is PingpongLobby:
				(screen as PingpongLobby).show_invite_status(data)
		&"notice":
			if screen is PingpongLobby:
				(screen as PingpongLobby).message(data.text)
			elif _online_result and screen is BadmintonResult:
				(screen.get_node("%Unrated") as Label).text = data.text
			else:
				notice.emit(data.text)
		&"closed":
			if not _joined:
				return
			_joined = false
			_can_rematch = false
			if screen is PingpongLobby:
				_back()
			elif _online_result and screen is BadmintonResult:
				(screen.get_node("%Rematch") as Button).disabled = true
				(screen.get_node("%Unrated") as Label).text = data.text
			notice.emit(data.text)
		&"lobby":
			if not screen is PingpongLobby:
				_request(A.LEAVE)
				return
			_joined = true
			court_id = data.court
			(screen as PingpongLobby).show_lobby(data)
		&"start":
			if not data.resumed and not _joined:
				_request(A.LEAVE)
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
	_joined = true
	_online_result = false
	court_id = info.court
	_client = PingpongMatchClient.new(info.seat, info.snapshot)
	_client.send_input = _wire.move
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
	_can_rematch = data.rematch
	_joined = _can_rematch
	view.finish_online(data.winner)
	var summary := {"winner": 0 if data.winner == me else 1, "my_team": 0, "mode": "friend_1v1",
			"score": [data.score[me], data.score[1 - me]], "stats": data.stats[me], "opponent_stats": data.stats[1 - me],
			"opponent": view.names[1 - me], "seconds": data.seconds, "rated": false}
	var looks := [view.team_looks[me], view.team_looks[1 - me]]
	match_finished.emit(court_id, summary)
	await host.get_tree().create_timer(0.7).timeout
	while screen == view and view.feel.holds_result():
		await host.get_tree().process_frame
	if screen != view:
		return
	var page := _show(RESULT) as BadmintonResult
	page.show_result(summary)
	page.show_faces(looks)
	page.show_match_saved(data.saved)
	(page.get_node("Center/Card/Columns/Left/ScoreRow/GreenChip") as Label).text = "ĐỐI THỦ"
	if not str(data.reason).is_empty():
		(page.get_node("%Unrated") as Label).text = data.reason
	(page.get_node("%Rematch") as Button).disabled = not _can_rematch
	page.rematch_requested.connect(func() -> void: _request(A.REMATCH))
	page.leave_requested.connect(close)
	if _can_rematch:
		page.focus_default()
	else:
		(page.get_node("%Leave") as Button).grab_focus()
