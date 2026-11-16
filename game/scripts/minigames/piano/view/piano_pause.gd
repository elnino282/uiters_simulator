class_name PianoPause
extends Control
## 22 · Tạm dừng piano (G7, Figma 99:127, half scale): the piano's own pause. It stops only the song (the room keeps
## running). Tiếp tục, Chơi lại, Hiệu chỉnh độ trễ and Rời đàn. A view only: the screen opens it and listens to its
## signals; Esc closes it through the screen.

signal resume_requested
signal replay_requested
signal calibrate_requested
signal leave_requested


func _ready() -> void:
	(%Resume as Button).pressed.connect(resume_requested.emit)
	(%Replay as Button).pressed.connect(replay_requested.emit)
	(%Calibrate as Button).pressed.connect(calibrate_requested.emit)
	(%Leave as Button).pressed.connect(leave_requested.emit)
	hide()


## `focus` puts the keyboard on Tiếp tục (off in previews).
func open(focus: bool = true) -> void:
	show()
	if focus:
		(%Resume as Button).grab_focus()


func close() -> void:
	hide()
