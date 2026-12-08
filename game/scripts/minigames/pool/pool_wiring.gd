class_name PoolWiring
extends RefCounted
## The pool flow on the campus (PD-102), a Mediator laid out like the badminton flow (BadmintonWiring). The shell
## opens it when the player presses E at a pool table's MinigameEntry (Tòa A floor 2); it holds ModeController's
## MINIGAME mode while open and shows one screen at a time in the shell's MinigameHost: Kiểu đấu (Đấu máy 1v1;
## Bạn bè 1v1; Cách chơi) → độ khó → cách chơi → the match → the result (Đấu lại or Rời bàn). Esc goes one screen
## back; from Kiểu đấu it leaves. Matches against the computer run on this device and are not rated;
## `match_finished` reports each one, and online the server keeps its result (bind_net, PoolScoreGame) and the result
## page shows its answer. Stars stay on the device (PoolScreen keeps them).

signal match_finished(court_id: StringName, summary: Dictionary)
signal closed
signal notice(text: String)

const SCENE_DIR := "res://scenes/minigames/pool/"
const MODE_MENU := SCENE_DIR + "pool_mode_menu.tscn"
const DIFFICULTY := SCENE_DIR + "pool_difficulty.tscn"
const HOW_TO := SCENE_DIR + "pool_how_to.tscn"
const MATCH := SCENE_DIR + "pool_match.tscn"
const RESULT := SCENE_DIR + "pool_result.tscn"
const ONLINE_MODE := &"friend_1v1"

var modes: ModeController
var host: Control
var screen: Control = null
var court_id: StringName = &""
var mode: StringName = &"npc_1v1"
var difficulty: StringName = &"normal"
## The seed of the next match (tests set it); 0 takes the clock.
var next_seed: int = 0
## The player's look now: () -> AvatarLook. The player's head in the HUD wears it.
var player_look: Callable
## This device's settings (the shell gives them), or null.
var settings: LocalSettings
## Where the match screen keeps its stars (the shell's settings file; tests use their own).
var settings_path: String = LocalSettings.DEFAULT_PATH
var _net: NetClient
## Results sent on this connection and not answered yet. The server answers them in the order they were sent, so only
## the last answer awaited is about the result on show.
var _unanswered: int = 0


func _init(mode_controller: ModeController, minigame_host: Control) -> void:
	modes = mode_controller
	host = minigame_host


## Online, each match against the computer is reported to the server (ServerScores, PoolScoreGame).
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


## Online in a room: Bạn bè 1v1 can be played.
func is_online() -> bool:
	return false


func close() -> void:
	if not is_open():
		return
	_leave()
	_swap(null)
	modes.release(ModeController.Mode.MINIGAME)
	closed.emit()


func _show_modes() -> void:
	var menu := _show(MODE_MENU)
	menu.call(&"set_online_enabled", is_online())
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
	mode = chosen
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
	page.connect(&"back_requested", _on_mode_chosen.bind(mode))
	page.call(&"focus_default")


## The match screen on show, with this device's settings and the player's look.
func _open_table() -> PoolScreen:
	var game := (load(MATCH) as PackedScene).instantiate() as PoolScreen
	game.settings_path = settings_path
	game.settings = settings
	game.touch_enabled = TouchSettings.is_enabled(settings)
	_swap(game)
	game.my_look = player_look.call() as AvatarLook if player_look.is_valid() else null
	return game


func _start_match() -> void:
	var game := _open_table()
	game.match_finished.connect(_show_result)
	game.leave_requested.connect(close)
	var rng_seed := next_seed if next_seed != 0 else int(Time.get_ticks_usec() % 1_000_000) + 1
	next_seed = 0
	game.begin(difficulty, rng_seed)
	if _net != null:
		_net.open_round(PoolScoreGame.GAME, court_id, String(difficulty))


func _show_result(summary: Dictionary) -> void:
	match_finished.emit(court_id, summary)
	var online := _net != null and _net.is_online()
	if online:
		_unanswered += 1
		_net.finish_round(PoolScoreGame.GAME, summary)
	var looks: Array = (screen as PoolScreen).team_looks if screen is PoolScreen else []
	var result := _show(RESULT) as PoolResult
	result.show_result(summary)
	result.show_sent(online)
	result.call(&"show_faces", looks)
	result.connect(&"rematch_requested", _start_match)
	result.connect(&"leave_requested", close)
	result.call(&"focus_default")


## The server's answer to a round. Another minigame's, an earlier match's, or one that comes once the result is closed
## is not shown.
func _on_round_result(answer: Dictionary) -> void:
	if str(answer.get("game", "")) != PoolScoreGame.GAME or int(answer.get("reason", -1)) in ServerScores.OPENING_REFUSALS:
		return
	_unanswered = maxi(_unanswered - 1, 0)
	if _unanswered == 0 and screen is PoolResult:
		(screen as PoolResult).show_saved(answer)


func _leave() -> void:
	pass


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
