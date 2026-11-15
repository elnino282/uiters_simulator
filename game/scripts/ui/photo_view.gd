class_name PhotoView
extends Control
## Photo mode overlay (PD-035): viewfinder corners round the player, a hint row and the result of the last shot.
## C (`photo`) opens and closes it, Esc closes it, E (`interact`) presses the shutter. It decides nothing: whoever
## listens to `shutter_pressed` checks the shot and answers with finish_shot() or show_result(). C and Esc are read in
## _unhandled_key_input so Esc closes the view before the pause menu sees it. No alpha (UI_STYLE §1).

signal shutter_pressed

const HINT := "E: chụp · C / Esc: thoát"
const TOO_FAR := "Lại gần hơn: %s"
const NOTHING := "Không có gì để chụp ở đây"
## Viewfinder corners, centred on the screen (the camera follows the player).
const FRAME := Rect2(176, 92, 288, 176)
const CORNER := 16.0
const LINE := 2.0
const INK := Color("222034")
const PAPER := Color("eee5cf")
## The shutter flash: one short beat of paper colour, then the view closes.
const FLASH_SECONDS := 0.1

var _flash_left: float = 0.0

@onready var _result: Label = %Result
@onready var _flash: ColorRect = %Flash
@onready var _panel: Control = $Panel


func _ready() -> void:
	hide()
	_flash.hide()
	show_result("")
	set_process(false)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed(&"photo"):
		get_viewport().set_input_as_handled()
		if visible:
			close()
		else:
			open()
	elif visible and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()


## The shutter listens in _unhandled_input so any `interact` event works (a key, or an action from a pad).
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		if not _flash.visible:
			shutter_pressed.emit()


func open() -> void:
	show_result("")
	show()


func close() -> void:
	_flash.hide()
	set_process(false)
	hide()


## The last shot failed: say why and stay open (no penalty).
func show_result(text: String) -> void:
	_result.text = text
	_result.visible = not text.is_empty()
	# The proportional font gives odd widths; an even panel keeps the centred hint on whole pixels.
	_panel.custom_minimum_size.x = 0.0
	_panel.custom_minimum_size.x = ceilf(_panel.get_combined_minimum_size().x / 2.0) * 2.0


## The shot was valid: flash, then close.
func finish_shot() -> void:
	show_result("")
	_flash.show()
	_flash_left = FLASH_SECONDS
	set_process(true)


func is_flashing() -> bool:
	return _flash.visible


func _process(delta: float) -> void:
	_flash_left -= delta
	if _flash_left <= 0.0:
		close()


func _draw() -> void:
	var r := FRAME
	# Each corner is an L of two bars: an ink bar one pixel larger on every side under a paper bar.
	for corner in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
		var sx := 1.0 if corner.x == r.position.x else -1.0
		var sy := 1.0 if corner.y == r.position.y else -1.0
		for bar in [Vector2(CORNER, LINE), Vector2(LINE, CORNER)]:
			var rect := Rect2(corner, Vector2(bar.x * sx, bar.y * sy)).abs()
			draw_rect(rect.grow(1.0), INK)
		for bar in [Vector2(CORNER, LINE), Vector2(LINE, CORNER)]:
			draw_rect(Rect2(corner, Vector2(bar.x * sx, bar.y * sy)).abs(), PAPER)
