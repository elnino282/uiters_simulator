class_name InviteCard
extends PanelContainer
## A room member asks the player to come and play (PD-083): who and what, Đồng ý and Bỏ qua. Not modal: the player keeps
## walking, and the card goes away by itself after SECONDS. A view only: `accepted` carries what offer() was given.

signal accepted(court: StringName, mode: StringName)

const SECONDS := 15.0

var _court: StringName
var _mode: StringName
var _left: float = 0.0


func _ready() -> void:
	(%Accept as Button).pressed.connect(func() -> void:
		dismiss()
		accepted.emit(_court, _mode))
	(%Decline as Button).pressed.connect(dismiss)
	hide()
	set_process(false)


## Shows `text` for an invitation to `court` in `mode`; a newer invitation replaces the one on show.
func offer(text: String, court: StringName, mode: StringName) -> void:
	(%Text as Label).text = text
	_court = court
	_mode = mode
	_left = SECONDS
	show()
	set_process(true)


func dismiss() -> void:
	hide()
	set_process(false)


func text() -> String:
	return (%Text as Label).text


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		dismiss()
