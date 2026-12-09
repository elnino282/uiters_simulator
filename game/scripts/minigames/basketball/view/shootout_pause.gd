class_name ShootoutPause
extends Control
## 07b · Tạm dừng bóng rổ (G6): the minigame's own pause. It stops only the basketball screen (the campus and the
## online room keep running). Tiếp tục, Chơi lại (Luyện tập: Chơi Arcade) and Rời sân. A view only: the screen opens
## it and listens to its signals; Esc closes it through the screen.

signal resume_requested
signal replay_requested
signal arcade_requested
signal leave_requested

const REPLAY := "Chơi lại"
const ARCADE := "Chơi Arcade"

var practice: bool = false


func _ready() -> void:
	(%Resume as Button).pressed.connect(resume_requested.emit)
	(%Replay as Button).pressed.connect(func() -> void:
		if practice:
			arcade_requested.emit()
		else:
			replay_requested.emit())
	(%Leave as Button).pressed.connect(leave_requested.emit)
	hide()


## Hides the PC "Esc Tiếp tục" row and sizes buttons >= 44 px on touch screens (Figma A30).
func set_touch_enabled(on: bool) -> void:
	var esc_row := get_node_or_null("Card/Rows/EscRow") as Control
	if esc_row != null:
		esc_row.visible = not on
	for path: String in ["%Resume", "%Replay", "%Leave"]:
		TouchUi.apply_min_height(get_node_or_null(path) as Control, on)
	var card := get_node_or_null("Card") as Control
	if card != null:
		card.reset_size()


## Shows the pause for Arcade or Luyện tập; `focus` puts the keyboard on Tiếp tục (off in previews).
func open(practice_mode: bool, focus: bool = true) -> void:
	practice = practice_mode
	(%Replay as Button).text = ARCADE if practice else REPLAY
	show()
	if focus:
		(%Resume as Button).grab_focus()


func close() -> void:
	hide()
