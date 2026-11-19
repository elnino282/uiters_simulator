class_name FootballHowTo
extends Control
## Cách chơi (PD-066): the keys of the player's seat, read from the InputMap, and how kicks go. Before a match it
## offers Vào trận; from the menu only Quay lại. A view only: FootballWiring listens. Esc goes back.

signal start_requested
signal back_requested

## Action suffix → what it does.
const ROWS := [[&"left", &"right", "chạy"], [&"jump", null, "nhảy, đánh đầu"], [&"kick", null, "sút"],
		[&"super", null, "siêu sút (một lần mỗi trận)"]]


func _ready() -> void:
	(%Start as Button).pressed.connect(start_requested.emit)
	(%Back as Button).pressed.connect(back_requested.emit)
	var lines := PackedStringArray()
	for row: Array in ROWS:
		var keys := key_name(row[0])
		if row[1] != null:
			keys += " / " + key_name(row[1])
		lines.append("%s   %s" % [keys, row[2]])
	lines.append("Esc   tạm dừng")
	(%Keys as Label).text = "\n".join(lines)


## `can_start`: shown before a match (Vào trận), or from the menu (only Quay lại).
func setup(can_start: bool) -> void:
	(%Start as Button).visible = can_start


func focus_default() -> void:
	((%Start if (%Start as Button).visible else %Back) as Button).grab_focus()


## The physical key of the player's action `hf_p1_<slot>`.
static func key_name(slot: StringName) -> String:
	for event in InputMap.action_get_events(StringName("hf_p1_%s" % slot)):
		if event is InputEventKey:
			return (event as InputEventKey).as_text_physical_keycode()
	return "?"


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
