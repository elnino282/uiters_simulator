class_name LocalInput
extends RefCounted
## The player's keys as an Intent (G8, PD-046; side view G8R, PD-059): A/D or the arrows run left and right; the bb_*
## actions are J throw (hold) or fake (tap), K steal, W/↑/Space/L jump (block, dunk), Shift dash, I super shot. The
## versus screen asks for it once per simulation tick, and only while the match has the keyboard (MINIGAME mode, not
## paused, no text field focused).

const BUTTONS := {&"bb_throw": Intent.THROW, &"bb_steal": Intent.STEAL, &"bb_jump": Intent.JUMP,
		&"bb_dash": Intent.DASH, &"bb_super": Intent.SUPER}

var enabled: bool = true
var _seq: int = 0


func intent(_sim: MatchSim) -> Intent:
	var result := Intent.new()
	_seq += 1
	result.seq = _seq
	if not enabled:
		return result
	result.move = Vector2(Input.get_axis(&"move_left", &"move_right"), 0.0)
	for action: StringName in BUTTONS:
		if Input.is_action_pressed(action):
			result.buttons |= BUTTONS[action]
	return result
