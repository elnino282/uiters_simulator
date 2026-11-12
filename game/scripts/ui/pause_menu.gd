class_name PauseMenu
extends Control
## Pause overlay (UI_STYLE §6). The `pause` action opens and closes it; PROCESS_MODE_ALWAYS keeps it alive
## while the tree is paused. It listens in _unhandled_input so that _unhandled_key_input owners of Esc, such
## as the campus map, close first. Only open() and close() touch `paused`: showing the node does not, which
## is how previews display it.

signal opened
signal closed
signal title_requested
## "Về bàn phát thẻ" (CHAPTER_1 §7): the menu closes first, then whoever listens moves the player.
signal desk_requested

const TITLE_SCENE := "res://scenes/ui/title_screen.tscn"

## Off: "Về màn hình chính" only closes the menu and emits title_requested.
@export var handle_navigation: bool = true

var _is_open: bool = false

@onready var _resume: UiMenuButton = %Resume
@onready var _desk: UiMenuButton = %Desk
@onready var _to_title: UiMenuButton = %ToTitle


func _ready() -> void:
	hide()
	_resume.pressed.connect(close)
	_desk.pressed.connect(_on_desk_pressed)
	_to_title.pressed.connect(_on_to_title_pressed)
	set_desk_available(false)


## Locks or unlocks "Về bàn phát thẻ" (locked until the gate check; see StuckWiring).
func set_desk_available(on: bool) -> void:
	_desk.disabled = not on


func _on_desk_pressed() -> void:
	close()
	desk_requested.emit()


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


## Leaving is safe: whoever listens to title_requested saves first (SaveWiring), so there is no second press.
func _on_to_title_pressed() -> void:
	close()
	title_requested.emit()
	if handle_navigation:
		get_tree().change_scene_to_file(TITLE_SCENE)

