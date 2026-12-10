class_name PingpongHowTo
extends VersusHowTo
## Cách chơi of table tennis (PD-104): the shared controls page with table tennis' own lines (its scene). The paddle
## is the pointer or the finger, with no button on screen, so the touch page has no diagram of buttons.


func _ready() -> void:
	super()
	if _mini_layout != null:
		(_mini_layout.get_parent() as Control).hide()
