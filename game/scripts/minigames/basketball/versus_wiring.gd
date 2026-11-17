class_name VersusWiring
extends RefCounted
## The versus flow of the basketball minigame (G8, PD-045), owned by BasketballWiring, which opens it from the court
## menu's Đối kháng and still holds the MINIGAME mode. Kiểu đấu (Figma 61:150) → độ khó (61:292) → cách chơi (62:200)
## → the match (63:75) → the result (64:161), which offers a rematch or leaving. Esc goes one screen back. Matches
## against the computer are not rated. The screens live in the shell's MinigameHost; this object only switches them.

## Back from the first screen: the court menu shows again.
signal back_requested
## Rời sân: the whole basketball flow closes.
signal leave_requested
## A match ended (the screen's summary).
signal match_finished(court_id: StringName, summary: Dictionary)

const SCENE_DIR := "res://scenes/minigames/basketball/"
const MODE_MENU := SCENE_DIR + "versus_mode_menu.tscn"
const DIFFICULTY := SCENE_DIR + "versus_difficulty.tscn"
const HOW_TO := SCENE_DIR + "versus_how_to.tscn"
const MATCH := SCENE_DIR + "versus.tscn"
const RESULT := SCENE_DIR + "versus_result.tscn"

## Shows a screen in the host (BasketballWiring._swap).
var swap: Callable
var court_id: StringName = &""
var mode: StringName = &"npc_1v1"
var difficulty: StringName = &"normal"
## The seed of the next match (tests set it); 0 takes the clock.
var next_seed: int = 0


func _init(swap_screen: Callable) -> void:
	swap = swap_screen


## Opens the first screen: the kind of match.
func open(court: StringName) -> void:
	court_id = court
	var menu := _show(MODE_MENU)
	menu.connect(&"mode_chosen", _on_mode_chosen)
	menu.connect(&"back_requested", back_requested.emit)
	menu.call(&"focus_default")


func _on_mode_chosen(chosen: StringName) -> void:
	mode = chosen
	var screen := _show(DIFFICULTY)
	screen.call(&"setup", chosen)
	screen.connect(&"difficulty_chosen", _on_difficulty_chosen)
	screen.connect(&"back_requested", open.bind(court_id))
	screen.call(&"focus_default")


func _on_difficulty_chosen(level: StringName) -> void:
	difficulty = level
	var screen := _show(HOW_TO)
	screen.call(&"setup", true)
	screen.connect(&"start_requested", _start_match)
	screen.connect(&"back_requested", _on_mode_chosen.bind(mode))
	screen.call(&"focus_default")


func _start_match() -> void:
	var screen := _show(MATCH) as VersusScreen
	screen.match_finished.connect(_show_result)
	screen.leave_requested.connect(leave_requested.emit)
	var rng_seed := next_seed if next_seed != 0 else int(Time.get_ticks_usec() % 1_000_000) + 1
	next_seed = 0
	screen.start(mode, difficulty, rng_seed)


func _show_result(summary: Dictionary) -> void:
	match_finished.emit(court_id, summary)
	var result := _show(RESULT)
	result.call(&"show_result", summary)
	result.connect(&"rematch_requested", _start_match)
	result.connect(&"leave_requested", leave_requested.emit)
	result.call(&"focus_default")


## Instantiates the screen at `path` and puts it in the host. The menu screens are addressed by signal and method
## name: they are plain views with no types this flow depends on.
func _show(path: String) -> Control:
	var screen := (load(path) as PackedScene).instantiate() as Control
	swap.call(screen)
	return screen
