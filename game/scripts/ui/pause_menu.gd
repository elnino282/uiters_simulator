class_name PauseMenu
extends Control
## Pause overlay (UI_STYLE §6). The `pause` action opens and closes it; PROCESS_MODE_ALWAYS keeps it alive
## while the tree is paused. It listens in _unhandled_input so that _unhandled_key_input owners of Esc, such
## as the campus map, close first. Only open() and close() touch `paused`: showing the node does not, which
## is how previews display it.

signal opened
signal closed
signal title_requested

## The boot splash, which hosts the title and its music; in the same run it skips its intro (PD-071).
const TITLE_SCENE := "res://scenes/boot/splash.tscn"

## Off: "Về màn hình chính" only closes the menu and emits title_requested.
@export var handle_navigation: bool = true
## Off: the `pause` action does not open it. The online game's shell turns it off: Esc opens the five-tab menu
## there and nothing pauses the tree (G10, PD-057).
@export var listens: bool = true

var _is_open: bool = false

@onready var _resume: UiMenuButton = %Resume
@onready var _to_title: UiMenuButton = %ToTitle


func _ready() -> void:
	hide()
	_resume.pressed.connect(close)
	_to_title.pressed.connect(_on_to_title_pressed)


func _exit_tree() -> void:
	if _is_open:
		get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"pause") or (not listens and not _is_open):
		return
	get_viewport().set_input_as_handled()
	if _is_open:
		close()
	else:
		open()


func is_open() -> bool:
	return _is_open


func open() -> void:
	if _is_open:
		return
	_is_open = true
	get_tree().paused = true
	show()
	_resume.grab_focus()
	opened.emit()


func close() -> void:
	if not _is_open:
		return
	_is_open = false
	hide()
	get_tree().paused = false
	closed.emit()


## There is no local save (PD-048), so leaving for the title screen starts the next game fresh.
func _on_to_title_pressed() -> void:
	close()
	title_requested.emit()
	if handle_navigation:
		get_tree().change_scene_to_file(TITLE_SCENE)

