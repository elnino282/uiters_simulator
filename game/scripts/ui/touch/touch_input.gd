class_name TouchInput
extends RefCounted
## Injects touch widget state into Godot's InputMap via Input.parse_input_event(InputEventAction) so both
## polling (`Input.is_action_pressed` / `get_vector`) and event handlers (`_input` / `_unhandled_input`) receive it.


static func set_action(action: StringName, pressed: bool, strength: float = 1.0) -> void:
	if action == &"":
		return
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	ev.strength = strength if pressed else 0.0
	Input.parse_input_event(ev)

