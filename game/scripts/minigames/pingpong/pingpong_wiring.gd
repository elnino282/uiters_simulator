class_name PingpongWiring
extends RefCounted
## The table-tennis flow on the campus (PD-104), a Mediator laid out like the pool flow (PoolWiring) without its
## online and practice parts. The shell opens it when the player presses E at a table-tennis table's MinigameEntry
## (Tòa A floor 2); it holds ModeController's MINIGAME mode while open and shows one screen at a time in the shell's
## MinigameHost: Kiểu đấu (Đấu máy 1v1; Cách chơi) → độ khó → cách chơi → the match → the result (Đấu lại or Rời
## bàn). Esc goes one screen back; from Kiểu đấu it leaves. The match runs on this device and is not rated;
## `match_finished` reports each one, and online the server keeps its result (bind_net, PingpongScoreGame) and the
## result page shows its answer.

signal match_finished(court_id: StringName, summary: Dictionary)
signal closed
## Cài đặt in a match screen's pause (VersusPause): the shell opens the page over the match (MENU-02).
signal settings_requested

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


func is_open() -> bool:
	return screen != null


func open(court: StringName) -> bool:
	if is_open() or not modes.is_exploring() or not modes.request(ModeController.Mode.MINIGAME):
		return false
	court_id = court
	_show_modes()
	return true


func close() -> void:
	if not is_open():
		return
	_swap(null)
	modes.release(ModeController.Mode.MINIGAME)
	closed.emit()


func _show_modes() -> void:
	var menu := _show(MODE_MENU)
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
	if _unanswered == 0 and screen is BadmintonResult:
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
	if next != null:
		host.add_child(next)
		if next.has_signal(&"settings_requested"):
			next.connect(&"settings_requested", settings_requested.emit)
