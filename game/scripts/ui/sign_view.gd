class_name SignView
extends Control
## Full-screen view of a sign's close-up image. `interact` or `pause` closes it. It listens in
## _unhandled_key_input so it closes before the pause menu sees Esc and before the detector sees E, and the
## press that opened it, which arrives in _unhandled_input, cannot close it again.

signal opened
signal closed

@onready var _image: TextureRect = %Image
@onready var _hint: Label = %Hint
@onready var _touch_close: Button = %TouchClose
@onready var _overlay: ColorRect = $Overlay

var _touch_enabled: bool = false


func _ready() -> void:
	hide()
	_touch_close.pressed.connect(close)
	_overlay.gui_input.connect(_on_overlay_input)


## Shows the 44x44 top-right touch close button and hides [E] Đóng on touch screens (Figma A11).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	if is_node_ready():
		_hint.visible = not on
		_touch_close.visible = on


func _on_overlay_input(event: InputEvent) -> void:
	if not visible:
		return
	var tapped := event is InputEventScreenTouch and event.is_pressed()
	var clicked := event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and event.is_pressed()
	if tapped or clicked:
		_overlay.accept_event()
		close()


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


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"interact") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()
	elif (event is InputEventScreenTouch or (event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)) and event.is_pressed():
		get_viewport().set_input_as_handled()
		close()
