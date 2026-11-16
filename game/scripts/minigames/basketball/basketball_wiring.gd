class_name BasketballWiring
extends RefCounted
## The basketball minigame flow (G6, PD-044/045), created by the shell. E at a court opens the court menu (Figma 61:49)
## while the player explores; Ném bóng (Figma 17:38) plays an Arcade round of 60 seconds, whose result (Figma 59:146)
## offers Chơi lại or Rời sân, or a Luyện tập session left through its pause (Chơi Arcade, Rời sân). The flow holds
## the MINIGAME mode from the menu to the exit, so the player stands still on the court (still seen by the room). The
## screens live in the shell's MinigameHost; this object only switches them. Scores go to the server in G6b.

## An Arcade round ended (the shell will send it to the server in G6b).
signal round_finished(court_id: StringName, summary: Dictionary)
## The flow closed and gave the controls back.
signal closed

const MENU := preload("res://scenes/minigames/basketball/court_menu.tscn")
const SHOOTOUT := preload("res://scenes/minigames/basketball/shootout.tscn")
const RESULT := preload("res://scenes/minigames/basketball/shootout_result.tscn")

var modes: ModeController
var host: Control
## The open screen, or null.
var screen: Control = null
var court_id: StringName = &""
## The best round of this session (G6a; the server keeps records in G6b).
var _best_makes: int = -1


func _init(mode_controller: ModeController, minigame_host: Control) -> void:
	modes = mode_controller
	host = minigame_host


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
	modes.release(ModeController.Mode.MINIGAME)
	closed.emit()


func _show_menu() -> void:
	var menu := MENU.instantiate() as CourtMenu
	_swap(menu)
	menu.show_record(_best_makes)
	menu.focus_default()
	menu.shootout_chosen.connect(_start_shootout)
	menu.back_requested.connect(close)


func _start_shootout(practice: bool = false) -> void:
	var game := SHOOTOUT.instantiate() as ShootoutScreen
	_swap(game)
	game.round_finished.connect(_show_result)
	game.replay_requested.connect(_start_shootout.bind(practice))
	game.arcade_requested.connect(_start_shootout.bind(false))
	game.leave_requested.connect(close)
	game.start(_best_makes, practice)


func _show_result(summary: Dictionary) -> void:
	var makes := int(summary.makes)
	var new_record := makes > 0 and makes > _best_makes
	_best_makes = maxi(_best_makes, makes)
	round_finished.emit(court_id, summary)
	var result := RESULT.instantiate() as ShootoutResult
	_swap(result)
	result.show_summary(summary, new_record)
	result.focus_default()
	result.replay_requested.connect(_start_shootout.bind(false))
	result.leave_requested.connect(close)


func _swap(next: Control) -> void:
	if screen != null:
		host.remove_child(screen)
		screen.queue_free()
	screen = next
	if next != null:
		host.add_child(next)
