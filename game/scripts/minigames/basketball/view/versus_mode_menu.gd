class_name VersusModeMenu
extends Control
## 12 · Chọn kiểu đấu (G8, Figma 61:150, half scale): the four kinds of a Đối kháng match. Đấu NPC 1v1 and 2v2 are
## played offline; Bạn bè 1v1 and 2v2 Online are shown but locked ("Sắp có") until online matches exist. Esc (or Quay
## lại) goes back to the court menu. A view only: VersusWiring listens to its signals.

signal mode_chosen(mode: StringName)
signal back_requested

const SOON := "Sắp có"
## The "Chọn" button of each mode.
const BUTTONS := {&"npc_1v1": ^"%Npc1v1", &"npc_2v2": ^"%Npc2v2", &"friend_1v1": ^"%Friend1v1", &"online_2v2": ^"%Online2v2"}
const ONLINE_MODES: Array[StringName] = [&"friend_1v1", &"online_2v2"]


func _ready() -> void:
	for mode: StringName in BUTTONS:
		(get_node(BUTTONS[mode]) as Button).pressed.connect(mode_chosen.emit.bind(mode))
	(%Back as Button).pressed.connect(back_requested.emit)
	set_online_enabled(false)


## Keyboard focus on Đấu NPC 1v1 (the wiring calls it when the menu opens in the game).
func focus_default() -> void:
	(%Npc1v1 as Button).grab_focus()


## Unlocks Bạn bè 1v1 and 2v2 Online; locked, their buttons are disabled and a "Sắp có" chip sits by the name.
func set_online_enabled(on: bool) -> void:
	for mode in ONLINE_MODES:
		var button := get_node(BUTTONS[mode]) as Button
		button.disabled = not on
		button.tooltip_text = "" if on else SOON
	(%Friend1v1Soon as Control).visible = not on
	(%Online2v2Soon as Control).visible = not on


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
