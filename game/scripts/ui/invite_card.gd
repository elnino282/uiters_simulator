class_name InviteCard
extends PanelContainer
## The card of invitations and meetings on the right of the HUD (PD-083, PD-085, PD-098), one thing at a time
## (MeetWiring chooses). INVITE: who asks and where, Đồng ý and Bỏ qua; after SECONDS it folds into the Bạn bè tab's
## list. GUIDE: where the player is being led and Hủy chỉ đường. ARRIVED: what the two can do there. Not modal: the
## player keeps walking. A bar shrinks with the time left. A view only: it reports through signals.

signal answered(id: int, accept: bool)
## The invitation's time on the card is up: it still waits in the list.
signal folded(id: int)
signal guide_cancelled
## The arrival's action (Vào trận), or its Đóng or time running out.
signal arrival_closed(act: bool)

enum Mode { NONE, INVITE, GUIDE, ARRIVED }

const SECONDS := 15.0
const ACCEPT := "Đồng ý"
const DECLINE := "Bỏ qua"
const CANCEL_GUIDE := "Hủy chỉ đường"
const CLOSE := "Đóng"
## The countdown bar: the accent colour of the primary button, full width at first.
const BAR_COLOR := Color("c46c56")

var mode: Mode = Mode.NONE
## How long the card stays (ReturnCard's is shorter).
var seconds: float = SECONDS
## The invitation on show (INVITE).
var _id: int = 0
var _left: float = 0.0

@onready var _accept: Button = %Accept
@onready var _decline: Button = %Decline
@onready var _bar: ColorRect = %Countdown


func _ready() -> void:
	_accept.pressed.connect(func() -> void: _press(true))
	_decline.pressed.connect(func() -> void: _press(false))
	dismiss()


## Expands Đồng ý / Bỏ qua / Đóng action buttons to >= 44 px height on touch screens (desktop untouched).
func set_touch_enabled(on: bool) -> void:
	TouchUi.apply_min_height(_accept, on, TouchUi.DEFAULT_TOUCH_MIN_HEIGHT)
	TouchUi.apply_min_height(_decline, on, TouchUi.DEFAULT_TOUCH_MIN_HEIGHT)


## Shows invitation `id`; showing it again keeps its time.
func show_invite(id: int, text: String) -> void:
	if mode == Mode.INVITE and _id == id:
		(%Text as Label).text = text
		return
	_id = id
	_show(Mode.INVITE, text, ACCEPT, DECLINE)


## Shows a question with its own two answers as invitation 0 (An's court offer, ONB-04); showing it again keeps its
## time.
func show_question(text: String, accept: String, decline: String) -> void:
	if mode == Mode.INVITE and _id == 0 and visible:
		return
	_id = 0
	_show(Mode.INVITE, text, accept, decline)


## Shows where the player is being led, with a line about the way.
func show_guide(place: String, note: String) -> void:
	_show(Mode.GUIDE, place + "\n" + note, "", CANCEL_GUIDE)


## Shows what can be done at the meeting place; `action` "" has only Đóng. Showing it again keeps its time.
func show_arrived(text: String, action: String) -> void:
	if mode != Mode.ARRIVED:
		_show(Mode.ARRIVED, text, action, CLOSE)


func dismiss() -> void:
	mode = Mode.NONE
	hide()
	set_process(false)


func text() -> String:
	return (%Text as Label).text


## The part of its time the card has left, 1 to 0 (the bar's width).
func time_left() -> float:
	return clampf(_left / seconds, 0.0, 1.0)


func _show(new_mode: Mode, text: String, accept: String, decline: String) -> void:
	mode = new_mode
	(%Text as Label).text = text
	_accept.text = accept
	_accept.visible = not accept.is_empty()
	_decline.text = decline
	_left = seconds
	_bar.visible = mode != Mode.GUIDE
	show()
	set_process(mode != Mode.GUIDE)
	_draw_bar()


func _press(accept: bool) -> void:
	var was := mode
	dismiss()
	match was:
		Mode.INVITE:
			answered.emit(_id, accept)
		Mode.GUIDE:
			guide_cancelled.emit()
		Mode.ARRIVED:
			arrival_closed.emit(accept)


func _process(delta: float) -> void:
	_left -= delta
	_draw_bar()
	if _left > 0.0:
		return
	var was := mode
	dismiss()
	if was == Mode.INVITE:
		folded.emit(_id)
	elif was == Mode.ARRIVED:
		arrival_closed.emit(false)


func _draw_bar() -> void:
	_bar.color = BAR_COLOR
	_bar.custom_minimum_size.x = roundf((_bar.get_parent() as Control).size.x * time_left())
