class_name VersusDifficulty
extends Control
## 13 · Đấu NPC: chọn độ khó (G8; v2 G8R, Figma 109:287, half scale): Dễ / Vừa / Khó for a match against the computer, beside
## the rules of a match. A level is picked on its row (Vừa at first) and "Bắt đầu trận" confirms it. Esc (or Quay
## lại) goes back to the kinds of match. A view only: VersusWiring listens to its signals.

signal difficulty_chosen(level: StringName)
signal back_requested

## The heading of each kind of match against the computer.
const TITLES := {&"npc_1v1": "Đấu NPC 1v1"}
## The row of each level.
const ROWS := {&"easy": ^"%Easy", &"normal": ^"%Normal", &"hard": ^"%Hard"}


func _ready() -> void:
	var group := ButtonGroup.new()
	for id: StringName in ROWS:
		(get_node(ROWS[id]) as Button).button_group = group
	(%Start as Button).pressed.connect(func() -> void: difficulty_chosen.emit(level()))
	(%Back as Button).pressed.connect(back_requested.emit)


## Names the kind of match in the heading: &"npc_1v1" (the only one since the side view, PD-059).
func setup(mode: StringName) -> void:
	(%Heading as Label).text = TITLES.get(mode, TITLES[&"npc_1v1"])


## The level picked now: &"easy", &"normal" or &"hard".
func level() -> StringName:
	for id: StringName in ROWS:
		if (get_node(ROWS[id]) as Button).button_pressed:
			return id
	return &"normal"


## Keyboard focus on Bắt đầu trận (the wiring calls it when the screen opens in the game).
func focus_default() -> void:
	(%Start as Button).grab_focus()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
