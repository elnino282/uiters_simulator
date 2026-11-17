class_name VersusHowTo
extends Control
## 15 · Hướng dẫn điều khiển (G8; v2 G8R, Figma 109:522, half scale): the six actions of a side-view match and their
## keys on PC (Chạy, Nhảy, Ném | Cướp, Lướt, Siêu ném) and the six Mẹo chơi lines (118:296, with "Siêu ném không bị
## chặn" 120:178). Before
## a match "Đã hiểu, vào trận" starts it; opened from the pause it only goes back. The Android tab is shown but locked
## ("Sắp có") until the touch controls exist. Esc (or Quay lại) goes back. A view only.

signal start_requested
signal back_requested
## Học chơi (G8T-5, PD-065), shown with Đã hiểu, vào trận.
signal tutorial_requested

const SOON := "Sắp có"


func _ready() -> void:
	(%Start as Button).pressed.connect(start_requested.emit)
	(%Tutorial as Button).pressed.connect(tutorial_requested.emit)
	(%Back as Button).pressed.connect(back_requested.emit)
	(%AndroidTab as Button).tooltip_text = SOON


## `can_start` shows "Đã hiểu, vào trận" and Học chơi; false when the page is read during a match (only back).
func setup(can_start: bool) -> void:
	(%Start as Button).visible = can_start
	(%Tutorial as Button).visible = can_start


## Keyboard focus on Đã hiểu, vào trận when it shows.
func focus_default() -> void:
	if (%Start as Button).visible:
		(%Start as Button).grab_focus()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
