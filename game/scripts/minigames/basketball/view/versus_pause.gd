class_name VersusPause
extends Control
## 18 · Tạm dừng (G8, Figma 64:81, half scale): the pause of a Đối kháng match. Tiếp tục, Cách chơi, Cài đặt (locked,
## "Sắp có": settings arrive in G10) and Rời trận; an online match keeps running and the card says so. A view only:
## the match screen opens it and listens to its signals; Esc closes it through the screen.

signal resume_requested
signal how_to_requested
signal leave_requested

const SOON := "Sắp có"


func _ready() -> void:
	(%Resume as Button).pressed.connect(resume_requested.emit)
	(%HowTo as Button).pressed.connect(how_to_requested.emit)
	(%Leave as Button).pressed.connect(leave_requested.emit)
	(%Settings as Button).tooltip_text = SOON
	hide()


## Shows the pause; `online` adds "Trận online vẫn đang chạy". `focus` puts the keyboard on Tiếp tục (off in previews).
func open(online: bool, focus: bool = true) -> void:
	(%OnlineNote as Label).visible = online
	show()
	if focus:
		(%Resume as Button).grab_focus()


func close() -> void:
	hide()
