class_name PauseMenu
extends Control
## Pause overlay (UI_STYLE §6). The `pause` action opens and closes it; PROCESS_MODE_ALWAYS keeps it alive
## while the tree is paused. It listens in _unhandled_input so that _unhandled_key_input owners of Esc, such
## as the campus map, close first. Only open() and close() touch `paused`: showing the node does not, which
## is how previews display it.

signal opened
signal closed
signal title_requested

const TITLE_SCENE := "res://scenes/ui/title_screen.tscn"
## Leaving discards progress (no save yet), so the first press only asks for a second one.
const TO_TITLE_TEXT := "Về màn hình chính"
const CONFIRM_TEXT := "Chưa lưu! Bấm lần nữa"

## Off: "Về màn hình chính" only closes the menu and emits title_requested.
@export var handle_navigation: bool = true

var _is_open: bool = false
var _confirming: bool = false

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
	if not event.is_action_pressed(&"pause"):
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
	_set_confirming(false)
	get_tree().paused = true
	show()
	_resume.grab_focus()
	opened.emit()


func close() -> void:
	if not _is_open:
		return
	_is_open = false
	_set_confirming(false)
	hide()
	get_tree().paused = false
	closed.emit()


func _on_to_title_pressed() -> void:
	if not _confirming:
		_set_confirming(true)
		return
	close()
	title_requested.emit()
	if handle_navigation:
		get_tree().change_scene_to_file(TITLE_SCENE)


func _set_confirming(on: bool) -> void:
	_confirming = on
	_to_title.text = CONFIRM_TEXT if on else TO_TITLE_TEXT
