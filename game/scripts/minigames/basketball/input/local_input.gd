class_name LocalInput
extends RefCounted
## The player's keys as an Intent (G8, PD-046; side view G8R, PD-059; G8T, PD-061): A/D or the arrows run left and
## right; W/↑/Space/L jump; J is the action button (shoot on the floor, shoot or dunk in the air, steal without the
## ball); K steals too; S/↓ (`move_down`) pump fakes with the ball or plants a block stance without it; Shift dashes,
## and so does a second tap of a direction soon after the first; I super shot. The versus screen asks for it once per
## simulation tick, and only while the match has the keyboard (MINIGAME mode, not paused, no text field focused). When
## the keyboard is taken away (not `enabled`, interrupt()) the Intent says CANCEL instead of letting the keys go, and a
## key held through it must be pressed again.

const BUTTONS := {&"bb_throw": Intent.THROW, &"bb_steal": Intent.STEAL, &"bb_jump": Intent.JUMP,
		&"bb_dash": Intent.DASH, &"bb_super": Intent.SUPER, &"move_down": Intent.DOWN}
## A direction pressed again within this many ticks of letting it go is a dash (a double tap).
const DOUBLE_TAP_TICKS := 27

var enabled: bool = true
var _seq: int = 0
## Per direction (left, right): held on the last tick, and the tick it was last let go.
var _held: Array[bool] = [false, false]
var _released_at: Array[int] = [-1000, -1000]
var _tick: int = 0
var _interrupted: bool = false
## Actions held when the keyboard was taken away: they wait for a new press.
var _stale: Array[StringName] = []
## Buttons pressed between two simulation ticks (latch()), and the buttons of the last Intent.
var _latched: int = 0
var _last_buttons: int = 0


func intent(_sim: MatchSim) -> Intent:
	var result := Intent.new()
	_seq += 1
	result.seq = _seq
	if not enabled or _interrupted:
		_interrupted = false
		_held = [false, false]
		_latched = 0
		_last_buttons = 0
		_stale.assign(BUTTONS.keys().filter(Input.is_action_pressed))
		result.buttons = Intent.CANCEL
		return result
	result.move = Vector2(Input.get_axis(&"move_left", &"move_right"), 0.0)
	result.buttons = _buttons() | _latched
	_latched = 0
	if double_tap(Input.is_action_pressed(&"move_left"), Input.is_action_pressed(&"move_right")):
		result.buttons |= Intent.DASH
	_last_buttons = result.buttons
	return result


## The keyboard was taken away for a moment (the window or the tab lost the focus, a touch was cut off).
func interrupt() -> void:
	_interrupted = true


## A frame without a simulation tick (slow motion): a key tapped now still counts on the next tick.
func latch() -> void:
	if enabled and not _interrupted:
		_latched |= _buttons() & ~_last_buttons


func _buttons() -> int:
	var held := 0
	for action: StringName in BUTTONS:
		if not Input.is_action_pressed(action):
			_stale.erase(action)
		elif action not in _stale:
			held |= BUTTONS[action]
	return held


## Feeds this tick's direction keys; true on the tick a direction is pressed again soon after it was let go.
func double_tap(left: bool, right: bool) -> bool:
	_tick += 1
	var tapped := false
	for index in 2:
		var down := left if index == 0 else right
		if down and not _held[index] and _tick - _released_at[index] <= DOUBLE_TAP_TICKS:
			tapped = true
			_released_at[index] = -1000  # a third tap needs a new pair
		elif not down and _held[index]:
			_released_at[index] = _tick
		_held[index] = down
	return tapped
