class_name SignView
extends Control
## Full-screen view of a sign's close-up image. `interact` or `pause` closes it. It listens in
## _unhandled_key_input so it closes before the pause menu sees Esc and before the detector sees E, and the
## press that opened it, which arrives in _unhandled_input, cannot close it again.

signal opened
signal closed

@onready var _image: TextureRect = %Image


func _ready() -> void:
	hide()


func show_sign(texture: Texture2D) -> void:
	if visible or texture == null:
		return
	_image.texture = texture
	show()
	opened.emit()


func close() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"interact") or event.is_action_pressed(&"pause"):
		close()
