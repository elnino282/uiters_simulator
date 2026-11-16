class_name LocalInput
extends RefCounted
## The player's keys as an Intent (G8, PD-046): WASD or the arrows move; the bb_* actions are J throw, K steal,
## L or Space block, Shift dash, I pass. The versus screen asks for it once per simulation tick, and only while the
## match has the keyboard (MINIGAME mode, not paused, no text field focused).

const BUTTONS := {&"bb_throw": Intent.THROW, &"bb_steal": Intent.STEAL, &"bb_block": Intent.BLOCK,
		&"bb_dash": Intent.DASH, &"bb_pass": Intent.PASS}

var enabled: bool = true
var _seq: int = 0


func intent(_sim: MatchSim) -> Intent:
	var result := Intent.new()
	_seq += 1
	result.seq = _seq
	if not enabled:
		return result
	result.move = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	for action: StringName in BUTTONS:
		if Input.is_action_pressed(action):
			result.buttons |= BUTTONS[action]
	return result
