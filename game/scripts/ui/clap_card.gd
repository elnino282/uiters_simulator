class_name ClapCard
extends PanelContainer
## Someone nearby just finished a song at the piano (PD-094): "<tên> vừa đàn xong" and Vỗ tay (V, or the button). Not
## modal: the player keeps walking, nothing of the piano opens, and the card goes by itself after PianoRules.CLAP_SECONDS.
## A view only: `clapped` names the pianist's peer.

signal clapped(pianist_id: int)

const TEXT_FORMAT := "%s vừa đàn xong"
const ACTION := &"piano_clap"

var _pianist: int = 0
var _left: float = 0.0


func _ready() -> void:
	(%Clap as Button).pressed.connect(_clap)
	hide()
	set_process(false)


## Offers to clap for the peer `pianist_id`; a newer play replaces the one on show.
func offer(display_name: String, pianist_id: int) -> void:
	_pianist = pianist_id
	(%Text as Label).text = TEXT_FORMAT % display_name
	_left = PianoRules.CLAP_SECONDS
	show()
	set_process(true)


## The pianist of the card on show, 0 when hidden.
func pianist() -> int:
	return _pianist if visible else 0


func dismiss() -> void:
	hide()
	set_process(false)


func set_touch_enabled(on: bool) -> void:
	(%ClapKey as Control).visible = not on
	TouchUi.apply_min_height(%Clap as Button, on)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(ACTION):
		get_viewport().set_input_as_handled()
		_clap()


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		dismiss()


func _clap() -> void:
	dismiss()
	clapped.emit(_pianist)
