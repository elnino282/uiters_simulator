class_name FootballMenu
extends Control
## Sân bóng đá UIT (PD-066): a 1v1 against the computer at Dễ, Vừa or Khó, the controls page, or back to the campus.
## A view only: FootballWiring listens to its signals. Esc (or Rời sân) goes back to the campus.

signal level_chosen(level: StringName)
signal how_to_requested
signal back_requested

const LEVELS := {&"easy": ^"%Easy", &"normal": ^"%Normal", &"hard": ^"%Hard"}


func _ready() -> void:
	for level: StringName in LEVELS:
		(get_node(LEVELS[level]) as Button).pressed.connect(level_chosen.emit.bind(level))
	(%HowTo as Button).pressed.connect(how_to_requested.emit)
	(%Back as Button).pressed.connect(back_requested.emit)


## Keyboard focus on Vừa (the wiring calls it when the menu opens in the game).
func focus_default() -> void:
	(%Normal as Button).grab_focus()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
