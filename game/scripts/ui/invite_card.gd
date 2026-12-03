class_name InviteCard
extends PanelContainer
## A room member asks the player to come and play (PD-083) or to meet somewhere (PD-085): who and what, Đồng ý and
## Bỏ qua. Not modal: the player keeps walking, and the card goes away by itself after SECONDS; a bar under the
## buttons shrinks with the time left. A view only: `accepted` carries what offer() was given, `meet_answered` the
## answer to offer_meet() (a card that runs out answers nothing).

signal accepted(court: StringName, mode: StringName)
signal meet_answered(inviter: int, spot: String, accept: bool)

const SECONDS := 15.0
## The countdown bar: the accent colour of the primary button, full width at first.
const BAR_COLOR := Color("c46c56")

var _court: StringName
var _mode: StringName
## A meeting invitation's inviter (0 for a match invitation) and place.
var _inviter: int = 0
var _spot: String = ""
var _left: float = 0.0


func _ready() -> void:
	(%Accept as Button).pressed.connect(func() -> void: _answer(true))
	(%Decline as Button).pressed.connect(func() -> void: _answer(false))
	hide()
	set_process(false)


## Shows `text` for an invitation to `court` in `mode`; a newer invitation replaces the one on show.
func offer(text: String, court: StringName, mode: StringName) -> void:
	_inviter = 0
	_court = court
	_mode = mode
	_show(text)


## Shows a meeting invitation from the peer `inviter` to `spot` (MeetRules); a newer invitation replaces it.
func offer_meet(text: String, inviter: int, spot: String) -> void:
	_inviter = inviter
	_spot = spot
	_show(text)


func dismiss() -> void:
	hide()
	set_process(false)


func text() -> String:
	return (%Text as Label).text


## The part of its time the card has left, 1 to 0 (the bar's width).
func time_left() -> float:
	return clampf(_left / SECONDS, 0.0, 1.0)


func _show(text: String) -> void:
	(%Text as Label).text = text
	_left = SECONDS
	show()
	set_process(true)
	_draw_bar()


func _answer(accept: bool) -> void:
	dismiss()
	if _inviter != 0:
		meet_answered.emit(_inviter, _spot, accept)
	elif accept:
		accepted.emit(_court, _mode)


func _process(delta: float) -> void:
	_left -= delta
	_draw_bar()
	if _left <= 0.0:
		dismiss()


func _draw_bar() -> void:
	var bar := %Countdown as ColorRect
	bar.color = BAR_COLOR
	bar.custom_minimum_size.x = roundf((bar.get_parent() as Control).size.x * time_left())
