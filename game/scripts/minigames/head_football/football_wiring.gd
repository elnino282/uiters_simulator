class_name FootballWiring
extends RefCounted
## The head-football flow on the campus (PD-066), a Mediator like BasketballWiring. The shell opens it when the player
## presses E at the football pitch's MinigameEntry; it holds ModeController's MINIGAME mode while open and shows one
## screen at a time in the shell's MinigameHost: the menu (Dễ / Vừa / Khó, Cách chơi, Rời sân) → Cách chơi → the match
## → the result (Đấu lại or Rời sân). Esc goes one screen back; from the menu it leaves. Matches against the computer
## are offline and not rated; `match_finished` reports each one.

signal match_finished(court_id: StringName, summary: Dictionary)
signal closed

const MENU := preload("res://scenes/minigames/head_football/football_menu.tscn")
const HOW_TO := preload("res://scenes/minigames/head_football/football_how_to.tscn")
const MATCH := preload("res://scenes/minigames/head_football/football_versus.tscn")
const RESULT := preload("res://scenes/minigames/head_football/football_result.tscn")

var modes: ModeController
var host: Control
var screen: Control = null
var court_id: StringName = &""
var difficulty: StringName = &"normal"
## The seed of the next match (tests set it); 0 takes the clock.
var next_seed: int = 0
## The player's look now: () -> AvatarLook. The player's athlete wears it.
var player_look: Callable


func _init(mode_controller: ModeController, minigame_host: Control) -> void:
	modes = mode_controller
	host = minigame_host


func is_open() -> bool:
	return screen != null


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
	modes.release(ModeController.Mode.MINIGAME)
	closed.emit()


func _show_menu() -> void:
	var menu := MENU.instantiate() as FootballMenu
	_swap(menu)
	menu.level_chosen.connect(func(level: StringName) -> void:
		difficulty = level
		_show_how_to(true))
	menu.how_to_requested.connect(_show_how_to.bind(false))
	menu.back_requested.connect(close)
	menu.focus_default()


func _show_how_to(before_match: bool) -> void:
	var page := HOW_TO.instantiate() as FootballHowTo
	_swap(page)
	page.setup(before_match)
	page.start_requested.connect(_start_match)
	page.back_requested.connect(_show_menu)
	page.focus_default()


func _start_match() -> void:
	var game := MATCH.instantiate() as FootballVersusScreen
	_swap(game)
	game.match_finished.connect(_show_result)
	game.leave_requested.connect(close)
	var rng_seed := next_seed if next_seed != 0 else int(Time.get_ticks_usec() % 1_000_000) + 1
	next_seed = 0
	game.my_look = player_look.call() as AvatarLook if player_look.is_valid() else null
	game.start(difficulty, rng_seed)


func _show_result(summary: Dictionary) -> void:
	match_finished.emit(court_id, summary)
	var result := RESULT.instantiate() as FootballResult
	_swap(result)
	result.show_result(summary)
	result.rematch_requested.connect(_start_match)
	result.leave_requested.connect(close)
	result.focus_default()


func _swap(next: Control) -> void:
	if screen != null:
		host.remove_child(screen)
		screen.queue_free()
	screen = next
	if next != null:
		host.add_child(next)
