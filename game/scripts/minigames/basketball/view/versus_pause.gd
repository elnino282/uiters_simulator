class_name VersusPause
extends Control
## 18 · Tạm dừng (G8, Figma 64:81, half scale): the pause of a Đối kháng match. Tiếp tục, Cách chơi, Cài đặt (the
## shell opens the Cài đặt page over the match and the pause; MENU-02) and Rời trận; an online match keeps running and
## the card says so. A view only: the match screen opens it and listens to its signals; Esc closes it through the screen.

signal resume_requested
signal how_to_requested
## Cài đặt: the match screen passes it on to its wiring and the shell (MenuPages.open_settings_over).
signal settings_requested
signal leave_requested

const ENDED := "Trận đã kết thúc"
const ENDED_NOTE := "lúc bạn mất kết nối"
const TO_COURT := "Về sân"
## Rời trận says what it costs in an online match (basketball, badminton, pool: leaving is a loss at once).
const LEAVE := "Rời trận"
const LEAVE_ONLINE := "Rời trận (xử thua)"


func _ready() -> void:
	(%Resume as Button).pressed.connect(resume_requested.emit)
	(%HowTo as Button).pressed.connect(how_to_requested.emit)
	(%Settings as Button).pressed.connect(settings_requested.emit)
	(%Leave as Button).pressed.connect(leave_requested.emit)
	hide()


func set_touch_enabled(on: bool) -> void:
	for target: Control in [%Resume, %HowTo, %Settings, %Leave]:
		TouchUi.apply_min_height(target, on, 50.0)


## Shows the pause; `online` adds "Trận online vẫn đang chạy" and names the loss on Rời trận. `focus` puts the keyboard on Tiếp tục (off in previews).
func open(online: bool, focus: bool = true) -> void:
	(%OnlineNote as Label).visible = online
	(%Leave as Button).text = LEAVE_ONLINE if online else LEAVE
	show()
	if focus:
		(%Resume as Button).grab_focus()


## The card of an online match that is gone (it ended while the player was disconnected): only Về sân (leave_requested).
## `note` says how it ended once the server told (badminton); without it the card only says when.
func open_ended(note: String = ENDED_NOTE) -> void:
	(get_node("Center/Card/Rows/Title") as Label).text = ENDED
	(%OnlineNote as Label).text = note
	(%OnlineNote as Label).show()
	for button: Button in [%Resume, %HowTo, %Settings]:
		button.hide()
	(%Leave as Button).text = TO_COURT
	show()
	(%Leave as Button).grab_focus()


## The card at the end of a short practice: into a match at Dễ (resume_requested), again (how_to_requested) or back
## (leave_requested).
func open_done(title: String, line: String) -> void:
	(get_node("Center/Card/Rows/Title") as Label).text = title
	(%OnlineNote as Label).text = line
	(%OnlineNote as Label).show()
	(%Resume as Button).text = "Vào trận máy Dễ"
	(%HowTo as Button).text = "Tập lại"
	(%Settings as Button).hide()
	(%Leave as Button).text = "Quay lại"
	show()
	(%Resume as Button).grab_focus()


func close() -> void:
	hide()
